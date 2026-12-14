import Foundation

/// 已看记录（落盘）。
///
/// - 已看过的 asset.localIdentifier 追加写在 Application Support/seen_items.txt；
/// - 「保留 / 删除」计数存在 UserDefaults；
/// - 只有 clear() 才会清空，重启 App、重新随机、切筛选都不会丢。
final class SeenStore {
    static let shared = SeenStore()

    private let fileURL: URL
    private let defaults = UserDefaults.standard
    private let lock = NSRecursiveLock()
    private var cache: Set<String>?

    private enum Keys {
        static let kept = "seen.kept"
        static let deleted = "seen.deleted"
    }

    private init() {
        let fm = FileManager.default
        let dir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("seen_items.txt")
    }

    var kept: Int { defaults.integer(forKey: Keys.kept) }
    var deleted: Int { defaults.integer(forKey: Keys.deleted) }
    var processed: Int { kept + deleted }

    func all() -> Set<String> {
        lock.lock()
        defer { lock.unlock() }
        if let cache = cache { return cache }
        var set = Set<String>()
        if let text = try? String(contentsOf: fileURL, encoding: .utf8) {
            for line in text.split(separator: "\n") {
                let key = String(line).trimmingCharacters(in: .whitespacesAndNewlines)
                if !key.isEmpty { set.insert(key) }
            }
        }
        cache = set
        return set
    }

    func contains(_ key: String) -> Bool {
        all().contains(key)
    }

    /// 记一条已看，重复的不会重复写盘。
    func mark(_ key: String) {
        lock.lock()
        defer { lock.unlock() }
        var set = cache ?? all()
        if set.contains(key) { return }
        set.insert(key)
        cache = set
        appendLine(key)
    }

    func addKept() {
        defaults.set(kept + 1, forKey: Keys.kept)
    }

    func addDeleted() {
        defaults.set(deleted + 1, forKey: Keys.deleted)
    }

    /// 手动清空：唯一会丢掉已看记录的入口。
    func clear() {
        lock.lock()
        defer { lock.unlock() }
        cache = []
        try? FileManager.default.removeItem(at: fileURL)
        defaults.removeObject(forKey: Keys.kept)
        defaults.removeObject(forKey: Keys.deleted)
    }

    private func appendLine(_ key: String) {
        guard let data = (key + "\n").data(using: .utf8) else { return }
        if let handle = try? FileHandle(forWritingTo: fileURL) {
            defer { try? handle.close() }
            if (try? handle.seekToEnd()) != nil {
                handle.write(data)
            }
        } else {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}

/// 收藏（本机记录，独立于系统「个人收藏」）。
final class FavoritesStore {
    static let shared = FavoritesStore()

    private let defaults = UserDefaults.standard
    private let key = "favorites.ids"

    private init() {}

    func all() -> Set<String> {
        Set(defaults.stringArray(forKey: key) ?? [])
    }

    func contains(_ id: String) -> Bool {
        all().contains(id)
    }

    func add(_ id: String) {
        var set = all()
        set.insert(id)
        save(set)
    }

    func remove(_ id: String) {
        var set = all()
        set.remove(id)
        save(set)
    }

    func clear() {
        defaults.removeObject(forKey: key)
    }

    private func save(_ set: Set<String>) {
        defaults.set(Array(set), forKey: key)
    }
}
