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

    private enum Keys {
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
        case .appear: showDoggo(.random())
        case .breakStarted, .breakEnded: showDoggo(.bark)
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

    /// 選んだ犬に、ほかの犬種から選んだなかまを加える
    nonisolated static func pack(leader: Breed, others: [Breed], size: Int) -> [Breed] {
        let companions = others.filter { $0.id != leader.id }.shuffled().prefix(max(0, size - 1))
        return ([leader] + companions).shuffled()
    }

    /// 設定を確かめるため、すぐに犬を出す
    func preview() {
        showDoggo(.bark)
    }

    private func showDoggo(_ behavior: DoggoBehavior) {
        guard let breed = selectedBreed,
              let screen = NSScreen.main ?? NSScreen.screens.first else { return }

        let breeds = Self.pack(
            leader: breed, others: store.breeds, size: Self.effectivePackSize(packSize, isUnlocked: packStore.isUnlocked))
        let doggos = breeds.enumerated().map { slot, breed in
            DoggoObstruction(
                behavior: behavior, breed: breed, screenSize: screen.frame.size, size: dogSize,
                slot: slot, count: breeds.count)
        }
        overlayWindow.show(doggos, on: screen)

        clearTask?.cancel()
        clearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(behavior.duration))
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
