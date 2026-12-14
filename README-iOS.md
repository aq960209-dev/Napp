# NAPP 随手刷图 · iOS 18 版（v2.1）

和安卓版 `SwipeGallery v2.0` 功能对齐的原生 iOS 版本：随机刷相册里的图片/视频，左滑删除、右滑保留、下滑收藏，长按实况照片播放，长按视频 2 倍速，卡片右上角看详细信息，已看记录持久化。

- 技术栈：SwiftUI + Photos + AVFoundation，最低 iOS 18.0，iPhone 竖屏
- Bundle ID：`com.napp.gallery`（可改）
- 版本：2.1（3）

> ⚠️ 这个工程是在 Windows 上写的，**没有经过 Xcode 编译和真机验证**（iOS 必须在 macOS 上编译）。第一次构建如果报错，把报错贴给我，我按报错逐条改。

---

## 一、v2.1 改了什么：App 内回收站（左滑不再每次都弹系统确认）

iOS 的 `PHAssetChangeRequest.deleteAssets` 每调一次必弹一次系统确认，左滑一路删下去等于每张都要点一次。现在改成两步：

- **左滑 → 进 App 自己的回收站**：`GalleryViewModel.trashCurrent()` 只做三件事——记已看、记 `TrashStore`（UserDefaults 存 `localIdentifier`）、从牌堆移除；**完全不碰系统相册，不弹任何窗**，左滑手感立刻回到安卓那种顺滑。
- **顶部右侧新增垃圾桶图标**（在心形右边，同样是 `LiquidGlass` 圆钮）：点开是 `TrashView`，三列网格 + 勾选，右上角「全选/取消全选」，底部一条玻璃条「删除选中（N）」。
- **只弹一次确认**：删除走 `PhotoLibrary.deleteAssets(_:)`，把选中项塞进**同一个** `performChanges` 里，iOS 只会弹一次授权确认；成功后从 `TrashStore` 移除，并回调 `model.purge(ids:)` 把牌堆和「共 N」同步扣掉。
- **系统里已经没了的自动清理**：打开回收站时逐条 `fetchAssets(withLocalIdentifiers:)`，取不到的（在照片 App 里删掉的）直接从记录里剔掉。
- **☰ 菜单里保留系统入口**：新增「照片 App · 最近删除」，但 iOS 没有公开深链能直接进「最近删除」相册，所以这里点开是说明弹窗 + 「打开照片 App」按钮（`photos-redirect://`），App 自己的回收站是顶部那个垃圾桶。

> 顺带：底栏的垃圾桶和左滑现在是同一个行为（进 App 回收站）；真正进系统「最近删除」只发生在回收站的「删除选中」，进系统后仍可在 30 天内恢复。

## 二、v2.0 改了什么（对齐安卓 2.0）

- **详细信息不再新开窗口**：原来是 `Popup` 风格的浮层，现在整套详情画在 `GalleryView` 的同一个 `ZStack` 里（`DetailsOverlay`），不创建新窗口，所以点开不会闪黑。
- **点开即有内容**：`DetailsLoader` 带缓存（按 `localIdentifier`），卡片成为当前张时（`CardView.task`）就 `prefetch`，点按钮直接命中缓存，不再「先转圈再替换」导致高度跳变。
- **实况照片播放不再闪黑**：`PlayerUIView` 背景改成透明（`backgroundColor = .clear`、`isOpaque = false`），静态图永远垫在底下，`AVPlayerLayer.isReadyForDisplay` 变 true 之后才 0→1 淡入 120ms。视频卡同样处理。
- **「向外扩展」动画**：打开小窗时 `scaleEffect 0.90→1` + `opacity 0→1`，锚点 `UnitPoint.topTrailing`（从信息按钮那个方向长出来）；小窗 ↔ 全屏用 `Animatable` 自定义 Card（`DetailsCard`）做连续 morph，320ms `timingCurve(0.4, 0, 0.2, 1)`，宽 298pt→屏宽、高 396pt→屏高、圆角 22→0、内边距/标签宽/字号（10→12.5、11→14.5、标题 13→20）全部按 progress 插值。
- **顶部四个控件改液态玻璃**：新增 `Views/Glass.swift` 的 `LiquidGlass<S: Shape>`，`ultraThinMaterial` 磨砂 + 底色 + 厚度渐变（0.26/0.06/0.10/0.14）+ 左上径向光斑 + 1.2pt 亮边，和底部 `GlassActionBar` 同一套视觉语言。未选中胶囊 `white 0.13 / glow 1`，选中 `white 0.92 / glow 0.35`，收藏圆钮玻璃化。
- **详情小窗本身是深色液态玻璃**：`tint = black 0.62 → 0.86`、`glow = 0.80 → 0.42`，压在亮照片上也读得清；外面 42% 黑色遮罩承接「点外面关闭」。

