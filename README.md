# BiliPlus

纯原生 **SwiftUI** 编写的第三方哔哩哔哩客户端，界面采用 iOS 26 Liquid Glass 风格，无 Flutter / WebView 壳，无第三方依赖。

本项目为独立实现，功能与信息架构参考了开源项目 **PiliPlus**（GPL-3.0），部分交互与视觉参考了 **MiniBili** 官网公开的功能清单、更新日志与截图。与 PiliPlus、MiniBili 的作者及哔哩哔哩官方均无关，未使用其源码、商标或图标。

## 功能

- **首页**：直播 / 推荐 / 热门 / 分区 / 番剧 / 影视；顶栏 tabs 与底栏胶囊加大（48pt / 56pt），顶栏为悬浮玻璃 overlay（无额外底色带，滚动时内容从顶栏玻璃背后穿过），底部 Dock 悬浮在内容之上、贴近底边，玻璃只模糊下方内容而按钮与选中态保持清晰（四种玻璃样式分别调底色/描边，无玻璃样式也有胶囊轮廓）；左右滑动切换顶部 feed 而非底部 Dock；视频卡片可滚到 Dock 与 Home 指示条下方；推荐与热门各自独立数据与分页，切换不再显示同一批视频；推荐来源可选 App 推荐（`app.bilibili.com/x/v2/feed/index`）或 Web 推荐（`/x/web-interface/wbi/index/top/feed/rcmd`）；推荐过滤（标题与分区关键词、时长、播放量、已关注 UP 豁免、保留上次刷新内容）；瀑布流滑到底自动加载下一页；热门主列表对齐 PiliPlus 走 `/x/web-interface/popular`（`pn`/`ps` 分页，滑到底自动加载下一页），热门页顶部另设排行榜 / 每周必看（`/popular/series/list` + `/series/one`）/ 入站必刷（`/popular/precious`）三个独立入口；直播列表采用与首页一致的双列沉浸式卡片；直播间 HLS 多候选线路 + 卡帧看门狗自动重取流；修复直播画面停在首帧不动（`AVPlayerLayer` 绑定 `player`、等待 `AVPlayerItem` 就绪后起播）。
- **液态玻璃覆盖**：共享组件 `Components.swift` 新增 `glassField`（输入框玻璃胶囊，聚焦强调色描边）、`glassBadge`（小徽标玻璃胶囊，媒体上为 clear 玻璃 + 黑压暗）、`GlassBarBackground`（顶栏吸边玻璃，内容从栏后模糊穿过并向内容侧渐隐）、`GlassBadgeModifier`；`GlassCard` / `SettingsGroup` / 评论卡 / 动态卡 / 字幕互动卡 / 历史行 / 下载分组 / 收藏夹行全部复用 `GlassCardSurface` 同一玻璃材质。标准按钮统一为系统原生 `.buttonStyle(.glass)` / `.buttonStyle(.glassProminent)`（常态通透、点击/长按有系统玻璃形变），自定义圆角玻璃按钮统一 `PressableButtonStyle` + `.appGlass`（`interactive(true)`）。覆盖：顶部胶囊、Dock、分段选择、详情 Tab、聊天气泡、直播间控件与聊天、动态正文引用/投票/视频卡、发布动态编辑器、弹幕面板、图片查看器工具按钮、收藏夹选择、下载/历史/收藏/稍后再看列表与卡片、设置各分组与内联输入框、搜索框与筛选胶囊、评论输入栏、播放器媒体控件、登录/WebDAV/CDN 表单。原生设置 App、通讯录共享 Sheet 作为基准（圆角玻璃胶囊、高光细边、媒体 clear 玻璃 + 压暗）。
- **液态玻璃按钮**：底部 Dock 使用系统原生 `TabView` 玻璃标签栏——选中项由系统呈现放大镜透镜（背景高斯模糊 + 折射），长按/长按时整个胶囊与图标放大、按压区域变清晰成透镜，长按滑动由系统连续跟随；未读/新动态角标用原生 `.badge`。顶部胶囊（首页 / 动态 / 详情 Tab）、`SegmentedPills` 与各操作胶囊使用系统 `.buttonStyle(.glass)` + `.tint(accent)`（选中=强调色文字/图标 + 中性玻璃），按下/长按由系统原生玻璃放大并与相邻按钮液化融合，不再手绘透镜、高光渐变或色散边。独立按钮（动态操作栏、关注/已关注、加载更多等）平常为原生通透玻璃，激活态为系统玻璃 + 强调色轻染。
- **播放器**：AVPlayer 播放，DASH 音视频选轨与 html5 合流回退；画质、音质、倍速（更多面板内 0.5x–3.0x）、全屏、画中画、AirPlay 投屏、音量；进度条无滑块（整条可拖动/点按定位，提交后固定显示目标进度不回弹，0.3s seek 容差）；高能进度条（贴视频底边的细线波峰 + 半透明粉色填充；全屏波峰单独占一行位于进度条上方，不交叉；看点列表点击跳转，可在设置关闭）；双击画面右半快进 15 秒 / 左半快退 15 秒，长按画面 2.5x 倍速（松手恢复），左右滑跳转进度（满屏滑动幅度随时长增加，10 分钟视频约 90 秒、上限 300 秒），上下滑调亮度（均可单独关闭）；全屏顶部标题靠左、中间后退 10 秒/播放/前进 10 秒（侧钮 50pt / 播放 78pt / 间距 30pt）、底部最右「…」收纳弹幕、弹幕设置、下载、字幕、倍速、清晰度、音质；全屏自动横屏，重力转回竖屏时自动退出全屏回详情页并恢复竖屏、继续播放（只关覆盖层不中断 AVPlayer），关闭按钮退出同样恢复竖屏；进入/切集加载期间隐藏播放控件，仅显示加载提示，加载完成后按原规则显示；普通视频、番剧、影视播放器左右贴屏幕边缘并按真实视频流宽高比自适应；详情页标题栏紧贴播放器并向上覆盖状态栏，标题栏与状态栏共用视频上半部分 500ms 实时取色高斯模糊（深色压暗 0.46→0.30、浅色白蒙层 0.36→0.24 渐变衔接播放器上边缘），整页环境背景实时采样整帧模糊取色（`VideoTintSampler` 使用视频原生 YUV420 平面取帧，500ms 低频采样，避免 BGRA 转换与解码竞争导致绿屏 / 闪烁 / 撕裂）；播放器右上角音量滑块为 2.5pt 细轨道 + 9pt 小圆点、60pt 宽（左侧留白、3 秒无操作自动收起、交互重置计时）；进入详情页后自动播放且按设备横竖屏自动进入/退出全屏横屏；播放器左上/右上胶囊图标 16pt、视觉高度 38pt、命中区 44pt，叠在视频上的玻璃带约 32% 黑色压暗；更多菜单图标用强调色、文字随亮暗模式自适应；删除 Mini 播放器，退出视频页立即停止播放并释放，进入下一个视频不续播上一个；看视频与听视频均支持锁屏播放（`AVAudioSession(.playback)` + `MPNowPlayingInfoCenter` 封面/标题/UP 主/进度/速率 + `MPRemoteCommandCenter` 播放暂停、拖动、±10s、分 P 上下曲）；清晰度需会员档右侧绘制大会员「大」图标；深色进入首帧即深黑底避免白闪；听视频（独立全屏界面：封面放大至 80% 屏宽、标题/UP 头像与统计/播放控件同步放大、底部功能按钮下移、锁定竖屏并屏蔽后台自动画中画且退出或冷启动恢复、定时退出按钮显示已启用状态与倒计时；视频简介限高（104pt）在卡片内上下滑动浏览，不展开撑出屏幕；投币图标与视频详情页统一为 `bitcoinsign.circle`；包含封面、UP 主、发布时间含时分、BV 号、互动数据可点进评论区、播放控件、播放列表、定时退出含当前播放完退出）、字幕、AI 视频总结、空降助手（默认节点 `https://bsb.prts.cc`）；播放进度记忆；本地文件续播。
- **弹幕**：随播放进度同步；字号、不透明度、速度、行高、显示区域、颜色、加粗、合并；关键词与正则屏蔽、同步屏蔽词（`/x/dm/filter/user` 查/增/删，关键词/正则/用户规则与本地规则合并）、智能云屏蔽等级 0–11、按弹幕类型/彩色/发送者屏蔽；离线弹幕随下载落盘，播放时优先加载本地弹幕并提供手动刷新。
- **视频详情与互动**：标题栏与播放器固定在顶部，上滑详情时不动；标题下方显示播放量、弹幕数、当前在看人数（`/x/player/online/total`）与发布绝对日期时间；详情/评论两页支持左右滑动切换；点赞、投币、收藏（可选收藏夹）、分享、加入稍后再看、下载；简介与标签；玻璃卡片与封面背景（卡片玻璃透明度在 设置 → 主题与外观 → 详情页玻璃 调节，深色下压暗避免下部发亮）；相关推荐同样应用推荐过滤规则。
- **视频卡片**：双列卡片标题 footnote 字号、次要色，弱化视觉重心；长按菜单：屏蔽 UP 主（确认后调用拉黑接口）、添加到稍后再看、分享、B 站官方 AI 总结（`/x/web-interface/view/conclusion/get`，需登录；登录失效时提示先登录）、复制 BV 号。
- **搜索**：综合 / 视频 / 番剧 / 影视 / 用户 / 直播 / 专栏；筛选、排序、时长与分区；热搜与搜索建议；搜索历史；加载更多。
- **稍后再看**：标题与右上角排序筛选/列表网格/清空按钮固定在顶栏并居中对齐，列表内容穿过顶栏与状态栏滚动；点击视频卡片可进入详情；长按卡片菜单为「删除当前视频」；清空全部先弹出确认「确认删除全部视频？」，确认后才执行。
- **动态**：综合 / 视频 / 追番（默认显示可在 设置 → 动态设置 → 动态页默认显示 中选择），顶部胶囊固定悬浮、左右滑切换且内容按方向飞入；顶部「动态」大标题与右侧搜索/发布图标同一行居中对齐；综合/视频/追番分段胶囊随内容同步上移，到顶部后吸顶不再移动，向下回滑接近顶部时随之回落，回到顶部停在初始位置；标题随滚动淡出/淡入；UP 头像栏已移除；切换分段时顶部胶囊与首页同款滑动动画，下方徽标/图片预取完成后整块同步切换；卡片不再显示「多少人点赞/评论/转发」摘要行；接近底部自动预取下一页；本次启动周期内缓存列表，仅下拉刷新或点击「有新动态」提示时重新请求；动态卡片与内嵌视频/投票/直播/专栏卡统一 24pt 弧度、四边 14pt 间距，内嵌卡与关注胶囊使用零实时玻璃采样的静态轻量材质（`ListGlassCardSurface` / `ListGlassPillSurface`），卡片底部四枚操作按钮（点赞/评论/稍后再看/分享）使用系统原生 `.buttonStyle(.glass)` + `.buttonBorderShape(.capsule)` + `.tint(...)` 纯液态玻璃胶囊（无渐变描边与手动缩放）；动态卡片底部四枚操作胶囊保持紧凑内容自适应（视觉高约 34pt、命中区 ≥44pt），三页右上角玻璃圆钮统一视觉 40pt / 命中 44pt；顶栏标题淡出与分段胶囊连续上移吸顶、下拉刷新提示与横滑切分段均由挂在 UIScrollView 上的同一 UIKit 协调器直接驱动 UIView alpha/transform（零 SwiftUI body 逐帧重算），下拉超过 15% 屏高生效、松手即刷新并立即隐藏提示（iPhone 17 模拟器 120 张动态卡 420pt/s 匀速滚动 6s 实测 60.0 FPS，p95/p99 帧间隔 16.67ms），UP 主显示等级与大会员徽标；底部操作栏四个按钮等宽等间距，稍后再看与分享仅显示图标；未登录态与稍后再看统一为玻璃顶栏 + 34pt 大标题 + 垂直居中的登录提示；转发、视频、1–9 图、投票、直播、专栏、纯文字；发布图文动态；动态卡片底部操作栏：左侧点赞，中间评论与添加到稍后再看，右侧分享；图片下载/解码移出主线程、UP 主徽标预取限并发 4；「追番」分段当前周期无动态时，兜底展示已订阅番剧/影视的最近更新（来自关注列表 `new_ep` 字段）；动态页稍后再看按钮支持再次点击移出并即时轻震动反馈；已加入稍后再看的动态视频按钮进入页面即高亮（拉取账号稍后再看 bvid 集合）；Dock「动态」角标改为当前未看视频数量（动态流视频去重、排除观看历史/本地进度）；进入动态页浏览后当前视频自动记为已看、角标清零，之后仅有新视频时重新计数；从 Dock 进入动态页或在综合/视频/追番间切换时自动拉取最新内容并清除提示，仅停留在当前页面期间后台轮询发现新内容才显示「有新动态，点击刷新」。动态分段切换以当前选中项为基准（不再误跳分段）且不再等待全量预取，约 70ms 即切换显示；深色模式选中/激活按钮使用强调色底 + 白色文字保证可读；横向切换时标签保持单一按钮身份，字号字重位置不变仅变色。
- **UP 主空间**：投稿 / 动态 / 收藏（无主页 tab）；认证信息与认证图标、IP 属地、实名信息、充电人数（点击进充电详情）、UID、粉丝勋章、等级前 B 站粉闪电图标；关注、发私信、分享 UP 主、搜索 TA 的内容、投稿搜索与分页；非本人空间才显示拉黑 UP 主；认证图标在动态与评论区统一复用；右上角锚定原生 `Menu`；发私信与关注按钮并入头像行右侧，长昵称跑马灯滚动不与右侧胶囊重叠；充电人数与投稿/粉丝/关注四项并列显示且可点开充电详情。
- **全屏图片查看**：评论配图、动态 1–9 图、动态直播/专栏封面、听视频封面均可点击全屏显示；支持捏合与双击缩放、按住滑动半个屏幕或点击关闭按钮关闭，未覆盖区域用当前图片高斯模糊铺满全屏（含底部安全区），多图支持左右切换；关闭按钮位于状态栏下方。
- **评论**：匿名 / 登录均走 `/x/v2/reply/main` + 极简 `pagination_str` 取完整列表（每页 20 条、可翻页，避免旧分页串只回 3 条）；视频详情页「详情 / 评论」胶囊内嵌切换（选中胶囊滑动、不拉起独立评论页，切换动画跟随胶囊方向左右滑入，胶囊高度收紧，正文字号加大）；番剧、影视详情页同样带评论区；热 / 新排序、楼中楼、评论关键词过滤、@ 阈值、自动折叠、主评论与二级回复均显示 IP 属地，二级评论展开/收起按钮定宽不跳动；评论正文把 `[doge]` 等占位符渲染为 B 站官方表情图片，图文混排时图片位于文字下方并按原始宽高比等比缩放、多图横向顶部对齐不重叠；发送评论；评论者等级徽标 LV0–LV6 由浅到深配色（LV6 为 B 站粉），大会员显示「大」标识。
- **我的**：iPhone 17 一屏完整显示、无滚动条；顶部右侧设置齿轮、其左侧消息入口（带未读角标）（系统导航栏隐藏，切 tab 不跳动）；资料卡整卡可点进入本人 UP 空间（头像、昵称、等级徽标、大会员「大」标识、硬币与经验进度条、关注 / 粉丝 / 硬币）；四宫格入口（离线缓存 / 观看记录 / 我的收藏 / 稍后再看）；稍后再看与观看记录两列预览卡（可刷新、点击进入）；底部账号信息与退出当前账号已移入设置 › 账号与隐私；历史记录；稍后再看（搜索、排序、移除）；我的收藏（收藏夹内搜索、排序、多选、移动 / 复制）；下载管理；消息（私信会话、快捷表情、已读）。
- **番剧 / 影视**：番剧、电影、电视剧、纪录片、综艺索引；详情、选集、切换剧集播放、追番；会员集明确提示。
- **下载**：默认下载画质按当前账号可用分辨率动态列出（含会员档，非固定最高 720P）；下载时可选清晰度（真实可用档位，会员档显示「大」）并默认同时下载弹幕；DASH 音视频下载与合流、断点续传；进行中 / 已完成队列持久化；离线缓存页显示封面、标题、UP 主、视频大小、时长与画质，支持更新弹幕；本地播放优先加载离线弹幕，播放器与缓存行提供弹幕手动刷新；文件大小显示、单项删除、清除已完成；可通过「文件」App 访问下载目录。
- **设置**：主题色与浅 / 深色外观、玻璃样式、自定义壁纸（相册选图）与背景模糊强度、首页与卡片、播放、弹幕、画质与音源、评论、动态、搜索、下载、隐私、网络与缓存、存储与清理；设置内搜索（20 个入口，中英文关键词实时过滤并跳转子页）；动态设置 › 动态页默认显示（综合 / 视频 / 追番）；设置页账户卡片与分组统一使用液态玻璃卡片（浅色模式 0.30 白色提亮，保留壁纸透色与模糊），账户卡片可进入本人 UP 空间；设置 › 账号与隐私提供当前账号信息、添加账号、退出登录；深色模式壁纸压暗、设置卡片与「我的」卡片降低底纹并压暗；动态设置带图标；播放器手势与高能进度条开关；CDN 设置（线路对齐 PiliPlus 的 ali/alib/cos/cosb/hw/08c/tf/akamai 等 19 条，单一列表同屏显示测速延迟与选中态，点任意线路即切手动并高亮，自动模式使用测速最快线路，支持自定义域名；播放地址按所选线路替换域名，Akamai 签名 URL 保留原地址）；应用内非 B 站功能网页链接统一通过 `SFSafariViewController` 打开；备份与恢复默认本地文件、WebDAV 可切换，两者同用完整备份 `biliplus.backup.v2`（104 项设置 + 自定义壁纸图片（如有）+ 全部已保存账号凭据与当前激活账号，导出明文凭据前必须确认；旧版 `biliplus.settings.v1` 仅设置备份仍可导入）；左侧边缘右滑统一返回上级（左右滑动切内容页面除外）；标题/名称/描述类单行文本左对齐换行且不超出容器；长按倍速选项胶囊加大并保证菜单内容显示，需要自填内容的设置胶囊提示文字居中，CDN 手动线路选择即时生效，关于页显示真实 AppIcon。
- **登录**：二维码扫码登录；支持多账号；凭证保存在系统钥匙串。

