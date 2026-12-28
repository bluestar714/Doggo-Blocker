import CoreAudio
import CoreGraphics
import CoreMediaIO
import Foundation
import IOKit.pwr_mgt

/// 犬を延期する理由
enum BusyReason: Equatable, Sendable {
    case microphone
    case camera
    /// 画面スリープを抑止しているアプリ（動画、ビデオ会議、プレゼンテーションなど）
    case keepingDisplayAwake(app: String)

    var label: String {
        switch self {
        case .microphone: "マイク使用中"
        case .camera: "カメラ使用中"
        case .keepingDisplayAwake(let app): "動画・会議中: \(app)"
        }
    }
}

/// 利用状況を調べる。録音や撮影はせず「使用中か」だけを見るので、権限の許可は要らない。
enum ActivityMonitor {
    /// 最後のキーボード・マウス操作からの秒数
    static func idleSeconds() -> TimeInterval {
        // CGEventType にない「すべてのイベント」を表す値（kCGAnyInputEventType）
        guard let anyInput = CGEventType(rawValue: ~0) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    }

    static func busyReason() -> BusyReason? {
        if isCameraInUse() { return .camera }
        if isMicrophoneInUse() { return .microphone }
        return appKeepingDisplayAwake().map { .keepingDisplayAwake(app: $0) }
    }

    // MARK: - マイク

    /// 「Hey Siri」の待ち受けなど、常時マイクを使うシステムのプロセス
    private static let ignoredAudioBundleIDs: Set<String> = [
        "com.apple.CoreSpeech", "com.apple.corespeechd",
    ]

    private static func isMicrophoneInUse() -> Bool {
        var address = audioAddress(kAudioHardwarePropertyProcessObjectList)
        let system = AudioObjectID(kAudioObjectSystemObject)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr, size > 0 else { return false }
        var processes = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &processes) == noErr else { return false }
        let count = Int(size) / MemoryLayout<AudioObjectID>.size

        return processes.prefix(count).contains { process in
            var running: UInt32 = 0
            var runningSize = UInt32(MemoryLayout<UInt32>.size)
            var runningAddress = audioAddress(kAudioProcessPropertyIsRunningInput)
            guard AudioObjectGetPropertyData(process, &runningAddress, 0, nil, &runningSize, &running) == noErr,
                  running != 0 else { return false }
            return !ignoredAudioBundleIDs.contains(bundleID(of: process) ?? "")
        }
    }

    private static func bundleID(of process: AudioObjectID) -> String? {
        var address = audioAddress(kAudioProcessPropertyBundleID)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(process, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }

    private static func audioAddress(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
    }

    // MARK: - カメラ

    private static func isCameraInUse() -> Bool {
        var address = cameraAddress(kCMIOHardwarePropertyDevices)
        let system = CMIOObjectID(kCMIOObjectSystemObject)
        var size: UInt32 = 0
        guard CMIOObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr, size > 0 else { return false }
        var devices = [CMIOObjectID](repeating: 0, count: Int(size) / MemoryLayout<CMIOObjectID>.size)
        var used: UInt32 = 0
        guard CMIOObjectGetPropertyData(system, &address, 0, nil, size, &used, &devices) == noErr else { return false }

        return devices.prefix(Int(used) / MemoryLayout<CMIOObjectID>.size).contains { device in
            var running: UInt32 = 0
            var runningUsed: UInt32 = 0
            var runningAddress = cameraAddress(kCMIODevicePropertyDeviceIsRunningSomewhere)
            let status = CMIOObjectGetPropertyData(
                device, &runningAddress, 0, nil, UInt32(MemoryLayout<UInt32>.size), &runningUsed, &running)
            return status == noErr && running != 0
        }
    }

    private static func cameraAddress(_ selector: Int) -> CMIOObjectPropertyAddress {
        CMIOObjectPropertyAddress(
            mSelector: CMIOObjectPropertySelector(selector),
            mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
            mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
    }

    // MARK: - 画面スリープの抑止

    /// 動画とは関係なく画面を点けておくためのツール
    private static let ignoredAwakeProcesses: Set<String> = ["caffeinate", "Amphetamine", "KeepingYouAwake"]

    private static func appKeepingDisplayAwake() -> String? {
        var result: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&result) == kIOReturnSuccess,
              let assertions = result?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return nil }
        return displayAwakeProcess(in: assertions.sorted { $0.key.intValue < $1.key.intValue }.flatMap(\.value))
    }

    static func displayAwakeProcess(in assertions: [[String: Any]]) -> String? {
        let types: Set<String> = ["PreventUserIdleDisplaySleep", "NoDisplaySleepAssertion"]
        for assertion in assertions {
            guard let type = assertion["AssertType"] as? String, types.contains(type),
                  (assertion["AssertLevel"] as? Int ?? 255) != 0 else { continue }
            let name = assertion["Process Name"] as? String ?? "不明なアプリ"
            if !ignoredAwakeProcesses.contains(name) { return name }
        }
        return nil
    }
}