## 三、详细信息字段（MediaDetails.swift）

`MediaDetailsBuilder` 走 Photos 框架：

| 字段 | 来源 |
| --- | --- |
| 文件名 / 类型 / 来源 | `PHAssetResource.originalFilename`、扩展名、`mediaSubtypes`（截图/全景/慢动作） |
| 大小 | 照片用 `PHContentEditingInput.fullSizeImageURL` 的文件大小；视频用 `requestAVAsset` 的 URL |
| 实况片段 | `PHAssetResource` 的 `.pairedVideo` 写临时文件后取大小 |
| 分辨率 / 时长 / 拍摄时间 / 修改时间 | `PHAsset.pixelWidth/Height`、`duration`、`creationDate`、`modificationDate` |
| 所在相册 / 收藏 | `PHAssetCollection.fetchAssetCollectionsContaining`、`isFavorite` |
| 位置 | `PHAsset.location`，可点，拉起 Apple 地图 |
| 相机 / 镜头 / 光圈 / 快门 / ISO / 焦距 / 方向 | `ImageIO` 读 `fullSizeImageURL` 的 EXIF（`kCGImagePropertyExif*`） |
| 标识 | `localIdentifier` |

底部「复制」把整段信息写进 `UIPasteboard`，按钮会短暂变成「已复制」。

## 四、安装到 iPhone（没有 Mac 也能装）

### 路线 A：GitHub Actions 出未签名包 + 爱思助手签名（Windows 首选，免费）

出包脚本 `.github/workflows/ios-build.yml` 已经按爱思助手的要求调好了，产出的 `NappGallery-unsigned.ipa` 是**完全未签名**的：不带 `_CodeSignature`、不带 `embedded.mobileprovision`、不带 `SC_Info`，只保留标准 `Payload/NappGallery.app`，二进制已是 arm64 并 `chmod +x`。

1. 把 `H:\IOSProjects\NappGallery` 里的内容（含隐藏的 `.github` 目录）推到一个 GitHub 仓库，push 会自动跑；也可以 Actions → Run workflow 手动跑。
2. 等 Actions 跑完（5–8 分钟），在该次运行的 **Artifacts** 下下载 `NappGallery-ipa`。GitHub 给的是 zip，**解压出里面的 `NappGallery-unsigned.ipa`**（爱思助手只认 `.ipa`，别把 zip 直接丢进去）。想先确认干净，可以看那一步日志：`codesign -dv` 应该输出 `code object is not signed at all`。
3. Windows 装爱思助手（i4tools），iPhone 用数据线连上，手机上点「信任此电脑」。
4. 爱思助手 → **工具箱 → IPA 签名**（新版在首页右侧「IPA 签名」）→ 添加 IPA，选刚解压的 `NappGallery-unsigned.ipa`。
5. 在签名列表里把 **Apple ID 换成你自己的**（免费账号即可）。如果第一次用，会要求输入账号密码 + 二次验证码，并且爱思会让你在设置里勾「信任此设备」。
6. 建议勾上 **「自动修改 Bundle ID」**（免费账号下 Bundle ID 必须全网唯一，不改很容易报 `This app ID is not available`）。也可以手动填 `com.你的名字.napp`。
7. 点「开始签名」，等它注入证书和 entitlements；完成后在「我的设备 → 应用」里点 **安装**。
8. 手机上：设置 → 通用 → **VPN与设备管理** → 点你的 Apple ID → 信任。
9. 手机上：设置 → 隐私与安全性 → 滑到底 → **开发者模式** → 打开 → **重启手机**（iOS 16 起必须，否则点开就闪退）。
10. 免费账号限制：签名 **7 天过期**、最多 3 个自签 App。7 天后用同一个 ipa 在爱思助手再签一次、覆盖安装即可，**已看记录、收藏、App 内回收站都不会丢**。

> 用 Sideloadly 也行，步骤同上，只是第 4–7 步换成：IPA 拖进 Sideloadly → 填 Apple ID → Start，需要先装 iTunes（或 iCloud for Windows）拿 Apple 驱动。

### 路线 B：有 Mac / 借一台 Mac（最省事）

1. 安装 Xcode 16 或更新（iOS 18 SDK）。
2. `brew install xcodegen && cd NappGallery && xcodegen generate`，双击 `NappGallery.xcodeproj`。
   - 不想装 XcodeGen：Xcode → New → Project → iOS App（SwiftUI + Swift），删掉模板的 `ContentView.swift` 和 `xxxApp.swift`，把 `NappGallery/` 下的 `App`、`Core`、`Views`、`Assets.xcassets` 拖进工程（勾 Copy items if needed、Create groups）。
3. target → Signing & Capabilities → Team 选你的 Apple ID（Personal Team 即可），Bundle Identifier 改成唯一的。
4. 插上 iPhone → Run。
5. 首次运行后同样要去打开开发者模式并信任证书（同路线 A 的第 5、6 步）。

