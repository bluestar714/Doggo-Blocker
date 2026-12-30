import SwiftUI

/// 行動に使う小物。同梱の絵と同じ 200×160、右向き、地面が y = 152 の座標で描く。
enum BehaviorProps {
    static let canvas = CGSize(width: 200, height: 160)

    private static let brown = Color(red: 0.48, green: 0.29, blue: 0.16)

    /// おしっこの水たまり
    struct Puddle: View {
        /// 広がり（0〜1）
        let size: Double

        var body: some View {
            Ellipse()
                .fill(Color(red: 0.95, green: 0.81, blue: 0.29))
                .overlay(alignment: .topLeading) {
                    Ellipse().fill(.white.opacity(0.6)).frame(width: 14, height: 2.5).offset(x: 10, y: 2)
                }
                .frame(width: 52, height: 10)
                .scaleEffect(size)
                .position(x: 24, y: 151)
        }
    }

    struct Poop: View {
        var body: some View {
            VStack(spacing: -4) {
                Capsule().frame(width: 9, height: 10)
                Capsule().frame(width: 19, height: 11)
                Capsule().frame(width: 30, height: 12)
            }
            .foregroundStyle(brown)
            .overlay(alignment: .topLeading) {
                Capsule().fill(.white.opacity(0.35)).frame(width: 7, height: 2.5).offset(x: 8, y: 9)
            }
            .position(x: 24, y: 140)
        }
    }

    /// ごはんの入った皿
    struct Bowl: View {
        /// ごはんの残り（0〜1）
        let remaining: Double

        var body: some View {
            ZStack(alignment: .bottom) {
                Ellipse()
                    .fill(brown)
                    .frame(width: 42, height: 6 + 18 * remaining)
                    .offset(y: -11)
                BowlShape()
                    .fill(Color(red: 0.86, green: 0.27, blue: 0.28))
                    .frame(width: 56, height: 17)
            }
            .frame(width: 56, height: 40, alignment: .bottom)
            .position(x: 176, y: 133)
        }
    }

    private struct BowlShape: Shape {
        func path(in rect: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: rect.minX + 4, y: rect.minY))
                path.addLine(to: CGPoint(x: rect.maxX - 4, y: rect.minY))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
                path.closeSubpath()
            }
        }
    }
}