更细的功能与设置项对照见 [docs/PILIPLUS_PARITY.md](docs/PILIPLUS_PARITY.md)，MiniBili 参考资料整理见 [RESEARCH.md](RESEARCH.md)。

## 深色模式界面截图（假测试数据）

以下截图由本地模拟器在深色模式下生成，画面中的昵称、UID（`10000001`）、视频标题与统计数据全部来自 `--demo-screenshots` 内置的虚构测试数据（`DemoData.screenshotProfile` / `screenshotVideos` / `screenshotDynamics`），不包含任何真实账号信息。

| 首页 | 动态 | 稍后再看 | 我的 | 设置 |
| --- | --- | --- | --- | --- |
| ![首页](docs/screenshots/dark-home.png) | ![动态](docs/screenshots/dark-follow.png) | ![稍后再看](docs/screenshots/dark-watchlater.png) | ![我的](docs/screenshots/dark-profile.png) | ![设置](docs/screenshots/dark-settings.png) |

## 环境要求

- macOS + **Xcode 27**（iOS 26 SDK，Liquid Glass API）
- iOS 26.0+ 真机或模拟器
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)：`brew install xcodegen`
- 无需 CocoaPods / SPM 第三方依赖

## 构建

```bash
xcodegen generate
open BiliPlus.xcodeproj
```

