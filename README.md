# BiliPlus — 液态玻璃风格的原生 iOS 客户端（独立实现）

一个用 **SwiftUI + iOS 26 Liquid Glass** 从零实现的学习项目。功能设计参考了 MiniBili 官网公开的信息（功能清单、更新日志、截图），**不是 MiniBili 的源码，也不与其作者或哔哩哔哩官方有关**。

## 能做什么

- 首页推荐 / 热门 / 直播 / 影视，双列或单列玻璃视频卡片，系统壁纸背景
- 底部标签可在「设置 › 布局与导航」中开关，导航栏宽度随开启的标签数量自适应（至少保留一个）
- 动态（综合 / 视频 / 追番）、分区浏览、UP 主空间
- 搜索：类型胶囊、筛选、搜索历史（可编辑删除）、空结果仍保留类型栏
- 视频详情：播放器 + 弹幕浮层、详情/评论分段、点赞投币收藏分享、分 P 列表
- 评论：热/新排序、楼中楼、**超过 8 行自动折叠**、写评论
- 我的：登录（短信/扫码界面）、历史记录按今天/昨天/更早分组并显示进度、稍后再看、收藏、下载
- 设置：主题色、玻璃样式（标准/清澈/染色/无）、浅色与深色分别设壁纸、卡片样式、语言、隐身模式、播放行为、空降助手片段类型、自定义 CDN、搜索历史等，**改设置即时预览**
- WebDAV 备份：设置 › WebDAV 备份，真实 WebDAV 客户端（MKCOL/PROPFIND/PUT/GET + Basic 认证）把 94 项设置（阶段 6 起含 `detailCardGlassOpacity`）导出为 `biliplus.settings.v1` JSON 上传，或下载备份立即恢复；密码仅存钥匙串，日志不打印
- 悬浮 Mini 播放器 / 经典播放器（控制栏显示视频标题）、长按倍速、双指画面比例、滑动调音量
- 已下载视频边播边存进度；再次打开或从画中画恢复时接着上次进度播放，不从开头重播
- 网络不可用时自动回退到本地演示数据，界面始终可交互

详细核查与实现映射见 [RESEARCH.md](RESEARCH.md)。

## 编译要求

- **macOS + Xcode 27**（iOS 26+ SDK，Liquid Glass API 需要）
- **iOS 26.0+** 真机或模拟器；无需 CocoaPods / SPM 第三方依赖
- **XcodeGen**（生成 `BiliPlus.xcodeproj`）：`brew install xcodegen`

## 编译步骤

1. 生成工程并打开：
   ```bash
   xcodegen generate
   open BiliPlus.xcodeproj
   ```
2. 选择目标 `BiliPlus`，选一台 iOS 26 模拟器先跑通（模拟器不需要签名）。
3. 真机：在 Target → Signing & Capabilities 选择自己的 Apple ID / Team，改 Bundle ID（`com.example.biliplus`）。
4. `⌘R` 运行。

> 当前环境（iOS 上的 DSH）没有 Swift 编译器，源码已通过 GitHub Actions 的 Xcode 27 构建验证。

新增/删除 Swift 文件后，重新执行 `xcodegen generate` 即可（`project.yml` 会自动收录 `BiliPlus/` 下所有源码和资源）。

## 目录结构

```
BiliPlus/
├── BiliPlusApp.swift              # @main、音频会话（听视频/画中画）
├── Models/                         # Video / Comment / User / Download
├── Services/                       # 网络、钥匙串、设置、账号、播放器、下载、演示数据
├── Navigation/Route.swift          # 导航路由
├── Views/                          # 全部界面（含 Liquid Glass 封装）
└── Assets.xcassets/                # App 图标与主题色
project.yml                         # XcodeGen 工程描述
scripts/check_sources.js            # 无编译器环境下的静态检查
templates/ios-build.yml             # GitHub Actions 打包模板（见下）
```

## 网络与数据

