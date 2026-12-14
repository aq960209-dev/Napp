import Foundation
import Photos
import SwiftUI

/// 牌堆 + 计数 + 已看记录的业务状态。
final class GalleryViewModel: ObservableObject {
    @Published private(set) var items: [MediaItem] = []
    @Published private(set) var total: Int = 0
    @Published private(set) var loading: Bool = true
    @Published private(set) var kept: Int = SeenStore.shared.kept
    @Published private(set) var deleted: Int = SeenStore.shared.deleted
    @Published private(set) var busy: Bool = false
    @Published var errorText: String?
    @Published var filter: GalleryFilter = .all

    var processed: Int { kept + deleted }

    var current: MediaItem? { items.first }

    func isFavorite(_ item: MediaItem?) -> Bool {
        guard let item = item else { return false }
        return FavoritesStore.shared.contains(item.id)
    }

    /// 重新随机：只把「没看过」的放进牌堆，计数保持不变。
    func reload() {
        loading = true
        let currentFilter = filter
        let all = PhotoLibrary.fetch(filter: currentFilter)
        let seen = SeenStore.shared.all()
        let fresh = all.filter { !seen.contains($0.id) }.shuffled()

        items = fresh
        total = all.count
        kept = SeenStore.shared.kept
        deleted = SeenStore.shared.deleted
        loading = false

        print("NappGallery deck: total=\(all.count) seen=\(seen.count) unseen=\(fresh.count)")
    }

    func setFilter(_ newFilter: GalleryFilter) {
        guard newFilter != filter else { return }
        filter = newFilter
        reload()
    }

    /// 右滑保留
    func keep() {
        guard let item = items.first else { return }
        SeenStore.shared.mark(item.id)
        SeenStore.shared.addKept()
        kept = SeenStore.shared.kept
        items.removeFirst()
    }

    /// 下滑收藏
    func favoriteCurrent() {
        guard let item = items.first else { return }
        SeenStore.shared.mark(item.id)
        FavoritesStore.shared.add(item.id)
        items.removeFirst()
    }

    /// 心形：已收藏则取消（停在当前这张），未收藏则收藏并翻页。
    func toggleFavoriteCurrent() {
        guard let item = items.first else { return }
        if FavoritesStore.shared.contains(item.id) {
            FavoritesStore.shared.remove(item.id)
            objectWillChange.send()
        } else {
            favoriteCurrent()
        }
    }

    /// 左滑删除：先放进 App 内回收站（不弹系统确认），点顶部回收站图标再一次性真删。
    func trashCurrent() {
        guard let item = items.first else { return }
        SeenStore.shared.mark(item.id)
        SeenStore.shared.addDeleted()
        TrashStore.shared.add(item.id)
        deleted = SeenStore.shared.deleted
        items.removeFirst()
    }

    /// 回收站里真删成功之后：这些照片已经不在相册里，从牌堆和总数里清掉。
    func purge(ids: [String]) {
        guard !ids.isEmpty else { return }
        let drop = Set(ids)
        for id in ids {
            FavoritesStore.shared.remove(id)
        }
        items.removeAll { drop.contains($0.id) }
        // 这些真的从相册消失了，按当前筛选重新数一遍「共 N」
        total = PhotoLibrary.fetch(filter: filter).count
        print("NappGallery trash: purged \(ids.count) item(s), total=\(total)")
    }

    /// 手动清空已看记录，然后整库重新随机。收藏不受影响。
    func clearHistory() {
        SeenStore.shared.clear()
        kept = 0
        deleted = 0
        reload()
    }
}
