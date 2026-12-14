import Foundation
import Photos

enum GalleryFilter: String, CaseIterable, Identifiable {
    case all
    case image
    case video

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return "全部"
        case .image: return "图片"
        case .video: return "视频"
        }
    }
}

/// 一条本机媒体（照片 / 视频 / 实况照片）。
struct MediaItem: Identifiable, Equatable {
    let asset: PHAsset

    var id: String { asset.localIdentifier }

    var isVideo: Bool { asset.mediaType == .video }

    var isLivePhoto: Bool { asset.mediaSubtypes.contains(.photoLive) }

    var durationSeconds: Double { asset.duration }

    static func == (lhs: MediaItem, rhs: MediaItem) -> Bool {
        lhs.id == rhs.id
    }
}
