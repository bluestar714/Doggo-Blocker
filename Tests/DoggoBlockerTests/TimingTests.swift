import XCTest
@testable import DoggoBlocker

final class TimingTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    private func settings(_ mode: TimingMode) -> TimingSettings {
        var settings = TimingSettings()
        settings.mode = mode
        return settings
    }

    /// 1秒ずつ進め、起きた動作とその秒数を返す
    private func run(
        _ scheduler: inout DoggoScheduler, _ seconds: ClosedRange<Int>,
        idle: (Int) -> TimeInterval = { _ in 0 }, busy: (Int) -> BusyReason? = { _ in nil }
    ) -> [Int: DoggoScheduler.Action] {
        var actions: [Int: DoggoScheduler.Action] = [:]
        for second in seconds {
            actions[second] = scheduler.tick(
                now: start.addingTimeInterval(TimeInterval(second)), idle: idle(second), busy: { busy(second) })
        }
        return actions
    }

    func testMischiefIntervalExceedsLongestObstruction() {
        let longest = DoggoBehavior.allCases.map(\.duration).max()!
        XCTAssertGreaterThan(TimingSettings.mischiefInterval(forFrequency: 90), longest)
    }

    func testIntervalRepeats() {
        var scheduler = DoggoScheduler(settings: settings(.interval), now: start)
        XCTAssertEqual(run(&scheduler, 1...2500), [1200: .appear, 2400: .appear])
    }

    func testShortAbsenceHoldsUntilReturn() {
        var scheduler = DoggoScheduler(settings: settings(.interval), now: start)
        // 1100秒から離席し、1250秒に戻る
        let actions = run(&scheduler, 1...1300, idle: { (1100..<1250).contains($0) ? Double($0 - 1100) : 0 })
        XCTAssertEqual(actions, [1250: .appear])
    }

    func testLongAbsenceRestartsCountdown() {
        var scheduler = DoggoScheduler(settings: settings(.interval), now: start)
        let actions = run(&scheduler, 1...2700, idle: { (1000..<1400).contains($0) ? Double($0 - 1000) : 0 })
        XCTAssertEqual(actions, [2599: .appear])
    }

    func testSleepCountsAsAbsence() {
        var scheduler = DoggoScheduler(settings: settings(.interval), now: start)
        XCTAssertEqual(run(&scheduler, 1...100), [:])
        XCTAssertEqual(run(&scheduler, 5000...6100), [:])
        XCTAssertEqual(scheduler.status, .waiting(until: start.addingTimeInterval(6200)))
    }

    func testAwayDetectionCanBeDisabled() {
        var off = settings(.interval)
        off.skipWhenAway = false
        var scheduler = DoggoScheduler(settings: off, now: start)
        XCTAssertEqual(run(&scheduler, 1...1300, idle: { Double($0) }), [1200: .appear])
    }

    func testBusyDefersWithGrace() {
        var scheduler = DoggoScheduler(settings: settings(.interval), now: start)
        // 動画を見ていて操作がなくても、離席とはみなさない
        let idle: (Int) -> TimeInterval = { $0 <= 2000 ? Double($0) : 0 }
        let busy: (Int) -> BusyReason? = { $0 <= 2000 ? .camera : nil }
        XCTAssertEqual(run(&scheduler, 1...2000, idle: idle, busy: busy), [:])
        XCTAssertEqual(scheduler.status, .deferred(.camera))
        XCTAssertEqual(run(&scheduler, 2001...2100, idle: idle, busy: busy), [2030: .appear])
    }

    func testBusyDeferralCanBeDisabled() {
        var off = settings(.interval)
        off.deferWhenBusy = false
        var scheduler = DoggoScheduler(settings: off, now: start)
        XCTAssertEqual(run(&scheduler, 1...1300, busy: { _ in .microphone }), [1200: .appear])
    }

    func testPomodoroCycleWhenRestingProperly() {
        var scheduler = DoggoScheduler(settings: settings(.pomodoro), now: start)
        // 休憩開始の1500秒で手を止め、1800秒の終了後に戻る
        let actions = run(&scheduler, 1...3300, idle: { (1500...1800).contains($0) ? Double($0 - 1500) + 10 : 0 })
        XCTAssertEqual(actions, [1500: .breakStarted, 1800: .breakEnded, 3300: .breakStarted])
    }

    func testPomodoroNagsWhileWorkingThroughBreak() {
        var scheduler = DoggoScheduler(settings: settings(.pomodoro), now: start)
        let actions = run(&scheduler, 1...1800)
        XCTAssertEqual(actions.filter { $0.value == .appear }.keys.sorted(), Array(stride(from: 1530, to: 1800, by: 30)))
        XCTAssertEqual(actions[1800], .breakEnded)
    }

    func testSettingsRoundTripAndClamp() throws {
        let name = "DoggoBlockerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertEqual(TimingSettings(defaults: defaults), TimingSettings())

        var changed = settings(.pomodoro)
        changed.workMinutes = 50
        changed.skipWhenAway = false
        changed.save(to: defaults)
        XCTAssertEqual(TimingSettings(defaults: defaults), changed)

        defaults.set(9999, forKey: "intervalMinutes")
        XCTAssertEqual(TimingSettings(defaults: defaults).intervalMinutes, 120)
    }

    func testDisplayAwakeDetection() {
        func assertion(_ type: String, _ process: String) -> [String: Any] {
            ["AssertType": type, "AssertLevel": 255, "Process Name": process]
        }
        XCTAssertNil(ActivityMonitor.displayAwakeProcess(in: [
            assertion("PreventUserIdleSystemSleep", "powerd"),
            assertion("PreventUserIdleDisplaySleep", "caffeinate"),
        ]))
        XCTAssertEqual(ActivityMonitor.displayAwakeProcess(in: [
            assertion("NoDisplaySleepAssertion", "Google Chrome"),
        ]), "Google Chrome")
    }
}
