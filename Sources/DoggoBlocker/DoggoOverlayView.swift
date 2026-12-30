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
    /// 水たまりの広がり、またはごはんの減り具合（0〜1）
    @State private var progress: Double = 0
    /// 用を足し終えたか
    @State private var isRelieved = false

    init(doggo: DoggoObstruction) {
        self.doggo = doggo
        height = doggo.height
        frames = doggo.breed.loadFrames(for: doggo.behavior, height: height)
        _position = State(initialValue: doggo.start)
        _movingRight = State(initialValue: doggo.movingRight)
    }

    var body: some View {
        dog
            .background { props(inFront: false) }
            .overlay { props(inFront: true) }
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

    /// 行動に使う小物。犬の絵と別に描くので、絵文字や利用者が追加した犬種でも出る
    @ViewBuilder private func props(inFront: Bool) -> some View {
        let unit = height / BehaviorProps.canvas.height
        Group {
            switch doggo.behavior {
            case .marking where !inFront: BehaviorProps.Puddle(size: progress)
            case .poop where !inFront && isRelieved: BehaviorProps.Poop().transition(.scale(scale: 0.2, anchor: .top))
            case .eat where inFront: BehaviorProps.Bowl(remaining: 1 - progress)
            default: EmptyView()
            }
        }
        .frame(width: BehaviorProps.canvas.width, height: BehaviorProps.canvas.height)
        .scaleEffect(x: movingRight ? unit : -unit, y: unit)
        // 絵文字は足元が絵より高い位置にある
        .offset(y: frames.isEmpty ? -17 * unit : 0)
        .allowsHitTesting(false)
    }

    private func smallCaption(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 17 * doggo.sizeScale, weight: .bold))
            .foregroundStyle(.orange)
            .shadow(radius: 2)
            .fixedSize()
            .offset(y: -20 * doggo.sizeScale)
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
        case .eat: smallCaption("もぐもぐ…")
        case .marking: smallCaption(isRelieved ? "なわばり！" : "シーッ…")
        case .poop: smallCaption(isRelieved ? "スッキリ！" : "う〜ん…")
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

        case .eat:
            withAnimation(.linear(duration: doggo.behavior.duration - 0.5)) { progress = 1 }

        case .marking, .poop:
            withAnimation(.easeOut(duration: DoggoBehavior.toiletDuration)) { progress = 1 }
            guard await pause(DoggoBehavior.toiletDuration) else { return }
            withAnimation(.spring(duration: 0.35, bounce: 0.4)) { isRelieved = true }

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
