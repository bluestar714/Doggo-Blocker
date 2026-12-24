import Foundation

/// いつ犬を出すかを決める。時刻と利用状況は外から渡すので、単体でテストできる。
struct DoggoScheduler {
    enum Action: Equatable {
        case appear
        case breakStarted
        case breakEnded
    }

    enum Status: Equatable {
        case waiting(until: Date)
        case onBreak(until: Date)
        case away
        case deferred(BusyReason)
    }

    private enum Phase {
        case waiting(due: Date)
        case onBreak(end: Date, nextDog: Date)
    }

    /// これ以上操作がなければ、時間が来ても犬を出さずに待つ
    static let holdIdle: TimeInterval = 60
    /// 会議や動画が終わってから犬を出すまでの猶予
    static let graceAfterBusy: TimeInterval = 30
    /// ポモドーロの休憩中に作業を続けていると、この間隔で犬が来る
    static let breakNagInterval: TimeInterval = 30
    /// 休憩中、この秒数以内に操作があれば作業中とみなす
    static let breakActiveIdle: TimeInterval = 10

    let settings: TimingSettings
    private(set) var status: Status
    private var phase: Phase
    private var lastTick: Date
    private var lastBusy: (date: Date, reason: BusyReason)?

    init(settings: TimingSettings, now: Date) {
        self.settings = settings
        lastTick = now
        let due = now.addingTimeInterval(settings.waitDuration)
        phase = .waiting(due: due)
        status = .waiting(until: due)
    }

    /// これ以上離席したら休憩したとみなし、待ち時間を最初から数え直す
    private var resetIdle: TimeInterval {
        settings.mode == .mischief ? Self.holdIdle : 300
    }

    /// 1秒ごとに呼ぶ。`busy` は必要なときだけ評価する。
    mutating func tick(now: Date, idle: TimeInterval, busy: () -> BusyReason?) -> Action? {
        // スリープ中はタイマーが止まるので、前回からの空きも離席として扱う
        let gap = now.timeIntervalSince(lastTick)
        lastTick = now
        if settings.skipWhenAway, gap >= resetIdle {
            restart(now: now)
            return nil
        }

        switch phase {
        case .waiting(let due):
            return tickWaiting(due: due, now: now, idle: idle, busy: busy)
        case .onBreak(let end, let nextDog):
            return tickBreak(end: end, nextDog: nextDog, now: now, idle: idle, busy: busy)
        }
    }

    private mutating func tickWaiting(
        due: Date, now: Date, idle: TimeInterval, busy: () -> BusyReason?
    ) -> Action? {
        let isIdle = settings.skipWhenAway && idle >= Self.holdIdle
        let isDue = now >= due
        guard isDue || isIdle else {
            status = .waiting(until: due)
            return nil
        }

        let reason = busy()
        // 動画や会議を見ている間は、操作がなくても離席ではない
        if isIdle, reason == nil {
            if idle >= resetIdle { restart(now: now) }
            status = .away
            return nil
        }
        guard isDue else {
            status = .waiting(until: due)
            return nil
        }
        if settings.deferWhenBusy {
            if let reason { lastBusy = (now, reason) }
            if let lastBusy, now.timeIntervalSince(lastBusy.date) < Self.graceAfterBusy {
                status = .deferred(lastBusy.reason)
                return nil
            }
        }

        restart(now: now)
        guard settings.mode == .pomodoro else { return .appear }
        let end = now.addingTimeInterval(settings.breakDuration)
        phase = .onBreak(end: end, nextDog: now.addingTimeInterval(Self.breakNagInterval))
        status = .onBreak(until: end)
        return .breakStarted
    }

    private mutating func tickBreak(
        end: Date, nextDog: Date, now: Date, idle: TimeInterval, busy: () -> BusyReason?
    ) -> Action? {
        func isBlocked() -> Bool { settings.deferWhenBusy && busy() != nil }

        if now >= end {
            restart(now: now)
            return isBlocked() ? nil : .breakEnded
        }
        // 終了の合図と重ならないよう、終わり際には出さない
        guard now >= nextDog, idle < Self.breakActiveIdle,
              end.timeIntervalSince(now) > Self.breakActiveIdle else { return nil }
        phase = .onBreak(end: end, nextDog: now.addingTimeInterval(Self.breakNagInterval))
        return isBlocked() ? nil : .appear
    }

    private mutating func restart(now: Date) {
        let due = now.addingTimeInterval(settings.waitDuration)
        phase = .waiting(due: due)
        status = .waiting(until: due)
        lastBusy = nil
    }
}
