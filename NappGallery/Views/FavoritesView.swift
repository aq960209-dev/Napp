import Photos
import SwiftUI

/// 收藏夹：三列网格，点一下取消收藏。
struct FavoritesView: View {
    var onBack: () -> Void

    @State private var items: [MediaItem] = []

    private let columns = [
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6)
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Text("收藏")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)

                Spacer()

                Text("\(items.count) 张 · 点一下取消收藏")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.4))
            }
            .padding(.horizontal, 10)

            if items.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "heart")
                        .font(.system(size: 26))
                        .foregroundStyle(Color.white.opacity(0.3))
                    Text("还没有收藏，下滑卡片或点心形就收进来")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.white.opacity(0.45))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(items) { item in
                            FavoriteCell(item: item) {
                                FavoritesStore.shared.remove(item.id)
                                load()
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 6)
                    .padding(.bottom, 24)
                }
            }
        }
        .onAppear { load() }
    }

    private func load() {
        let ids = FavoritesStore.shared.all()
        guard !ids.isEmpty else {
            items = []
            return
        }
        var assets: [PHAsset] = []
        for id in ids {
            if let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject {
                assets.append(asset)
            }
        }
        items = assets.map { MediaItem(asset: $0) }
    }
}

private struct FavoriteCell: View {
    let item: MediaItem
    var onRemove: () -> Void

    @State private var image: UIImage? = nil

    var body: some View {
        ZStack {
            Theme.card
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
            VStack {
                HStack {
                    Spacer()
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(Color.black.opacity(0.55)))
                }
                Spacer()
            }
            .padding(5)
        }
        .frame(height: 130)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture(perform: onRemove)
        .task(id: item.id) {
            image = await PhotoLibrary.image(
                for: item.asset,
                targetSize: CGSize(width: 320, height: 320),
                contentMode: .aspectFill
            )
        }
    }
}