- 公开接口：`api.bilibili.com/x/web-interface/popular`、`search/type`、`view`、`x/v2/reply`。
- 请求头带 UA / Referer；若已在 App 内登录，会从 Keychain 读取 SESSDATA 作为 Cookie。
- **不上传任何数据到自有服务器**；动态等需要登录/WBI 签名的接口在演示版直接返回本地样例。
- 演示登录只在本地生成凭证并写入 Keychain，不向 B 站发请求。

## GitHub Actions 构建

工作流 `ios-build.yml` 使用 `runs-on: xcode-27`（GitHub 托管的 Xcode 27 镜像）。

| 触发 | 执行内容 | 产物 |
| --- | --- | --- |
| `push` / `pull_request`（main） | XcodeGen + 模拟器免签名编译（Release，`CODE_SIGNING_ALLOWED=NO`） | 无 artifact，不打包 IPA |
| `workflow_dispatch`，`build_ipa=false`（默认） | 同上 | `BiliPlus-iOS-Simulator` |
| `workflow_dispatch`，`build_ipa=true` | 模拟器编译 + 真机 arm64 免签名编译 + 打包 | `BiliPlus-iOS-Simulator`、`BiliPlus-unsigned-ipa` |

- `BiliPlus-unsigned-ipa` 为 `Payload/BiliPlus.app` 结构的未签名 IPA，可用 AltStore / Sideloadly 等工具自签安装
- 真机 IPA 只在 Actions 页面手动 Run workflow 并勾选 `build_ipa` 时构建；普通 push / PR 不再打包或上传 IPA
- 若要做 TestFlight 包，需把签名证书、Provisioning Profile、App Store Connect API 密钥放进 Secrets，并按 `templates/ios-build.yml` 注释启用签名步骤
- 公开仓库可用免费 runner，私有仓库按分钟计费

## 免责声明

仅供学习与个人使用。与哔哩哔哩官方、MiniBili 及其作者无关；未使用其商标、图标、源码或私有接口。第三方客户端的账号风险请自行评估。

## 本地模拟器构建（带钥匙串权限）

模拟器构建需要 ad-hoc 签名并嵌入模拟器 entitlements（`application-identifier`、`keychain-access-groups`，见 `BiliPlus/BiliPlus.simulator.entitlements`），否则钥匙串写入返回 `errSecMissingEntitlement(-34018)`，登录态无法跨重启保存。`project.yml` 已按 `sdk=iphonesimulator*` 配置 `CODE_SIGN_ENTITLEMENTS` 与 `CODE_SIGN_IDENTITY = "-"`，真机签名配置保持不变。

```sh
xcodegen generate
xcodebuild -project BiliPlus.xcodeproj -scheme BiliPlus -configuration Debug \
  -sdk iphonesimulator -destination "generic/platform=iOS Simulator" \
  -derivedDataPath .build/DerivedData \
  CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY="-" build
```

验证：`codesign -d --entitlements :- <app>` 在模拟器产物上可能显示空字典，因为模拟器把 entitlements 写入二进制 `__TEXT,__entitlements` 段（`BiliPlus.app-Simulated.xcent`）；以 App 内 `--probe-keychain`（写入并读回）与杀进程后 `--probe-keychain-read` 的输出 `status=0`、`probeMatch=true` 为准。


## 已知限制

