// アプリアイコンを同梱の柴犬のイラストから描き出す。
// 使い方（リポジトリのルートで）: swift Scripts/generate-icon.swift
import AppKit

let output = URL(fileURLWithPath: "AppStore/Assets.xcassets/AppIcon.appiconset")
guard let dog = NSImage(contentsOfFile: "Sources/DoggoBlocker/Resources/Breeds/shiba/stand.svg") else {
    fatalError("stand.svg を読み込めません")
}

func draw(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    // 1024 のキャンバスに 824 の角丸四角（macOS のアイコンの標準的な余白）
    let transform = NSAffineTransform()
    transform.scale(by: CGFloat(pixels) / 1024)
    transform.concat()
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGradient(
        starting: NSColor(srgbRed: 0.55, green: 0.83, blue: 0.95, alpha: 1),
        ending: NSColor(srgbRed: 0.22, green: 0.56, blue: 0.82, alpha: 1))!.draw(in: tile, angle: -90)
    tile.addClip()
    NSColor(srgbRed: 0.49, green: 0.77, blue: 0.46, alpha: 1).setFill()
    NSRect(x: 100, y: 100, width: 824, height: 190).fill()
    let width: CGFloat = 780
    dog.draw(in: NSRect(x: 512 - width / 2 + 5, y: 205, width: width, height: width * 0.8))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

var images: [[String: String]] = []
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(size)@\(scale)x.png"
        try draw(pixels: size * scale).write(to: output.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(size)x\(size)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: output.appendingPathComponent("Contents.json"))
