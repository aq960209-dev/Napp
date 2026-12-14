import Photos
import SwiftUI

/// App 内回收站：左滑进来的照片先躺在这里，选好再一次性交给系统删除，
/// 因为一次 `performChanges` 只会弹一次系统确认。
struct TrashView: View {
    var onBack: () -> Void
    /// 真删成功后回调被删掉的 localIdentifier，页面外用来清牌堆和总数。
    var onPurged: ([String]) -> Void

    @State private var items: [MediaItem] = []
    @State private var selected: Set<String> = []
    @State private var working = false
    @State private var errorText: String?

    private let columns = [
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6)
    ]

    var body: some View {
        VStack(spacing: 0) {
            header
            content
            bottomBar
        }
        .onAppear { load() }
        .alert("删除失败", isPresented: Binding(
            get: { errorText != nil },
            set: { if !$0 { errorText = nil } }
        )) {
            Button("好", role: .cancel) { errorText = nil }
        } message: {
            Text(errorText ?? "")
        }
    }

    // MARK: - 头部

    private var header: some View {
        HStack(spacing: 0) {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Text("回收站")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)

            Text(items.isEmpty ? "" : "\(items.count) 项")
                .font(.system(size: 11))
                .foregroundStyle(Color.white.opacity(0.40))
                .padding(.leading, 8)

            Spacer(minLength: 0)

            if !items.isEmpty {
                Button {
                    if selected.count == items.count {
                        selected.removeAll()
                    } else {
                        selected = Set(items.map { $0.id })
                    }
                } label: {
                    Text(selected.count == items.count ? "取消全选" : "全选")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.88))
                        .padding(.horizontal, 13)
                        .padding(.vertical, 7)
                        .background(
                            LiquidGlass(
                                shape: Capsule(),
                                tint: Color.white.opacity(0.10),
                                glow: 0.9
                            )
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
    }

    // MARK: - 内容

    @ViewBuilder
    private var content: some View {
        if items.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "trash")
                    .font(.system(size: 26))
                    .foregroundStyle(Color.white.opacity(0.28))
                Text("回收站是空的")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.75))
                Text("左滑照片会先放进这里，不会立刻删掉")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.white.opacity(0.45))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 0) {
                Text("先收在这里，选好再一次性删除，系统只会弹一次确认")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.40))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 8)

                ScrollView {
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(items) { item in
                            TrashCell(item: item, picked: selected.contains(item.id)) {
                                toggle(item)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 20)
                }
            }
        }
    }

    // MARK: - 底部

    private var bottomBar: some View {
        HStack(spacing: 10) {
            Text("已选 \(selected.count) / 共 \(items.count)")
                .font(.system(size: 12))
                .foregroundStyle(Color.white.opacity(0.55))

            Spacer(minLength: 0)

            Button {
                purge()
            } label: {
                Text(working ? "正在删除…" : "删除选中（\(selected.count)）")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .background(Capsule().fill(Theme.red.opacity(0.92)))
            }
            .buttonStyle(.plain)
            .disabled(selected.isEmpty || working)
            .opacity(selected.isEmpty || working ? 0.42 : 1)
        }
        .padding(.horizontal, 22)
        .frame(height: 74)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule().stroke(
                LinearGradient(
                    colors: [Color.white.opacity(0.16), Color.white.opacity(0.04)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 1
            )
        )
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .opacity(items.isEmpty ? 0 : 1)
        .allowsHitTesting(!items.isEmpty)
    }

    // MARK: - 数据

    private func load() {
        let ids = TrashStore.shared.all()
        var assets: [PHAsset] = []
        var alive: [String] = []
        for id in ids.reversed() {
            if let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject {
                assets.append(asset)
                alive.append(id)
            }
        }
        // 系统里已经不存在的（比如在照片 App 里删掉了）顺手清掉
        if alive.count != ids.count {
            let aliveSet = Set(alive)
            TrashStore.shared.remove(ids.filter { !aliveSet.contains($0) })
        }
        items = assets.map { MediaItem(asset: $0) }
        selected = Set(selected.filter { alive.contains($0) })
    }

    private func toggle(_ item: MediaItem) {
        if selected.contains(item.id) {
            selected.remove(item.id)
        } else {
            selected.insert(item.id)
        }
    }

    private func purge() {
        guard !selected.isEmpty, !working else { return }
        let picked = items.filter { selected.contains($0.id) }
        let ids = picked.map { $0.id }
        let assets = picked.map { $0.asset }
        working = true
        errorText = nil

        Task {
            let ok = await PhotoLibrary.deleteAssets(assets)
            await MainActor.run {
                self.working = false
                if ok {
                    TrashStore.shared.remove(ids)
                    print("NappGallery trash: deleted \(ids.count) item(s)")
                    self.selected.removeAll()
                    self.onPurged(ids)
                    self.load()
                } else {
                    self.errorText = "没有删除成功，可能权限不够或你在系统弹窗里点了取消"
                }
            }
        }
    }
}

/// 回收站里的一格：点了切换选中，选中才显示勾。
private struct TrashCell: View {
    let item: MediaItem
    let picked: Bool
    var onTap: () -> Void

    @State private var image: UIImage? = nil

    var body: some View {
        ZStack {
            Theme.card
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
            if !picked {
                Color.black.opacity(0.28)
            }
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(picked ? Theme.green : Color.white.opacity(0.75))
                        .background(Circle().fill(Color.black.opacity(0.45)).frame(width: 22, height: 22))
                }
            }
            .padding(6)
        }
        .frame(height: 130)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(picked ? Theme.green.opacity(0.9) : Color.clear, lineWidth: 2)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .task(id: item.id) {
            image = await PhotoLibrary.image(
                for: item.asset,
                targetSize: CGSize(width: 320, height: 320),
                contentMode: .aspectFill
            )
        }
    }
}
