import SwiftUI
import AppKit

extension Breed {
    /// 行動に使うコマを順に読み込む。画像がなければ空（絵文字で表示する）。
    @MainActor
    func loadFrames(for behavior: DoggoBehavior? = nil, height: CGFloat) -> [NSImage] {
        imageURLs(for: behavior).compactMap { url in
            guard let image = NSImage(contentsOf: url), image.size.height > 0 else { return nil }
            // SVG などを表示サイズで描画させ、拡大時のぼやけを防ぐ
            image.size = NSSize(width: image.size.width * height / image.size.height, height: height)
            return image
        }
    }
}

/// 犬種の静止画。設定画面の一覧で使う。
struct BreedImageView: View {
    let breed: Breed
    let height: CGFloat

    var body: some View {
        BreedFrameView(image: breed.loadFrames(height: height).first, emoji: breed.emoji, height: height)
    }
}

/// 1コマを表示する。画像がなければ絵文字を表示する。
struct BreedFrameView: View {
    let image: NSImage?
    let emoji: String
    let height: CGFloat

    var body: some View {
        if let image {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .frame(height: height)
        } else {
            Text(emoji)
                .font(.system(size: height * 0.7))
                .frame(height: height)
        }
    }
}

/// コマを順に切り替えて動かす。コマが1枚以下のとき、移動中は全体を弾ませる。
struct AnimatedBreedView: View {
    let frames: [NSImage]
    let emoji: String
    let height: CGFloat
    let framesPerSecond: Double
    let isMoving: Bool
    let start: Date

    var body: some View {
        if frames.count > 1 {
            TimelineView(.periodic(from: start, by: 1 / framesPerSecond)) { context in
                let index = Self.frameIndex(
                    elapsed: context.date.timeIntervalSince(start),
                    framesPerSecond: framesPerSecond, count: frames.count)
                BreedFrameView(image: frames[index], emoji: emoji, height: height)
            }
        } else if isMoving {
            TimelineView(.animation) { context in
                let elapsed = context.date.timeIntervalSince(start)
                BreedFrameView(image: frames.first, emoji: emoji, height: height)
                    .offset(y: -abs(sin(elapsed * .pi * 3)) * height * 0.08)
            }
        } else {
            BreedFrameView(image: frames.first, emoji: emoji, height: height)
        }
    }

    nonisolated static func frameIndex(elapsed: TimeInterval, framesPerSecond: Double, count: Int) -> Int {
        // 定刻ちょうどに呼ばれるため、丸め誤差で前のコマに戻らないよう少し足す
        Int((max(0, elapsed) * framesPerSecond + 0.01).rounded(.down)) % count
    }
}
