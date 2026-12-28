import Foundation

enum TimingMode: String, CaseIterable, Identifiable, Sendable {
    case mischief
    case interval
    case pomodoro

    var id: Self { self }

    var title: String {
        switch self {
        case .mischief: "いたずら"
        case .interval: "一定間隔"
        case .pomodoro: "ポモドーロ"
        }
    }
}

/// 犬が出るタイミングの設定。範囲外の値は読み込み時に丸める。
struct TimingSettings: Equatable, Sendable {
    static let frequencyRange: ClosedRange<Double> = 10...90
    static let intervalRange = 1...120
    static let workRange = 5...90
    static let breakRange = 1...30

    var mode: TimingMode = .mischief
    var frequency: Double = 30
    var intervalMinutes = 20
    var workMinutes = 25
    var breakMinutes = 5
    /// 離席中は犬を出さない
    var skipWhenAway = true
    /// 会議中・動画再生中は犬を延期する
    var deferWhenBusy = true

    /// いたずらモードの間隔。10% で 50 秒、90% で 10 秒。最長の妨害（5 秒）より必ず長い。
    static func mischiefInterval(forFrequency frequency: Double) -> TimeInterval {
        55 - frequency / 2
    }

    /// 次の犬（ポモドーロでは休憩開始）までの秒数
    var waitDuration: TimeInterval {
        switch mode {
        case .mischief: Self.mischiefInterval(forFrequency: frequency)
        case .interval: TimeInterval(intervalMinutes * 60)
        case .pomodoro: TimeInterval(workMinutes * 60)
        }
    }

    var breakDuration: TimeInterval { TimeInterval(breakMinutes * 60) }
}

extension TimingSettings {
    private enum Keys {
        static let mode = "timingMode"
        static let frequency = "frequency"
        static let intervalMinutes = "intervalMinutes"
        static let workMinutes = "workMinutes"
        static let breakMinutes = "breakMinutes"
        static let skipWhenAway = "skipWhenAway"
        static let deferWhenBusy = "deferWhenBusy"
    }

    init(defaults: UserDefaults) {
        func value<T: Comparable>(_ key: String, _ fallback: T, in range: ClosedRange<T>) -> T {
            min(max(defaults.object(forKey: key) as? T ?? fallback, range.lowerBound), range.upperBound)
        }
        mode = defaults.string(forKey: Keys.mode).flatMap(TimingMode.init) ?? mode
        frequency = value(Keys.frequency, frequency, in: Self.frequencyRange)
        intervalMinutes = value(Keys.intervalMinutes, intervalMinutes, in: Self.intervalRange)
        workMinutes = value(Keys.workMinutes, workMinutes, in: Self.workRange)
        breakMinutes = value(Keys.breakMinutes, breakMinutes, in: Self.breakRange)
        skipWhenAway = defaults.object(forKey: Keys.skipWhenAway) as? Bool ?? skipWhenAway
        deferWhenBusy = defaults.object(forKey: Keys.deferWhenBusy) as? Bool ?? deferWhenBusy
    }

    func save(to defaults: UserDefaults) {
        defaults.set(mode.rawValue, forKey: Keys.mode)
        defaults.set(frequency, forKey: Keys.frequency)
        defaults.set(intervalMinutes, forKey: Keys.intervalMinutes)
        defaults.set(workMinutes, forKey: Keys.workMinutes)
        defaults.set(breakMinutes, forKey: Keys.breakMinutes)
        defaults.set(skipWhenAway, forKey: Keys.skipWhenAway)
        defaults.set(deferWhenBusy, forKey: Keys.deferWhenBusy)
    }
}
