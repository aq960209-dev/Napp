import Photos
import SwiftUI

struct RootView: View {
    @StateObject private var model = GalleryViewModel()
    @State private var status: PHAuthorizationStatus = PhotoLibrary.currentStatus()
    @State private var brandVisible = true
    @State private var showFavorites = false
    @State private var showTrash = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            if status == .denied || status == .restricted {
                PermissionView(
                    denied: status == .denied,
                    onRequest: { Task { await askPermission() } },
                    onOpenSettings: openSettings
                )
            } else if showFavorites {
                FavoritesView(onBack: { showFavorites = false })
            } else if showTrash {
                TrashView(onBack: { showTrash = false }, onPurged: { ids in model.purge(ids: ids) })
            } else {
                GalleryView(
                    model: model,
                    onOpenFavorites: { showFavorites = true },
                    onOpenTrash: { showTrash = true }
                )
            }

            if brandVisible {
                SplashView()
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .task {
            await askPermission()
            try? await Task.sleep(nanoseconds: 900_000_000)
            withAnimation(.easeOut(duration: 0.26)) {
                brandVisible = false
            }
        }
    }

    private func askPermission() async {
        let current = PhotoLibrary.currentStatus()
        status = current == .notDetermined ? await PhotoLibrary.requestAccess() : current
        if status == .authorized || status == .limited {
            model.reload()
        }
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

/// 冷启动开屏：纯黑 + 居中 NAPP 字标。
struct SplashView: View {
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Image("LaunchLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 260)
        }
    }
}

/// 数据加载态：同一张字标，铺在纯黑上。
struct LoadingView: View {
    var body: some View {
        ZStack {
            Color.black
            Image("LaunchLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 220)
        }
    }
}
