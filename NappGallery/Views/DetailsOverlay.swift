import SwiftUI
import UIKit

/// 一次「打开详细信息」请求：哪张、是不是实况、信息按钮在屏幕上的位置（用来把窗口锚在按钮下面）。
struct DetailsRequest: Equatable {
    let item: MediaItem
    let isMotionPhoto: Bool
    let anchor: CGRect

    static func == (lhs: DetailsRequest, rhs: DetailsRequest) -> Bool {
        lhs.item.id == rhs.item.id && lhs.isMotionPhoto == rhs.isMotionPhoto && lhs.anchor == rhs.anchor
    }
}

private let dValue = Color(white: 0.965)
private let dLabel = Color(red: 183 / 255, green: 183 / 255, blue: 194 / 255)
private let dAccent = Color(red: 108 / 255, green: 142 / 255, blue: 255 / 255)

/// 详细信息叠层：和小窗同一个页面内绘制（不新开窗口，所以打开不会闪黑），
/// 打开时从右上角「长出」，双击在 小窗 ↔ 全屏 之间做连续 morph。
struct DetailsOverlay: View {
    let request: DetailsRequest
    var onDismiss: () -> Void

    @State private var entered = false
    @State private var expanded = false
    @State private var details: MediaDetails?

    var body: some View {
        GeometryReader { geo in
            let screen = geo.size
            let edges = Self.windowEdges()
            let smallW = min(298, screen.width - 28)
            let smallTop = min(max(request.anchor.maxY + 8, edges.top + 56), max(screen.height - 300, 88))
            let smallEnd = max(screen.width - request.anchor.maxX, 10)
            let smallH = max(min(396, screen.height - smallTop - edges.bottom - 24), 220)

            ZStack(alignment: .topTrailing) {
                Color.black.opacity(0.42 * (entered ? 1 : 0))
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { close() }

                DetailsCard(
                    progress: expanded ? 1 : 0,
                    request: request,
                    details: details,
                    screen: screen,
                    smallTop: smallTop,
                    smallEnd: smallEnd,
                    smallW: smallW,
                    smallH: smallH,
                    safeTop: edges.top,
                    safeBottom: edges.bottom,
                    onToggle: { toggleExpand() },
                    onClose: { close() }
                )
                .scaleEffect(entered ? 1 : 0.90, anchor: .topTrailing)
                .opacity(entered ? 1 : 0)
                .allowsHitTesting(entered)
            }
        }
        .ignoresSafeArea()
        .task(id: request.item.id) {
            if let hit = DetailsLoader.shared.cached(request.item) {
                details = hit
            } else {
                details = await DetailsLoader.shared.load(request.item, isMotionPhoto: request.isMotionPhoto)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.20)) {
                entered = true
            }
        }
    }

    private func toggleExpand() {
        let next = !expanded
        withAnimation(.timingCurve(0.4, 0.0, 0.2, 1.0, duration: 0.32)) {
            expanded = next
        }
        print("NappGallery details: double tap -> expanded=\(next)")
    }

    private func close() {
        withAnimation(.easeOut(duration: 0.16)) {
            entered = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            onDismiss()
        }
    }

    private static func windowEdges() -> (top: CGFloat, bottom: CGFloat) {
        let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
        let window = scene?.windows.first(where: { $0.isKeyWindow }) ?? scene?.windows.first
        let insets = window?.safeAreaInsets ?? .zero
        return (insets.top, insets.bottom)
    }
}

/// 会随 progress 连续变形的一张卡（尺寸、位置、圆角、字号都按 progress 插值）。
private struct DetailsCard: View, Animatable {
    var progress: CGFloat
    let request: DetailsRequest
    let details: MediaDetails?
    let screen: CGSize
    let smallTop: CGFloat
    let smallEnd: CGFloat
    let smallW: CGFloat
    let smallH: CGFloat
    let safeTop: CGFloat
    let safeBottom: CGFloat
    let onToggle: () -> Void
    let onClose: () -> Void

    @State private var copied = false

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let t = min(max(progress, 0), 1)
        let width = lerp(smallW, screen.width, t)
        let height = lerp(smallH, screen.height, t)
        let topPad = lerp(smallTop, 0, t)
        let endPad = lerp(smallEnd, 0, t)
        let radius = lerp(22, 0, t)
        let innerTop = lerp(0, safeTop, t)
        let innerBottom = lerp(0, safeBottom + 80, t)
        let hPad = lerp(15, 22, t)
        let rowPad = lerp(6, 11, t)
        let labelWidth = lerp(74, 92, t)
        let labelSize = lerp(10, 12.5, t)
        let valueSize = lerp(11, 14.5, t)
        let titleSize = lerp(13, 20, t)
        let subSize = lerp(10, 12.5, t)
        let hintSize = lerp(9, 11, t)

