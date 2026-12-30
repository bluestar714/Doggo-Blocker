import AppKit

@MainActor
final class DoggoManager: ObservableObject {
    static let shared = DoggoManager()

    nonisolated static let defaultBreedID = "shiba"

    @Published var isPaused = false {
        didSet { isPaused ? stop() : start() }
    }
    @Published var timing: TimingSettings {
        didSet {
            guard timing != oldValue else { return }
            timing.save(to: defaults)
            if !isPaused { start() }
        }
    }
    /// メニューと設定画面に出す現在の状態
    @Published private(set) var statusText = ""
    @Published var breedID: String {
        didSet { defaults.set(breedID, forKey: Keys.breedID) }
    }

    /// 犬のサイズ（%）
    @Published var dogSize: Double {
        didSet { defaults.set(dogSize, forKey: Keys.dogSize) }
    }

    static let packRange = 1...3
    /// いっしょに出す犬の数の設定。2匹以上は「なかまパック」の購入が必要
    @Published var packSize: Int {
        didSet { defaults.set(packSize, forKey: Keys.packSize) }
    }

    /// 2匹目以降の犬種。nil は「おまかせ」（毎回ランダム）
    @Published var companionIDs: [String?] {
        didSet { defaults.set(companionIDs.map { $0 ?? "" }, forKey: Keys.companionIDs) }
    }

    private enum Keys {
        static let companionIDs = "companionIDs"
        static let packSize = "packSize"
        static let dogSize = "dogSize"
        static let breedID = "breedID"
    }

    private let defaults = UserDefaults.standard
    private let store = BreedStore.shared
    private let packStore = PackStore.shared
    private var timer: Timer?
    private var scheduler: DoggoScheduler?
    private var clearTask: Task<Void, Never>?
    private lazy var overlayWindow = OverlayWindow()

    private init() {
        timing = TimingSettings(defaults: defaults)
        let size = defaults.object(forKey: Keys.dogSize) as? Double ?? DoggoObstruction.defaultSize
        dogSize = min(max(size, DoggoObstruction.sizeRange.lowerBound), DoggoObstruction.sizeRange.upperBound)
        let pack = defaults.object(forKey: Keys.packSize) as? Int ?? Self.packRange.lowerBound
        packSize = min(max(pack, Self.packRange.lowerBound), Self.packRange.upperBound)
        let companions = defaults.stringArray(forKey: Keys.companionIDs) ?? []
        companionIDs = (0..<(Self.packRange.upperBound - 1)).map {
            companions.indices.contains($0) && !companions[$0].isEmpty ? companions[$0] : nil
        }
        breedID = defaults.string(forKey: Keys.breedID) ?? Self.defaultBreedID
    }

    /// 選択中の犬種。削除されたか、未購入で選べなければ既定の犬種を使う。
    var selectedBreed: Breed? {
        store.breed(id: breedID).flatMap { canUse($0) ? $0 : nil } ?? store.breed(id: Self.defaultBreedID) ?? store.breeds.first
    }

    func canUse(_ breed: Breed) -> Bool {
        packStore.isUnlocked || breed.isFree
    }

    /// 設定に従って、待ち時間を最初から数え始める
    func start() {
        timer?.invalidate()
        scheduler = DoggoScheduler(settings: timing, now: Date())
        updateStatusText()
        let timer = Timer(timeInterval: 1, repeats: true) { _ in
            Task { @MainActor in
                DoggoManager.shared.tick()
            }
        }
        timer.tolerance = 0.2
        // メニューを開いている間も止まらないよう common モードで動かす
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stop() {
        timer?.invalidate()
        timer = nil
        scheduler = nil
        clearObstruction()
        updateStatusText()
    }

    private func tick() {
        let action = scheduler?.tick(
            now: Date(), idle: ActivityMonitor.idleSeconds(), busy: ActivityMonitor.busyReason)
        updateStatusText()
        switch action {
        case .appear: showDoggos { .random() }
        // 休憩の合図なので全員で吠える
        case .breakStarted, .breakEnded: showDoggos { .bark }
        case nil: break
        }
    }

    private func updateStatusText() {
        let text = scheduler.map { Self.statusText($0.status, now: Date()) } ?? "一時停止中"
        // 変化がないときに画面を更新しない
        if text != statusText { statusText = text }
    }

    nonisolated static func statusText(_ status: DoggoScheduler.Status, now: Date) -> String {
        func remaining(_ date: Date) -> String {
            let seconds = max(0, date.timeIntervalSince(now))
            return seconds < 60 ? "1分未満" : "約\(Int((seconds / 60).rounded(.up)))分"
        }
        return switch status {
        case .waiting(let date): "次の犬まで \(remaining(date))"
        case .onBreak(let date): "休憩中 残り\(remaining(date))"
        case .away: "離席中のため待機"
        case .deferred(let reason): "延期中（\(reason.label)）"
        }
    }

    /// 未購入（返金後を含む）なら、設定にかかわらず1匹にする
    nonisolated static func effectivePackSize(_ size: Int, isUnlocked: Bool) -> Int {
        isUnlocked ? size : 1
    }

    /// いっしょに出る犬種。`companionIDs` が nil（おまかせ）か見つからない犬は、ほかと重ならない犬種から選ぶ
    nonisolated static func pack(leader: Breed, companionIDs: [String?], breeds: [Breed]) -> [Breed] {
        let chosen = companionIDs.map { id in breeds.first { $0.id == id } }
        let used = Set(([leader] + chosen.compactMap { $0 }).map(\.id))
        var candidates = breeds.filter { !used.contains($0.id) }.shuffled()
        return [leader] + chosen.map { $0 ?? candidates.popLast() ?? leader }
    }

    /// 設定を確かめるため、すぐに犬を出す
    func preview() {
        // 1匹なら大きさを見やすいよう、その場で吠えさせる
        let isPack = Self.effectivePackSize(packSize, isUnlocked: packStore.isUnlocked) > 1
        showDoggos { isPack ? .random() : .bark }
    }

    /// - Parameter behavior: 1匹ごとに呼ばれ、その犬の行動を返す
    private func showDoggos(_ behavior: () -> DoggoBehavior) {
        guard let breed = selectedBreed,
              let screen = NSScreen.main ?? NSScreen.screens.first else { return }

        let size = Self.effectivePackSize(packSize, isUnlocked: packStore.isUnlocked)
        let breeds = Self.pack(
            leader: breed, companionIDs: Array(companionIDs.prefix(size - 1)), breeds: store.breeds).shuffled()
        let doggos = breeds.enumerated().map { slot, breed in
            DoggoObstruction(
                behavior: behavior(), breed: breed, screenSize: screen.frame.size, size: dogSize,
                slot: slot, count: breeds.count)
        }
        overlayWindow.show(doggos, on: screen)

        // 先に終わった犬は自分で消えるので、いちばん長い犬を待つ
        let duration = doggos.map(\.behavior.duration).max() ?? 0
        clearTask?.cancel()
        clearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled else { return }
            self?.clearObstruction()
        }
    }

    func clearObstruction() {
        clearTask?.cancel()
        clearTask = nil
        overlayWindow.clear()
    }
}
