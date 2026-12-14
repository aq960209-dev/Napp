import AVFoundation
import Foundation
import ImageIO
import Photos
import UIKit

/// 详情里的一行。
struct DetailRow: Identifiable {
    let id = UUID()
    var label: String
    var value: String
    /// 等宽字体（坐标、URI）
    var mono: Bool = false
    /// 蓝色强调（位置）
    var accent: Bool = false
    /// 值下面的一行小字提示
    var hint: String? = nil
    /// 有坐标时这一行可点，拉起地图
    var latitude: Double? = nil
    var longitude: Double? = nil
}

struct MediaDetails {
    var name: String
    var rows: [DetailRow]

    var plainText: String {
        var out = "\(name)\n"
        for row in rows {
            out += "\(row.label)：\(row.value)\n"
        }
        return out
    }
}

/// 取 PHAsset 的完整信息（照片走 PHContentEditingInput + ImageIO 读 EXIF，视频走 requestAVAsset 取容器信息）。
/// 结果按 localIdentifier 缓存，卡片成为当前张时就预热，点开是即时的。
enum MediaDetailsBuilder {

    // MARK: - 入口

    static func build(item: MediaItem, isMotionPhoto: Bool) async -> MediaDetails {
        let asset = item.asset
        let resources = PHAssetResource.assetResources(for: asset)
        var primary = resources.first(where: {
            $0.type == .photo || $0.type == .fullSizePhoto || $0.type == .video || $0.type == .fullSizeVideo
        })
        if primary == nil { primary = resources.first }
        let name = primary?.originalFilename ?? (item.isVideo ? "未命名视频" : "未命名图片")

        var rows: [DetailRow] = []
        rows.append(DetailRow(label: "文件名", value: name))
        rows.append(DetailRow(label: "类型", value: typeText(name: name, isVideo: item.isVideo, isLive: item.isLivePhoto)))
        rows.append(DetailRow(label: "来源", value: sourceText(asset)))

        // 文件大小 / EXIF 走同一次编辑输入
        var photoInfo: (exif: [String: Any], tiff: [String: Any], orientation: Int?)?
        if item.isVideo {
            if let url = await videoURL(asset), let bytes = fileSize(url) {
                rows.append(DetailRow(label: "大小", value: formatBytes(bytes)))
            }
        } else {
            let input = await contentEditingInput(asset)
            if let url = input?.fullSizeImageURL {
                if let bytes = fileSize(url) {
                    rows.append(DetailRow(label: "大小", value: formatBytes(bytes)))
                }
                photoInfo = imageProperties(url)
            }
            // 实况照片的内嵌视频大小
            if isMotionPhoto,
               let paired = resources.first(where: { $0.type == .pairedVideo || $0.type == .fullSizePairedVideo }) {
                let bytes = await pairedVideoSize(paired)
                if bytes > 0 {
                    rows.append(DetailRow(label: "实况片段", value: formatBytes(bytes)))
                }
            }
        }

        rows.append(DetailRow(label: "分辨率", value: "\(asset.pixelWidth) × \(asset.pixelHeight)"))
        if item.isVideo {
            rows.append(DetailRow(label: "时长", value: formatDuration(asset.duration)))
        }
        if let date = asset.creationDate {
            rows.append(DetailRow(label: "拍摄时间", value: formatDate(date)))
        }
        if let date = asset.modificationDate {
            rows.append(DetailRow(label: "修改时间", value: formatDate(date)))
        }
        if let album = albumTitle(asset) {
            rows.append(DetailRow(label: "所在相册", value: album))
        }
        rows.append(DetailRow(label: "收藏", value: asset.isFavorite ? "是" : "否"))

        if let location = asset.location {
            let lat = location.coordinate.latitude
            let lon = location.coordinate.longitude
            rows.append(
                DetailRow(
                    label: "位置",
                    value: String(format: "%.6f, %.6f", lat, lon),
                    mono: true,
                    accent: true,
                    hint: "点击这行在地图里打开",
                    latitude: lat,
                    longitude: lon
                )
            )
        } else {
            rows.append(DetailRow(label: "位置", value: "无（没有记录位置）"))
        }

        if let info = photoInfo {
            if let camera = cameraText(info.tiff) {
                rows.append(DetailRow(label: "相机", value: camera))
            }
            if let lens = info.exif[kCGImagePropertyExifLensModel as String] as? String, !lens.isEmpty {
                rows.append(DetailRow(label: "镜头", value: lens))
            }
            if let f = info.exif[kCGImagePropertyExifFNumber as String] as? Double {
                rows.append(DetailRow(label: "光圈", value: String(format: "f/%.1f", f)))
            }
            if let exposure = info.exif[kCGImagePropertyExifExposureTime as String] as? Double, exposure > 0 {
                let shutter: String
                if exposure >= 1 {
                    shutter = String(format: "%.1f s", exposure)
                } else {
                    shutter = "1/\(Int((1 / exposure).rounded())) s"
                }
                rows.append(DetailRow(label: "快门", value: shutter))
            }
            if let raw = info.exif[kCGImagePropertyExifISOSpeedRatings as String] {
                var iso: Int?
                if let list = raw as? [Int] {
                    iso = list.first
                } else if let list = raw as? [Double] {
                    iso = list.first.map { Int($0) }
                }
                if let iso = iso, iso > 0 {
                    rows.append(DetailRow(label: "ISO", value: "\(iso)"))
                }
            }
            if let focal = info.exif[kCGImagePropertyExifFocalLength as String] as? Double {
                rows.append(DetailRow(label: "焦距", value: String(format: "%.0f mm", focal)))
            }
            if let orientation = info.orientation {
                rows.append(DetailRow(label: "方向", value: orientationText(orientation)))
            }
        }

        if !item.isVideo {
            rows.append(DetailRow(label: "实况照片", value: isMotionPhoto ? "是" : "否"))
        }
        rows.append(DetailRow(label: "标识", value: asset.localIdentifier, mono: true))

        return MediaDetails(name: name, rows: rows)
    }

