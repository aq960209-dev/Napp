import AVFoundation
import Combine
import CoreMedia
import Photos
import SwiftUI

/// 视频卡：点一下切控件显隐，长按 2× 倍速，松手回 1×。
struct VideoCard: View {
    let asset: PHAsset

    @StateObject private var engine = VideoEngine()
    @State private var controlsVisible = true
    @State private var turbo = false
    @State private var videoVisible = false

    var body: some View {
        ZStack {
            Color.black

            if engine.ready {
                PlayerLayerView(player: engine.player) {
                    withAnimation(.easeOut(duration: 0.12)) {
                        videoVisible = true
                    }
                }
                .opacity(videoVisible ? 1 : 0)
            } else {
                ProgressView()
                    .tint(Color.white.opacity(0.35))
            }

            if engine.ready && controlsVisible {
                VStack {
                    HStack(spacing: 10) {
                        Spacer()
                        circleButton(
                            icon: engine.isPlaying ? "pause.fill" : "play.fill",
                            label: engine.isPlaying ? "暂停" : "播放"
                        ) {
                            engine.togglePlay()
                            autoHide()
                        }
                        circleButton(
                            icon: engine.muted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                            label: engine.muted ? "静音" : "有声"
                        ) {
                            engine.toggleMute()
                            autoHide()
                        }
                    }
                    .padding(12)

                    Spacer()

                    progressLine
                        .padding(.horizontal, 14)
                        .padding(.bottom, 12)
                }
            }

            if turbo {
                VStack {
                    HStack {
                        Spacer()
                        Text("2× 倍速")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.white.opacity(0.9)))
                        Spacer()
                    }
                    .padding(.top, 12)
                    Spacer()
                }
                .transition(.opacity)
            }
        }
        .task(id: asset.localIdentifier) {
            await engine.load(asset)
        }
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.15)) {
                controlsVisible.toggle()
            }
            autoHide()
        }
        .onLongPressGesture(minimumDuration: 0.25, maximumDistance: 24) {
            // 长按由 onPressingChanged 持续驱动
        } onPressingChanged: { pressing in
            guard engine.ready, engine.isPlaying else {
                turbo = false
                return
            }
            withAnimation(.easeInOut(duration: 0.12)) {
                turbo = pressing
            }
            engine.setSpeed(pressing ? 2.0 : 1.0)
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { _ in
            engine.replay()
        }
        .onDisappear {
            engine.stop()
        }
    }

    private func autoHide() {
        guard engine.isPlaying else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            withAnimation(.easeInOut(duration: 0.2)) {
                controlsVisible = false
            }
        }
    }

    private var progressLine: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.22))
                Capsule()
                    .fill(Color.white.opacity(0.92))
                    .frame(width: max(0, geo.size.width * engine.progress))
            }
        }
        .frame(height: 3)
    }

    private func circleButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.92))
                .frame(width: 34, height: 34)
                .background(Circle().fill(Color.black.opacity(0.45)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// 视频播放引擎：本地/云端的 PHAsset → AVPlayerItem。
final class VideoEngine: ObservableObject {
    let player = AVPlayer()

    @Published var ready = false
    @Published var isPlaying = false
    @Published var muted = true
    @Published var progress: Double = 0
    @Published var duration: Double = 0

    private var timeObserver: Any?
    private var loadedID: String?

    func load(_ asset: PHAsset) async {
        guard loadedID != asset.localIdentifier else { return }
        loadedID = asset.localIdentifier

        guard let item = await PhotoLibrary.playerItem(for: asset) else { return }
        player.replaceCurrentItem(with: item)
        player.isMuted = muted
        player.defaultRate = 1.0

        if item.duration.isNumeric {
            duration = item.duration.seconds
        }
        addTimeObserver()
        ready = true
        player.play()
        isPlaying = true
    }

    func togglePlay() {
        if player.rate > 0 {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            isPlaying = true
        }
    }

    func toggleMute() {
        muted.toggle()
        player.isMuted = muted
    }

    func setSpeed(_ speed: Float) {
        player.defaultRate = speed
        if player.rate > 0 {
            player.rate = speed
        }
    }

    func replay() {
        player.seek(to: .zero)
        player.play()
        isPlaying = true
    }

    func stop() {
        player.pause()
        if let observer = timeObserver {
            player.removeTimeObserver(observer)
            timeObserver = nil
        }
    }

    private func addTimeObserver() {
        guard timeObserver == nil else { return }
        let interval = CMTime(seconds: 0.25, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            guard let self = self else { return }
            if self.duration <= 0, let item = self.player.currentItem, item.duration.isNumeric {
                self.duration = item.duration.seconds
            }
            if self.duration > 0 {
                self.progress = max(0, min(1, time.seconds / self.duration))
            }
            self.isPlaying = self.player.rate > 0
        }
    }

    deinit {
        if let observer = timeObserver {
            player.removeTimeObserver(observer)
        }
    }
}

