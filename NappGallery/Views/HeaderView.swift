import SwiftUI

struct HeaderView: View {
    let total: Int
    let processed: Int
    let filter: GalleryFilter
    let favoriteOn: Bool

    var onFilter: (GalleryFilter) -> Void
    var onReload: () -> Void
    var onOpenFavorites: () -> Void
    var onOpenTrash: () -> Void
    var onOpenSystemTrash: () -> Void
    var onClearHistory: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("共 \(total)")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.white.opacity(0.40))
                        Text("已看 \(processed)")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.90))
                    }

                    Spacer()

                    Menu {
                        Button {
                            onReload()
                        } label: {
                            Label("重新随机", systemImage: "arrow.clockwise")
                        }
                        Button {
                            onOpenFavorites()
                        } label: {
                            Label("收藏夹", systemImage: "heart")
                        }
                        Divider()
                        Button {
                            onOpenSystemTrash()
                        } label: {
                            Label("照片 App · 最近删除", systemImage: "clock.arrow.circlepath")
                        }
                        Button(role: .destructive) {
                            onClearHistory()
                        } label: {
                            Label("清空已看记录", systemImage: "xmark")
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 19, weight: .regular))
                            .foregroundStyle(Color.white.opacity(0.75))
                            .frame(width: 44, height: 40)
                            .contentShape(Rectangle())
                    }
                }

                // 顶部中间：NAPP 字标（26pt 高，等比）
                Image("LaunchLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 26)
                    .accessibilityHidden(true)
            }

            HStack(spacing: 7) {
                ForEach(GalleryFilter.allCases) { item in
                    FilterPill(label: item.label, selected: item == filter) {
                        onFilter(item)
                    }
                }

                Spacer(minLength: 0)

                Button {
                    onOpenFavorites()
                } label: {
                    Image(systemName: favoriteOn ? "heart.fill" : "heart")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(favoriteOn ? Theme.pink : Color.white.opacity(0.62))
                        .frame(width: 34, height: 34)
                        .background(
                            LiquidGlass(
                                shape: Circle(),
                                tint: Color.white.opacity(0.08),
                                glow: 0.9
                            )
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("收藏夹")

                Button {
                    onOpenTrash()
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.62))
                        .frame(width: 34, height: 34)
                        .background(
                            LiquidGlass(
                                shape: Circle(),
                                tint: Color.white.opacity(0.08),
                                glow: 0.9
                            )
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("回收站")
            }
        }
        .padding(.top, 2)
        .padding(.bottom, 4)
    }
}

struct FilterPill: View {
    let label: String
    let selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 13, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? Color.black : Color.white.opacity(0.70))
                .padding(.horizontal, 15)
                .padding(.vertical, 7)
                .frame(minHeight: 32)
                .background(
                    LiquidGlass(
                        shape: Capsule(),
                        tint: selected ? Color.white.opacity(0.92) : Color.white.opacity(0.13),
                        glow: selected ? 0.35 : 1.0
                    )
                )
        }
        .buttonStyle(.plain)
    }
}