    // MARK: - 异步取素材

    private static func contentEditingInput(_ asset: PHAsset) async -> PHContentEditingInput? {
        await withCheckedContinuation { (continuation: CheckedContinuation<PHContentEditingInput?, Never>) in
            let options = PHContentEditingInputRequestOptions()
            options.isNetworkAccessAllowed = true
            asset.requestContentEditingInput(with: options) { input, _ in
                continuation.resume(returning: input)
            }
        }
    }

    private static func videoURL(_ asset: PHAsset) async -> URL? {
        let avAsset = await withCheckedContinuation { (continuation: CheckedContinuation<AVAsset?, Never>) in
            let options = PHVideoRequestOptions()
            options.isNetworkAccessAllowed = true
            options.deliveryMode = .automatic
            PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { avAsset, _, _ in
                continuation.resume(returning: avAsset)
            }
        }
        return (avAsset as? AVURLAsset)?.url
    }

    private static func pairedVideoSize(_ resource: PHAssetResource) async -> Int64 {
        let safeName = resource.assetLocalIdentifier.replacingOccurrences(of: "/", with: "_")
        let dest = FileManager.default.temporaryDirectory
            .appendingPathComponent("liveprobe_\(safeName).mov")
        if let bytes = fileSize(dest) { return bytes }
        let ok = await writeResource(resource, to: dest)
        guard ok else { return 0 }
        let bytes = fileSize(dest) ?? 0
        try? FileManager.default.removeItem(at: dest)
        return bytes
    }

