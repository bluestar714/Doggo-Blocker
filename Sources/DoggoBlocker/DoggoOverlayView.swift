import SwiftUI

struct DoggoOverlayView: View {
    let doggo: DoggoObstruction

    private let height: CGFloat
    private let frames: [NSImage]
    @State private var startDate = Date()

    @State private var position: CGPoint
    @State private var movingRight: Bool
    @State private var scale: CGFloat = 1
    @State private var rotation: Double = 0
    @State private var showingBark = false
    @State private var isFinished = false

    init(doggo: DoggoObstruction) {
        self.doggo = doggo
        height = doggo.height
        frames = doggo.breed.loadFrames(for: doggo.behavior, height: height)
        _position = State(initialValue: doggo.start)
        _movingRight = State(initialValue: doggo.movingRight)
    }

    var body: some View {
        dog
            .overlay(alignment: .top) { caption }
            .position(position)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
            .opacity(isFinished ? 0 : 1)
            .task { await animate() }
            .task {
                // いっしょに出た犬の行動が続いていても、自分の分が終わったら消える
                if await pause(doggo.behavior.duration) { isFinished = true }
            }
    }

    private var dog: some View {
        AnimatedBreedView(
            frames: frames,
            emoji: doggo.breed.emoji,
            height: height,
            framesPerSecond: doggo.breed.framesPerSecond(for: doggo.behavior),
            isMoving: doggo.behavior.isMoving,
            start: startDate
        )
        .scaleEffect(x: doggo.breed.needsFlip(movingRight: movingRight) ? -1 : 1, y: 1)
        // 向きは補間せず即座に切り替える
        .animation(nil, value: movingRight)
        .scaleEffect(scale)
        .rotationEffect(.degrees(rotation))
        .shadow(color: .black.opacity(0.3), radius: 5, x: 0, y: 5)
    }

    @ViewBuilder private var caption: some View {
        switch doggo.behavior {
        case .sitOnWork:
            Text("Zzz...")
                .font(.system(size: 17 * doggo.sizeScale))
                .foregroundStyle(.yellow)
                .shadow(radius: 2)
                .fixedSize()
        case .bark where showingBark:
            Text(doggo.breed.bark)
                .font(.system(size: 22 * doggo.sizeScale, weight: .bold))
                .foregroundStyle(.orange)
                .shadow(radius: 2)
                .fixedSize()
                .offset(x: (movingRight ? 60 : -60) * doggo.sizeScale, y: -40 * doggo.sizeScale)
        default:
            EmptyView()
        }
    }

    // ビューが消えると .task ごとキャンセルされる
    private func animate() async {
        switch doggo.behavior {
        case .walkAcross:
            let margin = doggo.offscreenMargin
            withAnimation(.linear(duration: doggo.behavior.duration)) {
                position.x = doggo.movingRight ? doggo.screenSize.width + margin : -margin
            }

        case .sitOnWork:
            withAnimation(.easeOut(duration: 0.5)) { scale = 1.2 }
            withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) { rotation = 5 }

        case .bark:
            withAnimation(.easeInOut(duration: 0.3).repeatCount(4, autoreverses: true)) { scale = 1.3 }
            for visible in [true, false, true] {
                showingBark = visible
                guard await pause(0.6) else { return }
            }

        case .playfulZoom:
            for point in doggo.zoomPoints {
                let target = CGPoint(x: doggo.screenSize.width * point.x, y: doggo.screenSize.height * point.y)
                movingRight = target.x >= position.x
                withAnimation(.easeInOut(duration: 0.8)) {
                    position = target
                    rotation = .random(in: -20...20)
                    scale = .random(in: 0.8...1.3)
                }
                guard await pause(0.8) else { return }
            }
        }
    }

    private func pause(_ seconds: Double) async -> Bool {
        (try? await Task.sleep(for: .seconds(seconds))) != nil
    }
}
