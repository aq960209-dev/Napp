import SwiftUI

/// 底部液态玻璃条：删除 / 收藏 / 保留。
struct GlassActionBar: View {
    let enabled: Bool
    let favoriteOn: Bool

    var onDelete: () -> Void
    var onFavorite: () -> Void
    var onKeep: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            item(title: "删除", icon: "trash", tint: Color.white.opacity(0.92), action: onDelete)
            item(
                title: "收藏",
                icon: favoriteOn ? "heart.fill" : "heart",
                tint: favoriteOn ? Theme.pink : Color.white.opacity(0.92),
                action: onFavorite
            )
            item(title: "保留", icon: "checkmark", tint: Color.white.opacity(0.92), action: onKeep)
        }
        .frame(height: 76)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule().stroke(
                LinearGradient(
                    colors: [Color.white.opacity(0.16), Color.white.opacity(0.04)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 1
            )
        )
        .padding(.horizontal, 24)
        .opacity(enabled ? 1 : 0.45)
        .allowsHitTesting(enabled)
    }

    private func item(title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 21, weight: .regular))
                Text(title)
                    .font(.system(size: 12))
            }
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