- **动态详情已赞初始态**：公开动态 feed / 动态详情接口不返回「当前用户是否已赞」字段，进入动态详情时的点赞状态为本地乐观状态（点击后走真实 `/x/dynamic/feed/thumb`，但重进页面不会回填已赞高亮）；未找到可用接口前不伪造。
- **分区树**：`/x/web-interface/region/index` 返回 `-400`，分区页使用本地 18 个主分区映射并在页面顶部标注「分区树接口暂不可用，当前显示本地分区映射」；子分区切换未实现。
- **分区视频列表**：`/x/web-interface/newlist` 返回的 `archives[].stat` 全为 0 且 `order` 参数不生效。App 对「最新」用 newlist 并逐条调用 `/x/web-interface/view` 回填真实统计；对「最多播放 / 最多收藏」改用该分区真实排行榜 `/x/web-interface/ranking/v2`（带真实统计）后本地按 view / favorite 排序，排行榜不可用时回退 newlist + 回填统计 + 本地排序。
- **短信登录**：B 站 web 短信登录需要极验/图形安全验证，当前未接入验证码组件，短信面板已标注「暂不可用」并禁用按钮，请使用扫码登录。
- **动态详情已赞 / 投票**：投票提交已传真实 `dynamic_id`；动态点赞初始态同上条。
- **直播列表/房间信息接口**：`/xlive/web-interface/v1/second/getList` 与 `/xlive/web-room/v1/index/getInfoByRoom` 匿名访问返回 `-352` 风控；直播列表改用公开可用的 `/xlive/web-interface/v1/index/getList?platform=web&page=N`，房间详情用 `/room/v1/Room/get_info` + `/x/web-interface/card` 补主播昵称/头像，弹幕 token 用 WBI 签名的 `getDanmuInfo?id=&web_location=444.8`。
- **直播弹幕发送**：改为真实 HTTP `/msg/sendmsg`（需登录 + csrf），按群规未实际公开发送，登录态发送未验证；未登录时界面提示「请先登录后发送弹幕」。
- **直播聊天历史**：`/xlive/web-room/v1/dM/gethistory` 匿名返回 `room: []`，未登录时聊天列表由 WebSocket 实时弹幕填充；登录态历史记录未验证。
- **PGC 番剧/影视播放**：`/pgc/view/web/season` 与 `/pgc/player/web/v2/playurl` 响应内容在顶层 `result`；匿名播放地址为 PCDN（`edge.mountaintoys.cn:4483` 或 302 到 `yirujs.com`），本 App 将 `upos-sz-mirrorhw*` 地址替换为常规 `upos-sz-mirror08c/cos/ali.bilivideo.com` 镜像（实测 AVFoundation 远端 `loadTracks` 在 mirror08c 最快，音视频各需约 6–12 秒）并给 AVURLAsset 加 out-of-band MIME `video/mp4`/`audio/mp4`。播放器对 PGC 优先走「合流 MP4」线路：同一 ep 以 `fnval=1&qn=64` 再请求一次 playurl，取单段 `durl`（progressive mp4），把 PCDN 的 `/upgcxcode/…mp4` 地址换到常规 upos 镜像（实测 08c/cos/ali 均 206 返回 video/mp4）后直接 `AVPlayerItem(url:)` 播放，绕过 AVURLAsset.loadTracks 的远端解析；实测 iPhone 18 Pro 匿名《鬼灭之刃》第 1 集 0.4 秒拿到镜像地址并出帧，《Charlotte》第 1→2→3 集连续切换均出帧（合流 mp4 为 360P）。合流不可用（多段 durl、请求失败）时回落 DASH：AVC(codecid 7) 优先、同编码 qn 降序，逐条尝试前 2 条候选轨（首条硬超时 40 秒、第二条 8 秒，超时会真正取消被放弃的合成任务），全部失败回落单视频轨起播；PGC 总看门狗 120 秒，每次换源/应用 item 后重置为 45–60 秒，远端 mp4 时长读取最多等 1.5 秒不阻塞起播。DASH 路径匿名最高 480P。非大会员点大会员集（如《鬼灭之刃》第 2 集 ep=267852，响应 `is_preview=1`、`error_code=-10403`）时，播放器与 `pgcPlayStream` 都在取流之前先判定 preview/errorCode：合流线路返回 nil，DASH 线路 v2/v1 均直接返回 `.needVip`，不再尝试试看 PCDN 地址、也不静默播放试看片段（试看 durl 的形态会随响应漂移，有时可经镜像改写使用）；界面显示「该集需要大会员，当前账号无法播放」，日志 `[PGCPlay] v2 ep=267852 code=0 result=needVip (rejected before makeStream)` 与 `[Player] pgc unavailable … reason=…`。登录态实测见校核/管理员在 AdminQR 的复测记录。
- **下载断点续传跨重启**：同一次运行内暂停/继续使用 URLSession `resumeData` 续传；进行中/暂停/失败任务会持久化（重开 App 队列仍在，恢复为「已暂停」并可点继续），但跨进程复用 resumeData 的续传未在真机实测；暂停后直接重试会从 0 重新下载。
- **离线播放**：下载完成后播放器优先读取本地 mp4（实测重开 App 从本地文件播放并续播 13.5s）；模拟器未单独切换飞行模式/断网验证。
- **推荐流过滤**：标题关键词、分区关键词（按接口 `tname`）、最短/最长时长、最低播放量由 `HomeView.filteredRecommendations` 在客户端过滤，接口单页返回条数会随之减少；「已关注 UP 豁免」需登录并拉取关注列表（最多 4 页 200 个），拉取在独立任务中进行、已加载集合缓存复用（下拉刷新不会取消或清空），匿名仅验证开关与不崩溃，豁免效果待登录态复测；点赞率、上次看到位置提示、详情页相关视频过滤未实现。
- **弹幕屏蔽**：仅支持内容关键词与正则（每行一个），在 `DanmakuOverlay` 排班前过滤；发送者 uid 未从 protobuf 分段接口解析，按用户屏蔽、高能进度条未实现。匿名只验证了设置页输入框存在，播放出帧前后对比待登录态复测。
- **DLNA 投屏**：未实现，仅有系统 AirPlay 路由按钮；没有 SSDP 发现或 UPnP AVTransport 推送，也未做 DLNA mock 设备实测。
- **P2 长尾未实现清单**：DLNA 投屏（仅系统 AirPlay）、音乐/热歌榜、课程（cheese）/漫画（comic）、粉丝勋章/粉丝列表/关注列表/黑名单/硬币/经验记录、评论搜索/发图/官方表情、直播增强（分区、开播提醒、弹幕屏蔽、SuperChat/贡献榜/舰长、清晰度切换）、设置内搜索、UP 空间更多 tab、番剧点评等，详见 `docs/PILIPLUS_PARITY.md`。
- **阶段 6 UI 打磨**：播放器按钮视觉缩小（命中区仍 ≥44pt）、播放器横向铺到屏幕左右边缘、倍速收进「…」更多菜单、进度条行更紧凑；详情页卡片真玻璃材质、背后封面图透出且透明度可调（详情页滑块 0–100%，Reduce Transparency 降级为不透明）；简介标签改流式换行、不再横向滚动溢出；App 图标更新为 1024×1024 简洁小电视+播放符号。
- **倍速入口**：更多面板内「播放速度 / 清晰度 / 音质」使用面板内自绘展开列表（嵌套系统 Menu 在自定义浮层里点选不触发），点选后真实改速并打日志 `[Player] speed set from more menu value=…`；XCUITest 已验证 1.0x→1.5x 生效且进度继续前进。
- **WebDAV 备份/恢复**：地址/用户/目录存本机，密码存钥匙串（`com.biliplus.webdav`），不写日志。备份文件 `biliplus_settings_ios.json` 含 94 项设置（阶段 6 起新增 `detailCardGlassOpacity`）（`biliplus.settings.v1`），不含登录凭证、下载任务、播放记录与搜索历史以外的本机数据。2026-12-21 在 iPhone 18 Pro 对模拟器内自建的本机 WebDAV mock 服务实测 MKCOL/PROPFIND/PUT/GET 与恢复生效；**公网真实 WebDAV 服务（坚果云等）未实测**，仅支持 Basic 认证（不支持 Digest/OAuth），备份格式与 PiliPlus 的设置文件不互通。
