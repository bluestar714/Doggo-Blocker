import AppKit

@MainActor
final class DoggoManager: ObservableObject {
    static let shared = DoggoManager()

    static let frequencyRange: ClosedRange<Double> = 10...90
    static let defaultBreedID = "shiba"

    @Published var isPaused = false {
        didSet { if isPaused { clearObstruction() } }
    }
    @Published var frequency: Double {
        didSet {
            defaults.set(frequency, forKey: Keys.frequency)
            startTimer()
        }
    }
    @Published var breedID: String {
        didSet { defaults.set(breedID, forKey: Keys.breedID) }
    }

    private enum Keys {
        static let frequency = "frequency"
        static let breedID = "breedID"
    }

    private let defaults = UserDefaults.standard
    private let store = BreedStore.shared
    private var timer: Timer?
    private var clearTask: Task<Void, Never>?
    private lazy var overlayWindow = OverlayWindow()

    private init() {
        let saved = defaults.object(forKey: Keys.frequency) as? Double ?? 30
        frequency = min(max(saved, Self.frequencyRange.lowerBound), Self.frequencyRange.upperBound)
        breedID = defaults.string(forKey: Keys.breedID) ?? Self.defaultBreedID
    }

    /// 選択中の犬種。削除されていれば既定の犬種を使う。
    var selectedBreed: Breed? {
        store.breed(id: breedID) ?? store.breed(id: Self.defaultBreedID) ?? store.breeds.first
    }

    /// 頻度 10% で 50 秒、90% で 10 秒。最長の妨害（5 秒）より必ず長い。
    nonisolated static func interval(forFrequency frequency: Double) -> TimeInterval {
        55 - frequency / 2
    }

    func startTimer() {
        timer?.invalidate()
        let interval = Self.interval(forFrequency: frequency)
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            Task { @MainActor in
                DoggoManager.shared.triggerObstruction()
            }
        }
    }

    func triggerObstruction() {
        guard !isPaused, let breed = selectedBreed,
              let screen = NSScreen.main ?? NSScreen.screens.first else { return }

        let doggo = DoggoObstruction(behavior: .random(), breed: breed, screenSize: screen.frame.size)
        overlayWindow.show(doggo, on: screen)

        clearTask?.cancel()
        clearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(doggo.behavior.duration))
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
