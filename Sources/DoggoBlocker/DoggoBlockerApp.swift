import SwiftUI
import AppKit

@main
struct DoggoBlockerApp: App {
    @StateObject private var doggoManager = DoggoManager.shared
    
    var body: some Scene {
        MenuBarExtra("Doggo Blocker", systemImage: "pawprint.fill") {
            Button("設定") {
                if let url = URL(string: "doggoblocker://settings") {
                    NSWorkspace.shared.open(url)
                }
            }
            Divider()
            Button("一時停止") {
                doggoManager.isPaused.toggle()
            }
            Divider()
            Button("終了") {
                NSApplication.shared.terminate(nil)
            }
        }
        
        Window("設定", id: "settings") {
            SettingsView()
                .frame(width: 320, height: 280)
        }
        .handlesExternalEvents(matching: ["settings"])
    }
}

@MainActor
class DoggoManager: ObservableObject {
    static let shared = DoggoManager()
    
    @Published var isPaused = false
    @Published var showSettings = false
    @Published var frequency: Double = 30
    @Published var doggoStyle: String = "🐕"
    @Published var mischiefLevel: Double = 50
    @Published var activeDoggo: DoggoObstruction?
    
    private var timer: Timer?
    private var overlayWindow: OverlayWindow?
    
    init() {
        startTimer()
        createOverlayWindow()
    }
    
    func startTimer() {
        timer?.invalidate()
        let interval = max(5, 60 - frequency)
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.triggerObstruction()
            }
        }
    }
    
    private func createOverlayWindow() {
        overlayWindow = OverlayWindow()
        overlayWindow?.orderFront(nil)
    }
    
    func triggerObstruction() {
        guard !isPaused else { return }
        
        let mischief = Int.random(in: 1...10)
        let behavior: DoggoBehavior
        if mischief <= 3 {
            behavior = .walkAcross
        } else if mischief <= 6 {
            behavior = .sitOnWork
        } else if mischief <= 8 {
            behavior = .bark
        } else {
            behavior = .playfulZoom
        }
        
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let frame = screen.frame
        
        let startX: Double
        switch behavior {
        case .walkAcross:
            startX = Bool.random() ? -100 : frame.width + 100
        default:
            startX = .random(in: 100...frame.width - 100)
        }
        
        let startY: Double
        switch behavior {
        case .walkAcross:
            startY = .random(in: frame.height * 0.3...frame.height * 0.7)
        case .sitOnWork:
            startY = .random(in: frame.height * 0.4...frame.height * 0.6)
        case .bark:
            startY = .random(in: frame.height * 0.5...frame.height * 0.8)
        case .playfulZoom:
            startY = .random(in: frame.height * 0.3...frame.height * 0.7)
        }
        
        activeDoggo = DoggoObstruction(
            behavior: behavior,
            startX: startX,
            startY: startY,
            style: doggoStyle
        )
        
        Task {
            await MainActor.run {
                overlayWindow?.startObstruction(doggo: activeDoggo!)
            }
        }
    }
    
    func clearObstruction() {
        activeDoggo = nil
        overlayWindow?.clearObstruction()
    }
}

enum DoggoBehavior: String, Codable {
    case walkAcross
    case sitOnWork
    case bark
    case playfulZoom
}

struct DoggoObstruction: Identifiable {
    let id = UUID()
    let behavior: DoggoBehavior
    let startX: Double
    let startY: Double
    let style: String
    let duration: Double
    
    init(behavior: DoggoBehavior, startX: Double, startY: Double, style: String, duration: Double? = nil) {
        self.behavior = behavior
        self.startX = startX
        self.startY = startY
        self.style = style
        switch behavior {
        case .walkAcross:
            self.duration = duration ?? 3
        case .sitOnWork:
            self.duration = duration ?? 5
        case .bark:
            self.duration = duration ?? 2
        case .playfulZoom:
            self.duration = duration ?? 4
        }
    }
}

class OverlayWindow: NSWindow {
    private var doggoView: NSHostingView<DoggoOverlayView>?
    private var timer: Timer?
    
    init() {
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let frame = screen.frame
        
        super.init(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        
        backgroundColor = .clear
        isOpaque = false
        level = .floating
        hasShadow = false
        ignoresMouseEvents = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }
    
    func startObstruction(doggo: DoggoObstruction) {
        let overlayView = DoggoOverlayView(doggo: doggo)
        let hostingView = NSHostingView(rootView: overlayView)
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        
        contentView = hostingView
        doggoView = hostingView
        makeKeyAndOrderFront(nil)
        
        Task {
            try await Task.sleep(nanoseconds: UInt64(doggo.duration * 1_000_000_000))
            await MainActor.run {
                clearObstruction()
                DoggoManager.shared.clearObstruction()
            }
        }
    }
    
    func clearObstruction() {
        contentView = nil
        doggoView = nil
        orderOut(nil)
    }
}

struct DoggoOverlayView: View {
    let doggo: DoggoObstruction
    
