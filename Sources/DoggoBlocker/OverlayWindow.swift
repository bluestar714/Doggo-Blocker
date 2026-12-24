import SwiftUI
import AppKit

/// 犬を表示する透明ウィンドウ。犬がいる間だけ画面に出る。
final class OverlayWindow: NSWindow {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        backgroundColor = .clear
        isOpaque = false
        level = .floating
        hasShadow = false
        ignoresMouseEvents = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    func show(_ doggo: DoggoObstruction, on screen: NSScreen) {
        contentView = NSHostingView(rootView: DoggoOverlayView(doggo: doggo))
        setFrame(screen.frame, display: true)
        orderFrontRegardless()
    }

    func clear() {
        orderOut(nil)
        contentView = nil
    }
}
