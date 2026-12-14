import Foundation

/// App 内回收站：左滑的照片先记在这里（不碰系统），点顶部回收站图标再一次性真删。
///
/// 只存 asset.localIdentifier 列表，写 UserDefaults；重启 App 不丢，
/// 只有「删除选中」真的删成功、或系统里那张已经不在了才会被移除。
final class TrashStore {
    static let shared = TrashStore()

    private let defaults = UserDefaults.standard
    private let key = "trash.ids"

    private init() {}

    func all() -> [String] {
        defaults.stringArray(forKey: key) ?? []
    }

    var count: Int { all().count }

    func contains(_ id: String) -> Bool { all().contains(id) }

    func add(_ id: String) {
        var ids = all()
        guard !ids.contains(id) else { return }
        ids.append(id)
        defaults.set(ids, forKey: key)
    }

    func remove(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        let drop = Set(ids)
        defaults.set(all().filter { !drop.contains($0) }, forKey: key)
    }

    func remove(_ id: String) {
        remove([id])
    }

    func clear() {
        defaults.removeObject(forKey: key)
    }
}