    @State private var position: CGPoint
    @State private var scale: CGFloat = 1.0
    @State private var rotation: Double = 0
    @State private var bounceCount = 0
    @State private var showingBark = false
    @State private var opacity: Double = 1
    
    init(doggo: DoggoObstruction) {
        self.doggo = doggo
        _position = State(initialValue: CGPoint(x: doggo.startX, y: doggo.startY))
    }
    
    var body: some View {
        GeometryReader { geometry in
            Group {
                switch doggo.behavior {
                case .walkAcross:
                    walkAcrossView
                case .sitOnWork:
                    sitOnWorkView
                case .bark:
                    barkView
                case .playfulZoom:
                    playfulZoomView
                }
            }
        }
        .allowsHitTesting(true)
        .onAppear {
            startAnimation()
        }
    }
    
    private var doggoText: some View {
        Text(doggo.style)
            .font(.system(size: 80))
            .scaleEffect(scale)
            .rotationEffect(.degrees(rotation))
            .shadow(color: .black.opacity(0.3), radius: 5, x: 0, y: 5)
    }
    
    private var walkAcrossView: some View {
        doggoText
            .position(x: position.x, y: position.y)
    }
    
    private var sitOnWorkView: some View {
        VStack(spacing: 8) {
            doggoText
            Text("Zzz...")
                .font(.title2)
                .foregroundColor(.yellow)
                .opacity(0.8)
        }
        .position(x: position.x, y: position.y)
    }
    
    private var barkView: some View {
        ZStack {
            doggoText
            if showingBark {
                Text("ワン！")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(.orange)
                    .offset(x: 60, y: -40)
            }
        }
        .position(x: position.x, y: position.y)
    }
    
    private var playfulZoomView: some View {
        doggoText
            .position(x: position.x, y: position.y)
    }
    
    private func startAnimation() {
        switch doggo.behavior {
        case .walkAcross:
            animateWalkAcross()
        case .sitOnWork:
            animateSitOnWork()
        case .bark:
            animateBark()
        case .playfulZoom:
            animatePlayfulZoom()
        }
    }
    
    private func animateWalkAcross() {
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let endX: Double = doggo.startX < 0 ? screen.frame.width + 100 : -100
        
        withAnimation(.linear(duration: doggo.duration)) {
            position = CGPoint(x: endX, y: doggo.startY)
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + doggo.duration) {
            withAnimation { opacity = 0 }
        }
    }
    
    private func animateSitOnWork() {
        withAnimation(.easeOut(duration: 0.5)) {
            scale = 1.2
        }
        
        withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) {
            rotation = 5
        }
    }
    
    private func animateBark() {
        showingBark = true
        
        withAnimation(.easeInOut(duration: 0.3).repeatCount(4, autoreverses: true)) {
            scale = 1.3
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            showingBark = false
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            showingBark = true
        }
    }
    
    private func animatePlayfulZoom() {
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let width = screen.frame.width
        let height = screen.frame.height
        
        let points = [
            CGPoint(x: width * 0.2, y: height * 0.3),
            CGPoint(x: width * 0.8, y: height * 0.3),
            CGPoint(x: width * 0.5, y: height * 0.7),
            CGPoint(x: width * 0.2, y: height * 0.7),
            CGPoint(x: width * 0.8, y: height * 0.5),
        ]
        
        var delay = 0.0
        for point in points {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                withAnimation(.easeInOut(duration: 0.8)) {
                    position = point
                    rotation = .random(in: -20...20)
                    scale = .random(in: 0.8...1.3)
                }
            }
            delay += 0.8
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            withAnimation { opacity = 0 }
        }
    }
}

struct SettingsView: View {
    @ObservedObject var manager = DoggoManager.shared
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Doggo Blocker 設定")
                .font(.headline)
                .padding(.top, 10)
            
            VStack(alignment: .leading, spacing: 10) {
                Text("妨害頻度: \(Int(manager.frequency))%")
                    .font(.subheadline)
                Slider(value: $manager.frequency, in: 10...90)
                    .frame(width: 260)
            }
            
            VStack(alignment: .leading, spacing: 10) {
                Text("犬の種類")
                    .font(.subheadline)
                HStack(spacing: 8) {
                    ForEach(["🐕", "🐕‍🦺", "🐩", "🦮", "🐶"], id: \.self) { style in
                        Button(action: {
                            manager.doggoStyle = style
                        }) {
                            Text(style)
                                .font(.system(size: 32))
                                .frame(width: 44, height: 44)
                                .background(manager.doggoStyle == style ? Color.blue.opacity(0.2) : Color.gray.opacity(0.1))
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            
            Divider()
            
            Button("閉じる") {
                manager.startTimer()
                if let window = NSApp.windows.first(where: { $0.identifier?.rawValue == "settings" }) {
                    window.close()
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}
