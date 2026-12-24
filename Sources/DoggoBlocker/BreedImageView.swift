import SwiftUI
import AppKit

/// 犬種の画像を表示する。画像がなければ絵文字を表示する。
struct BreedImageView: View {
    let breed: Breed
    var behavior: DoggoBehavior?
    let height: CGFloat

    var body: some View {
        if let image = loadImage() {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .frame(height: height)
        } else {
            Text(breed.emoji)
                .font(.system(size: height * 0.7))
                .frame(height: height)
        }
    }

    private func loadImage() -> NSImage? {
        guard let url = breed.imageURL(for: behavior),
              let image = NSImage(contentsOf: url), image.size.height > 0 else { return nil }
        // SVG などを表示サイズで描画させ、拡大時のぼやけを防ぐ
        image.size = NSSize(width: image.size.width * height / image.size.height, height: height)
        return image
    }
}