在 Xcode 中选择 `BiliPlus` scheme 与一台 iOS 26 模拟器运行；真机运行需在 Target → Signing & Capabilities 选择自己的 Team 并修改 Bundle ID（默认 `com.byteat.biliplus`）。

新增或删除 Swift 文件后重新运行 `xcodegen generate` 即可（`BiliPlus.xcodeproj` 由工程描述文件生成，不纳入版本管理）。

### 模拟器命令行构建

模拟器需要 ad-hoc 签名并嵌入模拟器 entitlements（`application-identifier`、`keychain-access-groups`，见 `BiliPlus/BiliPlus.simulator.entitlements`），否则钥匙串写入会返回 `errSecMissingEntitlement(-34018)`。

```bash
xcodegen generate
xcodebuild -project BiliPlus.xcodeproj -scheme BiliPlus -configuration Debug \
  -sdk iphonesimulator -destination "generic/platform=iOS Simulator" \
  -derivedDataPath .build/DerivedData \
  CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY="-" build
```

说明：`codesign -d --entitlements :-` 在模拟器产物上可能显示空字典，因为模拟器会把 entitlements 写入二进制 `__TEXT,__entitlements` 段（`BiliPlus.app-Simulated.xcent`）；以模拟器内的实际钥匙串行为或 App 自带的 `--probe-keychain` / `--probe-keychain-read` 输出为准。

