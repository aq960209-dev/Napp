import SwiftUI
import UIKit

struct GalleryView: View {
    @ObservedObject var model: GalleryViewModel
    var onOpenFavorites: () -> Void
    var onOpenTrash: () -> Void

    @State private var confirmClear = false
    @State private var detailsRequest: DetailsRequest?
    @State private var systemTrashHint = false

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                HeaderView(
                    total: model.total,
                    processed: model.processed,
                    filter: model.filter,
                    favoriteOn: model.isFavorite(model.current),
                    onFilter: { model.setFilter($0) },
                    onReload: { model.reload() },
                    onOpenFavorites: onOpenFavorites,
                    onOpenTrash: onOpenTrash,
                    onOpenSystemTrash: { systemTrashHint = true },
                    onClearHistory: { confirmClear = true }
                )
                .padding(.horizontal, 14)

                ZStack {
                    if model.loading {
                        LoadingView()
                    } else if model.items.isEmpty {
                        FinishedView(
                            kept: model.kept,
                            deleted: model.deleted,
                            onReload: { model.reload() },
                            onClear: { model.clearHistory() }
                        )
                    } else {
                        DeckView(model: model) { item, frame in
                            detailsRequest = DetailsRequest(
                                item: item,
                                isMotionPhoto: item.isLivePhoto,
                                anchor: frame
                            )
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 12)
                        .padding(.bottom, 100)
                    }

                    VStack {
                        Spacer()
                        GlassActionBar(
                            enabled: !model.items.isEmpty && !model.loading,
                            favoriteOn: model.isFavorite(model.current),
                            onDelete: { model.trashCurrent() },
                            onFavorite: { model.toggleFavoriteCurrent() },
                            onKeep: { model.keep() }
                        )
                        .padding(.bottom, 8)
                    }
                }
            }

            // 详情叠层画在同一个页面里（不新开窗口），盖在顶栏和底栏之上
            if let request = detailsRequest {
                DetailsOverlay(request: request) {
                    detailsRequest = nil
                }
                .zIndex(5)
            }
        }
        .alert("清空已看记录？", isPresented: $confirmClear) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) { model.clearHistory() }
        } message: {
            Text("清空后「已看」数量归零，所有照片会重新参与随机。\n已收藏的内容不受影响。")
        }
        .alert("打开系统「最近删除」", isPresented: $systemTrashHint) {
            Button("打开照片 App") { openPhotosApp() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("iOS 不允许第三方 App 直接打开系统的「最近删除」。\n打开照片 App 后：相簿 → 最近删除，在那里可以恢复或彻底删除。\nApp 自己的回收站是顶部右侧那个垃圾桶图标。")
        }
        .alert("删除失败", isPresented: Binding(
            get: { model.errorText != nil },
            set: { if !$0 { model.errorText = nil } }
        )) {
            Button("好", role: .cancel) { model.errorText = nil }
        } message: {
            Text(model.errorText ?? "")
        }
    }

    /// 跳到系统「照片」App（iOS 没有公开的「最近删除」深链，只能到 App 层面）。
    private func openPhotosApp() {
        guard let url = URL(string: "photos-redirect://") else { return }
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
    }
}
