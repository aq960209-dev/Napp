import AVFoundation
import Photos
import UIKit

/// Photos 框架封装：权限、取图、删图、视频条目、实况照片的动态片段。
enum PhotoLibrary {

    // MARK: - 权限

    static func currentStatus() -> PHAuthorizationStatus {
        PHPhotoLibrary.authorizationStatus(for: .readWrite)
    }

    static func requestAccess() async -> PHAuthorizationStatus {
        await withCheckedContinuation { (continuation: CheckedContinuation<PHAuthorizationStatus, Never>) in
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                continuation.resume(returning: status)
            }
        }
    }

    /// 弹出系统「选择更多照片」面板（.limited 状态下用）。
    static func presentLimitedPicker() {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
            return
        }
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: root)
    }

    // MARK: - 取数据

    /// 取全部（按筛选）媒体，按拍摄时间倒序。
    static func fetch(filter: GalleryFilter) -> [MediaItem] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]

        var assets: [PHAsset] = []
        if filter != .video {
            PHAsset.fetchAssets(with: .image, options: options).enumerateObjects { asset, _, _ in
                assets.append(asset)
            }
        }
        if filter != .image {
            PHAsset.fetchAssets(with: .video, options: options).enumerateObjects { asset, _, _ in
                assets.append(asset)
            }
        }
        return assets.map { MediaItem(asset: $0) }
    }

    // MARK: - 删除

    /// 删除到系统「最近删除」（iOS 一定会弹一次系统确认）。
    static func delete(_ asset: PHAsset) async -> Bool {
        await deleteAssets([asset])
    }

    /// 批量删除：一次 performChanges 只弹一次系统确认（回收站「删除选中」走这里）。
    static func deleteAssets(_ assets: [PHAsset]) async -> Bool {
        guard !assets.isEmpty else { return true }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets as NSArray)
            }
            return true
        } catch {
            return false
        }
    }

    // MARK: - 缩略图 / 大图

    static func image(for asset: PHAsset, targetSize: CGSize, contentMode: PHImageContentMode = .aspectFit) async -> UIImage? {
        await withCheckedContinuation { (continuation: CheckedContinuation<UIImage?, Never>) in
            let options = PHImageRequestOptions()
            options.isNetworkAccessAllowed = true
            options.deliveryMode = .highQualityFormat
            options.resizeMode = .fast
            options.version = .current

            let flag = FlagBox()
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: contentMode,
                options: options
            ) { image, info in
                if flag.done { return }
                let cancelled = (info?[PHImageCancelledKey] as? Bool) ?? false
                let failed = info?[PHImageErrorKey] != nil
                if cancelled || failed {
                    flag.done = true
                    continuation.resume(returning: nil)
                    return
                }
                if let image = image {
                    flag.done = true
                    continuation.resume(returning: image)
                }
            }
        }
    }

    // MARK: - 视频

    static func playerItem(for asset: PHAsset) async -> AVPlayerItem? {
        await withCheckedContinuation { (continuation: CheckedContinuation<AVPlayerItem?, Never>) in
            let options = PHVideoRequestOptions()
            options.isNetworkAccessAllowed = true
            options.deliveryMode = .automatic
            let flag = FlagBox()
            PHImageManager.default().requestPlayerItem(forVideo: asset, options: options) { item, _ in
                if flag.done { return }
                flag.done = true
                continuation.resume(returning: item)
            }
        }
    }

    // MARK: - 实况照片

    /// 把实况照片的内嵌动态片段导出成本地 .mov，长按时静音循环播放。
    static func livePhotoVideoURL(for asset: PHAsset) async -> URL? {
        let resources = PHAssetResource.assetResources(for: asset)
        guard let video = resources.first(where: {
            $0.type == .pairedVideo || $0.type == .fullSizePairedVideo
        }) else {
            return nil
        }

        let safeName = asset.localIdentifier.replacingOccurrences(of: "/", with: "_")
        let dest = FileManager.default.temporaryDirectory
            .appendingPathComponent("live_\(safeName).mov")
        if FileManager.default.fileExists(atPath: dest.path) { return dest }

        let ok = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            PHAssetResourceManager.default().writeData(for: video, toFile: dest, options: nil) { error in
                continuation.resume(returning: error == nil)
            }
        }
        return ok ? dest : nil
    }
}

/// 防止 PHImageManager 多次回调导致的重复 resume。
final class FlagBox {
    var done = false
}
