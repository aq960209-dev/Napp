import AVFoundation
import Photos
import SwiftUI
import UIKit

/// 单张卡片：照片 / 视频 / 实况照片。
struct CardView: View {
    let item: MediaItem
    var preview: Bool = false
    var livePlaying: Bool = false
    var onOpenDetails: ((MediaItem, CGRect) -> Void)? = nil

    @State private var image: UIImage? = nil
    @State private var infoFrame: CGRect = .zero

    var body: some View {
        ZStack {
            Theme.card

            if item.isVideo && !preview {
                VideoCard(asset: item.asset)
            } else {
                ZStack {
                    // 静态图永远垫在最下面：实况的动态片段叠在它上面，首帧到之前看到的还是这张图，不会闪黑
                    if let image = image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                    } else {
                        ProgressView()
                            .tint(Color.white.opacity(0.35))
                    }

                    if item.isLivePhoto && livePlaying && !preview {
                        LiveMotionView(asset: item.asset)
                    }
                }
            }

            if item.isLivePhoto {
                VStack {
                    HStack {
                        HStack(spacing: 5) {
                            Image(systemName: "circle.circle.fill")
                                .font(.system(size: 10))
                            Text("实况")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .foregroundStyle(Color.white.opacity(0.92))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.black.opacity(0.45)))

                        Spacer()
                    }
                    Spacer()
                }
                .padding(12)
                .allowsHitTesting(false)
            }
        }
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if !preview, let handler = onOpenDetails {
                Button {
                    handler(item, infoFrame)
                } label: {
                    Image(systemName: "info")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.black.opacity(0.45)))
                }
                .buttonStyle(.plain)
                .padding(12)
                .background(
                    GeometryReader { geo in
                        Color.clear
                            .onAppear { infoFrame = geo.frame(in: .global) }
                            .onChange(of: geo.frame(in: .global)) { _, newFrame in
                                infoFrame = newFrame
                            }
                    }
                )
                .accessibilityLabel("详细信息")
            }
        }
        .task(id: item.id) {
            // 卡片成为当前张时就把详情和实况片段备好，点开/按下去是即时的
            if !preview {
                DetailsLoader.shared.prefetch(item)
                if item.isLivePhoto && !item.isVideo {
                    _ = await PhotoLibrary.livePhotoVideoURL(for: item.asset)
                }
            }
            guard !(item.isVideo && !preview) else { return }
            let target = preview ? CGSize(width: 420, height: 620) : CGSize(width: 1240, height: 2000)
            image = await PhotoLibrary.image(for: item.asset, targetSize: target)
        }
    }
}

/// 实况照片的动态片段：静音循环播放导出的 .mov。
/// 背景透明，AVPlayerLayer 首帧真正显示（isReadyForDisplay）之后才 0 → 1 淡入。
struct LiveMotionView: View {
    let asset: PHAsset

    @State private var player: AVPlayer?
    @State private var visible = false

    var body: some View {
        ZStack {
            if let player {
                PlayerLayerView(player: player) {
                    withAnimation(.easeOut(duration: 0.12)) {
                        visible = true
                    }
                }
                .opacity(visible ? 1 : 0)
            }
        }
        .background(Color.clear)
        .task(id: asset.localIdentifier) {
            if let existing = player {
                // 复用已建好的播放器（避免每次重进都重新导出片段 + 重新起播）
                _ = await existing.seek(to: .zero)
                existing.play()
                return
            }
            guard let url = await PhotoLibrary.livePhotoVideoURL(for: asset) else { return }
            let newPlayer = AVPlayer(url: url)
            newPlayer.isMuted = true
            player = newPlayer
            newPlayer.play()
            NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: newPlayer.currentItem,
                queue: .main
            ) { _ in
                newPlayer.seek(to: .zero)
                newPlayer.play()
            }
        }
        .onDisappear {
            player?.pause()
        }
    }
}

/// AVPlayerLayer 的 SwiftUI 包装（比 VideoPlayer 更轻，不带系统控件）。
struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer
    var onReady: (() -> Void)? = nil

    func makeUIView(context: Context) -> PlayerUIView {
        let view = PlayerUIView()
        view.playerLayer.player = player
        view.onReady = onReady
        return view
    }

    func updateUIView(_ uiView: PlayerUIView, context: Context) {
        if uiView.playerLayer.player !== player {
            uiView.playerLayer.player = player
        }
        uiView.onReady = onReady
    }
}

final class PlayerUIView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }

    var playerLayer: AVPlayerLayer {
        // layerClass 保证是 AVPlayerLayer
        layer as! AVPlayerLayer
    }

    var onReady: (() -> Void)?
    private var readyObservation: NSKeyValueObservation?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        playerLayer.videoGravity = .resizeAspect
        readyObservation = playerLayer.observe(\.isReadyForDisplay, options: [.new]) { [weak self] layer, _ in
            guard layer.isReadyForDisplay else { return }
            DispatchQueue.main.async {
                self?.onReady?()
            }
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