    /// 把 PHAssetResource 写到本地（iOS 的 writeData 只有回调版，这里包一层 async）
    private static func writeResource(_ resource: PHAssetResource, to dest: URL) async -> Bool {
        await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            PHAssetResourceManager.default().writeData(for: resource, toFile: dest, options: nil) { error in
                continuation.resume(returning: error == nil)
            }
        }
    }

    // MARK: - 小工具

    private static func imageProperties(_ url: URL) -> (exif: [String: Any], tiff: [String: Any], orientation: Int?)? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] else {
            return nil
        }
        let exif = (props[kCGImagePropertyExifDictionary as String] as? [String: Any]) ?? [:]
        let tiff = (props[kCGImagePropertyTIFFDictionary as String] as? [String: Any]) ?? [:]
        let orientation = props[kCGImagePropertyOrientation as String] as? Int
        return (exif, tiff, orientation)
    }

    private static func fileSize(_ url: URL) -> Int64? {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        if let size = values?.fileSize, size > 0 { return Int64(size) }
        return nil
    }

    private static func albumTitle(_ asset: PHAsset) -> String? {
        let collections = PHAssetCollection.fetchAssetCollectionsContaining(asset, with: .album, options: nil)
        var title: String?
        collections.enumerateObjects { collection, _, stop in
            if let name = collection.localizedTitle {
                title = name
                stop.pointee = true
            }
        }
        return title
    }

    private static func cameraText(_ tiff: [String: Any]) -> String? {
        let make = (tiff[kCGImagePropertyTIFFMake as String] as? String) ?? ""
        let model = (tiff[kCGImagePropertyTIFFModel as String] as? String) ?? ""
        let text = "\(make) \(model)".trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : text
    }

    private static func typeText(name: String, isVideo: Bool, isLive: Bool) -> String {
        let ext = (name as NSString).pathExtension.uppercased()
        let base: String
        if ext.isEmpty {
            base = isVideo ? "视频" : "图片"
        } else {
            base = "\(ext) " + (isVideo ? "视频" : "图片")
        }
        return isLive ? base + "（实况）" : base
    }

    private static func sourceText(_ asset: PHAsset) -> String {
        let subtypes = asset.mediaSubtypes
        if subtypes.contains(.photoScreenshot) { return "截图" }
        if subtypes.contains(.photoPanorama) { return "全景" }
        if subtypes.contains(.videoHighFrameRate) { return "慢动作" }
        if asset.sourceType == .typeCloudShared { return "共享相簿" }
        if asset.sourceType == .typeiTunesSynced { return "电脑同步" }
        return "相机"
    }

    private static func orientationText(_ value: Int) -> String {
        switch value {
        case 1: return "正常"
        case 2: return "水平翻转"
        case 3: return "旋转 180°"
        case 4: return "垂直翻转"
        case 5: return "旋转 90° + 水平翻转"
        case 6: return "旋转 90°"
        case 7: return "旋转 270° + 水平翻转"
        case 8: return "旋转 270°"
        default: return "正常"
        }
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    static func formatDate(_ date: Date) -> String {
        dateFormatter.string(from: date)
    }

    private static func formatDuration(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private static func formatBytes(_ bytes: Int64) -> String {
        let value = Double(bytes)
        if value >= 1024 * 1024 * 1024 {
            return String(format: "%.2f GB", value / (1024 * 1024 * 1024))
        }
        if value >= 1024 * 1024 {
            return String(format: "%.2f MB", value / (1024 * 1024))
        }
        if value >= 1024 {
            return String(format: "%.0f KB", value / 1024)
        }
        return "\(bytes) B"
    }
}

/// 详情缓存：卡片成为当前张时预热，点开信息按钮直接读缓存（不再「先转圈再替换」，也就没有高度跳变）。
final class DetailsLoader {
    static let shared = DetailsLoader()

    private let lock = NSLock()
    private var cache: [String: MediaDetails] = [:]
    private var inflight: Set<String> = []

    func cached(_ item: MediaItem) -> MediaDetails? {
        lock.lock()
        defer { lock.unlock() }
        return cache[item.id]
    }

    func store(_ details: MediaDetails, for id: String) {
        lock.lock()
        cache[id] = details
        lock.unlock()
    }

    /// 后台预热（不阻塞界面）
    func prefetch(_ item: MediaItem) {
        lock.lock()
        if cache[item.id] != nil || inflight.contains(item.id) {
            lock.unlock()
            return
        }
        inflight.insert(item.id)
        lock.unlock()

        let id = item.id
        Task(priority: .utility) {
            let details = await MediaDetailsBuilder.build(item: item, isMotionPhoto: item.isLivePhoto)
            self.store(details, for: id)
            self.lock.lock()
            self.inflight.remove(id)
            self.lock.unlock()
        }
    }

    func load(_ item: MediaItem, isMotionPhoto: Bool) async -> MediaDetails {
        if let hit = cached(item) { return hit }
        let details = await MediaDetailsBuilder.build(item: item, isMotionPhoto: isMotionPhoto)
        store(details, for: item.id)
        return details
    }

    func clear() {
        lock.lock()
        cache.removeAll()
        lock.unlock()
    }
}
