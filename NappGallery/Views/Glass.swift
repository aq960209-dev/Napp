import SwiftUI

/// 液态玻璃材质：磨砂模糊 + 底色 + 自上而下厚度渐变 + 左上光斑 + 1.2pt 亮边。
/// 与底部工具条（GlassActionBar）同一套视觉语言，顶部筛选胶囊、收藏圆钮、详情小窗都复用它。
struct LiquidGlass<S: Shape>: View {
    var shape: S
    var tint: Color = Color.white.opacity(0.10)
    var glow: Double = 1.0

    var body: some View {
        GeometryReader { geo in
            let radius = max(geo.size.width, geo.size.height) * 0.55
            ZStack {
                shape.fill(.ultraThinMaterial)
                shape.fill(tint)
                shape.fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(0.26 * glow), location: 0.00),
                            .init(color: Color.white.opacity(0.06 * glow), location: 0.35),
                            .init(color: Color.black.opacity(0.10 * glow), location: 0.75),
                            .init(color: Color.white.opacity(0.14 * glow), location: 1.00)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                shape.fill(
                    RadialGradient(
                        colors: [Color.white.opacity(0.22 * glow), Color.clear],
                        center: UnitPoint(x: 0.22, y: -0.10),
                        startRadius: 0,
                        endRadius: radius
                    )
                )
                shape.stroke(
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(0.72 * glow), location: 0.00),
                            .init(color: Color.white.opacity(0.10 * glow), location: 0.45),
                            .init(color: Color.white.opacity(0.34 * glow), location: 1.00)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1.2
                )
            }
        }
    }
}

/// 线性插值，详情小窗 ↔ 全屏的 morph 都靠它。
func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
    a + (b - a) * t
}