        VStack(spacing: 0) {
            header(t: t, hPad: hPad, titleSize: titleSize, subSize: subSize)
            divider(hPad: hPad)
            rows(hPad: hPad, rowPad: rowPad, labelWidth: labelWidth, labelSize: labelSize, valueSize: valueSize, hintSize: hintSize)
            divider(hPad: hPad)
            footer(t: t, hPad: hPad)
        }
        .padding(.top, innerTop)
        .padding(.bottom, innerBottom)
        .frame(width: width, height: height)
        .background {
            LiquidGlass(
                shape: RoundedRectangle(cornerRadius: radius, style: .continuous),
                tint: Color.black.opacity(Double(lerp(0.62, 0.86, t))),
                glow: Double(lerp(0.80, 0.42, t))
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .shadow(color: .black.opacity(0.5), radius: 20, x: 0, y: 10)
        .padding(.top, topPad)
        .padding(.trailing, endPad)
        .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .onTapGesture(count: 2) { onToggle() }
    }

    // MARK: - 头部

    private func header(t: CGFloat, hPad: CGFloat, titleSize: CGFloat, subSize: CGFloat) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("详细信息")
                    .font(.system(size: titleSize, weight: .semibold))
                    .foregroundStyle(dValue)
                Text(details?.name ?? "正在读取…")
                    .font(.system(size: subSize))
                    .foregroundStyle(dLabel)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 0)

            Button {
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Color.black.opacity(0.42)))
            }
            .buttonStyle(.plain)
            .opacity(Double(min(max((t - 0.5) * 2, 0), 1)))
            .allowsHitTesting(t > 0.5)
        }
        .padding(.horizontal, hPad)
        .padding(.top, lerp(11, 16, t))
        .padding(.bottom, lerp(8, 12, t))
    }

    // MARK: - 内容

    private func rows(
        hPad: CGFloat,
        rowPad: CGFloat,
        labelWidth: CGFloat,
        labelSize: CGFloat,
        valueSize: CGFloat,
        hintSize: CGFloat
    ) -> some View {
        let list = details?.rows ?? []
        return ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 0) {
                if list.isEmpty {
                    HStack(spacing: 8) {
                        ProgressView().tint(Color.white.opacity(0.4))
                        Text("正在读取信息…")
                            .font(.system(size: valueSize))
                            .foregroundStyle(dLabel)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                } else {
                    ForEach(list) { row in
                        rowView(row, labelWidth: labelWidth, labelSize: labelSize, valueSize: valueSize, hintSize: hintSize)
                            .padding(.vertical, rowPad)
                    }
                }
            }
            .padding(.horizontal, hPad)
        }
    }

    private func rowView(_ row: DetailRow, labelWidth: CGFloat, labelSize: CGFloat, valueSize: CGFloat, hintSize: CGFloat) -> some View {
        let content = VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(row.label)
                    .font(.system(size: labelSize))
                    .foregroundStyle(dLabel)
                    .frame(width: labelWidth, alignment: .trailing)
                Text(row.value)
                    .font(.system(size: valueSize, design: row.mono ? .monospaced : .default))
                    .foregroundStyle(row.accent ? dAccent : dValue)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let hint = row.hint {
                Text(hint)
                    .font(.system(size: hintSize))
                    .foregroundStyle(dLabel.opacity(0.72))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }

        // 只有带坐标的行可点（避免抢掉整卡的「双击全屏」）
        return Group {
            if let lat = row.latitude, let lon = row.longitude {
                content
                    .contentShape(Rectangle())
                    .onTapGesture { openMap(lat: lat, lon: lon) }
            } else {
                content
            }
        }
    }

    private func divider(hPad: CGFloat) -> some View {
        Rectangle()
            .fill(Color.white.opacity(0.12))
            .frame(height: 0.6)
            .padding(.horizontal, hPad)
    }

    private func footer(t: CGFloat, hPad: CGFloat) -> some View {
        HStack(spacing: 10) {
            Text(t > 0.5 ? "双击回到小窗" : "双击全屏")
                .font(.system(size: lerp(10, 12, t)))
                .foregroundStyle(dLabel.opacity(0.75))
            Spacer(minLength: 0)

            Button {
                UIPasteboard.general.string = details?.plainText ?? ""
                copied = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    copied = false
                }
            } label: {
                Text(copied ? "已复制" : "复制")
                    .font(.system(size: lerp(11, 13, t), weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(Color.white.opacity(0.16)))
                    .overlay(Capsule().stroke(Color.white.opacity(0.22), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, hPad)
        .padding(.vertical, lerp(8, 12, t))
    }

    private func openMap(lat: Double, lon: Double) {
        let name = details?.name ?? ""
        let query = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        guard let url = URL(string: "https://maps.apple.com/?ll=\(lat),\(lon)&q=\(query)") else { return }
        UIApplication.shared.open(url)
    }
}