## 目录结构

```
BiliPlus/
├── BiliPlusApp.swift              # @main、音频会话（听视频 / 画中画）
├── Models/                        # Video / Comment / User / Download / Bangumi 等
├── Services/                      # 网络、钥匙串、设置、账号、播放器、下载、WebDAV、弹幕
├── Navigation/Route.swift         # 导航路由
├── Views/                         # 全部界面与 Liquid Glass 组件
└── Assets.xcassets/               # App 图标与主题色
docs/PILIPLUS_PARITY.md            # PiliPlus 功能与设置项对照表
RESEARCH.md                        # MiniBili 公开资料参考记录
project.yml                        # XcodeGen 工程描述
```

## 数据与隐私

- 所有请求直连哔哩哔哩公开接口，没有自有服务器，也不上传个人数据。
- 登录凭证仅保存在系统钥匙串；WebDAV 密码保存在钥匙串（`com.biliplus.webdav`），不写入日志。
- 无广告、无跟踪器、无内购。
- 设置中可清理缓存与搜索历史；完整备份包含全部设置、全部已保存账号的登录凭据（含 SESSDATA、bili_jct、DedeUserID 等实际字段）与当前激活账号，导出文件为明文 JSON，需用户确认后导出/上传，导入前确认覆盖；不包含下载任务或播放记录。旧版仅设置备份仍可导入且不改动当前账号。

