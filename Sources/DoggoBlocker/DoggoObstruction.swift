import Foundation

enum DoggoBehavior: String, CaseIterable, Sendable {
    case walkAcross
    case sitOnWork
    case bark
    case playfulZoom

    var duration: Double {
        switch self {
        case .walkAcross: 3
        case .sitOnWork: 5
        case .bark: 2
        case .playfulZoom: 4
        }
    }

    /// 画面上を移動する行動か
    var isMoving: Bool {
        switch self {
        case .walkAcross, .playfulZoom: true
        case .sitOnWork, .bark: false
        }
    }

    static func random() -> DoggoBehavior {
        switch Int.random(in: 1...10) {
        case ...3: .walkAcross
        case ...6: .sitOnWork
        case ...8: .bark
        default: .playfulZoom
        }
    }
}

/// 1回分の妨害。座標は画面左上を原点とする。
struct DoggoObstruction {
    /// 画面外に完全に隠れるための余白
    static let offscreenMargin: Double = 200

    let behavior: DoggoBehavior
    let breed: Breed
    let screenSize: CGSize
    let start: CGPoint
    let movingRight: Bool

    init(behavior: DoggoBehavior, breed: Breed, screenSize: CGSize) {
        self.behavior = behavior
        self.breed = breed
        self.screenSize = screenSize
        movingRight = Bool.random()

        let x: Double
        let yRange: ClosedRange<Double>
        switch behavior {
        case .walkAcross:
            x = movingRight ? -Self.offscreenMargin : screenSize.width + Self.offscreenMargin
            yRange = 0.3...0.7
        case .sitOnWork:
            x = .random(in: 0.15...0.85) * screenSize.width
            yRange = 0.4...0.6
        case .bark:
            x = .random(in: 0.15...0.85) * screenSize.width
            yRange = 0.5...0.8
        case .playfulZoom:
            x = .random(in: 0.15...0.85) * screenSize.width
            yRange = 0.3...0.7
        }
        start = CGPoint(x: x, y: .random(in: yRange) * screenSize.height)
    }
}
