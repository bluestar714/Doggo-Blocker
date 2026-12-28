import Foundation

/// 1つの犬種。`Breeds/<id>/breed.json` から読み込む。
struct Breed: Identifiable, Equatable, Sendable {
    /// 元の絵や絵文字が向いている方向
    enum Facing: String, Decodable, Sendable {
        case left, right, front
    }

    /// breed.json の内容。`name` 以外は省略できる。
    struct Manifest: Decodable, Equatable, Sendable {
        var name: String
        var order: Int?
        var emoji: String?
        var bark: String?
        var facing: Facing?
        var scale: Double?
        /// キーは "default" または `DoggoBehavior` の名前
        var images: [String: Frames]?
        /// 1秒あたりのコマ数。キーは `images` と同じ
        var fps: [String: Double]?
    }

    /// 画像ファイル名。JSON では1枚なら文字列、アニメーションなら配列で書く。
    struct Frames: Decodable, Equatable, Sendable, ExpressibleByArrayLiteral {
        let files: [String]

        init(arrayLiteral files: String...) {
            self.files = files
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let file = try? container.decode(String.self) {
                files = [file]
            } else {
                files = try container.decode([String].self)
            }
        }
    }

    static let defaultImageKey = "default"

    let id: String
    let directory: URL
    let manifest: Manifest
    /// 利用者が自分で追加した犬種か
    var isCustom = false

    /// 購入しなくても選べる同梱の犬種
    static let freeIDs: Set<String> = ["shiba", "corgi", "dachshund"]

    /// 「なかまパック」がなくても選べるか。自分で追加した犬種はいつでも選べる。
    var isFree: Bool { isCustom || Self.freeIDs.contains(id) }

    var name: String { manifest.name }
    var order: Int { manifest.order ?? 500 }
    var emoji: String { manifest.emoji ?? "🐕" }
    var bark: String { manifest.bark ?? "ワン！" }
    var facing: Facing { manifest.facing ?? .right }
    var scale: Double { min(max(manifest.scale ?? 1, 0.2), 4) }

    /// 行動専用の画像、なければ default の画像。どちらもなければ空（絵文字で表示する）。
    func imageURLs(for behavior: DoggoBehavior? = nil) -> [URL] {
        let images = manifest.images ?? [:]
        let frames = behavior.flatMap { images[$0.rawValue] } ?? images[Self.defaultImageKey]
        return (frames?.files ?? []).map { directory.appendingPathComponent($0) }
    }

    func framesPerSecond(for behavior: DoggoBehavior) -> Double {
        let fps = manifest.fps ?? [:]
        return min(max(fps[behavior.rawValue] ?? fps[Self.defaultImageKey] ?? 8, 0.5), 30)
    }

    /// 指定方向へ進むときに左右反転が必要か
    func needsFlip(movingRight: Bool) -> Bool {
        switch facing {
        case .left: movingRight
        case .right: !movingRight
        case .front: false
        }
    }
}