## Xcode 本地构建

项目只使用 Xcode 构建，不依赖任何 CI / Actions。版本号来自 `project.yml` 的 `MARKETING_VERSION`（当前 `0.2`）与 `CURRENT_PROJECT_VERSION`（当前 `11`），App 内「设置 → 关于 BiliPlus」直接读取实际构建产物的 `CFBundleShortVersionString` / `CFBundleVersion` 并显示真实 AppIcon。

```bash
xcodegen generate
open BiliPlus.xcodeproj
```

- 模拟器：Xcode 选择 `BiliPlus` scheme 与 iOS 26 模拟器直接 Run。
- 真机：Target → Signing & Capabilities 选择自己的 Team 并修改 Bundle ID。
- 未签名 arm64 IPA（AltStore / Sideloadly 自签用）：

```bash
xcodebuild -project BiliPlus.xcodeproj -scheme BiliPlus -configuration Release \
  -sdk iphoneos -destination "generic/platform=iOS" -derivedDataPath .build/IPADerivedData \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build
mkdir -p .build/ipa-staging/Payload
cp -R .build/IPADerivedData/Build/Products/Release-iphoneos/BiliPlus.app .build/ipa-staging/Payload/
(cd .build/ipa-staging && zip -r -q ../artifacts/BiliPlus-unsigned.ipa Payload)
```