### 路线 C：有 99 美元开发者账号

Xcode 归档上传 App Store Connect → TestFlight 邀请自己，90 天有效期，不用 7 天重签。个人自用一般没必要。

## 五、和安卓版的对应关系

| 功能 | 安卓 v2.0 | iOS 2.0 |
| --- | --- | --- |
| 随机刷全部/图片/视频 | MediaStore | Photos 框架 `PHAsset` |
| 左滑删除 | 静默移入系统回收站 | 先移入 App 内回收站（不弹窗），在回收站里「删除选中」时一次 `performChanges` 统一交系统，**只弹一次确认** |
| 右滑保留 / 下滑收藏 | ✅ | ✅ |
| 顶部 logo + 左上双行计数 + 玻璃胶囊 | ✅ | ✅ |
| 卡片右上角信息按钮 → 贴着按钮的小窗 | ✅ | ✅（`DetailsOverlay`，页面内绘制） |
| 双击小窗 → 全屏 / 再双击回小窗 | ✅ | ✅（`Animatable` morph） |
| 位置行点开地图 | 系统地图选择器 | Apple 地图 |
| 复制全部信息 | ✅ Toast | ✅ 按钮变「已复制」 |
| 实况照片长按播放 | 抽内嵌 MP4，透明快门 + 首帧淡入 | 导出 `pairedVideo` 成 .mov，透明底 + `isReadyForDisplay` 淡入 |
| 视频长按 2× | ✅ | ✅（`AVPlayer.defaultRate`） |
| 已看记录持久化 | `seen_items.txt` + SharedPreferences | `Application Support/seen_items.txt` + UserDefaults |
| App 内回收站 | 无（直接进系统回收站） | `TrashStore`（UserDefaults）+ `TrashView` 网格多选 + 一次确认批量删 |
| 开屏黑底 logo | windowBackground + Compose 层 | `UILaunchScreen` + 900ms 品牌页 |

**已知平台差异（不是 bug）**：真正交给系统删除时会弹一次确认（App 内回收站已经把这个次数压到一次）；iOS 没有能直接打开的「最近删除」深链，只能跳到照片 App 里手动进；权限选「仅选中的照片」时只能看到选中的部分。

## 六、代码结构

```
NappGallery/
  App/
    NappGalleryApp.swift     入口
    RootView.swift           权限分流 + 开屏品牌页 + 加载态
  Core/
    Theme.swift              配色
    GalleryFilter.swift      全部·图片·视频 + MediaItem
    SeenStore.swift          已看记录（落盘）+ 收藏
    TrashStore.swift         App 内回收站记录（落盘）
    PhotoLibrary.swift       权限、取媒体、删媒体、取图、视频条目、实况片段导出
    MediaDetails.swift       详情数据（Photos + ImageIO + AVFoundation）+ DetailsLoader 缓存
    GalleryViewModel.swift   牌堆/计数/操作
  Views/
    GalleryView.swift        页面骨架 + 详情叠层托管 + 确认弹窗
    HeaderView.swift         logo / 左上计数 / 玻璃筛选胶囊 / ☰ 菜单
    DeckView.swift           手势牌堆（左滑删·右滑留·下滑藏）+ 拖拽印章
    CardView.swift           卡片内容 + 信息按钮 + 实况动态 + AVPlayerLayer 包装
    VideoCard.swift          视频控件 / 进度线 / 长按 2× / 播放引擎
    DetailsOverlay.swift     详情小窗 ↔ 全屏 morph 叠层
    Glass.swift              液态玻璃材质 LiquidGlass + lerp
    GlassActionBar.swift     底部液态玻璃条
    FinishedView.swift       刷完面板
    FavoritesView.swift      收藏夹网格
    TrashView.swift          回收站网格多选 + 批量删除
    PermissionView.swift     权限说明
  Assets.xcassets            图标、启动字标、启动背景色
project.yml                  XcodeGen 工程描述
.github/workflows/ios-build.yml  云端出未签名 ipa
```

## 七、如果要改

- 改包名：`project.yml` 的 `PRODUCT_BUNDLE_IDENTIFIER`。
- 改显示名：`project.yml` 的 `CFBundleDisplayName`（现在是 `NAPP`）。
- 换 logo：替换 `Assets.xcassets/LaunchLogo.imageset/` 三张 png（260×84 / 520×168 / 780×253），图标换 `AppIcon.appiconset/AppIcon-1024.png`。
- 手势阈值：`DeckView.swift` 的 `hThresholdRatio = 0.13`、`vThresholdRatio = 0.08`（和安卓一致）。
- 小窗尺寸/圆角/字号：`DetailsOverlay.swift` 里 `smallW = min(298, ...)`、`smallH = min(396, ...)`、`lerp(...)` 的起止值。
