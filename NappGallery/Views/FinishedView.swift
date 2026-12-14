import SwiftUI

/// 没看过的都刷完了。
struct FinishedView: View {
    let kept: Int
    let deleted: Int
    var onReload: () -> Void
    var onClear: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Text(kept + deleted > 0 ? "没看过的都刷完了" : "这一轮刷完了")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)

            Text("已看 \(kept + deleted) 项 · 保留 \(kept) · 删除 \(deleted)")
                .font(.system(size: 13))
                .foregroundStyle(Color.white.opacity(0.5))
                .padding(.top, 8)

            Button(action: onReload) {
                Text("刷新看看有没有新图")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 26)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(Color.white))
            }
            .buttonStyle(.plain)
            .padding(.top, 22)

            Button(action: onClear) {
                Text("清空已看记录，重新刷一遍")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.white.opacity(0.85))
                    .padding(.horizontal, 22)
                    .padding(.vertical, 11)
                    .background(Capsule().fill(Color.white.opacity(0.10)))
            }
            .buttonStyle(.plain)
            .padding(.top, 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
