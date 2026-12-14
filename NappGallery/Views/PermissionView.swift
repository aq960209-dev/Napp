import Photos
import SwiftUI

/// 没权限时的说明面板。
struct PermissionView: View {
    let denied: Bool
    var onRequest: () -> Void
    var onOpenSettings: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Image("LaunchLogo")
                .resizable()
                .scaledToFit()
                .frame(height: 34)
                .padding(.bottom, 18)

            Text("需要读取照片权限")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)

            Text(
                denied
                    ? "系统里「照片」权限被关掉了。\n去设置里打开「完全访问」就能开始刷图。"
                    : "才能随机抽手机里的图片和视频来刷。\n所有内容都在本机处理，不会上传。"
            )
            .font(.system(size: 13))
            .foregroundStyle(Color.white.opacity(0.55))
            .multilineTextAlignment(.center)
            .padding(.top, 10)

            Button(action: denied ? onOpenSettings : onRequest) {
                Text(denied ? "去设置里打开" : "授权访问相册")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(Color.white))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 60)
            .padding(.top, 26)
        }
        .padding(.horizontal, 28)
    }
}
