import Foundation

enum DoggoBehavior: String, CaseIterable, Sendable {
    case walkAcross
    case sitOnWork
    case bark
    case playfulZoom
    case eat
    case marking
    case poop

    var duration: Double {
        switch self {
        case .walkAcross: 3
        case .sitOnWork: 5
        case .bark: 2
        case .playfulZoom: 4
        case .eat: 5
        case .marking: 4
        case .poop: 5
        }
    }

    /// marking と poop で用を足し終えるまでの秒数。同梱の絵もこの時刻に立ち姿へ戻る
    static let toiletDuration: Double = 3

    /// 画面上を移動する行動か
    var isMoving: Bool {
        switch self {
        case .walkAcross, .playfulZoom: true
        case .sitOnWork, .bark, .eat, .marking, .poop: false
        }
    }

    static func random() -> DoggoBehavior {
        switch Int.random(in: 1...14) {
        case ...3: .walkAcross
        case ...6: .sitOnWork
        case ...8: .bark
        case ...10: .playfulZoom
        case ...12: .eat
        case 13: .marking
        default: .poop
        }
    }
}

/// 1回分の妨害。座標は画面左上を原点とする。
struct DoggoObstruction {
    /// 設定で選べるサイズ（%）
    static let sizeRange: ClosedRange<Double> = 50...300
    static let defaultSize: Double = 100
    private static let baseHeight: Double = 130

    let behavior: DoggoBehavior
    let breed: Breed
    let screenSize: CGSize
    /// 設定によるサイズの倍率（1 が標準）
    let sizeScale: Double
    let start: CGPoint
    let movingRight: Bool

    /// 犬の表示の高さ
    let height: Double
    /// 画面外に完全に隠れるための余白
    let offscreenMargin: Double

    /// 走り回るときに順に向かう位置（画面に対する割合）
    let zoomPoints: [CGPoint]

    /// - Parameters:
    ///   - size: 設定のサイズ（%）
    ///   - slot: 何匹目か（0 から）。いっしょに出る犬が重なりにくいよう、画面を `count` 匹で分け合う
    ///   - count: いっしょに出る犬の数
    init(behavior: DoggoBehavior, breed: Breed, screenSize: CGSize, size: Double = defaultSize,
         slot: Int = 0, count: Int = 1) {
        self.behavior = behavior
        self.breed = breed
        self.screenSize = screenSize
        sizeScale = size / 100
        height = Self.baseHeight * breed.scale * sizeScale
        offscreenMargin = max(200, height)
        movingRight = Bool.random()

        // 大きな犬でも左右が切れにくい範囲（同梱の絵の幅は高さの 1.25 倍）
        let inset = min(max(screenSize.width * 0.15, height * 0.625), screenSize.width / 2)
        let visibleX = inset...(screenSize.width - inset)
        func share(_ range: ClosedRange<Double>) -> ClosedRange<Double> {
            let width = (range.upperBound - range.lowerBound) / Double(count)
            let lower = range.lowerBound + width * Double(slot)
            return lower...(lower + width)
        }
        let points = [(0.2, 0.3), (0.8, 0.3), (0.5, 0.7), (0.2, 0.7), (0.8, 0.5)]
        zoomPoints = points.indices.map {
            let point = points[($0 + slot * 2) % points.count]
            return CGPoint(x: point.0, y: point.1)
        }

        let x: Double
        let yRange: ClosedRange<Double>
        switch behavior {
        case .walkAcross:
            x = movingRight ? -offscreenMargin : screenSize.width + offscreenMargin
            yRange = 0.3...0.7
        case .sitOnWork:
            x = .random(in: share(visibleX))
            yRange = 0.4...0.6
        case .bark, .eat, .marking, .poop:
            x = .random(in: share(visibleX))
            yRange = 0.5...0.8
        case .playfulZoom:
            x = .random(in: share(visibleX))
            yRange = 0.3...0.7
        }
        // 横切る犬は上下に、それ以外は左右に分ける
        let y = behavior == .walkAcross ? share(yRange) : yRange
        start = CGPoint(x: x, y: .random(in: y) * screenSize.height)
    }
}
