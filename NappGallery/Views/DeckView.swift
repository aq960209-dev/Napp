import SwiftUI

/// 牌堆：左滑删除、右滑保留、下滑收藏，长按实况照片播放动态。
struct DeckView: View {
    @ObservedObject var model: GalleryViewModel
    var onOpenDetails: (MediaItem, CGRect) -> Void

    @State private var offset: CGSize = .zero
    @State private var livePressing = false

    private let hThresholdRatio: CGFloat = 0.13
    private let vThresholdRatio: CGFloat = 0.08
    private let flyDuration: Double = 0.19

    var body: some View {
        GeometryReader { geo in
            let size = geo.size

            ZStack {
                if model.items.count > 1 {
                    CardView(item: model.items[1], preview: true)
                        .scaleEffect(0.945)
                        .offset(y: 10)
                        .opacity(0.55)
                        .allowsHitTesting(false)
                }

                if let item = model.items.first {
                    CardView(item: item, preview: false, livePlaying: livePressing, onOpenDetails: onOpenDetails)
                        .overlay(alignment: .topLeading) { stampKeep }
                        .overlay(alignment: .topTrailing) { stampDelete }
                        .overlay(alignment: .bottom) { stampFavorite }
                        .offset(x: offset.width, y: offset.height)
                        .rotationEffect(.degrees(Double(offset.width / max(size.width, 1)) * 7))
                        .simultaneousGesture(dragGesture(size: size))
                        .onLongPressGesture(minimumDuration: 0.2, maximumDistance: 14) {
                            // 按住即播放，抬起由 onPressingChanged 收尾
                        } onPressingChanged: { pressing in
                            guard !item.isVideo, item.isLivePhoto else { return }
                            livePressing = pressing
                        }
                }
            }
            .frame(width: size.width, height: size.height)
        }
    }

    // MARK: - 手势

    private func dragGesture(size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                offset = value.translation
                if abs(value.translation.width) > 12 {
                    livePressing = false
                }
            }
            .onEnded { value in
                let dx = value.translation.width
                let dy = value.translation.height
                let predictedX = value.predictedEndTranslation.width
                let width = max(size.width, 1)
                let height = max(size.height, 1)

                if abs(dx) > width * hThresholdRatio || abs(predictedX) > width * 0.38 {
                    let toLeft = (abs(dx) > 1 ? dx : predictedX) < 0
                    if toLeft {
                        flyOut(direction: -1, size: size) { model.trashCurrent() }
                    } else {
                        flyOut(direction: 1, size: size) { model.keep() }
                    }
                    return
                }

                if dy > height * vThresholdRatio {
                    flyDown(size: size) { model.favoriteCurrent() }
                    return
                }

                withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                    offset = .zero
                }
            }
    }

    private func flyOut(direction: CGFloat, size: CGSize, then action: @escaping () -> Void) {
        withAnimation(.easeOut(duration: flyDuration)) {
            offset = CGSize(width: direction * size.width * 1.3, height: offset.height)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + flyDuration) {
            action()
            resetWithoutAnimation()
        }
    }

    private func flyDown(size: CGSize, then action: @escaping () -> Void) {
        withAnimation(.easeOut(duration: flyDuration)) {
            offset = CGSize(width: offset.width * 0.3, height: size.height * 1.2)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + flyDuration) {
            action()
            resetWithoutAnimation()
        }
    }

    private func resetWithoutAnimation() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            offset = .zero
        }
    }

    // MARK: - 拖拽时出现的印章

    private var stampKeep: some View {
        Text("保留")
            .font(.system(size: 22, weight: .heavy))
            .foregroundStyle(Theme.green)
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Theme.green, lineWidth: 3)
            )
            .rotationEffect(.degrees(-12))
            .opacity(stampOpacity(positive: true))
            .padding(26)
            .allowsHitTesting(false)
    }

    private var stampDelete: some View {
        Text("删除")
            .font(.system(size: 22, weight: .heavy))
            .foregroundStyle(Theme.red)
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Theme.red, lineWidth: 3)
            )
            .rotationEffect(.degrees(12))
            .opacity(stampOpacity(positive: false))
            .padding(26)
            .allowsHitTesting(false)
    }

    private var stampFavorite: some View {
        Text("收藏")
            .font(.system(size: 22, weight: .heavy))
            .foregroundStyle(Theme.pink)
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Theme.pink, lineWidth: 3)
            )
            .opacity(max(0, min(1, Double(offset.height) / 120)))
            .padding(26)
            .allowsHitTesting(false)
    }

    private func stampOpacity(positive: Bool) -> Double {
        let value = positive ? Double(offset.width) : Double(-offset.width)
        return max(0, min(1, value / 110))
    }
}