## 已知限制

- **动态已赞初始态**：公开动态接口不返回当前用户是否已赞，进入详情时为本地状态；点击点赞仍调用真实接口。
- **分区**：分区树接口不可用，分区页使用本地 18 个主分区映射，子分区切换未实现；分区视频列表按真实排行榜统计排序，「最新」通过详情接口回填真实统计。
- **短信登录**：B 站短信登录需要图形 / 极验安全验证，当前仅支持扫码登录，短信面板标注暂不可用。
- **直播**：发送弹幕需要登录并使用真实接口；直播间分区、开播提醒、SuperChat、贡献榜、舰长、清晰度切换等增强功能未实现。
- **弹幕屏蔽**：支持关键词、正则、云端同步屏蔽词、智能云屏蔽等级 0–11、按弹幕类型/彩色/发送者 midHash 屏蔽；云端规则增删需登录账号实测。
- **番剧 / 影视播放**：会员集在取流前判定并显示「该集需要大会员，当前账号无法播放」；免费集优先使用合流 MP4（360P，低于 DASH 480P）以缩短首帧时间，不可用时回退 DASH 合成。
- **下载**：下载时可选当前账号可用清晰度并默认同时下载弹幕，离线缓存页显示封面/标题/UP 主/大小/时长并支持更新弹幕；进行中 / 暂停 / 失败任务会持久化，重开 App 后恢复为已暂停；暂停后同进程内用 `resumeData` 续传，跨进程复用续传数据未实现；下载完成后本地播放与续播已支持；飞行模式离线未单独验证。
- **备份与恢复**：默认「本地文件」（系统分享面板导出、系统文件选择器导入），可切换「WebDAV」（Basic 认证，上传/下载同一份完整备份）；完整备份格式 `biliplus.backup.v2`，包含全部设置、自定义壁纸图片（Documents/custom-wallpaper.jpg，base64，20MB 上限）、全部已保存账号凭据与当前激活账号，仍兼容导入旧版 `biliplus.settings.v1` 仅设置备份；公网真实 WebDAV 服务尚未实测（仅对本机自建服务测试）。
- **推荐过滤**：已关注 UP 豁免与「上次看到这里」提示已实现；点赞率过滤未实现。
- **尚未实现**：DLNA 投屏（仅系统 AirPlay）、音乐 / 课程 / 漫画、关注列表、评论搜索 / 发图 / 输入官方表情面板（正文展示官方表情已实现）、直播间增强功能、UP 空间更多 tab、番剧点评等，详见对照表文末清单。
- 部分公开发布类操作（发送直播弹幕、发评论、发动态、提交投票、投币）在测试中未实际提交。

## 致谢

- [PiliPlus](https://github.com/bggRGjQaUbCoE/PiliPlus) / PiliPala 社区 —— 功能与信息架构参考（GPL-3.0，仅参考，不复制源码）
- [MiniBili](https://github.com/ResistanceTo/MiniBili-WEB)（仅官网仓库公开）—— 功能列表、更新日志与界面截图参考
- Apple SwiftUI · Liquid Glass · AVFoundation
- [bilibili-API-collect](https://github.com/SocialSisterYi/bilibili-API-collect) 接口文档

## 免责声明

本项目仅供学习与个人使用，与哔哩哔哩官方、PiliPlus 及 MiniBili 的作者无关；未使用其商标、图标、源码或私有接口。使用第三方客户端的账号风险请自行评估。
