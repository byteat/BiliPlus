# PiliPlus 功能 / 设置对照表

| 项 | 说明 |
|---|---|
| 项目 | `byteat/BiliPlus`（纯原生 SwiftUI + iOS 26 Liquid Glass） |
| 上游参考 | `bggRGjQaUbCoE/PiliPlus` main `72422c2`（GPL-3.0，只作功能与信息架构参考，不复制源码） |
| 上游范围 | `lib/pages` 顶层 115 个模块 + `video/` 18 个子模块；`setting/models/*.dart` 9 个模型文件 + `setting/view.dart` 分组 |
| 状态口径 | 按当前源码与实际走查整理：「已实现」= 有源码实现并经过验证；「部分」= 主干可用、缺口见说明；「未实现」= 本 App 无对应页面/服务/设置项；平台限定项在说明中标注 |
| 优先级 | P0 核心路径；P1 直播、下载、番剧影视详情及二级功能；P2 长尾与平台限定项 |

## 汇总

### 页面 / 功能（共 133 项）

| 优先级 | 已实现 | 部分 | 未实现 | 合计 |
|---|---|---|---|---|
| P0 | 8 | 29 | 0 | 37 |
| P1 | 9 | 17 | 12 | 38 |
| P2 | 4 | 3 | 51 | 58 |
| 合计 | 21 | 49 | 63 | 133 |

### 设置项（共 196 项）

| 优先级 | 已实现（接通） | 部分（接通） | 已移除（原只写不读） | 无消费（未实现） | 合计 |
|---|---|---|---|---|---|
| P0 | 9 | 1 | 0 | 0 | 10 |
| P1 | 20 | 16 | 3 | 6 | 45 |
| P2 | 10 | 4 | 8 | 119 | 141 |
| 合计 | 39 | 21 | 11 | 125 | 196 |

## 表 A　页面 / 功能对照

| 优先级 | 模块/功能 | PiliPlus 参考(路径) | BiliPlus 现状(文件:行 或「无」) | 状态 | 验收方式(模拟器操作路径/命令/接口) |
|---|---|---|---|---|---|
| P2 | 关于页（版本/说明）（`about`） | `lib/pages/about/view.dart:1-309` | BiliPlus/Views/SettingsPages.swift:941-985 | 已实现 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：我的→设置→关于 BiliPlus |
| P2 | 专栏文章详情（`article`） | `lib/pages/article/` | BiliPlus/Views/SearchView.swift:525-563；BiliPlus/Views/SafariView.swift | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：搜索→专栏→点文章→Safari 打开；核对原生详情/评论缺失 |
| P2 | 专栏列表（`article_list`） | `lib/pages/article_list/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：专栏列表加载/分页 |
| P2 | 音频模式/离线音频（`audio`） | `lib/pages/audio/view.dart:1-2646` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：视频页切音频模式/后台播放 |
| P2 | 黑名单管理（`blacklist`） | `lib/pages/blacklist/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：设置→隐私→黑名单列表/移除 |
| P2 | 小站动态页（BubblePage）（`bubble`） | `lib/pages/bubble/view.dart:1-231` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：小站动态列表加载 |
| P2 | 硬币记录（`coin_log`） | `lib/pages/coin_log/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：我的→硬币记录 |
| P1 | 公共页面骨架/通用组件（`common`） | `lib/pages/common/common_page.dart:1-112; lib/pages/common/` | BiliPlus/Views/Components.swift:1-256；BiliPlus/Services/APIClient.swift:1-402 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：逐页核对加载/空态/错误态 |
| P2 | 通讯录（`contact`） | `lib/pages/contact/view.dart:1-94` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：消息→通讯录 |
| P0 | 底部导航/主框架（首页·动态·我的）（`main`） | `lib/pages/main/view.dart:134-230; lib/pages/main/controller.dart:171-230` | BiliPlus/Views/RootTabView.swift:4-224；自绘 dock 已接未读角标 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：切四个底部标签核对选中态与页面保持；核对未读角标缺失 |
| P0 | 首页顶栏与首页标签（`home`） | `lib/pages/home/view.dart:44-150; lib/pages/home/controller.dart:66-74` | BiliPlus/Views/HomeView.swift:5-174；5 标签缺番剧，顶栏仅搜索圆钮 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：首页→切换各顶部标签；核对默认搜索词/消息角标/头像入口 |
| P0 | 推荐流（`rcmd`） | `lib/pages/rcmd/controller.dart; lib/pages/rcmd/view.dart` | BiliPlus/Views/HomeView.swift:155-166,267-279；BiliPlus/Services/BiliService.swift:42 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：首页→推荐→下拉刷新/上拉加载；设置推荐来源 app/web 后重进 |
| P0 | 热门列表（`hot`） | `lib/pages/hot/view.dart; lib/pages/hot/controller.dart` | BiliPlus/Views/HomeView.swift `loadPopular`（`/x/web-interface/popular` pn/ps 分页）；BiliPlus/Services/BiliService.swift `popularOutcome(page:)`；热门页顶部入口 `popularEntrances`（排行榜 / 每周必看 / 入站必刷）切到「分区」分段对应子页 | 已实现 | 2026-12-23 XCUITest `PopularTests/testPopularPaginationAndEntrances` 与 `PopularEntranceTests/testWeeklyEntranceFromPopular` passed：App 日志 `[Popular] load page=1 added=20 total=20` → 触底 `[Popular] loadMore page=2 added=20 total=40` … 至 page=14；点「每周必看」入口切到分区并显示最新一期「年度套娃2026」；接口 ego-browser 实测 `/x/web-interface/popular?pn=1&ps=20` code=0、20 条 |
| P0 | 分区浏览与分区榜（`rank`） | `lib/pages/rank/view.dart; lib/pages/rank/controller.dart` | BiliPlus/Views/CategoryView.swift:19-118；BiliPlus/Views/RankingView.swift:9-85 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：首页→排行切换分区；分区 tab→分区→列表 |
| P0 | 番剧/影视索引（六分类）（`pgc_index`） | `lib/pages/pgc_index/view.dart; lib/pages/pgc_index/controller.dart` | BiliPlus/Views/BangumiView.swift:10-142（MovieFeedView）；BiliPlus/Services/BiliService+Bangumi.swift:77-150（番剧 season_type=1；影视 index_type 102/2/5/3/7） | 已实现 | 实测：iPhone 18 Pro 影视默认电影 21 条、电视剧/纪录片/综艺 pill、加载更多 21→36；登录态通过番剧三列列表。缺口：上游筛选条件面板（排序/地区/年份）未实现 |
| P1 | 番剧/影视详情与选集播放（`pgc`） | `lib/pages/pgc/view.dart; lib/pages/pgc/controller.dart` | BiliPlus/Views/BangumiView.swift:146-415；BiliPlus/Services/BiliService+Bangumi.swift；BiliPlus/Services/BiliService+PlayStream.swift（pgcPlayStream/pgcMuxedURL） | 已实现 | 实测：登录态详情 9.7 分/26 话、追番/取消追番、我的追番与搜索结果进详情、第 1 集与《Charlotte》三集连续切换出帧、大会员集明确提示。限制：非会员影视出帧未验证；番剧点评（pgc_review）未实现 |
| P2 | 番剧评分/点评（`pgc_review`） | `lib/pages/pgc_review/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：番剧详情→点评列表与评分 |
| P0 | 搜索页（历史/热搜/建议/发现）（`search`） | `lib/pages/search/view.dart:52-120; lib/pages/search/controller.dart` | BiliPlus/Views/SearchView.swift:43-148,209-345 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：首页搜索钮→输入关键词看建议；清空看历史/热搜 |
| P0 | 搜索筛选面板（排序/时长/分区）（`search_panel`） | `lib/pages/search_panel/video/view.dart:56-104; lib/pages/search_panel/controller.dart:30-34,109-112` | BiliPlus/Views/SearchView.swift:5-41,185-205；仅排序+时长 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：搜索→筛选菜单改排序/时长，结果重查；核对分区筛选缺失 |
| P0 | 搜索结果与分页（`search_result`） | `lib/pages/search_result/view.dart; lib/pages/search_panel/video/view.dart:94-120` | BiliPlus/Views/SearchView.swift:347-602（含加载更多分页） | 已实现 | 实测：搜索 7 类 + 加载更多 20→39 通过 |
| P0 | 热搜榜（`search_trending`） | `lib/pages/search_trending/view.dart; lib/pages/search_trending/controller.dart` | BiliPlus/Views/SearchView.swift:307-345；BiliPlus/Services/BiliService+Search.swift:23 | 已实现 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：搜索页→热搜列表；点词触发搜索 |
| P0 | 视频详情与播放页（`video`） | `lib/pages/video/view.dart:1-2017; lib/pages/video/controller.dart:1-1643` | BiliPlus/Views/VideoDetailView.swift:5-545（tabPills 固定在 103-113 行）；BiliPlus/Views/PlayerView.swift:7-545 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：首页→点视频→播放/暂停/切画质/全屏；核对弹幕时间轴。2026-12-27 实测：详情/评论胶囊改为固定在播放器下方吸顶（对齐 PiliPlus `buildTabBar`），上滑时胶囊 y 不变、内容从其下方滚走，点击「评论」切换与底部评论栏正常，证据 `/tmp/biliplus-fix-20261227/after-detail-tabs-top.png`、`after-detail-tabs-scrolled.png` |
| P1 | AI 视频总结（`video/ai_conclusion`） | `lib/pages/video/ai_conclusion/view.dart` | BiliPlus/Views/VideoDetailView.swift:250-299；BiliPlus/Services/BiliService+AI.swift | 已实现 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→高级→启用AI总结；视频详情看 AI 总结/大纲 |
| P1 | 缓存面板（画质/音质/分P）（`video/download_panel`） | `lib/pages/video/download_panel/view.dart:69-71,307-375` | BiliPlus/Views/DownloadsView.swift `DownloadQualitySheet`；BiliPlus/Services/DownloadManager.swift（preferredQN/downloadDanmaku） | 部分 | 源码已实现并接入界面：下载时弹出真实 `playStream.qualities` 清晰度选择（会员档显示「大」）+「同时下载弹幕」开关（默认开），四入口已接入；下载面板未物理触发实测 |
| P0 | UGC 简介/标签/互动/分P（`video/introduction/ugc`） | `lib/pages/video/introduction/ugc/view.dart:1-1019` | BiliPlus/Views/VideoDetailView.swift:203-262,474-539 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：视频详情→简介/点赞/投币/收藏/下载/分享/分P 切换 |
| P1 | PGC 简介与选集（`video/introduction/pgc`） | `lib/pages/video/introduction/pgc/view.dart:1-485` | BiliPlus/Views/BangumiView.swift:203-292 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：番剧详情→简介、选集、追番、切集播放 |
| P2 | 本地/离线视频简介页（`video/introduction/local`） | `lib/pages/video/introduction/local/view.dart` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：下载管理→已完成→离线播放（当前走详情页 PlayerView） |
| P1 | 合集/系列列表（`video/medialist`） | `lib/pages/video/medialist/view.dart` | BiliPlus/Views/VideoDetailView.swift:504-539；仅分P | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：多P视频详情→分P 列表切 P；核对合集/系列缺失 |
| P1 | 播放页内 UP 主卡片（`video/member`） | `lib/pages/video/member/view.dart; lib/pages/video/member/controller.dart` | BiliPlus/Views/VideoDetailView.swift:219-237 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：视频详情→点 UP 主行进空间 |
| P2 | 视频笔记（`video/note`） | `lib/pages/video/note/view.dart; lib/pages/video/note/controller.dart` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：视频详情→笔记列表/发布笔记 |
| P0 | 投币面板（`video/pay_coins`） | `lib/pages/video/pay_coins/view.dart:1-543` | BiliPlus/Views/VideoDetailView.swift:369-382；BiliPlus/Services/BiliService+Actions.swift:118-129 固定1币 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：登录后视频详情→投币；核对币数选择缺失 |
| P1 | 分享/转发面板（`video/post_panel`） | `lib/pages/video/post_panel/view.dart` | BiliPlus/Views/VideoDetailView.swift:87-93,447-449；BiliPlus/Views/ShareSheet.swift | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：视频详情→分享→系统分享面板出链接 |
| P1 | 相关推荐（`video/related`） | `lib/pages/video/related/view.dart; lib/pages/video/related/controller.dart` | BiliPlus/Views/VideoDetailView.swift（相关推荐网格、`relatedPool`/`relatedSeenIDs`、`loadMoreRelatedIfNeeded`） | 已实现 | 首屏取 `/x/web-interface/archive/related` 过滤后展示 8 条，末尾 4 条内卡片出现即每次追加 8 条；余量用完后以当前最后一条推荐为种子再请求同一接口并去重/过滤。2026-12-26 iPhone 17 模拟器实测日志 `initial total=40 shown=8 pending=32` → `appended=8 total=16/24/32/40` → `fetch seedAid=95990510 returned=40 usable=40` → `total=48/56/64/72` |
| P0 | 评论区（排序/楼中楼/举报）（`video/reply`） | `lib/pages/video/reply/view.dart; lib/pages/video/reply/controller.dart` | BiliPlus/Views/CommentsView.swift:5-400 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：视频详情→评论→热/新排序、展开回复、点赞、举报、发评 |
| P0 | 新版评论输入与图片/表情（`video/reply_new`） | `lib/pages/video/reply_new/view.dart` | BiliPlus/Views/CommentsView.swift:363-400；纯文本输入 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：评论→输入框发评；核对表情/图片/@ 缺失 |
| P0 | 楼中楼回复（`video/reply_reply`） | `lib/pages/video/reply_reply/view.dart; lib/pages/video/reply_reply/controller.dart` | BiliPlus/Views/CommentsView.swift extraReplies 分页 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：评论→展开楼中楼→加载更多回复→回复某人 |
| P2 | 评论区关键词搜索（`video/reply_search_item`） | `lib/pages/video/reply_search_item/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：评论区搜索关键词 |
| P0 | 发送弹幕面板（`video/send_danmaku`） | `lib/pages/video/send_danmaku/view.dart:1-475` | BiliPlus/Views/DanmakuComposerView.swift:5-167 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：视频页→发弹幕→输入/选模式颜色→发送后出现提示 |
| P2 | 高能进度条/看点（`video/view_point`） | `lib/pages/video/view_point/view.dart` | BiliPlus/Services/BiliService+ViewPoint.swift；BiliPlus/Views/ViewPointWave.swift（细线波峰 Shape）；BiliPlus/Views/PlayerView.swift（贴视频画面底边、更多面板「高能看点」入口、看点列表）；BiliPlus/Views/FullscreenPlayerView.swift（全屏进度条波峰）；BiliPlus/Services/PlayerStore.swift（桥接）；SettingsStore `showViewPoints` | 已实现 | 实测 2026-12-21 iPhone 18 Pro / AdminQR（BV1NDCYz8Euh，`/x/player/wbi/v2` 日志 `[ViewPoint] cid=44406212283 loaded raw=10 keep=10`）：参考 IMG_6251 把高能进度条改为贴在视频画面底边的细线波峰（#FB7299，线宽 1pt），高能区半透明粉色填充，控件隐藏后常驻可见、不拦截手势；全屏进度条同样为波峰；更多面板「高能看点、10 个」→ 看点列表（德劳普纳异常巨浪 00:00–00:52、MaxWave 卫星测量 00:52–01:53 等真实条目）→ 点首条日志 `[ViewPoint] seek content=德劳普纳异常巨浪 from=0.0`；设置关闭「显示高能进度条」后无波峰（`i2-real-video-switch-off.png`）；浅色/深色截图 `p5-detail-glass-100-wave-light.png`、`p8-detail-glass-20-wave-light.png`、`p11-wave-dark.png` |
| P0 | 播放器控件（画质/进度/手势/全屏）（`video/widgets`） | `lib/pages/video/widgets/header_control.dart:1-1914; lib/pages/video/widgets/header_mixin.dart` | BiliPlus/Views/PlayerView.swift（控件、`PlayerGestureCatcher`、`handleDoubleTap`、`handlePlayerDrag`）；BiliPlus/Views/FullscreenPlayerView.swift（全屏控件与进度条高亮）；BiliPlus/Views/PlaybackProgressBar.swift（进度条 + 画面预览 overlay）；BiliPlus/Services/SeekPreviewStore.swift、BiliPlus/Views/SeekPreviewView.swift（videoshot 预览数据与气泡） | 部分 | 播放/暂停/切画质/倍速/全屏/进度拖动/±10s/进度条画面预览已实测（2026-12-26 详情页与全屏横屏 XCUITest 按住拖动截图 + 松手 seek 日志）；其余 PiliPlus 手势项（全屏手势反向等）未实现。2026-12-27 实测：全屏进入/退出改为等待窗口几何旋转完成再切换 cover（对齐 PiliPlus `await changeOrientation` → `_setFullScreen`），日志 `[Orientation] awaitLandscape done` 与 `[Fullscreen] present` 同毫秒、`[Orientation] awaitPortrait done` 与 `[Fullscreen] dismiss` 同毫秒；稳态横屏截图 2622×1206 `/tmp/biliplus-fix-20261227/after-fullscreen-stable.png`，退出回竖屏无黑帧/状态栏正常，`/tmp/biliplus-fix-20261227/orientation.log`。同日二次修复：手动全屏跟随设备实际横屏方向（`preferredLandscapeMask()`），去掉 400ms 定时防抖改 `pendingIntent` last-wins，cover 切换禁用额外转场动画，首次几何请求后留 250ms 连续旋转窗口避免重复 `requestGeometryUpdate`，移除私有 API 强改设备方向；证据 `/tmp/biliplus-orient-20261227/`。第三次修复（v0.3.7 用户复现稳定倒置）：修正 `UIDeviceOrientation` 与 `UIInterfaceOrientation` 左右命名相反导致的单向 mask 错配，设备竖直时改请求双向 `.landscape`，`awaitLandscape`/`drive` 以 `isLandscapeAligned()` 校验窗口与设备方向一致，并在进入时强制校正一次；证据 `/tmp/biliplus-orient-20261227-v2/` |
| P0 | 弹幕渲染与播放同步（`danmaku`） | `lib/pages/danmaku/view.dart:171-182; lib/plugin/pl_player/controller.dart:418,1207-1218` | BiliPlus/Views/DanmakuOverlay.swift（AVPlayer 周期时间驱动、排班缓存、不使用 DemoData） | 已实现 | 实测：弹幕三态与随暂停/拖动同步；屏蔽关键词/正则已在渲染前过滤（设置页可配置；同时间点前后对照仍部分验证） |
| P1 | 弹幕屏蔽规则/关键词（`danmaku_block`） | `lib/pages/danmaku_block/` | BiliPlus/Views/DanmakuOverlay.swift（`DanmakuBlockFilter`）；BiliPlus/Services/SettingsStore.swift（`danmakuBlockKeywords/Regex/Weight/BlockTypes/SyncedRules`）；BiliPlus/Models/Danmaku.swift（field 6/9/24 + CRC32）；BiliPlus/Services/BiliService+Danmaku.swift（`/x/dm/filter/user` 查/增/删）；BiliPlus/Views/SettingsPages.swift | 部分 | 源码已实现：本地关键词+正则、同步屏蔽词（云端规则合并）、智能云屏蔽等级 0–11、按弹幕类型/彩色/发送者 midHash 屏蔽并跳过自己；云端规则增删需账号，未实测 |
| P2 | DLNA 投屏（`dlna`） | `lib/pages/dlna/view.dart` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：播放页→投屏→发现设备并投屏 |
| P1 | 下载管理（`download`） | `lib/pages/download/view.dart; lib/pages/download/` | BiliPlus/Views/DownloadsView.swift；BiliPlus/Services/DownloadManager.swift（全量持久化/resumeData/403 候选回退/删除/离线弹幕落盘与刷新） | 部分 | 2026-12-24 实测 `--screenshot-downloads`：已完成行显示封面、标题、UP 主、时长、画质、大小与更新弹幕按钮；播放优先加载离线弹幕与手动刷新源码已实现，真实下载完成与离线播放未实测（沿用此前 DASH 合流 51.9MB 实测） |
| P0 | 动态流（`dynamics`） | `lib/pages/dynamics/view.dart:41-49; lib/pages/dynamics/widgets/` | BiliPlus/Views/FollowView.swift（动态卡片作者行 `DynamicAuthorHeader` 878-960 行、底部操作栏、`--demo-dynamics` / `--inject-long-author-name` UI 测试探针） | 部分 | 实测 2026-12-21 iPhone 17（XCUITest `AdminP6Tests/testDynamicActionBar` passed，`--demo-dynamics` 示例动态）：卡片底部操作栏从左到右为点赞（frame x=26）、评论（x=120.3）、稍后再看（x=198.7，文字完整不截断）、分享（x=310.3，最右）；点赞/稍后再看未登录提示「请先登录后点赞」「请先登录后加入稍后再看」；点评论进入动态详情；点分享弹出系统分享面板（t. bilibili.com 链接）。原有综合/视频/番剧切换、加载更多、点赞逻辑保留。2026-12-27 实测：长昵称虚构夹具下「已关注」胶囊固定单行（minWidth 68pt、lineLimit 1、fixedSize、layoutPriority 1），三张卡等宽不裁切，作者名省略号截断，证据 `/tmp/biliplus-fix-20261227/after-long-author.png`（对照用户原图 `IMG_6333.png`） |
| P0 | 发布动态（`dynamics_create`） | `lib/pages/dynamics_create/` | BiliPlus/Views/PublishDynamicView.swift:4-143；纯文字 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：动态→右上发布→输入文字→发布；核对图片/话题缺失 |
| P2 | 定时发布动态（`dynamics_create_reserve`） | `lib/pages/dynamics_create_reserve/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：发布动态→定时设置 |
| P2 | 投票动态（`dynamics_create_vote`） | `lib/pages/dynamics_create_vote/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：发布动态→添加投票→发布后投票卡片可投 |
| P0 | 动态详情与评论（`dynamics_detail`） | `lib/pages/dynamics_detail/` | BiliPlus/Views/DynamicDetailView.swift:5-180 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：动态卡片→详情→正文/图片/点赞/转发/评论 |
| P2 | @ 我的动态（`dynamics_mention`） | `lib/pages/dynamics_mention/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：动态→@我的列表 |
| P0 | 转发动态（`dynamics_repost`） | `lib/pages/dynamics_repost/` | BiliPlus/Views/DynamicDetailView.swift:115-127；仅文字弹窗 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：动态→分享→输入转发语→转发 |
| P2 | 选择话题（`dynamics_select_topic`） | `lib/pages/dynamics_select_topic/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：发布动态→选择话题 |
| P2 | 动态页标签栏（`dynamics_tab`） | `lib/pages/dynamics_tab/` | BiliPlus/Views/FollowView.swift:112-116；通用 SegmentedPills | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：动态 tab→切换分类标签 |
| P2 | 话题页（`dynamics_topic`） | `lib/pages/dynamics_topic/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：点话题→话题详情/热门动态 |
| P2 | 推荐话题（`dynamics_topic_rcmd`） | `lib/pages/dynamics_topic_rcmd/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：发布动态→推荐话题列表 |
| P1 | 表情面板（`emote`） | `lib/pages/emote/view.dart; lib/pages/emote/controller.dart` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：评论/私信/动态输入→表情面板选表情 |
| P1 | 番剧选集面板（`episode_panel`） | `lib/pages/episode_panel/view.dart` | BiliPlus/Views/BangumiView.swift:261-292 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：番剧详情→选集网格→切集 |
| P2 | 经验记录（`exp_log`） | `lib/pages/exp_log/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：我的→经验记录 |
| P1 | 粉丝列表（`fan`） | `lib/pages/fan/view.dart; lib/pages/fan/controller.dart` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：我的→粉丝→列表 |
| P2 | 粉丝勋章（`fans_medal`） | `lib/pages/fans_medal/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：我的→粉丝勋章 |
| P0 | 我的收藏（`fav`） | `lib/pages/fav/view.dart; lib/pages/fav/` | BiliPlus/Views/LibraryViews.swift:85-367 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：我的→我的收藏→收藏夹列表→进入视频网格 |
| P0 | 新建收藏夹（`fav_create`） | `lib/pages/fav_create/view.dart` | BiliPlus/Views/LibraryViews.swift:204-253 | 已实现 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：我的→我的收藏→新建→输入名称→创建成功 |
| P0 | 收藏夹详情（`fav_detail`） | `lib/pages/fav_detail/view.dart; lib/pages/fav_detail/controller.dart` | BiliPlus/Views/LibraryViews.swift:272-367 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：我的→我的收藏→点收藏夹→视频列表/加载更多 |
| P2 | 收藏夹排序（`fav_folder_sort`） | `lib/pages/fav_folder_sort/view.dart` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：我的→我的收藏→编辑排序 |
| P1 | 视频收藏夹选择面板（`fav_panel`） | `lib/pages/fav_panel/view.dart` | BiliPlus/Views/VideoDetailView.swift:94-152 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：视频详情→收藏→多收藏夹时弹选择面板→选夹收藏 |
| P1 | 收藏内搜索（`fav_search`） | `lib/pages/fav_search/` | BiliPlus/Views/LibraryViews.swift:606,619（FavoriteVideosView 按关键词过滤） | 已实现 | 实测：验收 r14 收藏夹内搜索 |
| P1 | 收藏夹内排序（`fav_sort`） | `lib/pages/fav_sort/view.dart` | BiliPlus/Views/LibraryViews.swift FavoriteVideosView 排序（最多播放/最近收藏） | 已实现 | 实测：验收 r14 收藏夹内排序 |
| P1 | 我的关注/TA的关注/分组管理（`follow`） | `lib/pages/follow/view.dart; lib/pages/follow/controller.dart` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：我的→关注列表/分组/黑名单管理 |
| P2 | 关注列表搜索（`follow_search`） | `lib/pages/follow_search/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：关注列表→搜索 |
| P2 | 关注分组排序（`follow_tag_sort`） | `lib/pages/follow_tag_sort/view.dart` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：关注列表→编辑分组排序 |
| P2 | 关注/粉丝/特别关注分类页（`follow_type`） | `lib/pages/follow_type/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：关注/粉丝/特别关注切换 |
| P2 | 关注分组面板（`group_panel`） | `lib/pages/group_panel/view.dart` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：关注列表→分组面板 |
| P0 | 历史记录（`history`） | `lib/pages/history/view.dart; lib/pages/history/` | BiliPlus/Views/ProfileView.swift:165-285 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：我的→历史记录→列表/编辑删除/刷新同步 |
| P0 | 历史搜索（`history_search`） | `lib/pages/history_search/view.dart; lib/pages/history_search/controller.dart` | BiliPlus/Views/ProfileView.swift:226-233（HistoryView 按 searchText 过滤） | 已实现 | 源码已按关键词过滤；验证时账号历史为空，过滤行为未单独点测 |
| P0 | 稍后再看（`later`） | `lib/pages/later/view.dart; lib/pages/later/` | BiliPlus/Views/LibraryViews.swift:28-81 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：我的→稍后再看→列表/刷新；核对分页与清空 |
| P1 | 稍后再看搜索（`later_search`） | `lib/pages/later_search/` | BiliPlus/Views/LibraryViews.swift:37,44（WatchLaterView 按关键词过滤） | 已实现 | 实测：稍后再看按关键词过滤/清除通过 |
| P1 | 直播推荐列表（`live`） | `lib/pages/live/view.dart; lib/pages/live/controller.dart` | BiliPlus/Views/HomeView.swift:196-263；BiliPlus/Services/BiliService+Live.swift | 已实现 | 实测：iPhone 18 Pro 列表 110 房间；登录态 14 条真实房间行；失败态/重试与加载更多源码区分；翻页未点测 |
| P1 | 直播分区（`live_area`） | `lib/pages/live_area/view.dart; lib/pages/live_area/controller.dart` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：直播→分区列表 |
| P1 | 直播分区详情（`live_area_detail`） | `lib/pages/live_area_detail/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：直播→分区→房间列表 |
| P2 | 直播弹幕屏蔽（`live_dm_block`） | `lib/pages/live_dm_block/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：直播间→屏蔽设置 |
| P2 | 直播表情（`live_emote`） | `lib/pages/live_emote/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：直播间→表情面板发送 |
| P2 | 已关注直播/开播提醒列表（`live_follow`） | `lib/pages/live_follow/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：直播→关注列表 |
| P1 | 直播间（播放/弹幕/聊天/关注/定时）（`live_room`） | `lib/pages/live_room/view.dart:1-4861; lib/pages/live_room/view.dart:668,961` | BiliPlus/Views/LiveRoomView.swift（`AVPlayerLayer` 绑定 `player`、等待 `AVPlayerItem.readyToPlay` 后起播、卡帧看门狗） | 部分 | 实测 2026-12-22 iPhone 17 模拟器：修复直播画面停在首帧不动（此前画面为底层封面，`playImmediately` 后 rate 被 `CurrentItemChanged` 重置为 0）；修复后 `room=27963374` 日志 `[Live] progress time=2.96 → 12.14 → 21.28 rate=1.0 status=2`，间隔 8 秒截图人物姿态/字幕变化；登录态真实 HLS 出帧、真实弹幕滚动、关注取关、静音、弹幕开关、更多菜单；发送弹幕未实际发送（按测试规范）。未实现：分区、开播提醒、弹幕屏蔽、直播表情、SuperChat/贡献榜/舰长、清晰度切换 |
| P1 | 直播搜索（`live_search`） | `lib/pages/live_search/` | BiliPlus/Views/SearchView.swift:409-417；BiliPlus/Services/BiliService+Search.swift:236 | 已实现 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：搜索→直播 tab→关键词→房间结果 |
| P2 | 日志表（`log_table`） | `lib/pages/log_table/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：设置→日志查看 |
| P0 | 登录（扫码/短信/密码/Cookie）（`login`） | `lib/pages/login/` | BiliPlus/Views/LoginView.swift:5-216；扫码+短信 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：我的→登录→扫码/短信完成登录；核对密码/Cookie 缺失 |
| P2 | 登录设备管理（`login_devices`） | `lib/pages/login_devices/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：我的→设置→账号→登录设备 |
| P2 | 登录记录（`login_log`） | `lib/pages/login_log/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：我的→设置→账号→登录记录 |
| P0 | 回复我的消息（`main_reply`） | `lib/pages/main_reply/` | BiliPlus/Views/MessagesView.swift:216-224；BiliPlus/Services/BiliService+IM.swift:256 | 已实现 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：我的→消息→回复→列表加载 |
| P2 | 赛事信息动态（`match_info`） | `lib/pages/match_info/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：动态中赛事卡片→赛事信息页 |
| P1 | UP 主空间资料页（含勋章/空间设置入口）（`member`） | `lib/pages/member/view.dart; lib/pages/member/controller.dart` | BiliPlus/Views/RootTabView.swift（投稿/动态/收藏三 tab，已删「主页」）；BiliPlus/Services/BiliService+Space.swift（`/x/v2/space` app 签名、认证/IP/实名/粉丝勋章/充电人数）；BiliPlus/Views/Components.swift（`OfficialVerifyBadge` 认证图标、`LevelBadge` 等级前闪电） | 部分 | 2026-12-24 实测 `--screenshot-user 946974`：认证文案+认证图标、UID、粉丝勋章、充电 2.9 万人与充电详情入口、私信/分享/搜索 TA 内容、关注按钮可见，`/x/v2/space code=0`；充电详情弹层、私信发送与菜单点击未物理 tap 实测 |
| P2 | UP 主专栏列表（`member_article`） | `lib/pages/member_article/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：UP 主空间→专栏 tab |
| P2 | UP 主音频列表（`member_audio`） | `lib/pages/member_audio/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：UP 主空间→音频 tab |
| P2 | UP 主课程列表（`member_cheese`） | `lib/pages/member_cheese/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：UP 主空间→课程 tab |
| P2 | UP 主投币视频（`member_coin_arc`） | `lib/pages/member_coin_arc/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：UP 主空间→投币过的视频 |
| P2 | UP 主漫画（`member_comic`） | `lib/pages/member_comic/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：UP 主空间→漫画 tab |
| P0 | UP 主投稿列表（`member_contribute`） | `lib/pages/member_contribute/view.dart; lib/pages/member_contribute/controller.dart` | BiliPlus/Views/RootTabView.swift:353-391,581-630 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：UP 主空间→投稿→网格/加载更多/分页 |
| P0 | UP 主动态列表（`member_dynamics`） | `lib/pages/member_dynamics/view.dart; lib/pages/member_dynamics/controller.dart` | BiliPlus/Views/RootTabView.swift:393-428,485-512 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：UP 主空间→动态→列表/加载更多 |
| P1 | UP 主公开收藏（`member_favorite`） | `lib/pages/member_favorite/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：UP 主空间→收藏 tab |
| P2 | 舰长/大航海列表（`member_guard`） | `lib/pages/member_guard/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：UP 主空间→舰长列表 |
| P1 | UP 主空间首页（`member_home`） | `lib/pages/member_home/view.dart` | BiliPlus/Views/RootTabView.swift:518-571 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：UP 主空间→头部资料/简介/数据/关注 |
| P2 | UP 主点赞视频（`member_like_arc`） | `lib/pages/member_like_arc/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：UP 主空间→点赞过的视频 |
| P1 | UP 主图文/opus（`member_opus`） | `lib/pages/member_opus/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：UP 主空间→图文动态列表 |
| P2 | UP 主关联番剧（`member_pgc`） | `lib/pages/member_pgc/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：UP 主空间→番剧 tab |
| P1 | UP 主个人资料详情（`member_profile`） | `lib/pages/member_profile/view.dart` | BiliPlus/Views/RootTabView.swift:518-571 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：UP 主空间→资料头部 |
| P1 | 空间内搜索（`member_search`） | `lib/pages/member_search/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：UP 主空间→搜索投稿/动态 |
| P1 | UP 主合集与系列（`member_season_series`） | `lib/pages/member_season_series/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：UP 主空间→合集/系列列表 |
| P2 | UP 主小店（`member_shop`） | `lib/pages/member_shop/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：UP 主空间→小店 tab |
| P2 | UP 主充电排行（`member_upower_rank`） | `lib/pages/member_upower_rank/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：UP 主空间→充电排行 |
| P0 | UP 主视频列表（`member_video`） | `lib/pages/member_video/view.dart` | BiliPlus/Views/RootTabView.swift:353-391 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：UP 主空间→投稿视频网格 |
| P2 | UP 主网页投稿列表（`member_video_web`） | `lib/pages/member_video_web/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：UP 主空间→网页投稿 |
| P0 | 我的页（`mine`） | `lib/pages/mine/view.dart:1-571; lib/pages/mine/controller.dart` | BiliPlus/Views/ProfileView.swift（参考 IMG_6252 重做：顶部右上角设置齿轮与其左侧消息入口、资料卡整卡可进本人 UP 空间、四宫格入口、稍后再看/观看记录预览、账号区；隐藏系统导航栏）；BiliPlus/Views/Components.swift `LevelBadge`；BiliPlus/Models/User.swift `AccountProfile`（level/exp/nextExp/isVip）；BiliPlus/Services/BiliService+Account.swift（nav 的 level_info/vip 解析、历史游标嵌套 history.bvid） | 部分 | AdminQR 实测 2026-12-21：`[Account] nav mid=4160761 level=6 exp=58623/0 vipStatus=0 vipType=1 isVip=true` → 资料卡显示 B 站粉 LV6 徽标 + 大会员「大」标识、硬币 2,179、经验 58623/58623 满进度条、关注 86/粉丝 28/硬币 2179；`[Profile] watchLater preview count=4 total=4` → 稍后再看两列预览卡（01:05 驾驶思路、06:17 国风志怪《棺床》）；`[History] parsed entries=20 raw=20` → 观看记录两列预览卡（00:04/06:04、00:00/01:03）；四宫格（离线缓存/观看记录/我的收藏/稍后再看）保留真实入口；顶部消息按钮在设置齿轮左侧并带未读角标，我的追番归入 设置 › 内容（离线缓存/主题外观在设置页已有入口）；隐藏系统导航栏，切 tab 不跳动；保留液态玻璃（设置玻璃圆钮、玻璃资料卡/入口卡）；浅色/深色截图 `p1-profile-light.png`、`p10-profile-dark.png`；评论等级徽标实测 `p14-comments-light.png`（LV6 粉 + 大、LV5 浅粉）。仍缺 PiliPlus 我的页的动态数/订阅/离线缓存管理明细等子项 |
| P0 | 消息中心（回复/@/赞）（`msg_feed_top`） | `lib/pages/msg_feed_top/` | BiliPlus/Views/MessagesView.swift:5-225；BiliPlus/Services/BiliService+IM.swift:256-318 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：我的→消息→回复/@/赞 tab 列表；核对未读角标 |
| P2 | 音乐详情/热歌榜（`music`） | `lib/pages/music/view.dart` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：音乐内容播放与热歌榜 |
| P2 | 我的回复（`my_reply`） | `lib/pages/my_reply/view.dart` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：我的→我的回复列表 |
| P2 | 入站必刷（`popular_precious`） | `lib/pages/popular_precious/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：热门→入站必刷入口与列表 |
| P2 | 每周必看（`popular_series`） | `lib/pages/popular_series/` | BiliPlus/Views/RankingView.swift（分区 → 每周必看）；BiliPlus/Services/BiliService.swift `weeklyIssues`/`weeklyVideos`（WBI 签名 + `web_location=333.934` + weekly Referer） | 已实现 | ego-browser 实测 `/popular/series/list` 403 期、最新 #404「年度套娃2026」；App 日志 `[Popular] weekly issue=404 ... added=50`（旧版入口）；2026-12-23 XCUITest `testWeeklyEntranceFromPopular` passed：热门页「每周必看」入口进入分区后显示「年度套娃」内容 |
| P1 | 图片保存/识别二维码面板（`save_panel`） | `lib/pages/save_panel/view.dart` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：长按图片→保存/识别二维码 |
| P0 | 设置主页与分组（`setting`） | `lib/pages/setting/view.dart:56-104; lib/pages/setting/models/*.dart` | BiliPlus/Views/SettingsView.swift（内容分组含 我的追番，账号与网络分组已移除 消息中心；账户卡片可进本人 UP 空间）；BiliPlus/Views/SettingsPages.swift:1-1076 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：我的→设置→逐组进入；对照表 B 逐项核对 |
| P2 | 设置内搜索（`settings_search`） | `lib/pages/settings_search/` | BiliPlus/Views/SettingsSearch.swift（20 个入口、`SettingsEntryDestination`，含 我的追番）；BiliPlus/Views/SettingsView.swift（搜索框与结果）；BiliPlus/Views/RootTabView.swift（`Route.settingsEntry` 复用同一目的地） | 已实现 | 实测 2026-12-21 iPhone 18 Pro：中文「弹幕」命中 1 项，点击进入弹幕设置页（「弹幕开关」「弹幕字号」可见）；输入「zzzz」显示空态「没有找到设置」；「WebDAV」命中并进入 WebDAV 页（`webdav-url` 存在）；英文「theme」命中「主题与外观」。修复 `a101884` 结果行不跳转缺陷：结果行改为纯展示视图（去掉内层空动作 Button 与 `.onTapGesture`），外层用 destination 式 NavigationLink |
| P1 | 站内分享给好友（`share`） | `lib/pages/share/view.dart` | BiliPlus/Views/ShareSheet.swift；BiliPlus/Views/VideoDetailView.swift:447-449 仅系统分享 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：视频详情→分享→系统面板；核对站内好友分享缺失 |
| P2 | 空间设置（`space_setting`） | `lib/pages/space_setting/view.dart` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：UP 主空间→空间设置 |
| P1 | 空降助手（SponsorBlock）（`sponsor_block`） | `lib/pages/sponsor_block/` | BiliPlus/Views/SettingsPages.swift；BiliPlus/Services/BiliService+SponsorBlock.swift（默认 `https://bsb.prts.cc`）；BiliPlus/Views/PlayerView.swift | 已实现 | 默认节点已由失效的 `https://www.bsbsb.top`（实测 404）改为社区当前官方主节点 `https://bsb.prts.cc`（`servers.v4.json` 首位、所有镜像上游；`/api/skipSegments?videoID=...&cid=...` 实测返回真实片段），用户自定义 `skipServer` 优先 |
| P1 | 订阅管理（合集/番剧）（`subscription`） | `lib/pages/subscription/view.dart; lib/pages/subscription/controller.dart` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：我的→订阅→列表/取消订阅 |
| P1 | 订阅详情（`subscription_detail`） | `lib/pages/subscription_detail/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：订阅→详情页 |
| P2 | 备份与恢复 / WebDAV（`webdav`） | `lib/pages/webdav/view.dart; lib/pages/setting/view.dart:96-99` | BiliPlus/Services/WebDAVClient.swift:1-263；BiliPlus/Views/WebDAVSettingsView.swift:1-360；BiliPlus/Services/SettingsStore.swift:588-720；BiliPlus/Views/SettingsView.swift:184-192；起点 `64c7929` | 已实现 | 实测 2026-12-21 iPhone 18 Pro 对本机 mock WebDAV（127.0.0.1:8765）：XCUITest `WebDAVUITests/testWebDAVBackup`、`testWebDAVRestore` passed；MKCOL 建目录、PROPFIND 207、PUT 2921 字节 88 项、GET 200 恢复 88 项；离线改 prefs（defaultQuality 16→80、appearance dark→system、danmakuFontSize 22→16）确认恢复立即生效；另在模拟器（登录态）实测 93 项备份/恢复/清除闭环与单斜杠路径通过。新增 `detailCardGlassOpacity` 后备份为 94 项；未对公网真实 WebDAV 服务实测；不支持与 PiliPlus JSON 互导（文件名/格式前缀不同）；支持旧版仅设置备份导入，也支持完整备份（全部设置 + 自定义壁纸图片 + 账号凭据 + 当前激活账号，格式 biliplus.backup.v2）导出/导入；不含下载任务/播放记录；模拟器（登录态）验证通过：mock 服务 93 项 3097 字节备份→改设置→恢复→清除闭环，服务端日志单斜杠 `MKCOL /BiliPlus`、`PROPFIND /BiliPlus`、`PUT /BiliPlus/biliplus_settings_ios.json`（）；公网真实服务仍未实测 |
| P2 | 内嵌网页容器（`webview`） | `lib/pages/webview/view.dart` | BiliPlus/Views/SafariView.swift；外链用 SFSafariViewController | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：点专栏/外链→Safari 打开 |
| P1 | 私信会话列表（`whisper`） | `lib/pages/whisper/view.dart; lib/pages/whisper/controller.dart` | BiliPlus/Views/MessagesView.swift:5-70；BiliPlus/Services/BiliService+IM.swift:50-80 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：我的→消息→私信→会话列表 |
| P2 | 私信黑名单/屏蔽（`whisper_block`） | `lib/pages/whisper_block/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：私信设置→屏蔽用户 |
| P1 | 私信聊天详情（`whisper_detail`） | `lib/pages/whisper_detail/view.dart:1-1400` | BiliPlus/Views/MessagesView.swift:227-373 | 部分 | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：我的→消息→私信→点会话→收发文本消息 |
| P2 | 私信链接设置（`whisper_link_setting`） | `lib/pages/whisper_link_setting/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：私信设置→链接展示 |
| P2 | 私信二级/辅助会话（`whisper_secondary`） | `lib/pages/whisper_secondary/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：私信→辅助会话列表 |
| P2 | 私信设置（`whisper_settings`） | `lib/pages/whisper_settings/` | 无 | 未实现 | 未实现（本 App 无该页面/服务）；目标：私信→设置页 |

## 表 B　设置项对照

| 优先级 | 模块/功能 | PiliPlus 参考(路径:行) | BiliPlus 现状(文件:行 或「无」) | 状态 | 验收方式(模拟器操作路径/命令/接口) |
|---|---|---|---|---|---|
| P0 | 弹幕设置·弹幕开关 | `lib/pages/setting/models/dm_settings.dart:18` | SettingsStore.swift:227；BiliPlus/Views/DanmakuOverlay.swift:61 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→弹幕设置→弹幕开关：关闭后视频弹幕层隐藏，重进仍保持 |
| P0 | 弹幕设置·启用点击弹幕 | `lib/pages/setting/models/dm_settings.dart:26` | SettingsStore.swift:228；BiliPlus/Views/DanmakuOverlay.swift:117-121 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→弹幕设置→启用点击弹幕：播放中点弹幕出现操作面板；关闭后不出现 |
| P1 | 弹幕设置·弹幕行高 | `lib/pages/setting/models/dm_settings.dart:33` | SettingsStore.swift:232；BiliPlus/Views/DanmakuOverlay.swift:116 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→弹幕设置→弹幕行高：滑块调行高，弹幕轨道间距变化 |
| P1 | 弹幕设置·显示会员彩色弹幕 | `lib/pages/setting/models/dm_settings.dart:43` | 已移除：`SettingsStore` 现无该属性，设置页无该开关 | 已移除（原只写不读） | 旧基线中该属性仅存值无消费，已在清理假开关时连同 UI 删除，当前 104 个设置键中不存在 |
| P1 | 弹幕设置·合并弹幕 | `lib/pages/setting/models/dm_settings.dart:49` | SettingsStore.swift `danmakuMerge`；BiliPlus/Views/DanmakuOverlay.swift:80（按文本全局去重） | 部分（接通） | 源码按文本全局去重，非上游按时间窗合并 |
| P1 | 动态设置·检查未读动态 | `lib/pages/setting/models/dyn_settings.dart:18` | SettingsStore.swift dynamicCheckInterval；RootTabView.swift:333、AccountStore.swift:173/250（周期检查未读） | 已实现（接通） | 源码消费点已接通；未逐项点击实测（需要登录态未读数据） |
| P2 | 动态设置·显示动态警告/争议信息 | `lib/pages/setting/models/dyn_settings.dart:30` | 已移除：SettingsStore 无该属性，设置页无该开关（无行为开关已清理） | 已移除（原只写不读） | 当前 104 个设置键中不存在；不保留无行为开关 |
| P1 | 动态设置·动态关键词过滤 | `lib/pages/setting/models/dyn_settings.dart:37` | SettingsStore.swift:250；BiliPlus/Views/FollowView.swift:36-44 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→动态设置→动态关键词过滤：设置→动态→关键词过滤输入词；关注页对应动态消失 |
| P2 | 动态设置·发布/转发动态反诈 | `lib/pages/setting/models/dyn_settings.dart:45` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→动态设置→发布/转发动态反诈：发布/转发后检查动态是否可见 |
| P1 | 动态设置·屏蔽带货动态 | `lib/pages/setting/models/dyn_settings.dart:52` | SettingsStore.swift:251；BiliPlus/Views/FollowView.swift:33-35 | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→动态设置→屏蔽带货动态：仅按文本含「带货」「广告」过滤 |
| P1 | 动态设置·动态/专栏详情页展示底部操作栏 | `lib/pages/setting/models/dyn_settings.dart:59` | SettingsStore.swift:252；BiliPlus/Views/FollowView.swift:228 | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→动态设置→动态/专栏详情页展示底部操作栏：仅动态卡片生效；无原生专栏详情页 |
| P1 | 动态设置·动态展示 | `lib/pages/setting/models/dyn_settings.dart:65` | SettingsStore.swift:254 dynFilterTag；BiliPlus/Views/FollowView.swift:28-46；BiliPlus/Views/SettingsPages.swift:510-514 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→动态设置→动态展示：综合/仅视频/仅图文三档过滤关注页 |
| P1 | 动态设置·显示动态互动内容 | `lib/pages/setting/models/dyn_settings.dart:74` | SettingsStore.swift showDynInteraction；FollowView.swift:369、DynamicDetailView.swift:37 | 已实现（接通） | 源码消费点已接通；未逐项点击实测 |
| P2 | 其它设置·退出时最小化 | `lib/pages/setting/models/extra_settings.dart:43` | 无（桌面限定） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：桌面端行为，iOS 不适用 |
| P2 | 其它设置·缓存路径 | `lib/pages/setting/models/extra_settings.dart:50` | 无（桌面限定） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：桌面端行为，iOS 不适用 |
| P2 | 其它设置·允许三方APP访问私有存储 | `lib/pages/setting/models/extra_settings.dart:57` | 无（桌面限定） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：桌面端行为，iOS 不适用 |
| P1 | 其它设置·空降助手 | `lib/pages/setting/models/extra_settings.dart:66` | SettingsStore.swift:277；BiliPlus/Services/BiliService+SponsorBlock.swift:13-49；BiliPlus/Views/PlayerView.swift:450-466 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→其它设置→空降助手：开启后播放命中片段自动跳过并提示 |
| P2 | 其它设置·番剧片头/片尾跳过类型 | `lib/pages/setting/models/extra_settings.dart:77` | SettingsStore.swift:274 skipSegments；BiliPlus/Services/BiliService+SponsorBlock.swift:37-42 | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→其它设置→番剧片头/片尾跳过类型：仅空降助手类别过滤，无番剧专用片头片尾接口 |
| P2 | 其它设置·禁用 SSL 证书验证 | `lib/pages/setting/models/extra_settings.dart:86` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→其它设置→禁用 SSL 证书验证：开启后自签证书请求可通过 |
| P1 | 其它设置·使用外部浏览器打开链接 | `lib/pages/setting/models/extra_settings.dart:93` | SettingsStore.swift:264；BiliPlus/Views/SearchView.swift:529-530；BiliPlus/Views/MessagesView.swift | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→其它设置→使用外部浏览器打开链接：搜索专栏/消息链接改用系统浏览器打开 |
| P2 | 其它设置·横向滑动阈值 | `lib/pages/setting/models/extra_settings.dart:99` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→其它设置→横向滑动阈值：手势滑动触发阈值可调 |
| P2 | 其它设置·刷新指示器高度 | `lib/pages/setting/models/extra_settings.dart:105` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→其它设置→刷新指示器高度：下拉刷新指示器高度变化 |
| P2 | 其它设置·显示热门推荐 | `lib/pages/setting/models/extra_settings.dart:112` | 无；BiliPlus/Views/HomeView.swift:167-174 仅排行列表 | 无消费（未实现） | 未实现；补后模拟器：设置→其它设置→显示热门推荐：热门页出现每周必看/入站必刷入口 |
| P0 | 其它设置·搜索建议 | `lib/pages/setting/models/extra_settings.dart:120` | SettingsStore.swift:260；BiliPlus/Views/SearchView.swift:90,112-129 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→其它设置→搜索建议：输入关键词出现联想列表 |
| P0 | 其它设置·记录搜索历史 | `lib/pages/setting/models/extra_settings.dart:126` | SettingsStore.swift:258,573-585 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→其它设置→记录搜索历史：关闭后搜索不写入历史并清空已有 |
| P2 | 其它设置·预览 Live Photo | `lib/pages/setting/models/extra_settings.dart:132` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→其它设置→预览 Live Photo：Live Photo 以视频方式预览 |
| P2 | 其它设置·侧滑关闭二级页面 | `lib/pages/setting/models/extra_settings.dart:140` | 已移除：SettingsStore 无该属性，设置页无该开关（无行为开关已清理） | 已移除（原只写不读） | 当前 104 个设置键中不存在；不保留无行为开关 |
| P2 | 其它设置·展示追番时间表 | `lib/pages/setting/models/extra_settings.dart:147` | 已移除：SettingsStore 无该属性，设置页无该开关（无行为开关已清理） | 已移除（原只写不读） | 当前 104 个设置键中不存在；不保留无行为开关 |
| P2 | 其它设置·静默下载图片 | `lib/pages/setting/models/extra_settings.dart:154` | 已移除：SettingsStore 无该属性，设置页无该开关（无行为开关已清理） | 已移除（原只写不读） | 当前 104 个设置键中不存在；不保留无行为开关 |
| P2 | 其它设置·长按/右键显示图片菜单 | `lib/pages/setting/models/extra_settings.dart:162` | 已移除：SettingsStore 无该属性，设置页无该开关（无行为开关已清理） | 已移除（原只写不读） | 当前 104 个设置键中不存在；不保留无行为开关 |
| P1 | 其它设置·震动反馈 | `lib/pages/setting/models/extra_settings.dart:175` | SettingsStore.swift:265,593-596；BiliPlus/Views/HomeView.swift:110-112；BiliPlus/Views/RootTabView.swift:160-162；BiliPlus/Views/Components.swift:90-92 | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→其它设置→震动反馈：仅三处选择反馈；点赞/投币/发送无触感 |
| P1 | 其它设置·大家都在搜 | `lib/pages/setting/models/extra_settings.dart:179` | SettingsStore.swift:261；BiliPlus/Views/SearchView.swift:94 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→其它设置→大家都在搜：搜索页显示/隐藏热搜榜 |
| P1 | 其它设置·搜索发现 | `lib/pages/setting/models/extra_settings.dart:186` | SettingsStore.swift:262；BiliPlus/Views/SearchView.swift:94 | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→其它设置→搜索发现：与「大家都在搜」共用同一 trending 列表，无独立数据源 |
| P1 | 其它设置·搜索默认词 | `lib/pages/setting/models/extra_settings.dart:193` | SettingsStore.swift enableSearchWord；SearchView.swift:169,235（默认词展示） | 已实现（接通） | 源码消费点：搜索页默认词；未逐项点击实测 |
| P1 | 其它设置·快速收藏 | `lib/pages/setting/models/extra_settings.dart:210` | SettingsStore.swift:298；BiliPlus/Views/VideoDetailView.swift:395-403 | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→其它设置→快速收藏：开启后点收藏直接收进默认收藏夹；无长按选夹 |
| P1 | 其它设置·启用AI总结 | `lib/pages/setting/models/extra_settings.dart:218` | SettingsStore.swift:299；BiliPlus/Views/VideoDetailView.swift:169-176,250-299 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→其它设置→启用AI总结：开启后视频详情出现 AI 总结 |
| P1 | 其它设置·消息页禁用"收到的赞"功能 | `lib/pages/setting/models/extra_settings.dart:225` | SettingsStore.swift:266；BiliPlus/Views/MessagesView.swift:13-15 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→其它设置→消息页禁用"收到的赞"功能：消息页隐藏「收到的赞」tab |
| P2 | 其它设置·启用HTTP/2 | `lib/pages/setting/models/extra_settings.dart:232` | 已移除：SettingsStore 无该属性，设置页无该开关（无行为开关已清理） | 已移除（原只写不读） | 当前 104 个设置键中不存在；不保留无行为开关 |
| P2 | 其它设置·连接重试次数 | `lib/pages/setting/models/extra_settings.dart:239` | SettingsStore.swift:288；BiliPlus/Services/APIClient.swift:130 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→其它设置→连接重试次数：改后请求失败重试次数变化（每次请求读取） |
| P2 | 其它设置·连接重试间隔 | `lib/pages/setting/models/extra_settings.dart:245` | SettingsStore.swift:289；BiliPlus/Services/APIClient.swift:131 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→其它设置→连接重试间隔：改后重试间隔变化（每次请求读取） |
| P2 | 其它设置·设置代理 | `lib/pages/setting/models/extra_settings.dart:252` | SettingsStore.swift:290；BiliPlus/Services/APIClient.swift:109-121 | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→其它设置→设置代理：仅 HTTP/HTTPS host:port；单例首次创建后需重启生效 |
| P2 | 其它设置·最大缓存大小 | `lib/pages/setting/models/extra_settings.dart:263` | SettingsStore.swift:291；BiliPlus/Services/APIClient.swift:103-108 | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→其它设置→最大缓存大小：仅 URLCache 磁盘上限；需重启生效 |
| P2 | 其它设置·检查更新 | `lib/pages/setting/models/extra_settings.dart:269` | 已移除：SettingsStore 无该属性，设置页无该开关（无行为开关已清理） | 已移除（原只写不读） | 当前 104 个设置键中不存在；不保留无行为开关 |
| P0 | 播放器设置·倍速设置 | `lib/pages/setting/models/play_settings.dart:36` | SettingsStore.swift:209 defaultSpeed；BiliPlus/Services/PlayerStore.swift:30；BiliPlus/Views/PlayerView.swift:220-225 | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→播放器设置→倍速设置：仅默认倍速；播放页无倍速切换入口 |
| P2 | 播放器设置·倾斜角度阈值 | `lib/pages/setting/models/play_settings.dart:43` | 无（Android 限定） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：Android 重力感应参数，iOS 不适用 |
| P2 | 播放器设置·音量均衡 | `lib/pages/setting/models/play_settings.dart:48` | 无（Android 限定） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：Android 音量均衡，iOS 不适用 |
| P2 | 播放器设置·超分辨率 | `lib/pages/setting/models/play_settings.dart:66` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→超分辨率：开启后高分辨率播放生效 |
| P0 | 播放器设置·自动播放 | `lib/pages/setting/models/play_settings.dart:73` | SettingsStore.swift:205；BiliPlus/Views/VideoDetailView.swift:153-157；BiliPlus/Services/PlayerStore.swift:29 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→播放器设置→自动播放：进入详情页自动播放；关闭后进入为暂停 |
| P2 | 播放器设置·全屏显示锁定按钮 | `lib/pages/setting/models/play_settings.dart:80` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→全屏显示锁定按钮：全屏控件出现锁定按钮 |
| P2 | 播放器设置·全屏显示截图按钮 | `lib/pages/setting/models/play_settings.dart:86` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→全屏显示截图按钮：全屏控件出现截图按钮 |
| P2 | 播放器设置·全屏显示电池电量 | `lib/pages/setting/models/play_settings.dart:92` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→全屏显示电池电量：全屏显示电量 |
| P1 | 播放器设置·双击快退/快进 | `lib/pages/setting/models/play_settings.dart:98` | BiliPlus/Services/SettingsStore.swift `doubleTapSeekEnabled`（默认 true，备份键）；BiliPlus/Views/PlayerView.swift `handleDoubleTap(at:)`；BiliPlus/Views/SettingsPages.swift 播放设置「播放器手势」分组 | 已实现（接通） | 实测 2026-12-21 iPhone 18 Pro XCUITest：双击右半提示「快进 10 秒」日志 `[Player] double-tap x=372 half=right seek=+10`；双击左半提示「快退 10 秒」日志 `[Player] double-tap x=30 half=left seek=-10`；关闭开关后双击无提示、无日志 |
| P1 | 播放器设置·左右侧滑动调节亮度/音量 | `lib/pages/setting/models/play_settings.dart:105` | BiliPlus/Services/SettingsStore.swift `swipeVolumeEnabled`/`swipeBrightnessEnabled`（默认 true，备份键）；BiliPlus/Views/PlayerView.swift `PlayerGestureCatcher`（UIPanGestureRecognizer，外层 ScrollView 等待其失败）与 `handlePlayerDrag`；SettingsPages.swift 播放设置「播放器手势」分组 | 已实现（接通） | 实测 2026-12-21 iPhone 18 Pro XCUITest：右滑提示「音量 100%」日志 `[Player] swipe-volume dx=110 80%->100%`，左滑 `[Player] swipe-volume dx=-110 100%->63%`；上滑提示「亮度 67%」日志 `[Player] swipe-brightness dy=-70 50%->67%`，下滑「亮度 32%」`dy=70 50%->32%`；纵向滑动时详情页未滚动（「简介」y 703.23→703.23），离开播放器日志 `[Player] brightness restored to 50%`；关闭开关后日志 `[Player] swipe-volume disabled`、`[Player] swipe-brightness disabled` 且无提示。方向为右加左减音量、上亮下暗 |
| P2 | 播放器设置·滚轮调节音量 | `lib/pages/setting/models/play_settings.dart:111` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→滚轮调节音量：外接滚轮调音量 |
| P2 | 播放器设置·调节系统亮度 | `lib/pages/setting/models/play_settings.dart:118` | 无（Android 限定） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：Android 系统亮度，iOS 不适用 |
| P2 | 播放器设置·中间滑动进入/退出全屏 | `lib/pages/setting/models/play_settings.dart:124` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→中间滑动进入/退出全屏：中部滑动切全屏 |
| P2 | 播放器设置·提前初始化播放器 | `lib/pages/setting/models/play_settings.dart:130` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→提前初始化播放器：进入详情页前预加载播放器 |
| P2 | 播放器设置·滑动跳转预览视频缩略图 | `lib/pages/setting/models/play_settings.dart:137` | `SettingsStore.swift` `showSeekPreview`（默认 true，持久化并纳入备份键）；`SettingsPages.swift` 播放设置开关；`PlaybackProgressBar.swift` / `SeekPreviewStore.swift` / `SeekPreviewView.swift` | 已实现（接通） | 设置→播放设置→滑动跳转预览视频缩略图（默认开）：关闭后详情页与全屏不再请求 videoshot、不显示预览；开启时点击或拖动进度条显示对应时间点画面。详见文末「2026-12-26 进度条画面预览（seek preview）」小节 |
| P2 | 播放器设置·显示高能进度条 | `lib/pages/setting/models/play_settings.dart:143` | BiliPlus/Services/SettingsStore.swift `showViewPoints`（默认 true，备份键）；BiliPlus/Views/SettingsPages.swift 播放设置开关；BiliPlus/Views/ViewPointWave.swift；BiliPlus/Views/PlayerView.swift 与 FullscreenPlayerView.swift | 已实现（接通） | 实测 2026-12-21 iPhone 18 Pro：开关默认开，真实视频 BV1NDCYz8Euh 的 `/x/player/wbi/v2` 返回 10 条 type==2 看点，在视频底边显示细线波峰 + 半透明粉色填充（内联/全屏）；设置页关闭后重进视频无波峰（`i2-real-video-switch-off.png`）；恢复开启后波峰重现。PiliPlus 该开关原用于弹幕密度曲线，本 App 改为展示 UP 主看点片段（接口 view_points） |
| P1 | 播放器设置·启用双指缩小视频 | `lib/pages/setting/models/play_settings.dart:150` | 已移除：SettingsStore 无该属性，设置页无该开关（无行为开关已清理） | 已移除（原只写不读） | 当前 104 个设置键中不存在；不保留无行为开关 |
| P2 | 播放器设置·启用拖拽字幕调整底部边距 | `lib/pages/setting/models/play_settings.dart:156` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→启用拖拽字幕调整底部边距：字幕可上下拖动 |
| P2 | 播放器设置·视频页显示相关视频 | `lib/pages/setting/models/play_settings.dart:162` | 无开关；BiliPlus/Views/VideoDetailView.swift:258-260,301-310 固定显示 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→视频页显示相关视频：设置开关可隐藏相关推荐 |
| P2 | 播放器设置·默认展开视频简介 | `lib/pages/setting/models/play_settings.dart:168` | 无开关；BiliPlus/Views/VideoDetailView.swift:21,480 固定折叠 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→默认展开视频简介：进入详情简介默认展开 |
| P2 | 播放器设置·横屏自动展开视频简介 | `lib/pages/setting/models/play_settings.dart:174` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→横屏自动展开视频简介：横屏自动展开简介 |
| P2 | 播放器设置·横屏分P/合集列表显示在Tab栏 | `lib/pages/setting/models/play_settings.dart:180` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→横屏分P/合集列表显示在Tab栏：横屏选集在 Tab 栏 |
| P2 | 播放器设置·横屏播放页在侧栏打开UP主页 | `lib/pages/setting/models/play_settings.dart:186` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→横屏播放页在侧栏打开UP主页：横屏侧栏打开 UP 主页 |
| P2 | 播放器设置·横屏在侧栏打开图片预览 | `lib/pages/setting/models/play_settings.dart:192` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→横屏在侧栏打开图片预览：横屏侧栏打开图片 |
| P2 | 播放器设置·显示视频警告/争议信息 | `lib/pages/setting/models/play_settings.dart:199` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→显示视频警告/争议信息：详情显示争议提示 |
| P2 | 播放器设置·显示视频分段信息 | `lib/pages/setting/models/play_settings.dart:205` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→显示视频分段信息：进度条显示分段 |
| P2 | 播放器设置·显示继续播放分P提示 | `lib/pages/setting/models/play_settings.dart:211` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→显示继续播放分P提示：续播时提示所在分P |
| P2 | 播放器设置·分P/合集：倒序播放从首集开始播放 | `lib/pages/setting/models/play_settings.dart:217` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→分P/合集：倒序播放从首集开始播放：倒序合集自动切首集 |
| P2 | 播放器设置·播放器音量 | `lib/pages/setting/models/play_settings.dart:225` | 无设置项；BiliPlus/Services/PlayerStore.swift:12 固定默认 0.8 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→播放器音量：设置初始音量 |
| P2 | 播放器设置·双击快进/快退时长 | `lib/pages/setting/models/play_settings.dart:238` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→双击快进/快退时长：双击步长可调 |
| P2 | 播放器设置·滑动快进/快退使用相对时长 | `lib/pages/setting/models/play_settings.dart:246` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→滑动快进/快退使用相对时长：滑动用相对时长 |
| P2 | 播放器设置·滑动快进/快退时长 | `lib/pages/setting/models/play_settings.dart:252` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→滑动快进/快退时长：滑满全宽对应时长 |
| P1 | 播放器设置·自动启用字幕 | `lib/pages/setting/models/play_settings.dart:261` | SettingsStore.swift `subtitleEnabled`/`subtitleSize`；PlayerView.swift 字幕任务；PlayerStore.swift `subtitleTracks/subtitleLines/subtitleTrackID`；SubtitleOverlay.swift `SubtitleSettingsSheet` | 已实现（接通） | 字幕轨道列表来自当前分 P `/x/player/wbi/v2` 的 `subtitle.subtitles`，默认自动优先 `lan` 以 zh 开头；详情页更多面板与全屏更多面板的「字幕设置」打开同一 sheet：显示字幕开关、轨道单选（自动/各语言/AI 字幕）、字号 12–28pt（步进 1）；开关关闭时不下载字幕正文、不渲染字幕层。2026-12-26 模拟器未登录时 player/v2 返回 0 条字幕，sheet 显示「该视频暂无可用字幕轨道」；真实账号有字幕轨道的播放渲染未实测 |
| P2 | 播放器设置·最小化时暂停/还原时播放 | `lib/pages/setting/models/play_settings.dart:268` | 无（桌面限定） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：桌面端行为，iOS 不适用 |
| P2 | 播放器设置·启用键盘控制 | `lib/pages/setting/models/play_settings.dart:275` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→启用键盘控制：外接键盘控制播放 |
| P2 | 播放器设置·自动佩戴直播间粉丝牌 | `lib/pages/setting/models/play_settings.dart:281` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→自动佩戴直播间粉丝牌：发直播弹幕自动戴牌 |
| P2 | 播放器设置·SuperChat (醒目留言) 显示类型 | `lib/pages/setting/models/play_settings.dart:287` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→SuperChat (醒目留言) 显示类型：直播间醒目留言展示 |
| P2 | 播放器设置·全屏 SuperChat 设置 | `lib/pages/setting/models/play_settings.dart:296` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→全屏 SuperChat 设置：全屏醒目留言样式 |
| P2 | 播放器设置·竖屏扩大展示 | `lib/pages/setting/models/play_settings.dart:302` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→竖屏扩大展示：竖屏视频宽高比放大 |
| P2 | 播放器设置·自动全屏 | `lib/pages/setting/models/play_settings.dart:309` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→自动全屏：播放开始自动全屏 |
| P2 | 播放器设置·自动退出全屏 | `lib/pages/setting/models/play_settings.dart:316` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→自动退出全屏：播放结束退出全屏 |
| P2 | 播放器设置·延长播放控件显示时间 | `lib/pages/setting/models/play_settings.dart:323` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→延长播放控件显示时间：控件 30 秒不隐藏 |
| P1 | 播放器设置·后台播放 | `lib/pages/setting/models/play_settings.dart:331` | 无开关；project.yml:23 仅声明 UIBackgroundModes audio | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→后台播放：退后台继续出声 |
| P1 | 播放器设置·后台画中画 | `lib/pages/setting/models/play_settings.dart:340` | 无开关；BiliPlus/Views/SystemPlayerView.swift:8,13-14 固定允许 PiP | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→播放器设置→后台画中画：系统播放器固定允许画中画，无开关 |
| P2 | 播放器设置·画中画不加载弹幕 | `lib/pages/setting/models/play_settings.dart:356` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→画中画不加载弹幕：PiP 时不渲染弹幕 |
| P2 | 播放器设置·全屏手势反向 | `lib/pages/setting/models/play_settings.dart:363` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→全屏手势反向：上下滑全屏方向反转 |
| P2 | 播放器设置·全屏展示点赞/投币/收藏等操作按钮 | `lib/pages/setting/models/play_settings.dart:370` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→全屏展示点赞/投币/收藏等操作按钮：全屏出现互动按钮 |
| P2 | 播放器设置·观看人数 | `lib/pages/setting/models/play_settings.dart:376` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→观看人数：显示同时在看人数 |
| P2 | 播放器设置·默认全屏方向 | `lib/pages/setting/models/play_settings.dart:383` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→默认全屏方向：默认横/竖全屏 |
| P2 | 播放器设置·底部进度条展示 | `lib/pages/setting/models/play_settings.dart:389` | 无（使用系统 AVPlayerViewController 控件） | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→底部进度条展示：底部进度条样式可配 |
| P2 | 播放器设置·后台音频服务 | `lib/pages/setting/models/play_settings.dart:399` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→后台音频服务：PiP 下保留音频控制 |
| P1 | 播放器设置·播放顺序 | `lib/pages/setting/models/play_settings.dart:408` | SettingsStore.swift:212；BiliPlus/Views/PlayerView.swift:344-359 | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→播放器设置→播放顺序：仅 autoPlayNext 开关，自动播同视频下一P；无循环/列表播 |
| P2 | 播放器设置·播放器设置仅对当前生效 | `lib/pages/setting/models/play_settings.dart:417` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→播放器设置→播放器设置仅对当前生效：临时播放器配置不持久化 |
| P1 | 隐私设置·黑名单管理 | `lib/pages/setting/models/privacy_settings.dart:16` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→隐私设置→黑名单管理：我的→设置→隐私→黑名单列表/移除 |
| P2 | 隐私设置·buvid设置 | `lib/pages/setting/models/privacy_settings.dart:21` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→隐私设置→buvid设置：设备标识可查看/重置 |
| P2 | 隐私设置·了解账号模式 | `lib/pages/setting/models/privacy_settings.dart:46` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→隐私设置→了解账号模式：账号模式说明页 |
| P0 | 推荐流设置·首页推荐来源 | `lib/pages/setting/models/recommend_settings.dart:17` | BiliPlus/Services/BiliService+Recommend.swift（App：`https://app.bilibili.com/x/v2/feed/index`；Web：`/x/web-interface/wbi/index/top/feed/rcmd`）；BiliPlus/Services/APIClient.swift（extraHeaders）；BiliPlus/Views/HomeView.swift（监听 `recommendSource` 变化清空重载、失败错误态）；SettingsPages.swift | 已实现（接通） | 实测 2026-12-21 iPhone 18 Pro：默认 App → 日志 `[Recommend] source=app page=1 failed=false items=10`，首页显示真实条目（「加里·凯勒《最重要的事，只有一件》精读」UP「达叔的财智日记」等）；设置切到 Web → `[Recommend] source changed to=web` → `[Recommend] source=web page=1 failed=false items=20`，首页变为 Web 推荐条目（「高中时智斗年级主任」UP「布丁的猫meme」等）；杀掉重开日志仍 `source=web`；切回 App 后 `[Recommend] source=app page=1 failed=false items=10`。接口失败时显示「推荐加载失败」与重试，不再回退热门冒充 |
| P1 | 推荐流设置·保留首页推荐刷新 | `lib/pages/setting/models/recommend_settings.dart:23` | BiliPlus/Services/SettingsStore.swift `recommendKeepRefresh`（默认 true）；BiliPlus/Views/HomeView.swift `load(advance:)` 与 `videoGrid`/`refreshBoundaryTip` | 已实现（接通） | 实测 2026-12-21 iPhone 18 Pro：XCUITest `P2FilterUITests/testRecommendFilterAndKeepRefresh` passed；日志 `[Recommend] refresh keepLast=true fresh=12 total=30 boundary=12`；AX `boundaryExists=2`（「上次看到这里」文案 + 分隔提示）；截图 （新内容置顶）。刷新时新内容插到顶部、旧内容保留在分隔线下方；若服务端本页无新内容则不重复追加 |
| P2 | 推荐流设置·显示上次看到位置提示 | `lib/pages/setting/models/recommend_settings.dart:39` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→推荐流设置→显示上次看到位置提示：刷新后显示上次位置提示 |
| P2 | 推荐流设置·点赞率 | `lib/pages/setting/models/recommend_settings.dart:55` | 无 | 无消费（未实现） | 未实现：推荐接口不返回可用的点赞率字段 |
| P1 | 推荐流设置·标题关键词过滤 | `lib/pages/setting/models/recommend_settings.dart:63` | SettingsStore.swift `recommendTitleKeywords`；BiliPlus/Views/HomeView.swift `filteredRecommendations` | 已实现（接通） | 源码按标题包含关键词丢弃；日志 `[Recommend] filter in=… droppedTitle=…`；本轮匿名实测分区过滤时同一过滤函数运行（droppedTitle=0），标题关键词丢弃为同一函数的既有分支，未单独注入关键词截图 |
| P2 | 推荐流设置·分区关键词过滤 | `lib/pages/setting/models/recommend_settings.dart:72` | SettingsStore.swift `recommendPartitionKeywords`；BiliPlus/Models/Video.swift:128-129,207（新增 `tname`/`tid` 解码）；BiliPlus/Views/HomeView.swift `filteredRecommendations`；SettingsPages「首页与推荐」输入框 | 已实现（接通） | 实测 2026-12-21 iPhone 18 Pro：离线设置关键词「单机游戏」，真机热搜推荐首屏日志 `[Recommend] filter in=20 kept=18 droppedPartition=2`；设置页输入框存在 `partitionFieldExists=true`（截图 `s1-home-settings-filters.png`）。分区名取接口 `tname`；搜索等无 tname 的内容不参与分区过滤 |
| P2 | 推荐流设置·视频时长 | `lib/pages/setting/models/recommend_settings.dart:81` | SettingsStore.swift `recommendMinDurationSec/recommendMaxDurationSec`；HomeView.swift `filteredRecommendations` | 已实现（接通） | 源码按 `duration` 过滤并在日志输出 `droppedDuration`；未单独注入阈值截图 |
| P2 | 推荐流设置·播放量 | `lib/pages/setting/models/recommend_settings.dart:89` | SettingsStore.swift `recommendMinViews`；HomeView.swift `filteredRecommendations` | 已实现（接通） | 源码按 `stats.view` 过滤并在日志输出 `droppedViews`；未单独注入阈值截图 |
| P2 | 推荐流设置·已关注UP豁免推荐过滤 | `lib/pages/setting/models/recommend_settings.dart:96` | SettingsStore.swift `recommendExemptFollowed`；BiliPlus/Services/BiliService+Account.swift `followingMids(mid:maxPages:)`（`/x/relation/followings` 最多 4 页 200 个）；HomeView.swift `refreshFollowedMidsIfNeeded`/`filteredRecommendations` | 已实现（接通） | 开关在设置「首页与推荐」。匿名 iPhone 18 Pro：开启时 `exemptEnabled=true followedMids=0 exempted=0`（不请求关注列表、不崩溃）；`c03d15d` 起关注列表拉取放在 `Task.detached`（不受 `.task(id:)`/下拉刷新取消影响），已加载集合缓存复用（日志 `followings cached mid=… count=…`），拉取为空/失败不覆盖已有集合，仅开关关闭或账号变化时清空。模拟器（登录态） `1b4634d` 冷启动实测 `[Recommend] followings … collected=86`、`filter … followedMids=86 exempted=1`；同版下拉刷新复现 `CancellationError` → `followedMids=0` 缺陷，`c03d15d` 修复后匿名回归通过（未登录不请求关注列表、不崩溃）；登录态下拉刷新实测日志 `followings cached mid=4160761 count=86` → `filter … followedMids=86 exempted=0`（该批新内容无关注 UP 命中；冷启动同版 `exempted=2`），刷新不再取消或清空关注集合 |
| P2 | 推荐流设置·过滤器也应用于详情页相关视频 | `lib/pages/setting/models/recommend_settings.dart:104` | 无 | 无消费（未实现） | 未实现：过滤器仅作用于首页推荐流 |
| P2 | 评论设置·显示视频评论 | `lib/pages/setting/models/reply_settings.dart:21` | 无开关；BiliPlus/Views/VideoDetailView.swift:42-49 固定显示评论入口 | 无消费（未实现） | 未实现；补后模拟器：设置→评论设置→显示视频评论：关闭后视频页隐藏评论 |
| P2 | 评论设置·显示番剧评论 | `lib/pages/setting/models/reply_settings.dart:27` | 无；BiliPlus/Views/BangumiView.swift:146-359 无评论入口 | 无消费（未实现） | 未实现；补后模拟器：设置→评论设置→显示番剧评论：番剧详情显示评论 |
| P1 | 评论设置·评论折叠行数 | `lib/pages/setting/models/reply_settings.dart:33` | SettingsStore.swift:243；BiliPlus/Views/CommentsView.swift | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→评论设置→评论折叠行数：长评论按设定行数折叠 |
| P2 | 评论设置·记录评论 | `lib/pages/setting/models/reply_settings.dart:43` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→评论设置→记录评论：本地记录发过的评论 |
| P2 | 评论设置·发评反诈 | `lib/pages/setting/models/reply_settings.dart:50` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→评论设置→发评反诈：发评后检查可见性 |
| P2 | 评论设置·使用「哔哩发评反诈」检查评论 | `lib/pages/setting/models/reply_settings.dart:58` | 无（Android 限定） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：Android 发评反诈，iOS 不适用 |
| P2 | 评论设置·屏蔽带货评论 | `lib/pages/setting/models/reply_settings.dart:67` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→评论设置→屏蔽带货评论：评论区隐藏带货评论 |
| P2 | 评论设置·屏蔽评论@数量 | `lib/pages/setting/models/reply_settings.dart:74` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→评论设置→屏蔽评论@数量：按 @ 数量过滤评论 |
| P2 | 评论设置·屏蔽只包含@的评论 | `lib/pages/setting/models/reply_settings.dart:80` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→评论设置→屏蔽只包含@的评论：隐藏纯 @ 评论 |
| P2 | 评论设置·屏蔽复制简介评论 | `lib/pages/setting/models/reply_settings.dart:86` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→评论设置→屏蔽复制简介评论：隐藏复制简介评论 |
| P2 | 评论设置·评论关键词过滤 | `lib/pages/setting/models/reply_settings.dart:92` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→评论设置→评论关键词过滤：评论区屏蔽关键词 |
| P2 | 评论设置·线程式评论折叠阈值 | `lib/pages/setting/models/reply_settings.dart:100` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→评论设置→线程式评论折叠阈值：楼中楼按深度折叠 |
| P2 | 评论设置·评论区搜索关键词 | `lib/pages/setting/models/reply_settings.dart:106` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→评论设置→评论区搜索关键词：评论区搜索关键词 |
| P1 | 评论设置·默认展示评论区 | `lib/pages/setting/models/reply_settings.dart:114` | SettingsStore.swift:284；BiliPlus/Views/VideoDetailView.swift:180-191 | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→评论设置→默认展示评论区：开启后点「评论」弹 sheet，非默认切换 tab |
| P1 | 评论设置·评论展示 | `lib/pages/setting/models/reply_settings.dart:121` | SettingsStore.swift:240；BiliPlus/Views/CommentsView.swift:8-17 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→评论设置→评论展示：热/新排序切换并重查 |
| P2 | 评论设置·楼中楼评论展示 | `lib/pages/setting/models/reply_settings.dart:130` | 无；BiliPlus/Views/CommentsView.swift extraReplies 固定追加分页 | 无消费（未实现） | 未实现；补后模拟器：设置→评论设置→楼中楼评论展示：楼中楼热/新排序 |
| P2 | 外观设置·显示窗口标题栏 | `lib/pages/setting/models/style_settings.dart:56` | 无（桌面限定） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：桌面端行为，iOS 不适用 |
| P2 | 外观设置·显示托盘图标 | `lib/pages/setting/models/style_settings.dart:63` | 无（桌面限定） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：桌面端行为，iOS 不适用 |
| P1 | 外观设置·横屏适配 | `lib/pages/setting/models/style_settings.dart:72` | 无；project.yml:24 iPhone 仅竖屏 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→横屏适配：iPhone 横屏与平板/折叠屏布局 |
| P2 | 外观设置·改用侧边栏 | `lib/pages/setting/models/style_settings.dart:80` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→改用侧边栏：平板/横屏改侧边栏导航 |
| P2 | 外观设置·隐藏侧边栏文字 | `lib/pages/setting/models/style_settings.dart:88` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→隐藏侧边栏文字：侧边栏仅显示图标 |
| P2 | 外观设置·App字体设置 | `lib/pages/setting/models/style_settings.dart:96` | 无；仅 SettingsStore.swift:564-571 interfaceScale 映射字号 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→App字体设置：自定义字体选择 |
| P2 | 外观设置·界面缩放 | `lib/pages/setting/models/style_settings.dart:102` | SettingsStore.swift:186,564-571；BiliPlus/Views/RootTabView.swift:149 | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→外观设置→界面缩放：映射为 dynamicTypeSize 档位，覆盖系统字号（见 HIG 表 Critical） |
| P2 | 外观设置·首页切换页面动画 | `lib/pages/setting/models/style_settings.dart:108` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→首页切换页面动画：首页标签切换动画可选 |
| P2 | 外观设置·首页显示刷新按钮 | `lib/pages/setting/models/style_settings.dart:116` | 无（桌面限定） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：桌面端行为，iOS 不适用 |
| P2 | 外观设置·页面过渡动画 | `lib/pages/setting/models/style_settings.dart:123` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→页面过渡动画：页面转场类型可选 |
| P2 | 外观设置·优化平板导航栏 | `lib/pages/setting/models/style_settings.dart:129` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→优化平板导航栏：平板导航栏布局切换 |
| P2 | 外观设置·MD3样式底栏 | `lib/pages/setting/models/style_settings.dart:136` | 无；iOS 原生 Liquid Glass 目标，不采用 MD3 | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：Material 底栏样式（不适用 iOS 目标） |
| P1 | 外观设置·悬浮底栏 | `lib/pages/setting/models/style_settings.dart:144` | BiliPlus/Views/RootTabView.swift:153-187 自绘悬浮胶囊 dock | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→外观设置→悬浮底栏：存在悬浮玻璃底栏但不可配置、无角标/收起 |
| P2 | 外观设置·显示粉丝勋章 | `lib/pages/setting/models/style_settings.dart:151` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→显示粉丝勋章：昵称旁显示粉丝勋章 |
| P2 | 外观设置·展示头像/评论/动态装饰 | `lib/pages/setting/models/style_settings.dart:158` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→展示头像/评论/动态装饰：头像框/评论装饰展示 |
| P2 | 外观设置·点击表情显示 Tooltip | `lib/pages/setting/models/style_settings.dart:165` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→点击表情显示 Tooltip：表情长按提示 |
| P2 | 外观设置·列表宽度（dp）限制 | `lib/pages/setting/models/style_settings.dart:173` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→列表宽度（dp）限制：平板/横屏列表最大宽度 |
| P2 | 外观设置·播放页移除安全边距 | `lib/pages/setting/models/style_settings.dart:179` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→播放页移除安全边距：播放页内容去安全区 |
| P2 | 外观设置·视频播放页使用深色主题 | `lib/pages/setting/models/style_settings.dart:185` | SettingsStore.swift:224；BiliPlus/Views/PlayerView.swift:177 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→外观设置→视频播放页使用深色主题：开启后播放页强制深色 |
| P2 | 外观设置·动态页启用瀑布流 | `lib/pages/setting/models/style_settings.dart:191` | 无；BiliPlus/Views/FollowView.swift:129 LazyVStack 单列 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→动态页启用瀑布流：动态页瀑布流布局 |
| P2 | 外观设置·动态页UP主显示位置 | `lib/pages/setting/models/style_settings.dart:199` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→动态页UP主显示位置：动态页 UP 主面板位置 |
| P2 | 外观设置·动态页显示所有已关注UP主 | `lib/pages/setting/models/style_settings.dart:211` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→动态页显示所有已关注UP主：动态页展开全部关注 UP |
| P2 | 外观设置·动态页展开正在直播UP列表 | `lib/pages/setting/models/style_settings.dart:218` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→动态页展开正在直播UP列表：动态页显示直播中 UP 列表 |
| P1 | 外观设置·动态未读标记 | `lib/pages/setting/models/style_settings.dart:225` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→动态未读标记：底栏动态显示未读角标 |
| P1 | 外观设置·消息未读标记 | `lib/pages/setting/models/style_settings.dart:232` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→消息未读标记：底栏消息显示未读角标 |
| P2 | 外观设置·消息未读类型 | `lib/pages/setting/models/style_settings.dart:240` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→消息未读类型：选择计入未读的消息类型 |
| P2 | 外观设置·顶/底栏收起类型 | `lib/pages/setting/models/style_settings.dart:246` | 已移除：SettingsStore 无该属性，设置页无该开关（无行为开关已清理） | 已移除（原只写不读） | 当前 104 个设置键中不存在；不保留无行为开关 |
| P1 | 外观设置·用户页默认展示TAB | `lib/pages/setting/models/style_settings.dart:258` | SettingsStore.swift:223；BiliPlus/Views/RootTabView.swift:289 | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→外观设置→用户页默认展示TAB：仅 投稿/动态 两档 |
| P2 | 外观设置·显示UP主页小店TAB | `lib/pages/setting/models/style_settings.dart:264` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→显示UP主页小店TAB：UP 空间显示小店 tab |
| P2 | 外观设置·首页顶栏收起 | `lib/pages/setting/models/style_settings.dart:271` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→首页顶栏收起：首页滑动收起顶栏 |
| P2 | 外观设置·首页底栏收起 | `lib/pages/setting/models/style_settings.dart:279` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→首页底栏收起：首页滑动收起底栏 |
| P2 | 外观设置·图片质量 | `lib/pages/setting/models/style_settings.dart:297` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→图片质量：封面按设置清晰度加载 |
| P2 | 外观设置·查看大图质量 | `lib/pages/setting/models/style_settings.dart:315` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→查看大图质量：大图查看清晰度 |
| P2 | 外观设置·深色下图片颜色叠加 | `lib/pages/setting/models/style_settings.dart:325` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→深色下图片颜色叠加：深色模式图片压暗 |
| P2 | 外观设置·气泡提示不透明度 | `lib/pages/setting/models/style_settings.dart:339` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→气泡提示不透明度：Toast 不透明度可调 |
| P0 | 外观设置·主题模式 | `lib/pages/setting/models/style_settings.dart:349` | SettingsStore.swift:178；BiliPlus/Views/RootTabView.swift:148 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→外观设置→主题模式：切换跟随系统/浅色/深色立即生效 |
| P1 | 外观设置·纯黑主题 | `lib/pages/setting/models/style_settings.dart:356` | SettingsStore.swift:185；BiliPlus/Views/WallpaperBackground.swift:15-16 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→外观设置→纯黑主题：深色+纯黑开关后背景变纯黑 |
| P1 | 外观设置·应用主题 | `lib/pages/setting/models/style_settings.dart:368` | SettingsStore.swift:179,20-29；BiliPlus/Views/SettingsPages.swift:113 | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→外观设置→应用主题：仅 6 个固定主题色，无动态取色 |
| P2 | 外观设置·我的页卡片 | `lib/pages/setting/models/style_settings.dart:374` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→我的页卡片：我的页顶部卡片样式 |
| P1 | 外观设置·默认启动页 | `lib/pages/setting/models/style_settings.dart:381` | SettingsStore.swift:222；BiliPlus/Views/RootTabView.swift:33-41 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→外观设置→默认启动页：改默认启动页后重启落在对应 tab |
| P2 | 外观设置·滑动动画弹簧参数 | `lib/pages/setting/models/style_settings.dart:392` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→滑动动画弹簧参数：弹簧参数可调 |
| P1 | 外观设置·首页标签页 | `lib/pages/setting/models/style_settings.dart:405` | SettingsStore.swift:197-198；BiliPlus/Views/HomeView.swift:35-53 | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→外观设置→首页标签页：仅 5 类、可隐藏与排序；缺番剧 |
| P1 | 外观设置·Navbar编辑 | `lib/pages/setting/models/style_settings.dart:418` | SettingsStore.swift:280,435-443；BiliPlus/Views/RootTabView.swift:68-71；BiliPlus/Views/SettingsPages.swift:219-230 | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→外观设置→Navbar编辑：仅开关标签，不可排序；含 4 类 |
| P2 | 外观设置·返回时直接退出 | `lib/pages/setting/models/style_settings.dart:423` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→外观设置→返回时直接退出：返回键行为可配 |
| P2 | 外观设置·屏幕帧率 | `lib/pages/setting/models/style_settings.dart:433` | 无（Android 限定） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：Android 高刷开关，iOS 不适用 |
| P2 | 外观设置·使用SSD（Server-Side Decoration） | `lib/pages/setting/models/style_settings.dart:877` | 无（Linux 限定） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：Linux 桌面限定，iOS 不适用 |
| P1 | 音视频设置·开启硬解 | `lib/pages/setting/models/video_settings.dart:25` | 已移除：SettingsStore 无该属性，设置页无该开关（无行为开关已清理） | 已移除（原只写不读） | 当前 104 个设置键中不存在；不保留无行为开关 |
| P2 | 音视频设置·免登录1080P | `lib/pages/setting/models/video_settings.dart:32` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→音视频设置→免登录1080P：未登录可选 1080P |
| P2 | 音视频设置·B站定向流量支持 | `lib/pages/setting/models/video_settings.dart:39` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→音视频设置→B站定向流量支持：定向流量线路生效 |
| P1 | 音视频设置·CDN 设置 | `lib/pages/setting/models/video_settings.dart:57` | SettingsStore.swift:275 customCDN；BiliPlus/Services/BiliService+PlayStream.swift | 部分（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→音视频设置→CDN 设置：仅自定义视频 CDN host，无直播 CDN/测速 |
| P2 | 音视频设置·直播 CDN 设置 | `lib/pages/setting/models/video_settings.dart:64` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→音视频设置→直播 CDN 设置：直播 CDN host 可配 |
| P2 | 音视频设置·CDN 测速 | `lib/pages/setting/models/video_settings.dart:70` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→音视频设置→CDN 测速：CDN 测速结果展示 |
| P2 | 音视频设置·音频不跟随 CDN 设置 | `lib/pages/setting/models/video_settings.dart:77` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→音视频设置→音频不跟随 CDN 设置：音频走备用 URL |
| P0 | 音视频设置·默认画质 | `lib/pages/setting/models/video_settings.dart:85` | SettingsStore.swift:206；BiliPlus/Views/PlayerView.swift:15 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→音视频设置→默认画质：设置默认画质后进视频按该 qn 起播 |
| P2 | 音视频设置·蜂窝网络画质 | `lib/pages/setting/models/video_settings.dart:92` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→音视频设置→蜂窝网络画质：蜂窝网络下使用较低画质 |
| P0 | 音视频设置·默认音质 | `lib/pages/setting/models/video_settings.dart:99` | SettingsStore.swift:207；BiliPlus/Views/PlayerView.swift:381 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→音视频设置→默认音质：切换默认音质后音频轨选择变化 |
| P2 | 音视频设置·蜂窝网络音质 | `lib/pages/setting/models/video_settings.dart:106` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→音视频设置→蜂窝网络音质：蜂窝网络下音质降档 |
| P1 | 音视频设置·直播默认画质 | `lib/pages/setting/models/video_settings.dart:113` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→音视频设置→直播默认画质：直播间按默认画质起播 |
| P2 | 音视频设置·蜂窝网络直播默认画质 | `lib/pages/setting/models/video_settings.dart:119` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→音视频设置→蜂窝网络直播默认画质：蜂窝下直播画质 |
| P1 | 音视频设置·首选解码格式 | `lib/pages/setting/models/video_settings.dart:126` | SettingsStore.swift:208；BiliPlus/Views/PlayerView.swift:379 | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；模拟器：设置→音视频设置→首选解码格式：切换 AVC/HEVC/AV1 后选轨变化 |
| P2 | 音视频设置·蜂窝网络首选解码格式 | `lib/pages/setting/models/video_settings.dart:133` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→音视频设置→蜂窝网络首选解码格式：蜂窝下解码格式 |
| P2 | 音视频设置·音频输出设备 | `lib/pages/setting/models/video_settings.dart:141` | 无（Android 限定） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：Android 音频输出，iOS 不适用 |
| P2 | 音视频设置·缓冲大小 | `lib/pages/setting/models/video_settings.dart:147` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→音视频设置→缓冲大小：缓冲大小可调 |
| P2 | 音视频设置·缓冲时长 | `lib/pages/setting/models/video_settings.dart:154` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→音视频设置→缓冲时长：缓冲时长可调 |
| P2 | 音视频设置·直播缓冲大小 | `lib/pages/setting/models/video_settings.dart:161` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→音视频设置→直播缓冲大小：直播缓冲大小 |
| P2 | 音视频设置·直播缓冲时长 | `lib/pages/setting/models/video_settings.dart:168` | 无 | 无消费（未实现） | 未实现；补后模拟器：设置→音视频设置→直播缓冲时长：直播缓冲时长 |
| P2 | 音视频设置·自动同步 | `lib/pages/setting/models/video_settings.dart:175` | 无（mpv 参数） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：mpv 参数，AVPlayer 不适用 |
| P2 | 音视频设置·视频同步 | `lib/pages/setting/models/video_settings.dart:181` | 无（mpv 参数） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：mpv 参数，AVPlayer 不适用 |
| P2 | 音视频设置·硬解模式 | `lib/pages/setting/models/video_settings.dart:187` | 无（mpv 参数） | 无消费（未实现） | 不适用 iOS（上游平台限定项，不计入 iOS 验收）：mpv 参数，AVPlayer 不适用 |
| P2 | WebDAV 设置（setting/view.dart 分组） | `lib/pages/setting/view.dart:96-99；lib/pages/webdav/view.dart` | BiliPlus/Views/WebDAVSettingsView.swift:7-360；路线 `Route.webDAV`；起点 `64c7929` | 已实现（接通） | 实测 2026-12-21 iPhone 18 Pro 与 模拟器（登录态）：设置→WebDAV 备份→地址/用户/密码（SecureField）/目录→测试连接（HTTP 207）→备份（当时 93 项 3097 字节；新增 `detailCardGlassOpacity` 后为 94 项）→恢复（立即生效）→清除配置；凭据存钥匙串（com.biliplus.webdav），密码不回显不写日志；公网真实服务未实测 |
| P2 | 关于（setting/view.dart 分组） | `lib/pages/setting/view.dart:100-103；lib/pages/about/view.dart` | BiliPlus/Views/SettingsPages.swift:941-985 AboutView | 已实现（接通） | 源码已实现并接入界面；已在模拟器上走查（未逐项单独点测处按源码消费路径标注）；设置→关于 BiliPlus→版本（读取实际构建 Bundle 版本）/项目说明 |

## 2026-12-21 P7 批次实测

| 项目 | 实现 / 接口 | 实测结果（iPhone 17 · Xcode 27.3 · DeviceHub 可视化模拟器） |
|---|---|---|
| 顶 / 底胶囊尺寸 | 首页顶栏 tabs 48pt、搜索 48×48；底栏 56pt、每槽 60pt、图标 24pt | 截图 `p7-screens/01-home-recommend.png` |
| 下拉刷新固定顶栏 | `HomeView` 顶栏移出 `ScrollView` | 源码结构；下拉刷新仅内容滚动 |
| 底栏切换滑动 | `TabView(.page)` 页面滑动 + 单一底栏选中胶囊弹簧位移，不随页面重建 | XCUITest `testHomePopularAndDock` passed（首页↔我的↔首页） |
| 深色设置底纹 | `SettingsGroup` 深色填充 0.42→0.10 | 截图 `p7-screens/40-settings-dark.png` |
| 动态设置图标 | `SettingsView` 改 `arrow.triangle.2.circlepath` 粉色徽标 | 源码与设置页截图 |
| 详情 / 评论胶囊内嵌 | 胶囊高度 34+3pt、`matchedGeometryEffect` 滑动；删除评论 sheet 分支；评论正文 16pt | XCUITest `testDetailCommentsInline` passed；截图 `10-detail.png`、`11-detail-comments-inline.png` |
| 评论官方表情 / 图文 | 解析 `content.emote` 渲染真实表情图；图片按原始宽高比最长边 150pt 置文字下方、多图横向顶部对齐 | 截图 `11-detail-comments-inline.png`（真实评论含表情与图片） |
| 瀑布流自动加载 | 推荐翻页、每周必看更早一期、直播下一页，末尾元素 onAppear 触发 | 日志 `[Recommend] loadMore page=2 added=9 total=19`；`[Popular] weekly issue=404 ... added=50` |
| 热门主列表（2026-12-23 更正） | `/x/web-interface/popular?pn=N&ps=20`，pn/ps 分页 | XCUITest 日志 `[Popular] load page=1 added=20 total=20` → `loadMore page=2..14` 每次 +20；每周必看/入站必刷为热门页顶部独立入口 |
| 热门 / 推荐切换 | 两套独立数组与分页 | XCUITest `testHomePopularAndDock` passed（热门→推荐→我的→首页） |
| 退出视频停止 | `VideoDetailView.onDisappear` 调 `PlayerStore.close()` 并移除 Mini 播放器栏 | 源码路径；Mini 栏与设置入口已删除 |
| 全屏前进 / 后退 | `FullscreenPlayerView` 后退 15 / 播放 / 前进 15 | XCUITest `testFullscreenAndMore` passed |
| 进度条无滑块 | `PlaybackProgressBar` 自绘轨道，无圆形滑块 | 截图 `20-fullscreen.png`（全屏）、详情页 |
| 长按 2.5x / 滑动 / 双击 15s | `PlayerGestureCatcher` 增加长按；水平滑按 `duration*0.15` 上限 300s；双击 ±15s | 日志 `double-tap ... seek=+15`、`long-press speed=2.5` → `ended speed=1.0`、`swipe-seek dx=220 duration=1610 delta=132.6` |
| 全屏标题与更多菜单 | 标题左对齐；底部最右 `…` 打开 248pt 宽菜单：弹幕、弹幕设置、刷新弹幕、下载、字幕设置、倍速、清晰度、音质。面板高度上限 = 当前可用高度 − 66pt 底部让位 − 8pt 顶边距，内容超出时在面板内纵向滚动；字幕设置行右侧显示当前轨道摘要并打开 `SubtitleSettingsSheet` | 2026-12-26 iPhone 17 横屏（874×402pt）实测：未滚动时面板底边在进度条上方、顶边距约 7pt，无越界；面板内上滑可露出「音质」；点字幕设置打开「字幕设置」sheet（显示字幕/字幕轨道/字幕大小）。历史 XCUITest `testFullscreenAndMore` 见旧记录 |
| 全屏自动横屏 / 退出恢复 | `OrientationManager` + AppDelegate 仅全屏允许横屏；退出请求竖屏 | 日志 `enterLandscape` 后无失败；截图 `20-fullscreen.png` 2622×1206、`22-after-fullscreen.png` 1206×2622 |
| 播放器宽高比自适应 | `Video.dimensionWidth/Height` 解码 + `PlayerStore.streamAspectRatio` 兜底 | 日志 `[Player] streamAspectRatio=1.778`；详情页按真实尺寸显示 |
| 影视 / 番剧评论与贴边 | `BangumiDetailView` 追加当前剧集 `CommentsView(aid:)`；播放器负边距贴边、按流宽高比 | XCUITest `testBangumiComments` passed；截图 `71-bangumi-detail.png`（播放画面全宽、评论 11,991 条） |
| 直播列表布局 / 直播卡帧 | 直播改为双列沉浸式卡片；`livePlayInfo` 遍历全部 HLS 候选（优先 ts/avc）+ 直播 Referer；看门狗 2 周期不前进重取流 | XCUITest `testLiveListAndRoom` passed；日志首轮 stall 后自动 reload 不再触发；截图 `60-home-live-grid.png`、`61-live-room.png`（直播画面与弹幕正常） |
| CDN 设置 | 新增 `CDNService`、`CDNSettingsView`；自动测速 HEAD 首包耗时；手动选腾讯云 COS / 阿里云 / 华为云 / 备用 08C / 阿里云备用 / 自定义；`PlayStream` 按选择替换域名 | XCUITest `testCDNSettings` passed；日志 `[CDN] speedtest ... 腾讯云 COS 312ms、阿里云备用 1234ms、其余不可达 best=upos-sz-mirrorcos.bilivideo.com`；播放日志 `host=upos-sz-mirrorcos.bilivideo.com`；截图 `31-cdn-after-speedtest.png` |
| 图标 | 浅色中性渐变底（白→#ECEFF6，无粉色底）、粉色电视轮廓（带天线）+ 居中圆角等边播放三角（按重心光学居中） | `BiliPlus/Assets.xcassets/AppIcon.appiconset/appicon-1024.png`（1024×1024 RGB，2026-12-23 重绘） |
| 启动 / 切换 / 点击动画 | 取消启动整体缩放（消除 Dock 首帧跳变），保留底栏弹簧位移与图标缩放、`PressableButtonStyle`（stiffness 300 / damping 24）；详情 / 评论切换跟随胶囊左右滑入；菜单弹出 scale 0.90 + opacity 弹簧 | 首页 / 底栏切换 XCUITest 与截图 |
| 文章规范收敛 | 浅色底 #EFEFF4、纯白玻璃卡片；移除彩色渐变壁纸与卡片光晕；无图占位改中性系统填充；评论卡改真玻璃 + 0.5pt 描边；进度条拖动时轨道放大 1.75x 弹回；搜索清除按钮捏出 | 截图 `p7-screens/100-glass-home.png`、`101-glass-settings.png`；源码 `WallpaperBackground.swift`、`DesignSystem.swift`、`PlaybackProgressBar.swift`、`SettingsView.swift` |
| 自定义壁纸 / 模糊 | `ThemeSettingsView` PhotosPicker 选图，存 App 文稿 `custom-wallpaper.jpg`；`wallpaperBlur` 0...1 映射 0...32pt 高斯模糊 + 中性蒙层；可移除 | 编译通过；设置页入口源码已接入（PhotosPicker 选图流程未做点击级实测） |

## 2026-12-23 动态页 / 深色模式 / 选中态复核

| 项目 | 实现与文件 | 复核结果（iPhone 17 · Xcode 27.3 · DeviceHub 可视化模拟器 + XCUITest） |
|---|---|---|
| 动态接近底部自动加载 | `DynamicFeedStore.loadMore()` + `FollowView.feedList` 距末尾 3 条预取 | 2026-12-23 登录态 XCUITest `LoggedInDynamicTests` passed；日志 `[DynamicFeed] load reset=true fetched=20 total=20 hasMore=true` → 触底 `load reset=false fetched=20 total=40 hasMore=true` |
| Dock 启动跳变 | `RootTabView` 移除启动整体 opacity/scaleEffect，安全区同步应用 | XCUITest `VerifyTests/testDockStableAndDynamicSessionCache` passed：启动后间隔 2 秒 Dock 首页按钮 frame 不变；截图 `bp-selection-light3.png` |
| 动态列表滚动流畅度 | `FollowView.dynamicCard` / `capsuleLabel` 去掉逐卡 `.ultraThinMaterial` 与阴影，改系统分组底色 + 0.5pt 描边 | 源码存在，模拟器渲染正常；帧率未仪器测量 |
| 动态左右滑切换 + 左右飞入 | `FollowView.switchKind` 单层内容先退出再替换飞入（`contentOpacity`/`contentOffset`） | XCUITest `VerifyTests/testFollowFixedHeaderAndSwipe` passed：左滑选中「视频」、综合独有文案不再存在、再左滑「追番」、右滑回「视频」 |
| 动态会话缓存 + 主动刷新提示 | `Services/DynamicFeedStore.swift` 保存本次启动周期列表；下拉刷新与「有新动态，点击刷新」按钮触发 `refresh()`；`FollowView` 用 `onScrollGeometryChange` 仅在顶部允许下拉刷新 | 登录态实测：切到首页再回动态日志 `[DynamicFeed] skip loadIfNeeded loaded=true items=40`（未重新请求）；顶部下拉 `refresh triggered` + `load reset=true`；中段上滑回顶不再触发刷新（`RefreshTests` passed）；伪造过期基线后日志 `hasNew=true`，XCUITest `NewDynamicsHintTests` 显示「有新动态，点击刷新」→ 点击后 `markSeen` 且提示消失 |
| Dock 角标 | `RootTabView.dockBadge` / 图标右上角 8pt 圆点或数字胶囊 + 背景色描边 | 登录态实测：日志 `[Badge] messageUnread=1 ... im=1`；截图红色像素定位「我的」槽角标圆胶囊 (880..921, 2324..2365)，过期基线时「动态」槽红点 (532..549, 2322..2339) |
| 动态固定顶栏 | `FollowView.fixedHeader` 移出 `ScrollView` 到 `.overlay(alignment: .top)`，内容 `padding(.top, 215)` | XCUITest `testFollowFixedHeaderAndSwipe` passed：上滑后「动态」标题 y 不变，卡片上移超过 20pt |
| 二级页深色与壁纸压暗 | `WallpaperBackground` 深色改黑蒙层 0.62 + 饱和度 0.7；`GlassCard` / `SettingsGroup` 深色加 0.36 黑压暗；`RootTabView.tabContent` 补壁纸背景 | 2026-12-23 登录态 + 自定义亮壁纸 + 深色实测：我的页、设置页截图（`/tmp/bp-dark-profile.png`、`/tmp/bp-dark-settings.png`，仅本地临时）；OCR 可读到关注/粉丝/硬币 2,181/经验 58643/58643/离线缓存/观看记录等，设置页分组标题与说明均清晰 |
| 个人信息进入 UP 空间 | `ProfileView.profileSection` 与 `SettingsView.accountCard` 接 `Route.user(Uploader(...))` | 登录态 XCUITest `LoggedInProfileTests/testProfileHeaderAndSettingsCardOpenSpace` passed：点资料卡进入 UP 空间（出现「投稿」），返回后点设置页账户卡片同样进入 |
| 消息入口移到「我的」 | `ProfileView.topBar` 消息按钮紧邻设置齿轮左侧并显示未读角标；`SettingsView` / `SettingsSearch` 移除消息中心 | XCUITest `VerifyTests/testProfileAndSettingsEntries` passed；`LoggedInProfileTests` 断言消息在设置左侧且紧邻（间距 <24pt、位于屏幕右侧）；截图我的页消息角标红色像素 (543..584, 216..257) |
| 深色「我的」卡片压暗 | `GlassCard` + `accountSection` 统一玻璃卡片，深色 0.10 底纹 + 0.36 黑压暗 | 实测截图 `bp-profile-dark-wall3.png` |
| 首页顶部胶囊切换内容飞入 | `HomeView.switchFeed` 单层内容先退出再替换飞入；`selectedFeed` 立即响应选中态 | XCUITest `VerifyTests/testHomeTabsSwitchAndSwipe` passed：推荐→热门显示「每周必看」且选中态正确，切回推荐，左滑切到热门 |
| 热门接口对齐 PiliPlus | 热门主列表 `BiliService.popularOutcome(page:)` 走 `/x/web-interface/popular`；每周必看 `weeklyIssues/weeklyVideos` 保留在分区子页，带 `web_location=333.934` 与 weekly Referer，先签名再普通请求 | ego-browser 实测 `/popular/series/list` code=0、403 期、最新 #404「年度套娃2026」；XCUITest `PopularTests` 日志主列表 page=1..14 每页 20 条；`PopularEntranceTests` 通过 |
| 顶 / 底胶囊选中态统一 | `DesignSystem.SelectionToken`：`accent.fillColor.opacity(0.16)` 浅色底纹 + `accent.color` 文字/图标；Dock 选中改上下 6pt、左右 4pt 内收胶囊 | 实测截图 `bp-selection-light3.png`、`bp-follow-demo.png` |

## 2026-12-23 第二批：图标 / 动态页布局 / 设置项 / 私信昵称

| 项目 | 实现与文件 | 复核结果（iPhone 17 · Xcode 27.3 · 模拟器 + XCUITest） |
|---|---|---|
| App 图标重绘 | `appicon-1024.png`：浅色中性渐变底，无粉色底；粉色电视轮廓（圆角描边 64pt + 双天线）；居中圆角等边播放三角（先按几何尺寸扣除圆角扩张，再按重心光学居中） | 生成 1024×1024 RGB；像素检查四角为 (255,255,255)/(236,239,246)，无粉色背景；构建通过并安装到模拟器 |
| Dock 角标不遮图标 | `RootTabView` 角标挂在图标右上角外侧：数字胶囊 offset (8,-8)，红点 offset (4,-4) | 截图红色像素定位：我的槽角标 bbox 由 (880..921, 2324..2365) 移到 (905..951, 2294..2340)，仍在 Dock 胶囊 (77..325, 760..816) 内；与 26pt 图标重叠由约 71% 降到约 10% 边角 |
| 浅色卡片提亮 | `GlassCard`、`SettingsGroup`、评论卡片在浅色玻璃上叠 `Color.white.opacity(0.72)`；深色保持原压暗 | 截图采样：我的页卡片 (195,195,199)→(237,237,238)，设置页卡片 (193..196)→(236,236,237)；深色逻辑未改动 |
| 动态 UP 头像栏紧凑 + 收起/展开 | `FollowView.avatarBar`：头像 54→44pt、间距 16→12、内边距 8→6、文本宽 62→52，`clipShape(Capsule())` 裁切右侧溢出；`avatarCollapsed` 随纵向拖动方向切换，头部高度 74pt 收起为 0 | XCUITest `DynamicLayoutTests` passed：向下浏览后「全部动态」按钮消失（收起），向上回滑后重新出现（展开）；首屏卡片 y 正常 |
| 动态操作栏等宽等间距 + 后两个纯图标 | `FollowView.dynamicCard` 四个按钮同一 `capsuleLabel`：`frame(maxWidth: .infinity)`，`HStack(spacing: 8)` 去掉 Spacer；稍后再看/分享传 `text: nil` | XCUITest passed：四按钮宽度 81.67/81.67/81.67/81.33pt，间距 8.0/7.67/8.0pt；页面无「稍后再看」「分享」文字节点 |
| 动态 UP 主等级与大会员 | 新增 `AuthorBadgeStore`（按 mid 缓存）+ `BiliService.userBadge(mid:)` 调 `/x/web-interface/card` 解析 `level_info.current_level` 与 `vip.type/status`；卡片作者名后显示 `LevelBadge` | XCUITest passed：首条动态 UP 主显示徽标，可访问标签「等级 LV6，大会员」 |
| 设置：动态页默认显示 | `SettingsStore.dynDefaultKind`（默认「综合」，写入备份键并随备份恢复）；`DynamicSettingsView` 新增「默认显示 › 动态页默认显示」选择器（综合 / 视频 / 追番）；`FollowView` 初始分段读取该设置 | XCUITest `SettingsDefaultTabTests` passed：设置页选「视频」→ 重启 App → 动态页默认选中「视频」；测试后恢复「综合」 |
| 私信未显示昵称排查 | 登录态日志：20 个会话中 17 个 `/x/web-interface/card` 正常返回昵称；3 个系统会话 talker=844424930131964/844424930131965/844424930131966 名片接口返回 code=-404「啥都木有」；ego-browser 匿名复测同样 -404 | `MessagesView.load` 按列表从上到下把未取到昵称的会话依次命名：社区中心（最后消息「登录操作通知」）、服务通知（「大会员服务开通成功通知」）、创作助手（「关于自然人UP主/主播计税时点变更通知」）；XCUITest `MessagesNamesTests` passed：三名称按顺序显示，不再出现「用户 + 数字ID」 |
| 下拉刷新手势 | `HomeView`/`FollowView` 记录手势开始时是否在顶部（`pullEligible`/`pullRejected`），中途滑到顶部的手势不触发刷新 | 历史结论（旧 `pullEligible`/`pullRejected` 实现）；`RefreshGuardTests` 不在本仓库，无法对当前 HEAD 复跑。当前源码结论见文末「2026-12-25 稍后再看失败保留与动态胶囊/确认弹层/横滑门禁/下拉刷新修复」 |

## 2026-12-23 第三批：动态页滚动收起 / 同步切换 / 角标描边

| 项目 | 实现与文件 | 复核结果（iPhone 17 · Xcode 27.3 · 模拟器 + XCUITest） |
|---|---|---|
| Dock 角标白框错位 | `RootTabView` 把 `.offset` 移到 `.overlay` 描边之后，白框与红色角标一起移动 | 截图：红色角标 bbox (907..948, 2297..2338) 中心 (927.5, 2317.5)；左右白框外沿 902..953 中心同为 927.5，四侧均紧贴白框 |
| 顶部「动态」标题 + UP 头像栏随滚动收起/展开 | `FollowView` 用 `onScrollGeometryChange` 滚动偏移方向判断（内容上移 >8pt 且偏移 >24 → 收起；偏移回落 >8pt → 展开；回顶展开；切换后 0.25s 内忽略高度变化抖动）；收起时大标题与头像栏一起隐藏，headerHeight 193→62pt | XCUITest `FinalRoundTests` passed：上滑后「动态」标题与「全部动态」按钮同时消失、继续上滑保持收起、下滑后两者重新出现（展开）；首卡点赞按钮 y 658.33→收起后 -0.33pt（列表随滚动上移） |
| UP 头像栏居中与溢出 | 头像 44→40pt、项宽 52→46pt、间距 12→6pt、内边距 10→8pt、头像栏高 74→70pt；`GeometryReader` + `frame(minWidth: geo.size.width, alignment: .center)` 内容不足一屏时水平居中；`clipShape(Capsule())` 裁切溢出 | 截图 ASCII 检查：7 个头像项（全部 + 6 位 UP）在 378pt 胶囊内完整显示并左右居中，右侧无截断溢出 |
| 顶部胶囊切换动画对齐首页 | `FollowView.topBar` 选中底纹加 `matchedGeometryEffect(id: "followTab", in: tabNamespace)`，`switchKind` 以 `MotionToken.selection` 驱动 `selectedKind`，与 `HomeView` 同一写法 | 源码与 `FinalRoundTests` 切换选中态验证；动画与首页同款弹簧（未逐帧录屏量化） |
| 切换内容同步出现 | `AuthorBadgeStore.prefetch(mids:)` 与 `RemoteImageLoader.prefetch(_:)`（合并同 URL 请求、每批 6 并发）；`CoverImage`/`AsyncAvatar` 初始化直接读缓存首帧显示；`FollowView.switchKind` 先等目标分段徽标+图片预取完成且旧内容退出后再整块替换；列表更新后后台预取 | XCUITest `FinalRoundTests` passed：切换视频/综合后徽标已就绪（标签「等级 LV6，大会员」）；预取路径经 `[AuthorBadge]` 日志确认 |
| 删除点赞/评论/转发摘要行 | `FollowView.dynamicCard` 移除 `showDynInteraction` 摘要 HStack；底部四按钮操作栏保留 | XCUITest `FinalRoundTests` passed：动态页不存在含「人点赞 / 条评论 / 次转发」的文本节点；操作栏四按钮仍正常 |

## 2026-12-23 第四批：移除 UP 头像栏 / 标题对齐 / 稍后再看固定顶栏

| 项目 | 实现与文件 | 复核结果（iPhone 17 · Xcode 27.3 · 模拟器 + XCUITest） |
|---|---|---|
| 删除 UP 头像栏 | `FollowView` 移除 `avatarBar`、`followedAuthors`、`selectedAuthorMid` 及按作者筛选空态文案；顶栏改为两行：第一行「动态」标题 + 搜索/发布图标，第二行综合/视频/追番分段胶囊 | XCUITest `Round4Tests/testDynamicHeaderNoAvatarBarSlowScrollAndAlignment` passed：页面不存在「全部动态」按钮 |
| 动态标题与右侧图标对齐 | `FollowView.fixedHeader` 第一行 HStack：`Text("动态")`（34pt bold）+ Spacer + 搜索圆钮 + 发布圆钮，居中垂直对齐 | XCUITest 实测：标题 frame midY 90.0pt，搜索按钮 midY 90.0pt（误差 0） |
| 缓慢滑动时标题收起/展开 | `onScrollGeometryChange` 改为累计同方向滚动增量 `scrollAccumulator`（累计 >8pt 且偏移 >20 收起；累计 <-8pt 展开；回顶展开），不再要求单次事件跳变 >8pt | XCUITest passed：用 `press(forDuration:thenDragTo:withVelocity:.slow)` 缓慢拖动，向下浏览后「动态」标题消失、搜索按钮常驻；缓慢回滑后标题恢复原位置 (16, 69.67) |
| 稍后再看固定顶栏与标题对齐 | `LibraryViews.WatchLaterView`：`topBar` 移出 `ScrollView` 到固定 `VStack` 顶部；标题「稍后再看」与返回/排序筛选/列表网格/清空按钮同一行居中对齐 | XCUITest `testWatchLaterHeaderFixedAndAligned` passed：标题 midY 89.0pt 与排序按钮 midY 89.0pt 对齐；上滑（slow）与再上滑（fast）后标题 y 68.67pt、排序按钮 y 67.0pt 均保持不变 |

## 2026-12-23 第五批：动态胶囊滚动吸顶 / 稍后再看交互修复

| 项目 | 实现与文件 | 复核结果（iPhone 17 · Xcode 27.3 · 模拟器 + XCUITest） |
|---|---|---|
| 动态分段胶囊随滚动上移并吸顶 | `FollowView.fixedHeader` 改为 ZStack：第一行「动态」标题 + 右侧搜索/发布图标固定；分段胶囊初始位于标题行下方（top 62pt），`pillsLift = min(max(scrollOffset,0),58)` 随滚动上移，到顶后吸顶；`titleOpacity` 在滚动 0…40pt 内淡出，回顶恢复；内容 padding top 固定 120pt，可穿过顶栏与状态栏 | XCUITest `Round5Tests/testDynamicPillsMoveWithScrollThenPin` passed：胶囊初始 y 126.0pt → 低速拖动 25pt 后 y 111.0pt（部分行程 15pt）→ 继续上滑后 y 68.0pt（上移 58pt 吸顶）→ 再上滑仍为 68.0pt → 回顶后恢复 126.0pt；上滑后「动态」标题节点消失，回顶恢复 |
| 稍后再看视频无法点击 | 根因：`CoverImage` 无条件附加 `.onTapGesture`（即使 `tapToZoom=false`），拦截了外层 `NavigationLink` 点击；改为仅 `tapToZoom=true` 时附加手势（`Components.swift`） | XCUITest `Round5Tests` passed：点稍后再看第一张视频卡片进入详情页（出现「返回」按钮与 `detail-top-title` / 播放器）；Home 卡片点击同样恢复（`HomeProbeTests` 返回按钮存在） |
| 稍后再看长按菜单 | `VideoCard` 新增 `onRemoveFromWatchLater` 闭包；传入时 contextMenu 用 destructive「删除当前视频」替代「添加到稍后再看」；`WatchLaterView` 网格传入 `{ delete(video) }` 调用真实移除接口并更新列表 | XCUITest passed：长按卡片菜单出现「删除当前视频」，不存在「添加到稍后再看」 |
| 稍后再看清空全部需确认 | `WatchLaterView` 清空按钮改为 `.alert("确认删除全部视频？")`，按钮「删除全部」(destructive) /「取消」；仅确认后调用 `clearAll()`（真实接口 + 清空本地列表） | XCUITest passed：点清空按钮出现「删除全部」与「取消」，点取消后弹窗关闭、列表保持；未实际执行真实删除以免清空账号数据 |
| 稍后再看固定顶栏 + 沉浸 | `WatchLaterView` 改为 `ScrollView` + `.overlay(alignment: .top)` 顶栏，标题与右上角工具胶囊同一行居中对齐；内容 top padding 70pt，滚动时穿过顶栏与状态栏；顶栏使用半透明渐变背景（`ignoresSafeArea(edges:.top)`） | XCUITest passed：上滑前后标题 y 68.67pt、排序按钮 y 67.0pt 不变；滚动后截图顶部状态栏/顶栏区域像素为内容图色透出（非纯底色），内容从顶栏下方穿过 |

## 2026-12-23 第六批：浅色玻璃卡片恢复通透 / 我的页账号区迁移

| 项目 | 实现与文件 | 复核结果（iPhone 17 · Xcode 27.3 · 模拟器 + XCUITest） |
|---|---|---|
| 浅色卡片恢复液态玻璃通透感 | `GlassCard`、`SettingsGroup`、评论卡片浅色白色提亮由 0.72 降至 0.30，保留 `Glass.regular` 玻璃材质与 0.42 白色底；深色逻辑不变 | 像素采样：纯 #EFEFF4 背景下我的/设置卡片约 (212..214)，较 v1.4 的 (195..200) 更亮；彩色自定义壁纸下卡片随背景透色为 (191,202,218)/(218,207,186) 等，透色明显；OCR 在彩色壁纸上可读关注/粉丝/硬币/经验/离线缓存/观看记录及设置分组标题 |
| 我的页移除账号区块 | `ProfileView` 移除底部 `accountSection`（账号列表、添加账号、退出当前账号）及调用；保留顶部消息/设置入口、资料卡、四宫格、稍后再看/观看记录预览 | XCUITest `Round6Tests` passed：我的页滑到底部不存在「退出当前账号」「添加账号」「退出登录」 |
| 设置 › 账号与隐私新增「添加账号」 | `PrivacySettingsView` 新增 `@State showLogin` 与「添加账号」行（`accessibilityIdentifier("settings-add-account")`），点击弹出 `LoginView` 全屏扫码；账号信息与「退出登录」保留 | XCUITest passed：设置搜索进入「账号与隐私」，存在「添加账号」与「退出登录」；点「添加账号」弹出登录页（出现「取消」与「扫码登录」），点取消返回 |

## 2026-12-23 第七批：液态玻璃按钮（平常态 / 选中态 / 点按·长按态）与动态卡片玻璃

| 项目 | 实现与文件 | 复核结果（iPhone 17 · Xcode 27.3 · 模拟器 + XCUITest） |
|---|---|---|
| 统一液态玻璃按钮 | `Components.swift` 新增 `LiquidGlassTabButtonStyle`、`RestingGlassPill`、`LiquidGlassLensBackground`（点按透镜）、`LiquidGlassButtonModifier`（独立按钮平常/激活态）、`GlassCardSurface`；`DesignSystem.swift` 新增 `MotionToken.lens` | 参考图 6271/6272 像素测量（非目视，模型不支持图像输入）：平常态选中项=强调色文字/图标+柔和玻璃胶囊（白色背景下比白低约 8%）；点按/长按态=镜片向栏外鼓出、透出底图被提亮约 +40、粉/黄/青绿色散亮边、透镜下方柔和灰影、选中内容放大到约 1.2×。实现取内容放大 1.12×、镜片比胶囊向外多鼓 4pt |
| 顶部胶囊 / 分段 / Dock | `HomeView.tabButton`、`FollowView.pillsRow`、`Components.SegmentedPills`、`VideoDetailView.tabPills` 改用 `LiquidGlassTabButtonStyle`；`RootTabView.customDock` 选中印记改 `RestingGlassPill`、按钮接入样式（选中态由外层统一绘制） | XCUITest `testPressed` passed：点按「视频」期间（`PRESS-START-pill`）镜片鼓出、背景 (237..241) 亮于页面底 (235)，文字转强调色 (207,93,115)/(194,34,65)；松手后 `62-follow-after-release` 选中「视频」=强调色 (194,34,65)+柔和胶囊 (220)，「综合」恢复黑色；Dock 点按「首页」期间镜片 (239..245)、松手恢复选中胶囊；`testGlass` passed：首页/动态/我的/设置正常 |
| 动态页卡片底色 | `FollowView.dynamicCard` 由 `Color(uiColor: .secondarySystemGroupedBackground)` 改为 `GlassCardSurface(shape: RoundedRectangle(24))`（与 `GlassCard` 同材质）；`GlassCard` 复用同一 surface | 浅色实拍：卡片内空区 (217,217,219)、页面底 (231,231,236) 且随卡片周边渐暗（玻璃投影），不再是纯白 255；彩色配图区可见玻璃透色；OCR 正常读到正文、点赞/评论数、UP 名、已关注 |
| 其它胶囊按钮 | 动态操作栏 `capsuleLabel`、关注按钮、`SearchView`/`ProfileView`/`LibraryViews`/`BangumiView`/`CommentsView`/`LiveRoomView`/`RootTabView` 中 17 处 `.background(.tertiarySystemFill, in: Capsule())` 改 `.liquidGlassButton(.capsule, insetY: 4)`；`AppGlassModifier` 增加高光描边 | 构建通过；动态操作栏/关注按钮为通透玻璃，已关注/已追番激活态为强调色+轻染色玻璃胶囊；加载更多等按钮玻璃化 |

## 2026-12-23 第八批：全 App 液态玻璃覆盖（常态 / 点击态 / 长按态对齐原生）

参考基准：iPhone 17 模拟器（iOS 27.3）Apple 原生 App 实测截图 + `liquid-glass-guide` skill（唯一液态玻璃实践规范；旧 HIG / ECC 参考资料已舍弃）。分工：管理员（共享组件 + 首页/动态/我的/搜索/稍后再看/详情评论/设置/播放器）、成文（私信/直播/动态正文/发布/弹幕/收藏夹/图片查看/下载）、校核（排行榜/分区/番剧/关注番剧/登录/WebDAV/CDN + 独立实测）。

| 文件 | 改动与原因 | 实测 / 状态 |
|---|---|---|
| Components.swift | 新增 `glassField`（输入框玻璃胶囊 + 聚焦强调色描边）、`glassBadge(onMedia:)`（小徽标玻璃，媒体上 clear 玻璃 + 35% 黑压暗）、`GlassBarBackground`（顶栏吸边玻璃，内容穿过时模糊向内容侧渐隐）；`PillLabel`、`TopSearchButton` 改玻璃；`GlassCardSurface` 供全 App 卡片复用 | 设置搜索、搜索页、历史底部搜索、评论输入栏、私信输入框均正常渲染；按压缩放/高光反馈 |
| HomeView.swift | 热门页三个入口（排行榜/每周必看/入站必刷）由不透明胶囊改原生 `.buttonStyle(.glass)` 并包 `GlassEffectContainer(spacing:10)`；重试按钮 `.glassProminent`/`.glass`；上次看到此处的分隔标签改玻璃胶囊；Dynamic Type 网格底改玻璃 | 实测热门页三个入口完整显示「排行榜/每周必看/入站必刷」，文字无截断（初版截断已调字号与内边距修复）；顶栏与四宫格正常 |
| FollowView.swift | 固定顶栏 `LinearGradient` 实底改 `GlassBarBackground` 吸边玻璃，内容从标题/胶囊背后穿过时模糊；重试按钮改原生玻璃；搜索/发布按钮加按压缩放 | XCUITest + 截图：浅色与深色动态页正常，标题/胶囊/卡片/操作栏清晰，无启动卡死 |
| ProfileView.swift | 顶部消息/设置按钮加按压反馈；游客登录 CTA 改 `.glassProminent`；观看记录条目由不透明底改 `GlassCardSurface` | 实测：顶部消息/设置玻璃圆钮图标清晰、未读角标显示正常（曾套 GlassEffectContainer 导致图标被洗淡，已撤回）；历史行玻璃卡片正常 |
| SearchView.swift | 搜索框改 `glassField(.rounded)` + `@FocusState` 聚焦描边；搜索/筛选按钮改原生 `.glass`；筛选胶囊、历史词胶囊、失败重试横幅、相关搜索行改玻璃（`liquidGlassButton`/`glassBadge`/`glassField`/`GlassCardSurface`） | 实测截图：搜索框玻璃胶囊 + 玻璃「搜索」按钮、选中「综合」强调色玻璃胶囊、历史词玻璃胶囊、热搜玻璃卡片、可读性正常 |
| LibraryViews.swift | 稍后再看顶栏渐变改 `GlassBarBackground`；搜索框改 `glassField`；稍后再看/收藏列表行改 `GlassCardSurface`；新建收藏夹输入框改玻璃；登录 CTA 改 `.glassProminent`；删除按钮改玻璃圆 | 实测截图：稍后再看顶栏玻璃、历史记录卡片/底部玻璃搜索框/编辑玻璃胶囊正常；加载更多按钮按压反馈 |
| VideoDetailView.swift | 收起视频的音频条改玻璃卡片 + 图标玻璃圆；UP 卡关注按钮改 `liquidGlassButton(selected:)`；投币面额选项改 `liquidGlassButton(.rounded, selected:)`；确认投币改 `.glassProminent`；底部操作栏/详情·评论 Tab/更多面板保持玻璃 | 实测截图：顶栏圆钮、详情/评论玻璃 Tab、玻璃卡、底部操作栏全部玻璃且可读 |
| CommentsView.swift | 评论卡改用共享 `GlassCardSurface`；评论操作胶囊改 `liquidGlassButton(selected:)`；输入框改 `glassField` + 发送按钮原生 `.glassProminent`；表情胶囊加按压反馈；图片占位改玻璃 | 编译通过；输入栏实测见构建截图（待登录态实测发送） |
| SettingsComponents.swift / SettingsView.swift / SettingsPages.swift | 设置分组复用 `GlassCardSurface`；设置搜索框改 `glassField` + `@FocusState`；设置内 8 处内联输入框（关键词/正则/代理等）加玻璃胶囊；下拉选择器标签改玻璃胶囊 | 实测截图：设置主页账户卡/搜索框/分组均玻璃；主题与外观子页分组与开关正常 |
| RootTabView.swift | 重试按钮改 `.glassProminent`；Dock 选中印记已为 `RestingGlassPill`、点按透镜已接入 | 实测：Dock 与首页/动态切换正常（见前批与 testDark） |
| PlayerView.swift / FullscreenPlayerView.swift / AudioOnlyPlayerView.swift / DanmakuOverlay.swift | 播放器媒体上的控件移除重复黑色实底，统一由 `appGlass(onMedia:)`/`glassBadge(onMedia:)` 的 clear 玻璃 + 35% 压暗呈现；加载/失败/提示胶囊改媒体玻璃；听视频圆形按钮由 `ultraThinMaterial` 改 `.appGlass(.circle)`；弹幕操作按钮加按压反馈 | 编译通过；实际播放覆盖层未在模拟器逐帧验证（需真实视频流） |
| MessagesView.swift | 会话列表/气泡改 `GlassCardSurface` 与 `RestingGlassPill(accent:)`；输入框 `glassField`；表情与发送按钮玻璃圆 | 实测截图：会话列表玻璃卡片、私信分段玻璃胶囊正常；会话内气泡与输入栏未逐项截图 |
| LiveRoomView.swift | 画面上静音/弹幕按钮改 `liquidGlassButton(.circle, onMedia:true)`；加载/错误玻璃；聊天行 `GlassCardSurface`；关注/发送按钮选中态玻璃；定时退出卡片改玻璃 | 编译通过；直播间需真实直播流，未逐项截图 |
| DynamicDetailView.swift / DynamicContentView.swift | 点赞/转发/分享三枚独立玻璃胶囊；统计按钮 `liquidGlassButton(selected:)`；转发/直播/专栏卡 `GlassCardSurface`；视频内嵌/投票卡 `liquidGlassButton(.rounded)` + `.glassProminent` 提交；九宫格 +N 改 clear 玻璃 | 编译通过；动态详情/投票未逐项截图 |
| PublishDynamicView.swift / DanmakuComposerView.swift / FavoritePickerSheet.swift / ImageLightboxView.swift / DownloadsView.swift | 正文编辑器/评论权限/添加图片块改玻璃卡片；弹幕输入框玻璃 + 位置分段 `LiquidGlassTabButtonStyle` + 颜色点玻璃圆；收藏夹列表玻璃 + 取消玻璃胶囊 + 重试 `.glassProminent`；图片查看器关闭/翻页媒体 clear 玻璃圆；下载管理按钮原生 `.glass`、已完成分组播放胶囊 + 删除玻璃圆 | 实测截图：下载管理页玻璃胶囊与删除圆钮清晰（曾因 GlassEffectContainer 洗淡，撤回容器后恢复）；图片查看器/弹幕面板/发布页未逐项截图 |
| RankingView | 排行/每周必看/入站必刷模式改 `SegmentedPills` 液态玻璃；每周必看期数行改原生 `.glass` 圆角按钮（中性 tint + 强调色图标）；重试 `.glassProminent` | 截图实测：排行榜、期数列表（年度套娃 2026 等）玻璃卡片清晰、选中胶囊正常 |
| CategoryView | 分区入口卡改原生 `.glass` 圆角按钮（`.tint(.primary)` 保中性文字、仅图标着色）；分区详情排序改 `SegmentedPills`；重试/加载更多改原生玻璃 | 截图复核：分区入口与分区详情（category.png / category2.png / category-detail.png） |
| BangumiView / FollowPGCView | 重试/加载更多改原生 `.glass`；追番按钮未追番 `.glass`、已追番 `.glassProminent`；选集格原生 `.glass` 圆角 + 当前集强调轻染；关注番剧系统 Picker 改 `SegmentedPills` | 编译通过；FollowPGC 截图与 Bangumi 选集按压动效未逐项实测 |
| LoginView | 工具条取消 → `.glass`；刷新二维码/登录 → `.glassProminent`；手机号/验证码输入容器改 `.appGlass(.rounded)`；发送验证码 → `.glass`（保持原禁用态） | 截图实测：登录二维码页玻璃取消圆钮、分段、玻璃卡正常可读 |
| WebDAVSettingsView | 配置/备份恢复 6 个纯文字行改为原生玻璃圆角按钮并放进 `GlassEffectContainer`；图标强调色、文字中性、清除红色 | 截图实测（webdav3.png）：中性玻璃按钮黑字可读，仅图标/破坏性操作用强调色 |
| CDNSettingsView | 自动/手动模式与候选线路改原生 `.glass` 玻璃选择行（选中强调色轻染 + 对勾）；开始测速改独立原生玻璃按钮；测速明细保留玻璃分组 | 编译通过；CDN 页未在验证机截图（`--screenshot-category` 未切到该页） |

### 本轮实测教训

| 现象 | 原因 | 处理 |
|---|---|---|
| 启动动画停在半途、屏幕整体放大发糊 | `GlassEffectContainer` 包住含横向 `ScrollView` 的顶部 tabs 玻璃 | 撤回该容器，tabs 与搜索按钮各自渲染，启动恢复 |
| 玻璃按钮内图标/文字被洗淡 | `GlassEffectContainer` 包住自定义 `.appGlass`/`.liquidGlassButton` 按钮 | 撤回全部此类包裹（Profile 顶部、下载已完成行、消息/直播表情条、动态详情操作栏、弹幕面板、图片查看器）；仅保留包原生 `.glass` 按钮的容器（首页热门入口、排行榜/WebDAV/CDN 已截图正常的） |
| 原生 `.glass` 按钮文字被根视图 tint 染成强调色 | 根部 `.tint(accent)` 会作用于 `.buttonStyle(.glass)` 的标签文字，按钮内写 `.foregroundStyle(.primary)` 不生效 | 中性玻璃按钮统一加 `.tint(.primary)`（首页热门入口、分区格、WebDAV 等），图标单独 `foregroundStyle(accent)`；主操作用 `.glassProminent`；实测热门入口恢复黑字 + 强调色图标 |

## 2026-12-23 第九批：选中态 / 长按态 / 长按滑动对齐原生（移除手绘透镜）

用户提供 iPhone 原生 App 三张参考图（选中态 IMG_6283、长按态 IMG_6282、长按并滑动态 IMG_6281）并指出：长按放大时原边缘仍在；选中态与长按态样式与原生完全不同；原生选中区域是类似放大镜的高斯模糊透镜，长按态整个胶囊/按钮/图标略放大、按压区域变清晰呈透镜。核查结论：参考图是系统 `TabView` 玻璃标签栏的原生行为；SwiftUI 公共 API 只有 `glassEffect` / `.buttonStyle(.glass)` / `.glassProminent` / `GlassEffectContainer`，无法用公共 API 给自绘胶囊复刻系统透镜，因此删除全部手绘仿造，改用系统原生控件/样式。

| 文件 | 改动与原因 | 实测 |
|---|---|---|
| RootTabView.swift | 底部 Dock 改为系统原生 `TabView` 玻璃标签栏：移除 `.toolbar(.hidden, for: .tabBar)`、删除自绘 `customDock`/`dockBadge`/`RootTabSafeArea` 调用；未读数与「有新动态」改用原生 `.badge(...)`（`messageUnread`、`Text("•")`）；`tabContent` 保留壁纸背景 | 实测截图：首页/动态/我的三个 tab 选中时出现系统透镜玻璃 + 强调色图标与标签，未读 1、新动态红点由原生 badge 显示；长按「动态」期间连续帧显示按压区放大的清晰透镜（透出下方卡片文字并放大折射、无原边缘残留），松手切换到动态 |
| Components.swift | 删除 `LiquidGlassLensBackground`、`LiquidGlassTabButtonStyle`、`liquidGlassLens` 及 `RestingGlassPill` 的白雾/渐变描边/色散/投影；`RestingGlassPill` 只保留系统玻璃 + 可选强调色轻染（`Glass.regular.tint`）；`LiquidGlassButtonModifier` 去除手绘高光边，未选中直接 `.glassEffect(...)`，选中用原生玻璃轻染；`AppGlassModifier` 恢复仅系统分隔线描边；`GlassBarBackground` 去掉手绘白色高光线。新增 `GlassTabButton`：选中 `.buttonStyle(.glass).tint(accent)`（中性玻璃 + 强调色文字/图标，贴近原生选中态），未选中 `.buttonStyle(.glass).tint(.primary)`；按下/长按由系统放大并液化融合 | 实测连续帧：长按顶部「热门」时该胶囊整体放大并与左右胶囊液化融合，无残留原边缘、无手绘透镜；松手后选中态为中性玻璃 + 强调色「热门」文字（原「推荐」变回黑色） |
| HomeView.swift | 顶部 6 个胶囊 tabs 改 `GlassEffectContainer` + `GlassTabButton`，去掉外层单一玻璃与自绘选中镜片；调整标签内边距使 6 项 + 搜索圆钮完整显示 | 实测首页截图：直播/推荐/热门/分区/番剧/影视 + 搜索完整可见，选中项强调色文字，长按原生放大融合 |
| FollowView.swift | 「综合/视频/追番」改 `GlassEffectContainer` + `GlassTabButton`，去掉外层玻璃与自绘镜片；保留吸边玻璃顶栏 | 实测截图：三项玻璃胶囊完整显示，选中「综合」强调色、其余黑字；深色见 testDark |
| VideoDetailView.swift | 「详情/评论」改 `GlassEffectContainer` + `GlassTabButton` 双列原生玻璃按钮，去掉自绘胶囊底/选中填充 | 实测视频详情演示页：两项玻璃胶囊、选中强调色文字、卡片与底部玻璃操作栏正常 |
| Components.swift `SegmentedPills` | 改为一组 `GlassTabButton`（去掉外层玻璃与手绘镜片），用于排行榜/搜索/消息/设置等分段 | 实测搜索/消息/登录/排行等页分段胶囊正常（校核与管理员截图） |
| DanmakuComposerView.swift | 弹幕位置（滚动/顶部/底部）改 `GlassTabButton` 原生玻璃组 | 编译通过；弹幕面板未截图 |
| ProfileView.swift / CommentsView.swift / RootTabView.swift | 4 处「加载更多」等按钮由 `.buttonStyle(.plain)` + 玻璃底改为 `PressableButtonStyle()` + 原生玻璃，保证按下有反馈 | 编译通过 |

### 补充（同日）：按钮尺寸收紧 / 浅色模式复核

| 项目 | 改动 | 实测 |
|---|---|---|
| 分段胶囊与入口按钮过大 | `GlassTabButton` 增加 `controlSize`（默认 `.small`）并收紧标签内边距：`FollowView` 综合/视频/追番 horizontal 14→6、vertical 3；`HomeView` 顶部 tabs 去固定 40 高；`VideoDetailView` Tab vertical 10→4；`SegmentedPills` horizontal 10→4、vertical 6→3；`DanmakuComposerView` 位置分段同步；`HomeView.popularEntrance`（排行榜/每周必看/入站必刷）与搜索框内「搜索」按钮改 `.controlSize(.small)` 并减小内边距/图标 | 截图实测：动态页三枚胶囊由约 72pt 高缩到约 44pt；热门页三个入口约 44pt 高、文字完整；首页 6 tabs + 搜索完整；搜索页 综合/视频/番剧/影视/用户/直播 紧凑排列、选中「综合」强调色文字 |
| 浅色模式 | 不是功能回退：`--screenshot-dark`（深色验收用启动参数）会强制 `.preferredColorScheme(.dark)`；验收脚本结束后 App 仍以该参数运行，切设置里的浅色也不会立即变浅 | 正常启动（无参数）下实测：主题与外观 → 深色 → 浅色，页面分别变黑/变浅并保存；`Store` 的 `appearance` 恢复为 `light` |

### 与前批的关系

- 第八批的卡片/输入框/徽标/吸边玻璃保留；被替换的仅是**手绘的选中胶囊与长按透镜**。
- 选中的底部 tab 由系统提供透镜；顶部/分段胶囊使用原生 `.glass` 中性玻璃 + 强调色标签（未使用 `.glassProminent` 实心粉填充，避免与原生选中态不符）。
- 未验证：系统原生长按连续动画只采到关键帧（长按中/松手后），未逐帧量化时长；顶部胶囊长按滑动过程未单独录屏（系统 `.glass` 交互由系统实现）。

## 2026-12-23 第十批（v2.0）：动态 / 稍后再看 / Dock / 播放器 / 详情 / 评论区修复

| # | 项目 | 改动文件与实现 | 实测 / 检查方式 |
|---|---|---|---|
| 1 | 动态页掉帧 | `Components.swift` 新增 `ListGlassCardSurface`（半透明质感底 + 顶部微高光，无逐卡实时背景采样），`FollowView.dynamicCard` 与兜底卡片改用；`RemoteImage.swift` 图片下载 + `UIImage(data:)` 解码移出 MainActor 到 `Task.detached`，预取批量 6→4；`AuthorBadgeStore.prefetch` 由全部并发改为每批 4 个 | 动态页滚动截图与实机滑动观察正常；未用 Instruments 量化 FPS |
| 1b | 追番无当前更新时显示已订阅最近更新 | `Models/Bangumi.swift` 新增 `FollowedBangumiUpdate`；`BiliService+Bangumi.swift` 新增 `followedBangumiUpdates`（关注列表 type=1 番剧 + type=2 影视，解析 `new_ep.cover/index_show/long_title/pub_time/duration`，按 `pub_time` 倒序合并）；`DynamicFeedStore` 新增每账号会话一次兜底加载；`FollowView` 在追番列表为空时显示「当前没有新的追番动态，以下是已订阅番剧 / 影视的最近更新」卡片（封面 + 名称 + 更新话数/集标题 + 相对时间，点击进番剧详情） | XCUITest `testBangumiFallback` 实机：点击「追番」后真实显示已订阅的《名侦探柯南》更新至第 1284 话、《罗小黑战记》《中国奇谭2》《宝可梦 地平线》等，非空状态、非推荐数据 |
| 2 | 已加入稍后再看的按钮变色 | `FollowView` 进入页面时 `loadWatchLaterSeed()` 分页拉取账号稍后再看 bvid（最多 10 页）；`isInWatchLater(item)` = 本会话已加入 或 bvid 在账号稍后再看集合；成功加入时同步写入 bvid 集合；`capsuleLabel(active:)` 使用强调色前景 + 轻染玻璃 | 实机截图：首条已存在于稍后再看的动态，时钟按钮自动为 `clock.fill` 强调色胶囊；未加入的保持普通玻璃 |
| 3 | Dock 动态角标 = 未看视频数量 | `AccountStore` 新增 `unseenDynamicVideoCount`、`videoIDs(in:)`、`updateDynamicVideos`、`recomputeUnseenDynamicVideoCount`：从动态流（含转发原动态）按出现顺序去重 bvid，排除 `history` 已看与 `PlaybackProgressStore.hasRecord` 本地有进度的视频；`refreshDynamicBadge` + `DynamicFeedStore.load` 更新候选，`refreshHistory`/`loadMoreHistory`/`record` 重算；`RootTabView` 改 `.badge(AccountStore.shared.unseenDynamicVideoCount)`，启动先 `refreshHistory` | 实机日志 `[Badge] dynamic unseen videos=6 candidates=7 watchedHistory=20`；首页/动态/我的截图 Dock「动态」右上角显示数字 `6`（原先是圆点） |
| 4 | 已看部分/看完视频的封面进度条 | `PlaybackProgressStore`：`save` 允许保存到片尾（续播 `progress(for:)` 仍过滤临结尾）；新增 `displayFraction(for:)`、`hasRecord(forID:)`、`VideoWatchProgress.fraction(for:)`（优先观看历史，其次本地播放进度）；`BiliService+Account` 历史解析把 `progress < 0`（B 站已看完）映射为满进度；`Components.CoverImage` 新增 `progress:` 参数与 `WatchProgressBar`（紧贴封面底部 3pt，黑底轨 + 强调色填充，位于圆角裁切内）；`VideoCard` 双列（进度条置于底部渐变之上）、单列、紧凑单列，`LibraryViews` 稍后再看/收藏列表行，`DynamicContentView` 视频卡均传入进度；历史行保留原有进度条 | 实机截图：稍后再看中已看部分的《一口气看完〈复联5〉…》封面底部出现约 60% 粉色进度条；历史页已有进度/满格条正常；未看视频不显示 |
| 5 | 切换时文字不动只变颜色 | `HomeView` 顶部 tabs、`FollowView` 综合/视频/追番、`SegmentedPills`、`VideoDetailView` 详情/评论、`DanmakuComposerView` 位置分段、`SearchView` 筛选胶囊全部改为固定字重（`.medium`）且不随选中改变字号/缩放；强调色仅由 `GlassTabButton` 的 `.tint(accent)/.tint(.primary)` 控制 | 实机截图：选「追番」时综合/视频宽度与位置不变、仅颜色变化；详情/评论 Tab 同高同字宽、只变色 |
| 6 | 稍后再看右上角胶囊真液态玻璃 | `LibraryViews.WatchLaterView.topBar`：去掉自绘 `.appGlass(.capsule, chrome: true)` 包三个 `.plain` 图标，改为 `GlassEffectContainer(spacing: 6)` + 三枚原生 `.buttonStyle(.glass).controlSize(.small)` 图标按钮（排序/筛选、布局切换、清空；前两枚 `.tint(.primary)`，清空 `.tint(.red)`） | 实机截图：右上为三枚系统原生玻璃圆钮（排序/布局/红色垃圾桶），无自绘胶囊 |
| 7 | 我的收藏合集封面 | `BiliService+Account.favoriteFoldersOutcome`：`created/list-all` 无 cover 字段，新增 `favoriteFolderFirstCover(mediaID:)` 调 `/x/v3/fav/resource/list?media_id&pn=1&ps=1&platform=web&order=mtime&type=0&tid=0` 取首条 `medias[0].cover`；`FavoriteFolderCoverCache`（@MainActor 内存缓存，仅缓存成功非空）；`loadFavoriteFolderCovers` 最多 4 并发、整阶段 5 秒超时上限、空收藏夹不请求不伪造、失败保持空串不阻塞列表 | 实机截图：我的收藏 8 个合集（默认收藏夹、装修&家具、GTA、好听ing、哄UP主专用、科普、MMD 等）显示首条视频封面；私有/取不到封面的 TGT 显示占位图 |
| 8 | 全屏手势/长按 + 横转竖自动回详情并继续播放 | `FullscreenPlayerView.swift`：新增与详情页同一 `PlayerGestureCatcher` 的手势层（置于控件层之下）：单击显隐、双击左右半屏 ±15s（受 doubleTapSeekEnabled）、左右滑比例 seek（受 swipeVolumeEnabled）、上下滑调亮度并退出恢复（受 swipeBrightnessEnabled）、长按 2.5x 倍速松手恢复；使用布局 `geo.size` 兼容横屏；进入过横屏后 `geo.size` 变竖屏、或 `UIDevice.orientationDidChangeNotification` 报竖屏时 `exitFullscreenForPortrait()`：`PlayerStore.shared.fullscreenPresented = false` + `dismiss()` 只关闭覆盖层；`onDisappear` 恢复长按速度/亮度并 `exitPortrait()`；新增 `--simulate-portrait-return` 测试参数走同一 `handleViewportChange(竖屏尺寸)` 路径 | 实机：全屏横屏截图确认控件（后退15 50pt/播放78pt/前进5 50pt，间距30）；带 `--simulate-portrait-return` 运行日志 `portrait detected -> dismiss fullscreen keep playback isPlaying=true rate=1.0`，截图回到竖屏详情页、播放器时间继续前进并显示字幕/BGM，无停播；物理旋转由 XCUIDevice 在自动化环境中未稳定触发，触发源为同一 `handleViewportChange`/UIDevice 通知 |
| 9 | 视频详情简介增加 BGM | `BiliService.swift` 新增 `videoBGM(bvid:)`（实测 `/x/web-interface/view/detail/tag` 必须带 `cid` 才有 `tag_type=="bgm"`：先取 view 的 cid，再取 detail/tag，取第一条 bgm 名称；`发现《…》`→`♫ BGM：《…》`，无则 nil 静默）+ `bgmDisplayText(from:)`；`VideoDetailView.swift` 新增 `bgmText` 状态、详情任务并行加载、简介卡内显示 `♫ BGM：《Never gonna give you up》` | 实机打开 `BV1GJ411x7h7`：简介卡出现 `♫ BGM：《Never gonna give you up》`（强调色描边胶囊）；无 bgm 的视频不显示占位；校核 ego-browser 真实接口证据：带 cid 时首条 bgm 标签原文 `发现《Never gonna give you up》` |
| 10 | 点赞投币收藏分享套用 Dock 效果 | `VideoDetailView.barButton` 移除 `.liquidGlassButton`/缩放内胶囊；四项直接排列在底部唯一 `.appGlass(.capsule, chrome:true)` 玻璃条内，激活项仅图标/数字变强调色，按钮改 `PressableButtonStyle` | 实机视频详情截图：底部仅一条连续玻璃胶囊 + 四个图标/数字（赞130万/投币38.9万/收藏62.3万/分享19.5万），无大胶囊套小胶囊 |
| 11 | 评论区 UP 主昵称用 B 站粉、无 UP 标志 | `CommentsView.swift` 主楼与楼中楼两处删除 `Text("UP")`/`PillLabel("UP", symbol:)` 徽标；`comment.isUploader`/`reply.isUploader` 时昵称用 `#FB7299`（0.984,0.447,0.600），非 UP 保持 primary；等级/大会员徽标保留 | 实机评论页正常渲染普通用户主色；UP 分支代码审阅通过，未在该视频首屏抓到 UP 评论（未逐项目视 UP 评论） |
| 补充 | 播放器中间控件放大、改为后退/前进各 10 秒 | `PlayerView.swift`：后退 10s（`gobackward.10`，44pt，seek -10）/播放（60pt）/前进 10s（`goforward.10`，44pt，+10），间距 26（原 38/52/38、18）；`FullscreenPlayerView.swift`：50/78/50pt，间距 30（原 44/70/44、22），无障碍标签同步 | 实机详情与全屏截图：详情控件 ⑩/暂停/⑩ 明显放大、间距更宽；全屏横屏截图 ⑩/暂停/⑩；BGM 视频实测进度从 00:11 到 00:35 持续播放 |

### 未逐项实测 / 说明

- 全屏手势的双击/左右滑/上下滑/长按已复用详情页已验证组件并编译通过，但自动化未逐一注入触摸事件截图；横转竖真实设备方向变更在 XCUITest 中触发不稳定，已通过同一 `handleViewportChange` 竖屏路径实测关闭覆盖层 + 继续播放（日志 isPlaying=true rate=1.0，截图回到详情页继续播放）。
- 动态页掉帧未用 Instruments 录 FPS；已移除逐卡实时模糊、图片解码移出主线程、预压缩预取并发。
- 评论区 UP 昵称粉色未在真实 UP 评论上截图（首屏无 UP 评论）。
- 所有验证基于 iPhone 17 模拟器 iOS 27.3 + 已登录账号；临时构建/测试文件已清理。

## 2026-12-23 第十一批：深色选中按钮可读性 / 切换文字缩放 / 动态切换与角标修复

| 项目 | 改动文件与实现 | 实测 |
|---|---|---|
| 深色模式关注/追番/激活按钮看不清 | `Components.swift` `RestingGlassPill`：深色选中态由 accent 0.18 + tint 0.30（暗粉底 + 粉字）改为强调色饱和玻璃底 + 黑色 22% 压暗（白字对比度约 ≥4.5），Reduce Transparency 深色同样用实底；浅色保持原有浅色轻染 + 强调色文字。`FollowView.swift`（已关注/已追番、动态操作栏激活点赞/稍后再看）、`VideoDetailView.swift`（UP 关注、投币选中）、`CommentsView.swift`、`SearchView.swift`、`DynamicDetailView.swift`、`DynamicContentView.swift`（投票勾选）、`LiveRoomView.swift`、`MessagesView.swift`（ChatView 表情/发送）、`RootTabView.swift`（UserProfileView 关注）选中态文字在深色下改白色；`BangumiView.swift` 已追番按钮 tint 由固定浅色 fillColor 改为跟随深浅色的 accent.color | 深色动态页实机截图：已关注与点赞/稍后再看激活按钮为亮粉玻璃底 + 白色文字/图标，清晰可读；浅色保持粉字浅底 |
| 横向滑动/点击切换时文字缩放模糊跳变 | `Components.swift` `GlassTabButton`：去掉按 selected 的 if/else 两个 Button 分支，改为同一个 Button 身份，仅 `.tint(selected ? accent : Color.primary)` 变化；避免系统玻璃按钮重建时对标签做出现/消失缩放模糊 | 实机录屏 15fps 抽帧对比（旧版切换帧标签明显放大模糊）：新版切换帧「综合/视频/追番」位置、字重、字号全程一致，只有颜色渐变；适用于首页顶部 tabs、动态分段、详情/评论、SegmentedPills、弹幕位置 |
| 动态默认视频→手动切综合→左滑误跳追番；综合等半天不显示 | `FollowView.swift`：左滑/右滑手势以 `selectedKind` 为当前基准计算下一项（原用可能滞后的 `kind`，视频索引 1 +1 直接到追番）；`switchKind` 不再 `await prefetch(targetItems)` 阻塞，旧内容 70ms 退出后立即切换到目标分段并飞入，封面/徽标各自异步补齐 | XCUITest 设默认「视频」→ 点「综合」：160ms 截图已显示综合完整动态；再左滑：选中态 `视频=true`，追番=false（修复前会跳追番） |
| Dock 动态角标数字消不掉 | `AccountStore.swift`：新增 `seenDynamicVideoIDs`（UserDefaults `biliplus.seenDynamicVideoIDs` 持久化）；`recomputeUnseenDynamicVideoCount` 排除历史已看、本地播放进度、已看集合；`updateDynamicVideos` 裁剪已看集合到当前候选；新增 `markDynamicVideosSeen()`；`DynamicFeedStore.load` 加载/刷新/翻页后标记当前动态已看；`FollowView` `onAppear` 与 `onChange(unseenDynamicVideoCount)` 在动态页可见时标记已看；切换账号/退出清空 | 重置已看集合后启动日志 `dynamic unseen videos=4 candidates=7 watchedHistory=20 seen=0`，首页截图 Dock 动态红色角标 `4`；XCUITest 进入动态页后日志 `unseen videos=0 ... seen=7`，动态页截图角标消失；离开后仅新出现的未看视频会重新计数 |
| 发布动态图片占位框底色太浓 | `PublishDynamicView.swift`：添加图片占位框由 `GlassCardSurface` 厚玻璃底 + 强调色虚线改为极轻 `systemBackground.opacity(0.32)` 底 + `separator.opacity(0.7)` 细虚线 | 实机发布动态 Sheet 截图：占位框淡雅融入背景，不再突兀 |
| 首页右上角搜索按钮比动态页大 | `HomeView.swift` 搜索圆钮由 48×48 + 16pt 图标改为与动态页一致：15pt 图标 + 40×40 内容 + `hitArea44()` + `.appGlass(.circle, chrome: true)` | XCUITest 实测按钮 frame：首页 `{44.5, 44.5}`，动态页 `{44.5, 44.5}`，大小一致 |

## 使用约定

| 约定 | 内容 |
|---|---|
| 状态更新 | 每完成一项，先在本机模拟器按「验收方式」实测，再把状态改为已实现/接通并在验收列补「实测日期 + 证据（截图/命令输出）」 |
| 只写不读项 | 修法二选一：接通消费点并补验收，或从设置页隐藏；不得保留开关但无行为 |
| 平台限定项 | 标注桌面/Android/Linux/mpv 的上游项在 iOS 不适用，保留在表内仅作覆盖记录，不纳入 iOS 验收 |
| 证据归档 | 构建输出、模拟器截图、接口返回放 PR 描述或验收记录，不入本表 |

## 最终缺口清单

| 缺口 | 状态 | 原因 / 说明 |
|---|---|---|
| DLNA 投屏（`dlna`） | 未实现 | 仅系统 AirPlay 路由（`RoutePickerView.swift` `AVRoutePickerView`）；无 SSDP 发现 / UPnP AVTransport 实现，本机也未做 DLNA mock 设备实测；不保留入口 |
| 音乐 / 热歌榜（`music`） | 未实现 | 无 music 页面与服务；播放器「听视频」模式源码存在（`PlayerView.swift:79-80,394-405`、`PlayerStore.audioOnly`），未做点击级实测 |
| 课程 cheese / 漫画 comic（`member_cheese`、`member_comic`） | 未实现 | 无页面、无接口接入、无入口 |
| 粉丝勋章（`fans_medal`）、粉丝列表、关注列表 / 分组、黑名单、硬币记录、经验记录 | 未实现 | 无对应页面与服务；粉丝勋章需登录态，未接入直播粉丝勋章接口；ProfileView 仅消息/历史/稍后再看/收藏/我的追番/下载/设置入口 |
| 直播增强：分区（`live_area`/`live_area_detail`）、开播提醒（`live_follow`）、直播弹幕屏蔽、直播表情、SuperChat、贡献榜、舰长、清晰度切换 | 未实现 | `LiveRoomView` 仅列表/房间信息/HLS 播放/真实弹幕/聊天/关注/静音/弹幕开关/更多菜单（分享、复制链接、房间号、定时退出）；未保留假入口；发送弹幕按测试规范不实际发送 |
| 评论增强：评论搜索、发图、输入官方表情面板、楼中楼热/新排序、发评反诈 | 未实现 | 评论正文已解析并展示 B 站官方表情图片（`content.emote`），图文混排图片按宽高比自适应；输入侧仍为文本，未接入评论搜索、发图与表情面板 |
| 弹幕屏蔽 · 用户黑名单 | 部分（源码存在，未运行验证） | 已解析 protobuf field 6 `midHash` 并实现按发送者屏蔽 + `/x/dm/filter/user` 云端用户规则（CRC32 hex）；需账号实测增删与生效 |
| PiP 设置开关、缓冲/超分、全屏手势反向、双击快进时长可调、横向滑动阈值等播放器 P2 项 | 未实现 | 高能进度条、双击快退/快进、左右滑调音量、上下滑调亮度已实现并实测（见对应行）；旧的无消费属性（`fullScreenGesture`、`enableHardwareDecode` 等）已从代码与设置页移除 |
| 推荐过滤：点赞率、显示上次看到位置提示 | 未实现 | 见对应表 B 行；接口不返回可用点赞率字段；详情页相关推荐过滤已实现（`a101884`，`RecommendFilter.apply` 共用） |
| 订阅管理/详情、入站必刷、UP 空间更多 tab（专栏/音频/合集/点赞/小店/收藏/搜索）、视频笔记、番剧点评（`pgc_review`）、图片保存面板、站内好友分享、登录设备/登录记录、话题/投票发布等 | 未实现 | 见对应表 A 行，本 App 无对应页面/服务 |
| 验证说明：已关注 UP 刷新批次豁免、弹幕屏蔽同时间点前后对照（含正则）、WebDAV 公网真实服务 | 部分已验证 | 已关注 UP 豁免：`1b4634d` 模拟器（登录态） 冷启动通过（followings 86 个、exempted=1），同日复现下拉刷新 `CancellationError → followedMids=0` 缺陷；`c03d15d` 改为 Task.detached + 缓存复用 + 空结果不覆盖已有集合，匿名 iPhone 18 Pro 回归通过（未登录不请求关注列表、不崩溃），登录态下拉刷新实测 `followings cached mid=4160761 count=86` → `filter … followedMids=86 exempted=0`（该批无关注 UP 命中；冷启动 `exempted=2`），不再取消或清零。弹幕屏蔽：关键词「哈」经设置 UI 写入并经 plist 确认，`BV1WGUpzVEkW` 播放正常、屏蔽运行帧未见含「哈」弹幕且其他弹幕仍在，但缺同时间点开关前后严格对照、正则 `^哈+` 未实测，仅部分验证。WebDAV：模拟器（登录态）实测 93 项备份/恢复/清除与单斜杠路径通过；公网真实 WebDAV 服务未实测（仅 Basic 认证）。其余匿名已验：分区关键词过滤 `in=20 kept=18 droppedPartition=2`、保留刷新 `fresh=12 total=30 boundary=12`（AX 含「上次看到这里」，交界画面未在截图中目检到）；登录态亦通过分区过滤、保留刷新、设置新控件与文案修正 |

### 补充：动态页自动刷新时机（仅停留在页面时的新内容才提示刷新）

| 项目 | 实现 | 实测 |
|---|---|---|
| 从 Dock 进入动态页 / 综合·视频·追番切换自动刷新最新 | `DynamicFeedStore.refresh()` 加 `guard !isLoading` 防重入，开始时立即 `hasNewDynamics=false` 再 `load(reset:true, markSeen:true)`；`FollowView.onAppear`（`store.loaded` 时）标已看并触发 `store.refresh()`；首次加载 `.task` 完成后若页面可见同样清除提示并 `markDynamicsSeen(topID)`；`switchKind`（点击胶囊与左右滑动共用）清提示并触发 `store.refresh()`；卡片仍保留旧列表直到新数据返回，不闪空白 | XCUITest `testAutoRefreshDynamics`（先把已读基线设为过期值）：启动日志 `hasNew=true`；点 Dock 动态后 `AR1-BANNER-false`，首屏直接为最新「粗犷毛线君 · 刚刚」；点「视频」`AR2-BANNER-false`、点「追番」`AR3-BANNER-false`、右滑回「视频」`AR4-BANNER-false`；日志每次切换均出现 `[DynamicFeed] refresh triggered` 并 `markSeen` 最新 topID |
| 停留在当前页面时新内容仍显示提示 | 提示条条件仍为 `hasNewDynamics && store.loaded`，仅后台轮询（`AccountStore.refreshDynamicBadge` 首条 ID 相对已读基线变化）才置 `hasNewDynamics=true`；`onChange(unseenDynamicVideoCount)` 只清 Dock 角标已看，不清提示 | 代码路径核对；本次未在服务端制造实时新动态（未逐帧录屏提示出现），入页与切换场景均无提示残留 |


### 补充：首页顶栏中心高度对齐其他页面

| 项目 | 改动 | 实测 |
|---|---|---|
| 首页顶部 tabs + 搜索按钮一行比其他页面低 3–4pt | `HomeView.swift`：顶部 tabs 容器高度 48→46、去掉 header 多余 `.padding(.vertical, 2)`（保留 overlay `.padding(.top, 4)`）；`ProfileView.swift` 顶部按钮行补 `.padding(.top, 1)` | XCUITest 实测按钮/标签中心 Y：首页搜索 `89.0`、首页 tabs `89.17`；动态搜索 `89.0`、发布 `89.0`；稍后再看排序/布局 `89.0`；我的消息/设置由 `88.0` 调到 `89.0`。首页搜索按钮 frame `{345.75, 66.75} 44.5×44.5` 与动态页搜索 `{289.75, 66.75} 44.5×44.5` 同高同中心 |

### 第十二批：界面与交互完善、完整备份恢复、动态页性能优化（v2.0.1 之后未提交改动）

| 项目 | 改动文件与原因 | 实测 / 未验证 |
|---|---|---|
| 稍后再看右上角圆形按钮 | `LibraryViews.swift`：排序、布局、清空三枚由 `.glass + .controlSize(.small)` 改为 `PressableButtonStyle()` + `.appGlass(.circle, chrome: true)` + 44pt 命中区，清空仍红色 | XCUITest `AuditTests/testWatchLater` 截图：三枚与左上返回同为圆形玻璃 |
| 完整导入导出 + WebDAV 方式 | `WebDAVClient.swift`（`BiliBackupService`，格式 `biliplus.backup.v2`）、`CredentialStore.swift`、`SettingsStore.swift`、`AccountStore.swift`、`WebDAVSettingsView.swift`、`SettingsView.swift`、`SettingsSearch.swift`、`BiliPlusApp.swift`：本地文件与 WebDAV 共用一份含 105 项设置、自定义壁纸图片（base64，20MB 上限）、全部账号凭据与激活账号的备份；导出前明文凭据确认、导入前摘要确认；兼容旧版 `biliplus.settings.v1`；`--probe-backup`/`--probe-restore` 只读诊断 | `--probe-restore` 实测 `result=ok settings=105 accounts=1 activeMid=4160761 wallpaper=false bytes=4276`，还原后钥匙串 `signedIn=true`；带 33719B JPEG 壁纸诊断备份 49437 字节、`wallpaper=true`；WebDAV 公网上传/下载、本地分享面板与文件选择器点击闭环未实测 |
| 设置页右侧胶囊对比度 | `SettingsComponents.swift`：`PlainPickerRow` 选中值 `.secondary→.primary`，胶囊加 `.tint(.primary)` 解除根 `.tint(accent)` 染色 | 浅色黑字对白底 ≈17.96:1、深色白字对灰底 ≈8.06:1（截图采样）；深浅色设置子页截图可见 |
| 单行文字换行与按钮/tab 居中 | 21 个视图文件：正文/标题/描述左对齐换行，tab/按钮/分段主文字居中换行；剩余 9 处 `lineLimit(1)` 均为数字/弹幕/时长等必须单行项 | 代码 grep 与截图目视；未逐页在大号动态字体下验证 |
| 左缘右滑返回 + 详情/评论横滑切换 | `RootTabView.swift`（`EdgeSwipeBackRegistry` / `EdgeSwipeBackAnchor` / `.edgeSwipeBack()`）、`VideoDetailView.swift`（`DetailTabSwipeAnchor`）、`SettingsComponents.swift`、`LoginView.swift` 等：左缘 `UIScreenEdgePanGestureRecognizer(.left)` 覆盖所有 Route 推入页与设置子页；详情/评论内容区横滑切页，忽略左缘 28pt 与嵌套横向滚动；首页/动态根 tab 无上级可返回 | XCUITest `AuditTests/testDetailSwipe`：内容区左滑进评论、右滑回详情、边界不越界、播放器区横滑不切页；左缘拖动从详情返回首页；其余二级页逐页手势未注入 |
| 加载提示与控件重叠 | `PlayerView.swift`：`if !streamError, !isLoadingStream` 才显示 `customControls` | 代码核对；加载瞬间未截到慢网画面 |
| 重力回竖屏后详情页仍横屏 | `OrientationManager.swift`、`FullscreenPlayerView.swift`、`VideoDetailView.swift`：`exitPortrait()` 立即锁回竖屏并递归刷新子控制器，250ms 重试最多 10 次至 `effectiveGeometry` 竖屏；`isReturningToPortrait` 防瞬时再进全屏；`exitFullscreenForPortrait()` 先锁竖屏再 dismiss | `--screenshot-bvid BV1sFUtzoErg --screenshot-fullscreen --simulate-portrait-return` 日志 `reached landscape attempt=2 → portrait detected → dismiss fullscreen keep playback isPlaying=true rate=1.0 → reached portrait attempt=1 → portrait restored`，截图竖屏详情页播放至 02:27；物理陀螺仪未注入 |
| 固定播放器与标题栏 | `VideoDetailView.swift`：`topBar` + `playerSection`/`collapsedBar` 移出 `ScrollView` 作为固定头，`ScrollView` 只承载 tabPills 与详情/评论；沉浸背景共用无硬分割线 | XCUITest `RoundTests/testStickyPlayer`：上滑两次前后 `player-edge-to-edge` frame 恒为 `(0,118,402,226)`，滚动后截图无白条 |
| 在看人数 + 发布绝对时间 | `BiliService.swift`：`videoOnlineCount(bvid:aid:cid:)` 调 `/x/player/online/total`（ego-browser 实测 `data.total="1000+"`、`data.count="375"`），按 `bvid-cid` 缓存，失败返回 nil；`Video.swift` 新增 `publishedDateTimeText`（本地简化 `MM-dd HH:mm`）；`VideoDetailView.swift` `titleCard` 用 `FlowLayout` 展示播放量、弹幕数、`1000+`（仅数字 + person 图标）、简化发布时间，单行紧凑排布 | XCUITest `RoundTests/testDarkDetail` 日志 `ROUND-online: 1000+ 人在看`；截图单行显示 `747万 / 2642 / 1000+ / 12-18 12:00` |
| 动态页视频卡弧度、间距、标题占位 | `FollowView.swift`、`DynamicContentView.swift`：外层卡与内嵌 `originCard`/`videoRow`/`voteCard`/`liveCard`/`articleCard` 圆角统一 24pt；`dynamicCard` VStack spacing 12→14、根 VStack spacing 10→14，使内嵌卡上/左/下/右距外层卡均 14pt；`videoRow` 标题占满至右侧箭头前再换行 | 深浅色动态页截图：24pt 同心圆角、四边 14pt、标题靠右换行 |
| 深色详情页下部背景过亮 | `VideoTintSampler.swift`、`VideoDetailView.swift`：深色 `VideoAmbientBackground` 蒙层 0.45→0.82 + 自下而上黑色渐变（底部再压 0.28），`ImmersiveVideoTitleBackdrop` 深色 0.34→0.82，封面模糊叠加深色 0.45→0.10；浅色不变 | 深色 BV1sFUtzoErg 采样：标题栏 (28,30,32)，下部 (40–42,41–44,45–47)，不再发亮 |
| 动态页滑动掉帧 | `Components.swift` 新增零 `.glassEffect` 的 `ListGlassPillSurface`（静态半透明 + 微高光 + 细描边，选中态深浅色配色同 `RestingGlassPill`）；`FollowView.swift`、`DynamicContentView.swift` 把动态卡内关注按钮、四个操作胶囊、内嵌视频/投票/直播/专栏卡由 `liquidGlassButton`/`GlassCardSurface` 改为静态材质，按压仍由 `PressableButtonStyle()` 提供；逐卡 `.task` 改为只挂末尾 3 条 | 逐卡 `.glassEffect` 由最多 6 处降为 0（顶部 chrome 玻璃不动），`RemoteImageLoader`/`AuthorBadgeStore` 已后台解码且每批 4 并发；XCUITest `RoundTests/testDynamicCard` 连续 6 次上滑通过、截图正常；**未用 Instruments 量化 FPS**，流畅度改善基于逐卡实时玻璃采样清零的代码事实 |

| 补充 | 底部沉浸、紧凑音量滑块、横竖屏自动全屏、动态稍后再看可取消 | `VideoDetailView.swift`：底栏去 chrome 实底改通透玻璃、滚动内容底留白减至 34pt；进入/旋转时按设备方向自动进/退全屏横屏（`OrientationManager.exitPortrait` 仅在横屏退竖屏时置防抖标志）；`PlayerView.swift`：60pt 宽 2.5pt 细轨道 + 9pt 小圆点音量滑块；`FollowView.swift`：稍后再看改 `toggleWatchLater` 支持移出并点击即轻震动 | Debug 编译 `BUILD SUCCEEDED`；浅/深色截图底栏透出底色（深色下方 RGB≈39,40,44）；`--probe-volume` 截图确认细轨道小圆点；`--screenshot-fullscreen --simulate-portrait-return` 日志 `reached landscape → portrait detected keep playback → portrait restored`；稍后再看取消/震动未自动化注入 |

| 补充 | 底部内容穿过悬浮栏 + 音量滑块留白与 3 秒自动收起 | `VideoDetailView.swift`：ScrollView 底留白 34→4pt，内容穿过通透 `.appGlass(.capsule)` 悬浮操作栏并延伸至屏幕底边；新增 `--probe-bottom-scroll` 只读诊断；`PlayerView.swift`：`CompactVolumeSlider` 轨道 `trackWidth = width - thumbSize`、`thumbX = trackWidth * ratio`，展开时 `.padding(.leading, 8)`，`volumeSliderHideTask` 3 秒无操作自动收起、交互重置计时 | Debug 编译 `BUILD SUCCEEDED`；浅/深色 `--probe-bottom-scroll` 截图确认简介标签与相关推荐卡片在悬浮栏后及栏下方正常显示；`--probe-volume` 截图核对左侧留白，日志 `[Player] volume slider auto-hidden after 3s`，3 秒后截图确认滑块收起 |

| 补充 | 底部内容延伸至屏幕物理底边 | `VideoDetailView.swift`：根视图 `.ignoresSafeArea(.container, edges: [.top, .bottom])`、内层 ScrollView `.ignoresSafeArea(edges: .bottom)`、内容底留白 0、底部 overlay `.padding(.bottom, 8)`；滚动底锚点挂在相关推荐 LazyVGrid 上（去掉末尾 14pt VStack 间距）；`--probe-bottom-scroll` 多次滚到底 | Debug 编译 `BUILD SUCCEEDED`；浅/深色滚到底截图与 0–40pt 像素采样确认操作栏下方为相关推荐封面/文字像素（非纯沉浸底色），卡片底边到达 y≈2622px 物理底边 |

| 补充 | 顶部标题栏及状态栏实时取色高斯模糊衔接 | `VideoTintSampler.swift` `ImmersiveVideoTitleBackdrop`：优先 `topBlurImage ?? ambientBlurImage`（视频上半部分 500ms 平滑刷新）、`blur(radius: 24)`、`saturation(1.32)`；深色压暗由 0.82 降为 0.46→0.30 垂直渐变、浅色白蒙层 0.36→0.24，向下靠近播放器逐渐变浅自然衔接；`VideoAmbientBackground` 下部压暗不变 | Debug 编译 `BUILD SUCCEEDED`；浅/深色 `--screenshot-bvid BV1sFUtzoErg` 顶部裁剪图与 RGB 采样：深色状态栏/标题栏 (124–146,132–155,141–168) 彩色蓝灰、浅色 (213–236,223–245,229–255) 彩色浅蓝，标题黑/白字清晰；深色下部仍为 (41,43,47)→(33,33,38) 未发亮 |

| 补充 | 首页顶栏滚动高斯模糊沉浸 | `HomeView.swift`：新增 `scrollOffset` 与 `.onScrollGeometryChange` 同步跟踪（保留 `isScrolledAtTop` 下拉刷新判定）；顶栏 overlay 背景加 `GlassBarBackground(edge: .top, fadeRatio: 0.30)`，随 `scrollOffset` 10→40pt 渐显 0→1，静止顶部无底色材质条 | Debug 编译 `BUILD SUCCEEDED`；浅色静止 (239,239,244)→滚动 (196–214,196–213,199–216) 模糊透视，深色静止 (0,0,0)→滚动 (42–69,42–69,43–71)；顶栏中心仍 89pt、搜索 44.5pt，下拉刷新提示不与顶栏重叠 |

### 第十三批：界面/交互补齐、听视频锁与锁屏播放、动态性能（v2.0.5）

| 项目 | 改动文件与原因 | 实测 / 未验证 |
|---|---|---|
| 评论区二级评论按钮与 IP 属地 | `CommentsView.swift`：展开/收起按钮与加载态统一 96pt 定宽，二级回复补 `reply.location` 与认证图标 | 编译通过；宽度未物理点击实测 |
| 左缘右滑跟手返回、取消振动 | `RootTabView.swift` `EdgeSwipeBackRegistry` 重写：NavigationStack 二级页启用原生 `interactivePopGestureRecognizer`，sheet 自定义 pan 用 `transform` 实时跟手，删除全部 `UIImpactFeedbackGenerator`，保留单控制器单识别器防护 | 编译通过 + XCUITest 4 项回归通过；未注入真实横滑手势断言跟手位移与无振动 |
| 「我的」一页无滚动条 | `ProfileView.swift`：移除 `ScrollView`，改 `GeometryReader` 自适应间距与紧凑封面高度，保留全部入口 | 实测 `--screenshot-profile`：全部区块一页显示、无滚动条、入口齐全 |
| UP 主空间 | `RootTabView.swift`、`BiliService+Space.swift`、`Components.swift`、`AuthorBadgeStore.swift`、`SettingsPages.swift`：窄右对齐菜单（分享 UP 主/发私信/搜索 TA 的内容/非本人显示拉黑）、删「主页」tab 与设置项；认证/等级/UID/实名/粉丝勋章/充电人数与充电详情入口；`/x/v2/space` app 签名 | 实测 `--screenshot-user 946974`：认证、LV6 粉闪电、UID 946,974、粉丝勋章、2.9 万人充电、私信/关注/搜索/三 tab 全部可见，日志 `/x/v2/space code=0`；充电详情弹层、私信发送、菜单点击未物理 tap 实测 |
| 动态页认证图标与滚动性能 | `FollowView.swift`、`DynamicFeedStore.swift`、`RemoteImage.swift`：认证图标复用 `OfficialVerifyBadge`（按卡 @State 隔离避免全局字典变更触发全卡重绘）；滚动偏移从整页 @State 隔离到顶栏子视图、过滤结果缓存、徽标读取按卡隔离、图片后台 `preparingForDisplay()` 预解码并扩大缓存 | 实测 `--screenshot-follow --demo-dynamics`：认证图标显示正常；XCUITest `testDynamicCard` 通过；未用 Instruments 量化 FPS |
| 深色详情首帧底色、卡片压暗与更多菜单 | `VideoTintSampler.swift`、`VideoDetailView.swift`、`DetailGlassCard.swift`：深色初始纯黑底 + 常驻压暗、卡片深色 0.50 压暗、更多菜单顶部 3 按钮放大、清晰度会员档绘制 `VipBigBadge` | 实测 `--screenshot-dark --screenshot-video`：进入即深黑、无白闪、卡片深炭灰与背景连续 |
| 设置页细节 | `SettingsComponents.swift`：长按倍速胶囊 minWidth 88/minHeight 44；`SettingsPages.swift`：8 处输入胶囊提示文字居中、关于页显示真实 AppIcon、同步屏蔽词与智能云屏蔽等级入口；`CDNSettingsView.swift`：19 条候选改静态列表行、手动选择即时生效、自定义域名居中 | 实测 `--screenshot-settings` 正常；菜单展开、物理点击与持久化未逐项实测 |
| 空降助手默认节点 | `BiliService+SponsorBlock.swift`：默认 `https://bsb.prts.cc`（原 `https://www.bsbsb.top` 已 404） | 实测 `/api/skipSegments?videoID=BV1bY4y1v7Mb&cid=564881041` 返回真实片段；备用主节点 `https://bsb.mugendaimewtype.com` 同样可用 |
| 下载清晰度、离线弹幕与离线缓存页 | `DownloadsView.swift` `DownloadQualitySheet` 与已完成行、`DownloadManager.swift` 弹幕落盘/删除/刷新、`PlayerView.swift` 离线弹幕优先加载 | 实测 `--screenshot-downloads`：封面/标题/UP 主/时长 09:51/大小 34.2 MB/画质/更新弹幕按钮可见；真实下载完成与离线播放未实测 |
| 听视频竖屏锁、禁自动 PiP、布局与定时状态 | `OrientationManager.swift`、`SystemPlayerView.swift`、`BiliPlusApp.swift`、`PlayerStore.swift`、`AudioOnlyPlayerView.swift`：内存态 `portraitLock` 与 `autoPiPSuppressed` 由 `audioOnly.didSet` 统一 enter/restore（冷启动全恢复）；封面 80% 屏宽、信息与控件放大、底部功能按钮下移、定时退出按钮状态化 | 实测 `--screenshot-audio-only --screenshot-bvid BV1bY4y1v7Mb`：封面 80% 屏宽、信息/统计/控件一屏完整、底部无大空白；重力旋转与后台 PiP 未物理注入实测 |
| 锁屏播放 | `PlayerStore.swift`：`.playback` 音频会话、`MPNowPlayingInfoCenter`（标题/UP/专辑/进度/速率/异步封面）、`MPRemoteCommandCenter`（播放暂停/拖动/±10s/分 P 上下曲），看视频与听视频共用同一 AVPlayer | 编译通过；真机锁屏控制中心与远程命令未实测 |

### 第十四批：听视频修复、弹幕面板与「我的」页布局、包名与版本号（v0.1）

| 项目 | 改动文件与原因 | 实测 / 未验证 |
|---|---|---|
| 听视频展示简介 | `AudioOnlyPlayerView.swift`：统计卡与控件之间新增 `descriptionSection(video)`，`video.description` 非空才显示，超 60 字可展开/收起 | 实测 `--screenshot-audio-only --screenshot-bvid BV1bY4y1v7Mb`：简介卡与「展开简介」正常显示 |
| 定时退出按钮图标发光 | `AudioOnlyPlayerView.swift`：`sleepActive` 时顶部与辅助行 `moon.zzz.fill` 叠强调色 `.shadow(opacity 0.7, radius 8)` + 强调色前景，保留倒计时/「播完」文字 | 编译通过；未设置定时后实拍对照 |
| 听视频实时进度、UP 头像与真实统计 | `AudioOnlyPlayerView.swift`：`AVPlayer.addPeriodicTimeObserver(0.25s)` 驱动 `@State currentTime` 替换仅依赖 TimelineView；`.task(id: video?.id)` 在统计为 0 / 头像或简介为空时调 `BiliService.video(bvid:)` 回填 `PlayerStore.shared.current`，不重载流 | 实测 `BV1bY4y1v7Mb`：进度 `00:02 / 11:19` 实时变化，LinusTechTips 头像、点赞 4150/投币 1013/收藏 576/分享 346/评论 292 均真实显示 |
| 听视频重力横屏弹播放器、后台自动 PiP | `VideoDetailView.swift`：方向判断与 `orientationDidChangeNotification` 在 `audioOnly` 时早返回；`PlayerStore.swift`：`audioOnly.didSet` 进入时关 `fullscreenPresented` / `pipRequested`；`SystemPlayerView.swift` + `PlayerView.swift`：听视频时摘掉底层 `playerLayer.player`、停 PiP 并禁用 `canStartPictureInPictureAutomaticallyFromInline`，退出时恢复；保留 `portraitLock` 与后台通知兜底 | 编译通过 + XCUITest 4 项回归通过；重力横竖屏与后台 PiP 未物理注入实测 |
| 发弹幕取消按钮与预览区重叠 | `DanmakuComposerView.swift`：去 `NavigationStack`/toolbar/navigationTitle，改 VStack 内显式标题行（左「取消」44pt 命中区、中「发弹幕」、右等宽占位），预览区在其下方 12pt | 编译通过；未展开弹幕面板截图 |
| 「我的」页底部空白与封面过扁 | `ProfileView.swift`：按可用高度减固定区块动态分配两行封面（约 100pt，上限 118），底部留白与 Dock 对齐 | 实测 `--screenshot-profile`：两行封面舒展、无滚动条、底部无明显空白、标题不被 Dock 遮挡 |
| 包名与版本号 | `project.yml` `PRODUCT_BUNDLE_IDENTIFIER` 改 `com.byteat.biliplus.app`、`MARKETING_VERSION` 改 `0.1`、`CURRENT_PROJECT_VERSION` 改 `1`；`BiliPlus.simulator.entitlements` 同步 application-identifier 与 keychain-access-groups；`README.md` 同步 | `xcodegen generate` + Debug 模拟器编译通过；IPA Info.plist 核对见发布记录 |

### 第十五批：CDN 单列表、起播提速、弹幕分色与 App 推荐登录态参数（v0.1 build 2）

| 项目 | 改动文件与原因 | 实测 / 未验证 |
|---|---|---|
| CDN 单列表 | `CDNSettingsView.swift` 删除第二份「手动线路」列表与只读测速结果列表，合并为一份 19 条 `cdnRow`（名称/host/延迟/「最快」角标/选中对勾），点任意行即设 `cdnMode="manual"` 与 `selectedCDN`；「开始测速」更新同一列表 | 编译通过 + XCUITest 4 项回归通过；未物理点击各线路 |
| 详情页起播提速 | `PlayerView.swift` 合流 MP4 短窗口 1.5s 优先探测（复用共享 `muxedTask`）；DASH 解析后立即用主视频轨 `applyItem` 快速首帧，后台 15s/8s 尝试 `makeComposition` 成功后保留进度无缝升级带音频轨（首条硬超时 40s→15s）；`VideoDetailView.swift` 详情周边请求改 `async let` 并行 | 实测 `BV1bY4y1v7Mb`：旧版 `resolved → apply video-only` 约 48s（显示「加载超时」）；新版 `resolved 09:34:41.635 → early muxed apply 09:34:41.641`（+6ms）→ `streamAspectRatio=2.000 09:34:43.811`（+2.18s），截图确认视频与弹幕正常播放 |
| 发弹幕取消按钮玻璃胶囊 | `DanmakuComposerView.swift`：「取消」改 `.buttonStyle(.glass)` + `.buttonBorderShape(.capsule)` + `.tint(.primary)`、minHeight 44、左右 14pt 内边距，与预览区间距 12pt | 编译通过；未展开面板截图 |
| 空降助手进度条分色 | `PlaybackProgressBar.swift` 增 `sponsorSegments` 与分类固定配色（广告橙/片头蓝/片尾紫/三连绿/回顾青/闲聊黄/其它粉）；`PlayerStore.swift` 增共享 `sponsorSegments`；`PlayerView.swift` 与 `FullscreenPlayerView.swift` 两处进度条传入并在切 P / `close()` 清空 | 编译通过；未注入真实带片段视频实测着色 |
| App 推荐登录态个性化 | `BiliService+Recommend.swift` 补 `x-bili-aurora-eid` / `x-bili-aurora-zone` 空请求头，`guidance` 已登录 `"0"` / 未登录 `"1"`，保留真实 `buvid` 与 `bootstrapDevice: true` 合并 Cookie，未加 `access_key`；`[Recommend]` 日志增 `signedIn` 与首条标题 | 实测未登录态 `source=app page=1 signedIn=false items=10 first=西北有孤忠… elapsed=0.67s`，page=2 10 条 0.52s；登录态 `signedIn=true` 未实测（模拟器未登录） |

### 第十六批：未登录态胶囊与 Dock 页布局一致（v0.1 build 3）

| 项目 | 改动文件与原因 | 实测 / 未验证 |
|---|---|---|
| 登录页「取消」胶囊文字裁切 | `LoginView.swift`：toolbar 下 `.buttonStyle(.glass)` 被压成窄圆并裁切「取消」；改 `Text("取消")` + `.lineLimit(1)` + `.fixedSize(horizontal: true)` + `.padding(.horizontal, 14)` + `.frame(width: 72, height: 44)` + `.glassBadge(.capsule)` + `.buttonStyle(.plain)` + `.tint(.primary)`；`DanmakuComposerView.swift`「取消」同步改同一写法 | 实测 `--screenshot-login-qr` / `--screenshot-login-sms` 截图：「取消」完整清晰、无重叠，命中区 72×44pt |
| 未登录 Dock「动态」/「稍后再看」登录提示位置不一致 | `LibraryViews.swift` 新增共享 `SignedOutTabView(title:message:)`（34pt 大标题 + 右侧搜索玻璃圆钮 + `Spacer` + `SignInRequiredView` + `Spacer`，padding 14/4/104 + `.ignoresSafeArea(.container, edges: .bottom)` + `.toolbar(.hidden)`）；`FollowView.signedOutView` 与 `WatchLaterView`（`embeddedInTab && !isSignedIn`）共用 | XCUITest 临时用例 `SignedOutAlignTests` 断言两页「登录 / 注册」按钮中心 Y 差 < 2pt 通过；`--screenshot-follow` 截图正常；用例执行后已删除 |

### 第十七批：登录页取消胶囊去白底（v0.1 build 4）

| 项目 | 改动文件与原因 | 实测 / 未验证 |
|---|---|---|
| 登录页「取消」胶囊白底 | `LoginView.swift`、`DanmakuComposerView.swift`：「取消」由 `.glassBadge(.capsule)`（浅色叠 `Color.white.opacity(0.20)` 造成白底）改为 `.appGlass(.capsule)`（`Color.clear` + `SettingsStore.shared.currentGlass()`，无白底填充）；保留 `Text("取消")` + `.lineLimit(1)` + `.fixedSize(horizontal: true)` + 72×44pt 命中区 + `.buttonStyle(.plain)` + `.tint(.primary)` | 实测 `--screenshot-login-qr`：胶囊通透、与「扫码登录/短信登录」质感一致，文字完整清晰 |

### 第十八批：备份导入刷新、默认本地备份、下载空态居中与包名定稿（v0.1 build 5）

| 项目 | 改动文件与原因 | 实测 / 未验证 |
|---|---|---|
| 备份导入后「我的」页刷新 | `AccountStore.swift` 新增 `.biliPlusBackupDidRestore` 通知；`WebDAVSettingsView.swift` `applyPendingImport()` 在 legacy 与完整备份两条分支恢复成功后统一 `await AccountStore.shared.reloadAfterRestore()` 并 post 通知；`ProfileView.swift` 改 `.task(id: AccountStore.shared.profile.mid)` + `.onReceive` 通知触发 `reload()` | `--probe-restore` 输出 `result=ok settings=105 accounts=0`；带账号导入后「我的」页即时刷新未实测（模拟器未登录、未走导入 UI） |
| 默认备份方式本地文件 | `WebDAVSettingsView.swift` `method` 默认由 `.webdav` 改 `.local`，WebDAV 仍可切换 | 编译通过；切换与持久化未实测 |
| 下载管理空态居中 | `DownloadsView.swift`：`tasks.isEmpty` 时走 `GeometryReader` + `EmptyStateView.frame(width:height:)` 垂直居中，不进入 ScrollView | 实测 `--screenshot-downloads`：「暂无下载任务」居中、无滚动条 |
| 包名与版本号 | `project.yml` `PRODUCT_BUNDLE_IDENTIFIER` 改 `com.byteat.biliplus`、`MARKETING_VERSION 0.1`、`CURRENT_PROJECT_VERSION 5`；`BiliPlus.simulator.entitlements` 与 `README.md` 同步 | `xcodegen generate` + Release 构建，IPA Info.plist 核对见发布记录 |

### 第十九批：下载设置动态分辨率、删除我的追番、关于页真图标与网页链接统一 SafariView（v0.1 build 6）

| 项目 | 改动文件与原因 | 实测 / 未验证 |
|---|---|---|
| 下载设置动态分辨率 | `SettingsPages.swift` `DownloadSettingsView` 增 `availableQualities`，`.task` 用公开视频 `BV1bY4y1v7Mb` 的 `video` + `playStream` 取 `stream.qualities`（反映当前账号 VIP 状态）按 qn 降序作「默认下载画质」选项，VIP 档右侧 `VipBigBadge`；失败回退 720P/480P/360P；`DownloadManager.qn(for:)` 覆盖 `PlayQuality.qualityLabel` 全标签；`SettingsComponents.swift` `PlainPickerRow` 增 `badgeFor` | 编译通过；账号 VIP 档与选高画质实际下载未实测（模拟器未登录） |
| 删除「我的追番」入口 | `SettingsView.swift` 删除入口行，`SettingsSearch.swift` 删除 `followingpgc` 条目与 case；`Route.followingPGC` 与 `FollowPGCView.swift` 保留无入口 | 编译通过；设置页与设置搜索已无该入口 |
| 关于页真实 AppIcon | 复制 `AppIcon.appiconset/appicon-1024.png` → `BiliPlus/Resources/appicon-1024.png`，`project.yml` sources 加 `- path: BiliPlus/Resources; buildPhase: resources`；`AboutAppIcon.load()` 优先 `appicon-1024` 资源；`Route.about` + `--screenshot-about` 探针 | 实测 `--screenshot-about`：真实粉色电视图标显示正常，84×84 圆角 18.8pt |
| 非 B 站网页链接统一 SafariView | `SearchView.swift`、`MessagesView.swift` 始终 `safariURL = SafariURL(url:)`；`SettingsPages.swift` `AboutView` GitHub 链接改 Button + `.sheet` SafariView；删除失效 `openInBrowser` 开关与 `SettingsStore` 属性/持久化/备份键（备份键 105→104）；B 站内部路由不变 | 编译通过；全工程已无 `UIApplication.shared.open` / `Link(destination:)` 网页跳转；点击展开 SafariView 未实测 |
| README 与关于页同步 | `README.md` 与 `AboutView` 清理过时内容（HIG 引用、不支持按发送者屏蔽、粉丝勋章未实现、上次看到位置提示未实现、我的追番入口、旧备份项数、CDN 双列表等），同步新功能 | 源码与 README 逐项核对 |

### 第二十批：听视频简介限高滚动与投币图标、动态操作胶囊纯液态玻璃、动态页掉帧量化实测（v0.1 build 7）

| 项目 | 改动文件与原因 | 实测 / 未验证 |
|---|---|---|
| 听视频简介限高内滚动 | `AudioOnlyPlayerView.swift`：删 `descExpanded` 与「展开/收起简介」，简介置 `ScrollView(.vertical, showsIndicators: false)` + `.frame(maxHeight: 104)`，短简介不占多余高度，外层 `Spacer(minLength: 0)` 仍把控件推到底部 | 实跑 `--screenshot-audio-only --screenshot-bvid BV1bY4y1v7Mb`：简介卡片内滚动、无「展开简介」、一屏完整；超长简介实际拖动手势未物理注入 |
| 投币图标统一 | `AudioOnlyPlayerView.swift`：`banknote` → `bitcoinsign.circle`，与 `VideoDetailView.swift` 一致 | 实跑截图核对投币图标为圆圈 B |
| 动态操作按钮纯液态玻璃 | `FollowView.swift`：`capsuleLabel` 移除 `ListGlassPillSurface` 背景/渐变高光/`.scaleEffect(1.05)`；点赞/评论/稍后再看/分享四枚（含 `NavigationLink`、`ShareLink`）统一 `.buttonStyle(.glass)` + `.buttonBorderShape(.capsule)` + `.tint(active ? accent : .primary)`，单一 Button 身份、minHeight 44 | 实跑 `--demo-dynamics --screenshot-follow`：四枚系统玻璃胶囊外观一致、无错位白描边；顺带修复 `DynamicFeedStore` demo 分支漏 `itemsVersion += 1` 导致示例动态被过滤缓存判空 |
| 动态页滑动掉帧彻查与修复 | `FollowView.swift`：① 移除 ScrollView 上两个 SwiftUI `DragGesture`（高优先级横滑 + 同时下拉），改为 UIKit `FeedHorizontalSwipeAnchor` 挂到 UIScrollView 的 `UIPanGestureRecognizer`（仅水平占优时激活）；② 顶栏标题淡出/胶囊上移吸顶与下拉刷新改由同一协调器 `CADisplayLink` 粗粒度量化（4pt / 8pt）写入 `DynamicScrollMetrics` / `DynamicPullMetrics`，仅 `TitleFadeChrome` / `PillsLiftChrome` / `PullRefreshIndicator` 小视图订阅，卡片列表不重算；③ 恢复「标题淡出 + 胶囊上移吸顶 + 下拉刷新图标在顶栏下方空白处」既定规格 | iPhone 17 模拟器 120 张重复 DemoData 动态卡、临时 CADisplayLink 探针 420pt/s 匀速滚动 6s（剔除首 1s，探针已删）：仅换系统 `.glass` 胶囊时 52.2 FPS（p95/p99 35.78/53.13ms，>20ms 39 帧）→ 移除每帧 `headerMetrics` 写入后 56.3 → 移除 SwiftUI `DragGesture` 后 59.2 → 最终恢复顶栏动画与下拉刷新后交替 A/B 各 3 次 **59.6 / 60.0 / 59.8 FPS**（p95/p99 16.67ms，>20ms 0–2 帧），与无顶栏动画对照组（59.8 / 59.6 / 59.8）差值 ≤0.2 FPS；未做 Instruments Time Profiler 与真机物理手势量化，标「未量化真机 FPS」；下拉刷新与横滑手势未物理注入 |

### 第二十一批：动态胶囊/顶栏/下拉/横滑收口与 UP 主空间布局（v0.1 build 8）

| 项目 | 改动文件与原因 | 实测 / 未验证 |
|---|---|---|
| 动态操作胶囊缩小与右上角圆钮统一 | `FollowView.swift` `capsuleLabel` 去 `.frame(maxWidth:.infinity)` / `.frame(minHeight:44)`，改 `.padding(.horizontal,8).padding(.vertical,5).fixedSize(horizontal:true)`，按钮保留 `.buttonStyle(.glass)` + `.buttonBorderShape(.capsule)` + `.controlSize(.small)` + `.frame(minHeight:44)`；发布动态与稍后再看返回按钮 46×46→40×40 + `.hitArea44()` | 实跑 `--demo-dynamics --screenshot-follow`：胶囊视觉高约 34pt、内容自适应，搜索与发布圆钮一致；三页 frame 断言未执行 |
| 顶栏连续丝滑、下拉刷新丝滑、横滑恢复 | `FollowView.swift` 新增 `DynamicChromeRegistry` + `UIKitChromeHost`（`UIHostingController` 容器 UIView），协调器在 CADisplayLink 中连续设 `title.alpha = 1 - min(y,40)/40`、`pills.transform.y = -min(y,58)`，取消 4pt 量化；下拉连续改 `contentInset.top` + `pullChrome.alpha/transform` 居中于空白区，阈值 `window.bounds.height * 0.15`（≈131pt），松手即 `store.refresh()` 并立即隐藏提示；横滑 `gestureRecognizerShouldBegin` 放宽到 `>8pt/1.2`、`handle` `>40pt/1.2` + `|v.x|>30`；根因修复 `findScrollView` 原 `contentSize.height > bounds.height*1.5` 门槛导致正常短列表下协调器不挂载，放宽为 `> bounds.height + 20` + 0.2s 重试 | 历史 FPS 数据。注：「松手即 `store.refresh()`」在后续版本中断链（至 `8fc4f5c` `Coordinator` 从未调用 `onPullRefresh`），不能沿用；2026-12-25 已修通并合成真实触摸实测，见文末 2026-12-25 批次（该 UIKit 下拉实现已被 2026-12-25 第三批全站统一替代：下拉刷新改为与首页同一套共享 SwiftUI 实现，0.15 屏高阈值与 UIKit 下拉逻辑已删除） |
| 「已关注」去底色描边 | `FollowView.swift` `DynamicAuthorHeader` 单一 Button 身份，背景 `ListGlassPillSurface.opacity(following ? 0 : 1)`、已关注文字 `.secondary` | 已撤销（用户反馈胶囊看不见）：2026-12-25 已去掉 `.opacity(following ? 0 : 1)` 并恢复静态材质底色，浅/深截图与对比度实测见文末 2026-12-25 批次 |
| UP 主空间更多菜单位置 | `RootTabView.swift` 工具栏改系统原生 `Menu` + `.menuStyle(.borderlessButton)` + `.tint(.primary)`，删硬编码 `.padding(.top,62)` 的 `moreMenuLayer` | 实跑 `--screenshot-user 946974` 右上角按钮正常；菜单弹出未物理点击实测 |
| UP 主空间私信/关注并入头像行与长昵称跑马灯 | `RootTabView.swift` `header` 左侧头像+昵称/认证/等级/UID（`.layoutPriority(1)`），右侧私信 40×40 + `followButton`（`.fixedSize()`），删独立按钮行；新增 `MarqueeText`（`PreferenceKey` 测宽 + `TimelineView(.animation)` 30pt/s 往返滚动，Reduce Motion 停止） | 实跑 `--screenshot-user 946974`：头像/昵称/UID 与私信/关注同一行，无左侧空白；长昵称探针隔 2s 连拍确认平滑滚动、单行不换行、不与右侧按钮重叠，探针已删 |
| 充电与投稿/粉丝/关注并列 | `RootTabView.swift` `spaceInfoSection` 四项等宽 `HStack`（投稿/粉丝/关注/充电），充电 B站粉数字点击仍弹 `showChargeSheet` 走 `/x/upower/up/member/rank/v2`，删原单独充电 infoRow | 实跑 `--screenshot-user 946974`：951 投稿 / 1936万 粉丝 / 688 关注 / 2.9万 充电 四项并列 |

### 第二十二批：动态手势防误触/停播/按钮统一、UP 主空间安全边距根因修复（v0.1 build 9）

| 项目 | 改动文件与原因 | 实测 / 未验证 |
|---|---|---|
| 横滑不误触视频播放 | `FollowView.swift`：水平占优时 `pan.cancelsTouchesInView = true` 并置 `DynamicGestureGate.isHorizontalSwiping`，`feedList` 在横滑期间 `.allowsHitTesting(false)`，松手延迟 0.08s 恢复 | 编译通过；横滑手势物理注入未实测 |
| 下滑胶囊上移吸顶与下拉提示不常驻 | `FollowView.swift`：`UIKitChromeHost` 连续设置 `pills.transform.y = -min(y,58)`、`title.alpha = 1 - min(y,40)/40`；`pullChrome.alpha` 在非下拉/松手/初始化为 0，刷新期间不显示 | 实跑滚动前/中截图：标题淡出、胶囊连续上移吸顶、静止无下拉提示 |
| 追番返回停播 | `BangumiView.swift`：`BangumiDetailView.onDisappear` 调 `PlayerStore.shared.close()`（此前只有 `VideoDetailView` 有） | 编译通过；返回停播未物理实测 |
| 右上角按钮统一 | `HomeView.swift` header `.padding(.horizontal, 14)`、`FollowView.swift` 标题行 12→14、`LibraryViews.swift` 返回钮 46→40 + `.hitArea44()`、`RootTabView.swift` 更多按钮 44→40 + `.hitArea44()` | 源码一致；XCUITest 逐页 frame 断言未执行 |
| UP 主空间卡片左右安全边距根因 | UIKit 探针定位：垂直 `HostingScrollView` 宽度被头像行固有宽度撑到 422–439pt > 屏幕 402pt，SwiftUI 26 因此对整份滚动内容做负向水平补偿，抵消了所有 `.padding`/`contentMargins`/`safeAreaPadding`/`additionalSafeAreaInsets`。`RootTabView.swift` 修复：头像 64→56pt、卡片内边距 16→12pt、HStack 间距 12→10、私信 40→36pt、关注 minWidth 76→68pt、`FansMedalBadge` 仅花徽+`LVn`；`MarqueeText` 理想宽度归零（`.frame(minWidth:0, idealWidth:0, maxWidth:.infinity)`）；`SegmentedPills` 与 `header` 加 `.frame(maxWidth:.infinity)`；`--screenshot-user` 改由 `initialPath` 推入 | UIKit 探针：`HostingScrollView bounds=402 content=402 offset=0`（原 422–439）；实跑 `--screenshot-user 12394995`/`946974`：头部卡片、三 tab、视频卡片左右均有约 16pt 边距，UID 位于约 149–155pt（原 136pt），昵称/认证/勋章/私信/关注同行无重叠 |
| UP 主空间昵称列、认证描述、充电与勋章 | `RootTabView.swift` + `BiliService+Space.swift`：昵称行 `HStack(alignment:.center)` + `MarqueeText` + 认证/大会员/勋章 `.fixedSize()`；私信落在空白处中央；`official.desc` 独占整行与关注右缘对齐、不早换行；充电白色；新增 `FansMedalBadge`（花徽图案+`LVn`）置于大会员旁；删除下方粉丝勋章/认证两行；`/x/v2/space` 的 `live_fans_wearing.detail_v2` 无 `medal_pic` 字段，使用真实 `medal_name`/`level`/`medal_color` 渲染 | 实跑 `--screenshot-user 12394995`：认证描述一行完整显示、私信居中、412 充电白色、`LV8` 勋章并入昵称行、底部两行已移除 |

### 第二十三批：动态手势锚点归属根因、头像/昵称进空间、删勋章（v0.1 build 10）

| 项目 | 改动文件与原因 | 实测 / 未验证 |
|---|---|---|
| 动态手势锚点归属根因（横滑误触、胶囊上移、下拉提示常驻 4 项连带修复） | `FollowView.swift`：`FeedHorizontalSwipeAnchor` 移入动态页 `ScrollView` 内部，从锚点 `superview` 向上找第一个 `UIScrollView`，删除按 `bounds.height` 全局猜测的 `findScrollView`（此前真实使用中从首页切到动态 Tab 时会挂到首页 ScrollView，导致 `--screenshot-follow` 探针假阳性）；修复 SwiftUI 瞬时多锚点留下的重复 pan（每滚动视图仅 1 条）；`gestureRecognizerShouldBegin` 单指 pan 一律放行 + `cancelsTouchesInView=true`，`.changed` 水平占优即置 `DynamicGestureGate.isHorizontalSwiping`/`lastHorizontalSwipe`，松手延迟 0.25s 恢复；`baseTopInset = scroll.adjustedContentInset.top`（实测 62pt），`UIKitChromeHost` 容器 `clipsToBounds=false`；`chrome.pull` 在静止/松手/`updateUIView` 归零，`onAppear`/`switchKind`/下拉刷新清 `hasNewDynamics` | XCUITest 物理水平拖动：`视频` 选中 `true`、未打开视频详情；UIKit 探针：从首页切到动态 Tab 后 `contentOffset.y=80` → 标题 `alpha=0`、胶囊 `ty=-58` 吸顶，回顶恢复；静止与滚动后 `pull.alpha=0`、XCUITest `下拉刷新` `isHittable=false`；物理纵向拖动/下拉松手与真机 FPS 未量化 |
| 右上角按钮统一 | `HomeView.swift`、`FollowView.swift`：`.appGlass(.circle, chrome: true)` 移到 `.hitArea44()` 之前（此前 `.hitArea44()` 的 44×44 frame 在玻璃之前导致视觉直径 44pt 而非 40pt）；动态页标题行顶部 padding 4→3 | XCUITest frame：首页搜索 `(344,67,44,44)`、动态搜索 `(290,68,44,44)`、发布 `(344,68,44,44)`，右缘 14pt |
| 点击头像/昵称进用户空间 | `FollowView.swift` `DynamicAuthorHeader`：头像与昵称列包进 `NavigationLink(value: Route.user(Uploader(...)))` + `.buttonStyle(.plain)`，`authorMid <= 0` 不包装，右侧关注按钮独立 | XCUITest 点首条动态作者名进入空间显示 `UID 946,974` |
| 用户空间删除勋章、扩展昵称 | `RootTabView.swift`、`BiliService+Space.swift`：删 `FansMedalBadge` 及无用的勋章字段/解析，昵称 `MarqueeText` + 认证/大会员徽标向右利用释放宽度，右侧按钮组 `.fixedSize()` 不重叠，卡片左右约 16pt 边距保留 | 实跑 `--screenshot-user 946974` 与 `12394995`：无勋章、昵称与认证图标向右扩展、不与私信/关注重叠 |

### 第二十四批：顶栏统一、胶囊吸顶、横滑防误触、评论体验与深色假数据截图（v0.2 build 11）

| 项目 | 改动文件与原因 | 实测 / 未验证 |
|---|---|---|
| 四页右上角按钮统一 | `DesignSystem.swift` 新增 `TopChromeMetrics`（40pt 视觉、8pt 间距、14pt 右缘、44pt 命中）；`HomeView`、`FollowView`、`LibraryViews`（稍后再看 Menu 补 44×44 frame）、`ProfileView`（按钮 38→40、`chrome: true` 后接 `.hitArea44()`） | XCUITest frame：首页 `(344,67,44,44)` midY=89.0、右缘 14.0；动态搜索/发布间距 8.0、midY=89.0、右缘 14.0；稍后再看间距 8.0、midY=89.0；我的消息/设置间距 8.0、midY=89.0、右缘 14.0 |
| 动态顶栏胶囊下滑吸顶 | `FollowView.swift` 改为 `ScrollView` 原生 `.onScrollGeometryChange` 写 `@Observable PillsLiftState`，由 `DynamicTitleLabel` 与 `DynamicLiftedPills` 子视图驱动（规避 `dismantleUIView` 竞争导致 transform 失效） | XCUITest 物理上滑：胶囊 `minY 124 → 72`（与搜索按钮同排 `midY=89.0`），继续上滑保持吸顶，回滑到顶恢复 `124.0` |
| 横滑不误触点击/播放 | `Components.swift` 新增 `GatedRouteLink` + `Route.swift` `biliPushPath` 环境绑定 + `RootTabView` 注入 `$path`；动态视频卡/投票/评论/作者链接改 Button 显式跳转并同步校验 `gate.isHorizontalSwiping` 与 `lastHorizontalSwipe`；`DynamicImageGrid` 加同一门禁 | 历史结论。门禁窗口与触发点已更新：2026-12-25 改为单次手势锁存 + 0.4s 窗口、`shouldBegin` 不直接置位，并补周边按钮与 `pushPath==nil` 分支门禁；合成真实触摸实测（含画弧、慢滑停稳即点）见文末 2026-12-25 批次 |
| UID 无逗号 | `RootTabView.swift`、`SettingsPages.swift`、`SettingsView.swift` 统一 `Text("UID \(String(...))")`，避免 LocalizedStringKey 千分位格式化 | XCUITest 读到 `UID 12394995`（无逗号）；截图 OCR `UID 10000001` |
| 评论区头像/昵称进空间 | `CommentsView.swift` 主评论与 `replyRow` 头像+昵称包 `NavigationLink(value: Route.user(...))` `.buttonStyle(.plain)` | XCUITest 点击作者进入空间读到 `UID 23083003` |
| 稍后再看液态玻璃 toast | `Components.swift` 新增 `GlassToast`（`.glassEffect(Glass.regular, in: Capsule())` + checkmark，2s 消失，scale 0.95 + opacity 弹簧，`allowsHitTesting(false)`）；`FollowView`/`VideoCard` 去除 alert/黑底提示 | XCUITest：点稍后再看 `alertCount=0`，toast 出现 |
| 动态四胶囊等宽与点赞持久化 | `FollowView.swift` 四枚同 `HStack(spacing:8)` 均 `.frame(maxWidth:.infinity)`；已赞 ID 持久化 UserDefaults `biliplus.likedDynamicIDs`，乐观更新 `heart.fill` + accent tint（与稍后再看激活同款）失败回滚 | XCUITest 四枚宽度 `[81.67, 81.33, 81.67, 81.33]`（最大差 0.33pt）、间距全 8.0pt；预置已赞启动后 `isSelected=true`；真实账号接口点赞未实测 |
| 评论更多面板不遮播放器 | `CommentsView.swift` 改底部 `.sheet(item:)` + `.presentationDetents([.height(300)])` 液态玻璃面板（`confirmationDialog` 在 iOS 26 实测居中仍压播放器，故改用底部 sheet） | XCUITest：面板按钮 minY 620–752，播放器底约 333，不遮挡 |
| 评论真实 emoji 与输入框高度 | `BiliService.swift` 新增 `replyEmotes()` 拉 `/x/emote/user/panel/web`；`CommentsView` 表情栏按钮显示 `EmoteButtonImage` 真图 + `CommentRichText` 草稿预览；写评论面板改 `fullScreenCover` + 透明背景 + 键盘 frame 监听，`TextEditor` 44pt→110pt 内只向上增高，`Send` 固定 64×44 | XCUITest：按钮内 `[doge]` 文本数为 0、像素含 17/21 色彩分箱；键盘弹出时 input 与 Send 同 y=447 同高 44pt，输入 4 行后 input 变为 y=381 高 110pt，Send 仍 y=447（delta=0） |
| GitHub 深色截图（假数据） | `DemoData.swift` 新增 `isScreenshotDemoMode`（`--demo-screenshots`）及 `screenshotProfile`/`screenshotVideos`/`screenshotHistory`/`screenshotDynamics`；`ProfileView`/`WatchLaterView`/`FollowView`/`HomeView`/`SettingsView`/`DynamicFeedStore` 接入仅展示层钩子（不碰凭据）；5 张深色 PNG 存 `docs/screenshots/` 并挂 README | 卸载旧实例清空钥匙串后全新安装实跑截图，macOS Vision OCR 逐张核对仅含虚构昵称与假标题、`UID 10000001` 无逗号；截图展示层用 `--demo-screenshots` 本地假徽标不请求真实用户名片 |

## 2026-12-25 稍后再看失败保留与动态胶囊/确认弹层/横滑门禁/下拉刷新修复

验证环境：Xcode 27.3（27C47）本地 `xcodegen generate` + `xcodebuild` Debug（`iphonesimulator`，ad-hoc 签名，`-derivedDataPath .build/DerivedData`）** BUILD SUCCEEDED **，修改的 5 个 Swift 文件无编译 warning；安装到已启动的 iPhone 17 模拟器（`3E3CAE8F-D565-42A6-97D2-5C2256CAFFE4`，iOS 27.3）。测试用仓库外临时 `VerifyHarness`（`~/.dsh/bot/workspace/verify/UITest`）注入 `XCSynthesizedEventRecord` 合成触摸轨迹执行 XCUITest，测完已删除临时测试文件与 ObjC 桥接文件并恢复原 harness 工程，BiliPlus 仓库未新增测试 target。模拟器当前未登录（钥匙串无登录凭据），涉及账号真实接口的项见各行未验证说明。截图与日志保存在仓库外本地目录 `~/.dsh/bot/workspace/verify/fix-evidence/`（`final-shots/` 与各测试日志，未提交进 git）。

| 项目 | 改动文件与原因 | 实测验证与未验证边界 |
|---|---|---|
| 稍后再看下拉失败不再清空列表 | `BiliService+Account.swift` `WatchLaterPage` 增加 `var failed: Bool = false`；`watchLaterPage` 保留签名→未签名接口回退，两次均失败（含 HTTP 412/5xx 重试耗尽、网络错误、非 0 code、`data`/`list` 解码为空）及取消（`Task.isCancelled` / `CancellationError`）均返回 `failed=true` 并写 `NSLog`，取消不再伪装成空列表成功。`LibraryViews.swift` `WatchLaterView` 加 `loadGeneration`、`initialLoadFailed`、`loadErrorToast`：`load(reset:)` 在 reset 时递增代次，`load(reset:false)` 同时守卫 `!isLoading`，`defer` 只在代次未变时复位加载标志；响应回来后先判 `!Task.isCancelled && generation == loadGeneration && requestedKeyword == keyword`，再判 `result.failed`；失败时不写 `videos/page/hasMore`、弹非阻塞 `.glassToast`，仅 `videos.isEmpty` 时置 `initialLoadFailed=true` 显示「稍后再看加载失败」与「重试」按钮（identifier `watchlater-retry`），成功才清除该状态并更新分页。`FollowView.loadWatchLaterSeed` 遇到 `result.failed` 记日志并停止继续翻页 | 模拟器 Debug 构建通过；`--demo-screenshots --screenshot-watchlater` 渲染正常（`watchlater-demo-light.png`）。失败不覆盖逻辑已按源码分支核对（`result.failed` 分支在 `page`/`hasMore`/`videos` 赋值之前 `return`），签名/未签名回退与取消分支代码核对一致。未验证：当前模拟器未登录，真实登录账号下拉遇到 412/断网时保留旧列表的线上实测、以及刷新与加载更多并发竞态的运行时实测未做 |
| 「已关注」胶囊恢复可见底色与可读文字 | `FollowView.swift` 删除 `.opacity(following ? 0 : 1)`，继续用静态 `ListGlassPillSurface`（未改成 `.glassEffect`）；文字色为 `colorScheme == .dark ? Color.white : SettingsStore.shared.accent.color`（深色已关注与未关注 `+ 关注` 均为白字，避免未关注深色 accent 色对比度掉到约 4.0:1；浅色为 accent 字）；补 `.accessibilityIdentifier("dyn-follow-\(mid)")`，保留 44pt 命中高与 `PressableButtonStyle`。`Components.swift` `ListGlassPillSurface` 新增带默认值的 `tintAlpha: CGFloat = 0.14` 与 `lightLift: CGFloat = 0`（浅色选中底可先铺白提亮再轻染 accent，Reduce Transparency 浅色分支同样使用 `tintAlpha` 与 `lightLift`，RT 深色选中改为 accent 实底 + 黑 22% 压暗）；关注胶囊传 `tintAlpha: 0.08, lightLift: 0.85` 使浅底比灰卡片更亮、accent 文字对比度达标，另一调用点投票选项在非 Reduce Transparency 下用默认值外观不变（RT+深色下同样走 accent 实底+黑压暗，投票文字为 `.primary` 可读） | XCUITest（`--demo-dynamics --demo-screenshots --screenshot-follow`）浅/深均通过：按钮 label `已关注`、frame `64×44pt`（高 44pt）。最终二进制截图采样：浅色胶囊底 `(246,233,236)` vs accent 笔画核心色 `(194,34,65)` 对比度 **4.94:1**（卡片底 `(222,222,227)` 比胶囊底暗）；深色胶囊底 `(168,46,70)` vs 白字 `(255,255,255)` 对比度 **6.68:1**（胶囊底 vs 卡片底 `(30,30,30)` 对比度 2.50:1）；深色未关注 `+ 关注` 在收口后二进制复测为纯白字（底 `(45,45,45)` vs 笔画核心 `(255,255,255)` 对比度 **13.77:1**，截图 `capsule-unfollowed-dark.png`）。截图 `capsule-follow-light.png` / `capsule-follow-dark.png`（及局部裁剪 `capsule-crop-light/dark.png`）。未验证：Reduce Transparency / Increase Contrast 系统开关组合未开启逐项截图实测（对应源码分支已核对） |
| 关注/取消关注改底部原生 sheet | `FollowView.swift` `.confirmationDialog` 改为 `.sheet(item: $followConfirmation)`（`PendingFollow: Identifiable`，`let id = UUID()` 默认排除于成员初始化器之外）；内容用 `NavigationStack` + inline 标题「取消关注这个 UP 主？」/「关注这个 UP 主？」+ 含 `pending.author` 的说明 + 两枚 `.buttonStyle(.glass)` 胶囊按钮（确认按钮按 `willFollow` 设 `nil`/`.destructive` role，标识 `follow-confirm-action`；「再想想」`.tint(.primary)`，标识 `follow-confirm-cancel`）+ `.presentationDetents([.height(270)])` + `.presentationDragIndicator(.visible)`。`applyFollowDecision(_ pending:)` 直接接收该次 `pending`（先关 sheet 再执行，不依赖后续状态变化），保留未登录提示与 `followBusy` 防重入；按钮动作与 `onFollowTap` 均加 `gestureGate.tapBlocked` 守卫 | XCUITest 浅/深点击「已关注」均弹出底部 sheet 并通过断言：标题存在、确认按钮 label `取消关注`、取消按钮 label `再想想`，点「再想想」后 sheet 关闭。取消按钮 frame `(27.2, 733.8, 347.6, 44.5)`，`midY / 屏高 = 0.865`（874pt 屏底部区域，非居中浮层）。先点首卡星野（mid 9000001）再点第二张卡阿澈（9000002），说明文案分别只含「星野」「阿澈」，未串 mid。截图 `follow-sheet-light.png` / `follow-sheet-dark.png` / `follow-sheet-second-author.png`，Vision OCR 读到标题、说明、「取消关注」「再想想」完整文本。未验证：确认按钮真实调接口关注/取关未执行（未登录态测试只点「再想想」取消分支，未发送写请求） |
| 动态页横滑门禁锁存与全点击入口拦截 | `FollowView.swift` `Coordinator` 加单次手势锁存 `gestureHadHorizontal` 与 `horizontalResetToken`：`.began` 重置锁存并递增 token；`.began/.changed` 满足横向位移（`abs(x)>10 && abs(x)>abs(y)*1.2`）或横向速度（`abs(vx)>120 && abs(vx)>abs(vy)*1.5`）即锁存，锁存后本次手势不再因纵向分量清回 false；`gestureRecognizerShouldBegin` 不再对所有单指 pan 直接置 `isHorizontalSwiping=true`；`.ended/.cancelled` 若曾横向占优刷新 `lastHorizontalSwipe` 并在 0.4s 后才清 `isHorizontalSwiping`（token 校验防旧计时器清掉新手势），`syncScroll(forceRelease:)` 只在 `.ended` 传 true。`Components.swift` `DynamicGestureGate` 加 `tapBlocked`（`isHorizontalSwiping || 距 lastHorizontalSwipe <0.4s`），`GatedRouteLink.blockedBySwipe()` 统一用它，`pushPath == nil` 的 `NavigationLink` 分支补 `.disabled(gate?.isHorizontalSwiping ?? false)`；移除 `feedList` `.allowsHitTesting` 里的 `Date()` 时间窗（只留 `!gestureGate.isHorizontalSwiping`）。`DynamicContentView.swift` `originCard` 的 `DynamicImageGrid` 补传 `gestureGate`，图片点击守卫改用 `gate.tapBlocked`。`FollowView` 点赞、稍后再看、关注按钮回调首行加 `guard !gestureGate.tapBlocked`，`ShareLink` 加 `.allowsHitTesting(!gestureGate.isHorizontalSwiping)` | 仓库外 XCUITest 合成真实触摸（`synthesizeWithError:` 同步完成整条轨迹，无 `.tap()` 等待）全部通过：①综合分段右滑 140pt（`target==current` 边界不切换内容）终点落视频卡未进详情；②先横滑 170pt 再向下画弧回到起点附近松手（净位移 dx=4.0、dy=38.0，终点纵向占优）落在视频卡上未进详情；③慢滑 1.0s + 原地停 1.2s 后松手，立即合成点击视频卡（点击完成距松手 0.288s <0.4s）被拦截未进详情，冷却 0.7s 后正常点击成功进入详情（`detail-top-title` 出现，截图 `gate-normal-tap-opens-detail.png`）；④横滑终点落「已关注」与「点赞」胶囊均未弹确认、未出现未登录点赞 toast；⑤纯纵向滚动后点击「已关注」正常弹出 sheet（`sheetShown=true`，门禁未误伤纵向手势后的点击）。未验证：`GatedRouteLink` 在 `biliPushPath == nil` 时的 `NavigationLink` 分支未单独搭环境点击实测（正常 `RootTabView` 均注入 `$path` 走 Button 分支）；分享 `ShareLink` 仅靠响应式 `allowsHitTesting` 拦截未单独统计误开分享面板次数（已含在整体 gate 窗口核对内） |
| 动态下拉阈值提示「松手刷新」与 busy 玻璃 toast | `FollowView.swift` 新增 `@Observable DynamicPullHintState`（只在跨阈值时翻转 `readyToRefresh`，不逐帧重算 SwiftUI body），`UIKitChromeHost` 内图标按状态旋转 180°、文案在「下拉刷新」/「松手刷新」间切换。`Coordinator.syncScroll` 改为 `!forceRelease && verticalPull && y < -2` 分支优先下拉展示，`forceRelease` 松手分支用 `let shouldRefresh = pullOffset >= threshold && forceRelease` 消费一次 `pullOffset` 并立即清零、复位 `readyToRefresh` 与提示 alpha/transform，随后调 `onPullRefresh()`（KVO 后续回调因 `pullOffset` 已为 0 不会重复触发；`cancelled` 传 `forceRelease: false` 不触发刷新）；阈值保持 `window.bounds.height * 0.15`（iPhone 17 上约 131pt）。`onPullRefresh` 闭包用 `guard !isPullRefreshing` 防重入并置锁，`Task` 内 `defer { isPullRefreshing = false }` 包住 `await store.refresh()`，`feed.onDisappear` 也复位 `isPullRefreshing`。`Components.swift` 新增独立 `.glassBusyToast(isPresented:text:bottomPadding:)`：`ProgressView`（small）+ `Text`，`.glassEffect(Glass.regular, in: Capsule())`、`allowsHitTesting(false)`、identifier `glass-toast`、Reduce Motion 分支动画，严格由外部 `isPresented` 显隐（无定时器，`onChange` 双向处理），`onDisappear` 清空内部 `shown` | 干净构建 XCUITest 合成下拉实测（位移用首卡按钮 `frame.minY` 差值实测）：①未达阈值（下拉位移约 51.7pt）按住时提示显示「下拉刷新」（`松手刷新` AX 不存在），截图 OCR 读出 `↓下拉刷新`（`pull-below-threshold-light-holding.png`），松手后无 busy toast、无刷新触发日志；②达阈值（位移约 195.7pt）浅/深按住时 `松手刷新=true` 且 `下拉刷新=false`，截图 OCR 分别读出 `↑ 松手刷新` 与 `↑松手刷新`（`pull-ready-light-holding.png` / `pull-ready-dark-holding.png`），松手后提示收起；模拟器日志中两次达阈值松手各产生恰好 1 条 `[DynamicFeed] pull-to-refresh release threshold reached` 和 1 条 `[DynamicFeed] refresh triggered`（间隔约 45ms，KVO 未重复触发）。③临时 3s 延迟探针构建（仅在 `onPullRefresh` 里按启动参数 `--probe-pull-delay` 休眠 3s，验证后已从源码移除、grep 计数为 0 并重编干净包复测）：浅/深 busy toast 均出现且截图 OCR 读出「正在刷新」（`busy-toast-light.png` / `busy-toast-dark.png`），toast frame `102×34.3pt` 位于 y≈648.7pt，与首卡点赞按钮（y≈413pt）不相交也不与底部 Dock 重叠；浅色从松手起算在 2.3s 时仍存在（未被 2s 自动关闭计时器关掉）、总可见时长约 3.46s（请求完成后立即消失），连续第二次下拉再次弹出并按时消失；深色同样完成出现与消失断言。未验证：真实登录态网络慢响应/接口失败（`store.loadFailed`）下 toast 时长未做线上实测（以受控 3s 延迟验证了外部布尔生命周期）；首页自绘下拉与其余原生 `.refreshable` 页面按该批次范围未改动（稍后再看后来已于下方第二批改为自绘菊花居中提示）；已知低概率边界：若触发下拉时 `DynamicFeedStore.refresh()` 因 `isLoading` 已在跑而立即返回，`isPullRefreshing` 会随 `defer` 立即复位，busy toast 一闪而过（该实现已被 2026-12-25 第三批全站统一替代：0.15 屏高阈值、「松手刷新」文案、底部 busy 玻璃 toast 与 DynamicPullHintState/UIKitChromeHost 下拉逻辑均已删除，改为首页同款阻尼下拉 + 顶栏下内联提示 + 内联「正在刷新…」） |

## 2026-12-25 第二批：稍后再看菊花居中 / 竖屏内嵌视频卡越界 / 追番横滑门禁

基线：`0f6438f`（`0.2.1 (12)`），本次不改 `project.yml`、不打包 IPA、不发 Release。开工前仓库 `git status` 干净。

验证环境：Xcode 27.3 本地 `xcodegen generate` + 模拟器 Debug 构建（ad-hoc 签名，`-derivedDataPath .build/DerivedData`），最终干净包 ** BUILD SUCCEEDED **，本次修改的 5 个 Swift 文件编译 0 warning；安装到已启动的 iPhone 17 模拟器（`3E3CAE8F-D565-42A6-97D2-5C2256CAFFE4`，iOS 27.3），核对已装 App 二进制与构建产物 SHA-256 完全一致（本节返工后最终干净包 SHA-256 为 `cc361ab7a5ce8b385bb4f3dcce33008de1ad3671083bc7731eff45b5ae83f05e`，干净包 4 项复测均直接在该最终二进制上运行通过）。模拟器当前未登录，涉及真实账号接口的验证边界见各行。

测试方法与探针清理：外部 `VerifyHarness`（`~/.dsh/bot/workspace/verify/UITest`）临时加入 `XCSynthesizedEventRecord` + `synthesizeWithError:` 触摸合成桥接与测试用例执行（测试源码与桥接文件全部在仓库外）。测试期临时探针（初版带 `FIX2-PROBE` 标记、返工后带 `RWK2-PROBE` 标记）只注入离线测试封面图到内存缓存、demo 分支测试动态/追番数据与稍后再看 `load` 的人为刷新延迟；初版纯青色块不能区分裁切与等比缩放，返工已改用上下纯红/纯蓝、中部绿底带左右品红/青侧条的特征色带图验证。全部测试结束后：`RemoteImage.swift` 与 `DynamicFeedStore.swift` 已 `git checkout` 还原，`LibraryViews.swift` 探针行全删，全源码 grep `FIX2-PROBE` / `RWK2-PROBE` / `probe-pull-delay` 计数为 **0**；随后重编干净包、安装并核对二进制 SHA-256 一致，在最终干净二进制上复跑关键断言（4 用例全部 passed，日志 `rework-clean-4tests-passed.log`，其中横屏布局与菊花两项亦含初版干净复测对应记录）。外部 `VerifyHarness` 已删除临时测试源与桥接并重新 `xcodegen generate` 恢复原工程（`BiliPlusUITests/` 恢复原有 5 个测试文件），本次临时 `.xcresult` 与临时日志已清理。截图与完整日志保存在仓库外 `~/.dsh/bot/workspace/verify/fix2-evidence/`（未提交进 git）。追番门禁一行门禁代码本轮返工未改，沿用初版探针包 2 项门禁 passed 结果。

| 项目 | 改动文件与原因 | 实测验证与未验证边界 |
|---|---|---|
| 稍后再看下拉菊花居中与高对比可见性 | `LibraryViews.swift` `WatchLaterView` 去掉原生 `.refreshable`，自绘 `WatchLaterPullIndicator`：`ProgressView().progressViewStyle(.circular).controlSize(.regular).tint(Color.primary)`（实测浅底深辐条、深底亮辐条，无浅色底托小方块），`allowsHitTesting(false)`，identifier `watchlater-pull-spinner`。垂直与水平中点不再靠固定偏移估算：通过 `.onGeometryChange` 在 `.global` 屏幕坐标系实测 `topBar` 底边（`topBarBottomGlobal`）与内容 VStack 顶部（`firstContentTopGlobal`，在 `.padding(.top, ...)` 之前测量），菊花用 `.position` 直接落在 `((topBarBottom + firstContentTop) / 2, 列表宽中心)`；下拉阈值 64pt 的 pan 状态 30Hz 轮询、松手只触发一次、`load(reset:)` 的 `failed`/代次/取消保留旧列表逻辑全部不变；松手刷新期间顶留白额外保持 `holdExtra = 56pt`（≥56pt），`if visible` 条件渲染保证隐藏时彻底离开 AX 树 | 探针包（2.5s 受控刷新延迟）浅/深 4 阶段 frame 与像素均通过：①下拉按住：菊花 AX `20×20`，中心 `midX=201.00`（对屏宽/列表中心 201.0 误差 **0.00pt**），`midY` 对 `(顶栏底 111.25 + 首卡顶)/2` 中点误差 **-1.46pt**（浅/深一致），上下不相交；②松手刷新保持留白：菊花仍在 AX，`midXErr=0.00pt`，`midYErr=-1.62pt`，与顶栏和首卡零相交；③像素辐条对比度（相对菊花旁空白背景）：浅/深四张图对比度 ≥3:1 的辐条像素分别为 **394 / 419（浅）与 424 / 536（深）个**，最大对比度 **10.68–14.88:1**，证明辐条清晰可见而非浅色小方块；④日志 `refresh-start`/`refresh-done` 每个测试进程各恰好 1 次，未达阈值松手无触发且菊花消失。最终干净包（无探针，`rework-clean-4tests-passed.log`）：浅/深菊花中心 `midXErr=0.00pt`、`midYErr=-1.625pt`、不相交、松手后与未达阈值松手后均从 AX 消失；干净包截图实测 CR≥3 辐条像素 **400（浅）/ 424（深）**，最大对比度 10.68 / 12.29:1。截图 `wl-spinner-pulling-light/dark.png`、`wl-spinner-refreshing-light/dark.png`（探针包）与 `clean-wl-spinner-pulling-light/dark.png`（最终干净包）。未验证：真实登录账号线上慢接口/失败保留列表的运行时网络测试未做（未登录模拟器，`load` 内 `failed` 逻辑源码未动）（该专用 30Hz Timer 菊花实现已被 2026-12-25 第三批全站统一替代：WatchLaterPullAnchor/WatchLaterPullIndicator/WatchLaterPullState/PullMetrics 整套删除，改为与首页同一套共享下拉机制；`load` 内 `failed`/代次/取消保留旧列表逻辑未变） |
| 动态页竖屏 9:16 内嵌视频卡等比缩放与边缘渐变 | 按用户定稿口径（覆盖初版 scaledToFill 裁切写法）：竖屏不改变卡片大小，缩略图缩放完整显示、左右空白填相近渐变。`DynamicContentView.swift` 新增私有 `DynamicVideoThumb` 供 `videoRow` 使用（`originCard` 转发原视频卡同样调 `videoRow` 自动复用）：外框固定 `112×68pt`、圆角 6、外层裁剪。当 `image.size.height > image.size.width` 时，底层铺满封面左右边缘（24×32 缩略位图采样左 3 列与右 3 列均色，mid 取左右均值，`LinearGradient` 起止过渡色 `.leading → .trailing`）渐变，前景 `Image.resizable().scaledToFit()` 在 `112×68` 内居中完整显示；采样在后台线程计算一次并缓存在静态 `NSCache` 与视图 `@State`（body 不遍历像素）。`height <= width` 横屏/方图及未加载占位继续用原 `CoverImage`（其他页面 `CoverImage` 外观未改）。时长角标与 `WatchProgressBar` 统一放外层最上层 `.overlay`（`CoverImage` 内不再重复传 progress） | 测试图用程序生成 540×960 **特征色带图**（非纯色块：上 1/4 纯红 `(255,0,0)`、中 1/2 绿 `(0,230,0)` 且左右各约 12% 侧条分别为品红 `(225,0,160)`/青 `(0,195,230)`、下 1/4 纯蓝 `(0,0,255)`），通过临时预置图片缓存渲染 `scaledToFit` 路径（探针验完已删除并 grep 为 0）。浅/深像素断言全部通过：①顶部纯红 `(255,0,0)` 与底部纯蓝 `(0,0,255)` 同时在 68pt 框内可见（中心列采样顶 `(255,0,0)`、中 `(0,230,0)`、底 `(0,0,255)`），未裁上下；②红色带实测前景宽 **38.00pt**（9:16 理论 `38.25pt`，误差 0.25pt ≤2pt），左右留白各 **37.00pt / 37.00pt** 对称居中（理论约 36.9pt）；③左侧渐变带从外到内像素 `(173,7,144)→(163,25,148)→(151,35,152)`、右侧 `(70,93,177)→(84,86,174)→(96,77,171)`（非纯黑、非纯白、非封面纯红铺满，且横向渐变过渡衔接封面），与中间前景边界清晰；④右下角时长 `00:41` 白色可读像素约 163 个。外框 AX `tf=(34, 298.33, 112, 68)` 精确 `112×68`，内嵌卡高 `84pt` 与横屏卡 `84pt` 完全一致，与作者 header 和四枚操作胶囊零相交；横屏卡缩略图 `112×68` 铺满不变。最终干净包横屏布局复测 `112×68`、`84pt` 通过（干净包截图与日志 `rework-clean-4tests-passed.log`）。截图 `portrait-fit-light.png` / `portrait-fit-dark.png`（探针包）。未验证：真实登录态线上 9:16 用户封面（如笔记本画面）的图片网络拉取未测（用同一 `RemoteImageLoader` + `UIImage` 渲染路径的离线特征色带图实测） |
| 追番分段横滑误触（动态卡 + 已订阅兜底卡） | 根因：`FollowView.bangumiFallbackList` 直接用裸 `NavigationLink(value: Route.bangumi(...))`，无 `gestureGate`；兜底行 `CoverImage` 也没有外层固定框裁剪。改为 `GatedRouteLink(route: Route.bangumi(...), gate: gestureGate)`（`GatedButtonStyle` 默认即 `PressableButtonStyle()`，保留原 `follow-bangumi-fallback-\(id)` 标识与样式），封面改固定 `118×70` 外层裁剪容器。`FollowPGCView.swift` 的番剧网格裸 `NavigationLink` 同步改走 `GatedRouteLink`（与全局 `biliPushPath` 一致）。上一轮 0.4s 冷却、`gestureHadHorizontal` 单次锁存、`@Observable` `allowsHitTesting` 恢复逻辑全部未改 | 真实合成触摸（`synthesizeWithError:`）：①追番分段内嵌视频动态卡（`--fix2-probe-bangumi-items` 注入 `kind == .bangumi` 且含视频卡的动态）：画弧横滑终点落视频卡未进视频详情，慢滑 1.0s+停 1.2s 松手即点未进详情，冷却 0.8s 后正常点击进入视频详情（`detail-top-title` 出现）并返回成功，纯纵向滚动后点击正常进详情；②追番兜底列表（`--fix2-probe-bangumi-fallback` 注入 2 条兜底数据）：右边界左滑落兜底卡与慢滑停稳松手即点均未进入番剧详情（`navigationBars.buttons == 0` 且 `pgc-player-edge-to-edge` 不存在），冷却 0.8s 后正常点击进入番剧详情（导航栏出现，截图 `bangumi-fallback-cooldown-entered.png`）并成功返回，纯纵向滚动后点击正常进入。上述 2 项门禁测试在探针包全部 passed；门禁协调器代码未因后续清理探针变动。未验证：`FollowPGCView` 独立页（「我的→我的追番」二级页）改走 `GatedRouteLink` 后未单独注入点击实测（该页自身无横滑切换手势，`gate` 默认 nil 走原有 `PressableButtonStyle`）；真实登录账号追番动态与番剧详情网络加载未测（模拟器未登录，进入详情以页面容器与导航栏为断言） |

### 发版 `0.2.2 (13)` 收口补充

发版前按校核复审建议补两处极小收口：`DynamicVideoThumb` 后台边缘色采样返回后增加 `guard !Task.isCancelled` 防取消窗口内旧色覆盖；缩略图几何 AX 标记（`dyn-video-thumb-box-`）包入 `#if DEBUG`，仅 Debug 测试构建保留，Release 包与 VoiceOver 不再出现该测试节点。版本号随 `project.yml` 更新为 `0.2.2 (13)`。收口后重新执行本地 Xcode 构建（模拟器 Debug + 真机 Release 未签名 IPA），并在新 Debug 二进制上复跑 `testCleanLandLight` 与 `testCleanWLLight`（均通过，`dyn-video-thumb-box-` 在 Debug 存在、在 Release 二进制字符串表中不存在）。

## 2026-12-25 第三批：全站下拉刷新统一为首页机制（动态页提示零重叠）

基线：`b9dfe9a`（`Release 0.2.2 (13)`），本批次未改 `project.yml`、未构建 IPA/Release、未 push。开工前仓库 `git status` 干净。

验证环境：Xcode 27.3 本地 `xcodegen generate` + 模拟器 Debug 构建（ad-hoc 签名，`-derivedDataPath .build/DerivedData`），最终干净包 ** BUILD SUCCEEDED **，本次修改的 Swift 文件编译 0 warning；安装到已启动的 iPhone 17 模拟器（`3E3CAE8F-D565-42A6-97D2-5C2256CAFFE4`，iOS 27.3）。触摸注入沿用仓库外 `VerifyHarness`（`~/.dsh/bot/workspace/verify/UITest`）的 `XCSynthesizedEventRecord` + `synthesizeWithError:` 真实合成触摸。测试期临时探针（均带 `FIX3-PROBE` 标记）：共享 modifier 内按 `--fix3-probe-pull-delay` 注入 2.5s 刷新延迟、各页刷新闭包 NSLog、FollowPGC/FavoriteVideos 的临时探针路由与 `--fix3-probe-offline` 跳过网络加载（避免无登录态下接口加载转圈让 XCUITest 等待 app idle 过久）、`--fix3-probe-new-pill` 注入新动态胶囊。验证完毕后全部探针已从源码删除，全源码 grep `FIX3-PROBE` / `fix3-probe` 计数为 **0**，重编干净包并安装复测。外部 `VerifyHarness` 的临时测试源（`Fix3Tests.swift`、`Fix3PagesTests.swift`、`CleanPagesTests.swift`）与桥接（`TouchSynth.h/.m`）已删除并重新 `xcodegen generate` 恢复原工程与原有 5 个测试文件；本次临时 `.xcresult` 与日志已清理。截图与日志保存在仓库外 `~/.dsh/bot/workspace/verify/fix3-evidence/`（未提交进 git）。证据归档说明：`probe-favorites-history-messages.log` 是早期一次因 app idle 等待超时导致 charge/favvideos/followpgc 失败的旧运行，已被后续 `probe-charge-followpgc-favvideos.log`（3 项 passed）替代，现文件名已改为 `probe-favorites-history-messages.failed-old.log`；`category`、`userprofile` 有干净包 below/above 通过证据（`clean-13tests-passed.log`）与模拟器刷新日志，但 refreshing 阶段 frame 未单独归档；其余页面三阶段探针均已通过并归档。

| 项目 | 改动文件与原因 | 实测验证与未验证边界 |
|---|---|---|
| 共享首页下拉机制 | 新增 `BiliPlus/Views/PullToRefresh.swift`：`@Observable PullRefreshState`、`PullRefreshHint`、`PullRefreshPlacement`（`.headerOverlay` / `.safeAreaTop`）、`PullToRefreshModifier` 与 `.pullToRefresh(state:placement:onScrollOffset:onRefresh:)`。手势与首页原实现逐参数一致：`.simultaneousGesture(DragGesture(minimumDistance: 24))`、纵向主导 `h > abs(w)*1.5`、`isScrolledAtTop` 锁存 `pullEligible/pullRejected`、阻尼 `pullDistance = min(h*0.5, 72)`、松手触发条件 `pullDistance >= 44 \|\| h >= 100`、触发前清零并 `guard !isPullRefreshing` 防重入、`Task` 执行 `onRefresh` 后复位。提示行 `PullRefreshHint`：刷新中 `ProgressView().controlSize(.small)`、否则 `arrow.down`（达阈值旋转 180°）；文案「下拉刷新 / 松开刷新 / 正在刷新…」`.caption2.secondary`；行高 `isPullRefreshing ? 30 : min(pullDistance*0.5, 30)`、`.clipped()`、`MotionToken.fade` 动画（`accessibilityReduceMotion` 时无动画）；AX 标识 `pull-refresh-hint` / `pull-refresh-hint-text`（容器 `.accessibilityElement(children: .contain)` 不覆盖子标识）。内容让位 `contentInset = isPullRefreshing ? 30 : pullDistance*0.5`；`safeAreaExtraInset = max(0, contentInset - hintRowHeight)` 供 `.safeAreaTop` 页面补足到与首页同款位移。`onScrollGeometryChange` 统一更新 `isScrolledAtTop` 并回调 `onScrollOffset`；`onDisappear` 复位全部下拉/刷新状态 | 探针包（2.5s 延迟）与干净包均实测：共享提示行与状态驱动正常；触发计数见各页行。未验证：Reduce Motion / Reduce Transparency / Increase Contrast 系统开关未逐项截图；真机物理触摸未测（模拟器合成触摸） |
| 首页 / 动态 / 稍后再看切到共享实现 | `HomeView.swift`：删除本地 pullDistance/isPullRefreshing/isScrolledAtTop/pullEligible/pullRejected 与本地 DragGesture/onScrollGeometryChange，改用 `pullState` + `.pullToRefresh(state:placement: .headerOverlay, onScrollOffset: { scrollOffset = $0 })`，内容顶 `64 + pullState.contentInset`，overlay VStack 中用共享 `PullRefreshHint`；补 `home-fixed-header` AX 标识（`.accessibilityElement(children: .contain)`）。`FollowView.swift`：删除 `DynamicChromeRegistry`、`UIKitChromeHost`、`DynamicPullHintState` 与 `FeedHorizontalSwipeAnchor` 中全部 pullOffset/baseTopInset/onPullRefresh/chrome.pull KVO 逻辑；`FeedHorizontalSwipeAnchor` 只保留横滑切分段与 `gestureGate` 单次锁存/0.4s 冷却（`gestureHadHorizontal`、`.began` 清 `isHorizontalSwiping` 等原样保留）；`pillsLiftState` 标题/胶囊上移逻辑保留并通过共享 `onScrollOffset` 更新；内容顶 `headerHeight + 6 + pullExtraTopInset`（`max(contentInset, belowHeaderRowsHeight - 6 + 4)` 兼顾「有新动态」胶囊共存）；overlay VStack(spacing: 8) 依次放 `fixedHeader`、共享 `PullRefreshHint`、新动态胶囊；`.onDisappear` 仅复位 `isOnScreen`（下拉状态由共享 modifier 复位）。`LibraryViews.swift` `WatchLaterView`：删除 `PullMetrics`、`WatchLaterPullState`、`WatchLaterPullIndicator`、`WatchLaterPullAnchor` 及所有 onGeometryChange/overlay 定位代码，改用 `pullState` + `.pullToRefresh(state:placement: .headerOverlay)`，顶栏 overlay 改为 VStack(spacing: 8) 内放 `topBar` 与共享 `PullRefreshHint`，内容顶 `70 + pullState.contentInset`；`load(reset:)` 内 `failed`/代次/取消保留旧列表逻辑一行未动。`Components.swift` 删除无调用方的 `glassBusyToast` | **动态页（浅/深）**：探针包 `Fix3Tests` 8 项全过。三阶段 frame（浅/深一致，单位 pt）：`follow-fixed-header` 底 158.0；①按住未达阈值：提示文字 `下拉刷新`，提示行 `(171.33, 190.83, 60.67, 13.33)`，首卡顶 235.42，顶间距 **32.83**、底间距 **31.25**；②按住达阈值：`松开刷新`，提示行 `(171.33, 198.33, 60.67, 13.33)`，首卡顶 294.08，顶间距 **40.33**、底间距 **82.42**；③刷新中：`正在刷新…`，提示行 `(164.67, 198.0, 72.67, 14.0)`，首卡顶 223.75，顶间距 **40.33**、底间距 **12.08**；三阶段水平居中误差 ≤0.67pt、均无 `glass-toast`。未达阈值松手不触发（日志无 refresh）、提示收起、首卡回到 187.75；达阈值松手后刷新中提示变内联菊花+「正在刷新…」、完成后消失、首卡回 187.75；连续第二次下拉可再触发并收起（每轮日志恰好 1 次 `follow-refresh`）；`--fix3-probe-new-pill` 共存：胶囊 `(124.67, 228.0, 152.67, 30.0)`，提示行 `198.33..211.67`，首卡顶 332.08，三者零重叠；非顶部下拉 `atTop=false eligible=false rejected=false` 未触发；横滑切「视频」成功且画弧落视频卡不误进详情、冷却后正常点击可进；干净包 5 项关键用例（below 浅/深、nontop、横滑切分段+门禁、连续两次）全过。**首页（浅/深）**：探针包 `testHomeLight`/`testHomeDark` 与干净包 `testHomeClean` 全过；`home-fixed-header` 底 111.0；below 顶/底间距 9.83/32.17，above 17.33/88.67，refreshing 17.0/14.0，水平误差 ≤0.67pt，三阶段无底部 toast；日志每进程恰好 1 次 `home-refresh`。**稍后再看（浅/深）**：探针包 `testWatchLaterLight`/`testWatchLaterDark` 与干净包 `testWatchLaterClean` 全过；`watchlater-topbar` 底 111.25；below 顶/底间距 17.58/34.17，above 25.08/90.67，refreshing 24.75/16.0，水平误差 ≤0.67pt；日志每进程恰好 1 次 `watchlater-refresh`；未达阈值松手不触发、刷新完成提示收起。截图 `probe-follow-*.png`、`probe-home-*.png`、`probe-watchlater-*.png`、`clean-clean-home-*.png`、`clean-clean-watchlater-*.png`、`clean-follow-*.png`。未验证：真实登录账号动态流接口慢响应/失败与真实网络下拉刷新时长未做线上实测（用受控 2.5s 延迟验证刷新中状态；demo 模式验证触发与收起）；`pillsLiftState` 上移在横滑/下拉测试中保持正常（未单独量化位移数值） |
| 8 处原生 `.refreshable` 全站替换 | `CategoryView.swift` `CategoryDetailView`、`FollowPGCView.swift` `FollowPGCView`、`LibraryViews.swift` `FavoritesView` 与 `FavoriteVideosView`、`MessagesView.swift` `MessagesView`（保留 `await load()` 后 `await AccountStore.shared.refreshUnreadCounts()` 两步顺序）、`ProfileView.swift` `HistoryView`（`AccountStore.shared.refreshHistory()`）、`RootTabView.swift` `UserProfileView`（保留按 `tab` 分支：uploads→`load(reset: true)`、dynamics→`loadDynamics(reset: true)`、favorites→`loadFavorites()`）与 `UserProfileView.chargeDetailSheet`（`loadChargeRank()`）全部去掉 `.refreshable`，改用共享 `.pullToRefresh(state:...)`。系统导航栏与弹层页用 `.safeAreaTop`：共享 modifier 以 `.safeAreaInset(edge: .top, spacing: 0)` 把 `PullRefreshHint` 钉在导航栏/弹层标题栏下方，并加 `.padding(.top, 4)` 保证提示（含小行高时被裁剪的文字）严格在安全区下方；页面内容顶 padding 加 `pullState.safeAreaExtraInset`（使总让位等于首页同款 `contentInset`）；条件分支页用 `Group` 包住并统一加该 padding。`FollowPGCView` 网格仍走 `GatedRouteLink`。`chargeDetailSheet` 额外改动：原 `List`（UICollectionView 自带回弹）会吞掉共享 `DragGesture` 的 translation（实测 onChanged 只有约 12–15pt、无法达到阈值），改为 `ScrollView + VStack(spacing: 0)` 玻璃分组卡片（保留「充电榜 · N 人」标题与头像/昵称/天数行），并加 `.interactiveDismissDisabled(true)` 防止 sheet 拖拽手势抢走下拉（关闭走右上角「完成」） | **系统导航栏代表页（探针包 2.5s 延迟 + 干净包即时刷新）**：`CategoryDetailView`（真实接口数据）：nav 底 116.0，below 顶/底间距 **2.96/9.12**，above **12.0/18.0**，refreshing **12.0/18.0**，水平误差 ≤0.67pt，三阶段无 busy toast，每进程 1 次 `category-refresh`；`UserProfileView`（真实接口 `--screenshot-user 946974`，导航栏+搜索栏底 170.0，首内容 `UID 946974`）：below **2.96/59.96**，above **12.0/68.83**，refreshing **12.0/68.83**，每进程 1 次 `userprofile-refresh`；`FollowPGCView`（探针路由 + 离线空态）：nav 底 116.0，below **2.96/7.12**，above **12.0/16.0**，refreshing **12.0/16.0**，每进程 1 次 `followpgc-refresh`；`FavoriteVideosView`（探针路由 + 离线空态）：nav 底 116.0，below **2.96/147.46**，above **12.0/156.33**，refreshing **12.0/156.33**，每进程 1 次 `favvideos-refresh`；`HistoryView` / `FavoritesView` / `MessagesView`（未登录态）：nav 底 116.0，below 顶距 2.96、底距 160.79–180.79，above 顶距 12.0、底距 169.67–189.67，refreshing 同 above，每进程各恰好 1 次对应 refresh 日志。**充电详情弹层（真实接口数据）**：sheet 导航栏「充电详情」下方独立占位，below 顶/底间距 **1.75/5.63**，above **10.55/14.44**，refreshing **11.52/12.80**，水平误差 ≤0.64pt，每进程 1 次 `charge-refresh`；干净包 below/above 均通过并正常收起。**干净包 `CleanPagesTests` 8 页（home、watchlater、category、history、favorites、messages、userprofile、charge）与 `Fix3Tests` 5 项合计 13 tests / 0 failures。** 截图 `probe-category-*.png`、`probe-userprofile-*.png`、`probe-charge-*.png`、`probe-followpgc-*.png`、`probe-favvideos-*.png`、`probe-history-*.png`、`probe-favorites-*.png`、`probe-messages-*.png` 及 `clean-clean-*.png`。**未验证/已知边界**：模拟器未登录，`HistoryView`/`FavoritesView`/`MessagesView`/`FavoriteVideosView`/`FollowPGCView` 仅在未登录或离线空态验证了提示布局、手势与触发日志，未验证登录态真实数据加载与刷新；`FollowPGCView` 与 `FavoriteVideosView` 的干净包未用 XCUITest 复跑（无登录态时真实接口加载的持续 `ProgressView` 使 XCUITest 等待 app idle 过久），这两页在探针包用 `--fix3-probe-offline` 验证，探针删除后逻辑不变；充电弹层由 `List` 改为 `ScrollView + LazyVStack` 并禁用交互式下滑关闭，视觉样式与可滚动性按截图与实测确认，但与原系统 List 的分隔/内边距样式略有差异；真实设备物理触摸与 Reduce Motion/Reduce Transparency/Increase Contrast 开关未逐项实测 |

### 发版 `0.2.3 (14)` 收口补充

发版前按校核复审建议补两处状态边界：`PullRefreshState` 增加 `refreshGeneration` 代次，切走页面 `reset()` 递增代次使在途旧刷新 Task 返回后不再误清新一轮的 `isPullRefreshing`；`reset()` 不再把 `isScrolledAtTop` 强制复位为 true，保留当前顶部判定。版本号随 `project.yml` 更新为 `0.2.3 (14)`。收口后重新执行本地 Xcode 构建（模拟器 Debug + 真机 Release 未签名 IPA），并在新 Debug 二进制上 `test-without-building` 复跑 5 项用例全部通过（`pre-release-retest.log`）。充电详情弹层保留 `.interactiveDismissDisabled(true)`（下拉刷新不与 sheet 拖拽关闭冲突，关闭走右上角「完成」）。


## 2026-12-26 本轮 12 项修复：全屏弹幕/更多面板、字幕设置、稍后再看同步、相关推荐流式加载、私信与设置项（未发版）

基线：`19437f5`（Release 0.2.3 (14)）。本轮只改代码与文档，不改 `project.yml`、不构建 IPA、不 push、不发 Release；待独立验收通过后由管理员安排发版。仓库根目录当前没有 `AGENTS.md`，开工读取的是 `docs/PILIPLUS_PARITY.md` 与 `liquid-glass-guide/SKILL.md`。

验证环境：Xcode 27.3（27C47）本地 `xcodebuild -project BiliPlus.xcodeproj -scheme BiliPlus -configuration Debug -destination 'platform=iOS Simulator,id=3E3CAE8F-D565-42A6-97D2-5C2256CAFFE4' -derivedDataPath /tmp/biliplus-dd build` → **BUILD SUCCEEDED**；iPhone 17 模拟器（iOS 27.3，402×874pt，未登录）安装实跑。交互验证沿用仓库外临时 `VerifyHarness`（`~/.dsh/bot/workspace/verify/UITest`，新增 `Round7Tests.swift`，未进仓库），XCTest 真实点击/滑动并导出截图到 `/tmp/bp-r7*`、`/tmp/bp-shots/`（均为本地临时文件）。模拟器未登录：真实账号的稍后再看、字幕轨道、私信会话与大会员状态未在本次实跑，逐项标注。

| # | 项目 | 改动文件与规格 | 实测 / 未验证 |
|---|---|---|---|
| 1 | 全屏横屏播放显示弹幕 | `PlayerStore.swift` 新增 `danmakuItems`、`danmakuTime`（切换视频/分 P、`close()` 清空）；`PlayerView.swift` 删除本地 `danmakuItems/danmakuTime`，周期观察者（30Hz，AVPlayer 时间）写入 `PlayerStore.shared.danmakuTime`，弹幕加载/离线缓存/发弹幕追加均写 `PlayerStore.shared.danmakuItems`；`FullscreenPlayerView.swift` 在系统播放器之上叠 `DanmakuOverlay(items: PlayerStore.shared.danmakuItems, time: PlayerStore.shared.danmakuTime)`，手势层仍在弹幕层之上 | 实测 `--screenshot-bvid BV1xx411c7mD --screenshot-fullscreen`：日志 `[Danmaku] loaded cid=62131 count=1648`，横屏 2622×1206 截图中滚动/顶部弹幕可见；全屏继续播放时弹幕随 AVPlayer 时间推进。暂停/拖动后弹幕静止与同步沿用 `DanmakuOverlay` 原有时钟语义，本轮未单独物理注入验证 |
| 2 | 全屏横屏更多面板不超出屏幕 | `FullscreenPlayerView.swift` `fullscreenMoreMenu(maxHeight:)` 改为 `ScrollView` + 内容高度测量（`FullscreenMoreMenuHeightKey`）：面板宽 248pt 不变，高度 = `min(内容实测高度, 可用高度 − 66 − 8)`；`GeometryReader` 提供当前安全区可用高度，`.scrollBounceBehavior(.basedOnSize)`，内容少时贴合内容 | 实测 iPhone 17 横屏：默认展开面板顶边距约 7pt、底边在底部进度条上方；面板内上滑后「音质、自动（最高）」露出，面板仍完整在屏内；未做 4.7 寸等更小横屏的实机核对 |
| 3 | 更多设置弹出框增加字幕设置 | `PlayerView.swift` 字幕任务键 `subtitleTaskKey = cid-enabled-trackID`，始终拉轨道列表、开启时下载所选轨道正文并写 `PlayerStore.shared.subtitleLines`；`VideoDetailView.swift` 更多面板在「弹幕设置」后新增「字幕设置」行（右侧摘要：关 / 开 / 当前轨道名，chevron，identifier `more-row-subtitle`）；`FullscreenPlayerView.swift` 原字幕开关改为「字幕设置」入口（detail 显示开关/轨道摘要，identifier `fullscreen-more-subtitle`）；`SubtitleOverlay.swift` 新增 `SubtitleSettingsSheet`：显示字幕开关、字幕轨道单选（自动优先中文 + 各轨道，AI 字幕标注「AI 生成」）、字号 12–28pt 步进 1 | 实测：详情页更多面板截图可见「字幕设置 开 ›」；全屏更多面板点按后打开「字幕设置」sheet（截图见 `/tmp/bp-r7c/`）。模拟器未登录时 `/x/player/wbi/v2` 返回 `tracks=0`，sheet 显示「该视频暂无可用字幕轨道」；真实账号有字幕轨道时的轨道切换与画面字幕渲染未实测 |
| 4 | 更多面板稍后再看状态同步 | `PlayerStore.swift` 新增 `@MainActor @Observable WatchLaterStore.shared`：按账号 mid 分桶字典 `membership[mid][key]` 存储；`state(aid:bvid:)` 只读、不修改任何 observable 状态（可在视图 body 安全调用），未登录/未查询/查询失败返回 nil；`setKnown/refresh/add/remove/toggle` 是唯一写入点。`refresh` 调 `BiliService.watchLaterContains`；`BiliService+Account.swift` 新增 `watchLaterContains`：逐页读 `/x/v2/history/toview/web`（每页 20，最多 100 页 = 2000 条），命中 aid 或 bvid 即 true，确认翻完为 false，未登录/接口失败/超过 2000 条返回 nil 并写日志。`add` 与 `toggle` 在状态为 nil 时先 `refresh`，仍为 nil 则返回「暂时无法确认稍后再看状态，请稍后重试」且不调用加入/移出接口，避免重复加入；已知在库时 `add` 直接返回「已在稍后再看」。`VideoDetailView.swift` 删除本地 `inWatchLater`，更多面板快捷项改用 store 的 `toggle`，页面 `.task(id: "aid-bvid")` 调 `refresh`；`PlayerView.swift` 顶部菜单同改 store 并在进入时 refresh；`VideoCard.addToWatchLater`、`LibraryViews` 删除、`FollowView` 动态稍后再看成功后同步 `setKnown` | 代码路径与编译通过；模拟器未登录，真实账号的初始在库状态回填、加入/移出后跨菜单同步未实跑（需登录态验收）。200 条上限已提高到 2000 条，超限时返回 nil 并由 store 拒绝盲加 |
| 5 | 长按视频卡片「屏蔽 UP 主」置底 | `VideoCard.swift` `.contextMenu` 顺序改为：删除当前视频/添加到稍后再看 → 分享 → AI 总结 → 复制 BV 号 → 屏蔽 UP 主（`role: .destructive`，最下）；确认弹层文案不变 | 源码顺序核对；长按菜单弹出与末项位置未物理注入实测 |
| 6 | 视频详情页推荐视频快到底自动流式加载 | `VideoDetailView.swift`：`related` 为已展示列表，新增 `relatedPool`（首屏未展示余量）、`relatedSeenIDs`（只含当前视频 + 已展示 id）、`relatedExemptMids`、`isLoadingMoreRelated`、`relatedExhausted`。首屏过滤后取前 8 展示、其余入池；`relatedExhausted` 初始恒为 false（不按 `relatedPool.isEmpty` 提前判定，余量 ≤8 甚至为 0 时末尾卡片仍会走种子拉取）；网格每张卡 `.task(id:)` 调 `loadMoreRelatedIfNeeded(after:)`，距末尾 4 条内触发，每次追加 8 条并带动画；本地池用完后以 `related.last` 的 aid 再请求 `/x/web-interface/archive/related`，应用同一 `RecommendFilter`、按 id 去重，过滤后为空保留原列表；只有追加结果为空时才置 `relatedExhausted = true`，入口 `guard !relatedExhausted` 保证结束态不再请求；底部显示加载中「正在加载更多推荐…」或结束「没有更多推荐了」 | 实测日志（BV1xx411c7mD）：`[Related] initial total=40 shown=8 pending=32` → `appended=8 total=16` → `24` → `32` → `40` → `fetch seedAid=95990510 returned=40 usable=40` → `total=48` → `56` → `64` → `72`；截图可见滚动后网格新增推荐卡。小余量边界用临时模拟构建实测（测后已还原源码并重编最终包）：`initial total=40 shown=8 pending=0` → `fetch seedAid=112907392189671 returned=0 usable=0` → `exhausted total=8`，之后继续上滑 4 次无新的 fetch/exhausted 日志。过滤后整个列表为空的分支未用真实数据触发 |
| 7 | 私信页底部透背景、系统提示行居中且胶囊更浅 | `Message.swift` `IMMessage` 增 `isSystemTip`；`BiliService+IM.swift` `isIMSystemTip(msgType:senderUID:text:)`：msg_type 18/10、senderUID 0，或正文含「对方关注或回复你之前 / 对方主动回复或关注你前 / 你只能发送1条文字消息 / 你只能发送一条文字消息」之一即系统提示。`MessagesView.swift` `ChatView`：系统提示改用居中 `Text(.caption)` + 全宽居中容器，文字 `Color.primary.opacity(0.75)`（浅色约 9:1、深色约 10.5:1，替代仅 3.11:1 的 secondary），胶囊填充为 `Color.primary.opacity(浅色 0.05 / 深色 0.08)` + `separator` 0.55 细描边（Reduce Transparency 回退 `secondarySystemGroupedBackground`），不再走聊天气泡的深玻璃；根 `VStack` 铺 `WallpaperBackground()`（含底部安全区），输入栏移除 `.background(.bar)` 实底 | 实测 `--screenshot-chat 946974 --screenshot-chat-demo`（仅 Debug 截图用固定样例，不联网）：浅色胶囊填充 (227,227,232)、文字实测 (57,57,58)，WCAG 对比度 **9.02:1**；深色填充 (20,20,20)、文字 (196,196,196)，**10.56:1**；胶囊带水平中心 x=602.5px（屏幕中心 603px），底部输入栏下方像素 (239,239,244) = 页面背景，无黑带。真实账号私信会话、平台实际返回的 msg_type 与长文本多行换行未实测 |
| 8 | 用户主页分享按钮图标视觉居中 | `RootTabView.swift` 本人空间头部分享按钮：`square.and.arrow.up` 16pt semibold 在 36pt 圆形玻璃内实测墨迹中心比圆心高约 0.8pt、偏右约 0.3pt（3× 截图 180×180pt 区域：圆心 (95,95)，墨迹中心 (96,92.5)），加 `.offset(x: -0.5, y: 1)` 光学补偿 | 实测 `--screenshot-self-space`（仅截图探针把示例 mid 视作本人以显示分享按钮）：偏移后墨迹中心 (94,95.5)，与圆心偏差 ≤1px@3x；放大截图视觉居中。真实登录态本人空间未走查 |
| 9 | 「我的」与设置页非大会员不再显示大会员 | 根因：nav 判定 `vipStatus == 1 OR vipType > 0`，实测日志中非会员账号 `vipStatus=0, vipType=1` 被判为大会员。`BiliService+Account.swift` `fetchProfile` 改为 `(vipStatus ?? 0) == 1 OR (vip?.status ?? 0) == 1`，不再用 `vipType`；同步收紧 `BiliService+Space.swift`（`memberProfile` 名片与空间详情、`userBadgeWithOfficial`）、`BiliService+IM.swift` `userBadge`、`Models/Comment.swift` 评论会员标识为只认 `status == 1`。上游 PiliPlus `lib/utils/accounts.dart` 同为 `vipStatus == 1`。`ProfileView` 与 `SettingsView` 的 `LevelBadge(isVip:)` 读取修正后的 `profile.isVip`，非会员不再渲染 `VipBigBadge` | 代码与日志字段对照；模拟器未登录无法实跑真实账号的「我的」/设置页；`--demo-screenshots` 假数据仍为 isVip=true（仅商店截图用），不影响真实账号 |
| 10 | 设置项选择弹窗：对勾在文字后、宽度收紧；选择胶囊降高、文字右移、提示符不贴边 | `SettingsComponents.swift` `PlainPickerRow`：系统 `Menu` 在 iOS 27 仍把对勾画在文字前且弹窗约 248pt 宽、右侧大片留白，改为胶囊按钮 + `.popover(attachmentAnchor: .point(.bottomTrailing), arrowEdge: .top)` + `.presentationCompactAdaptation(.popover)`；弹窗内每行 `[选项文字][会员「大」徽标（如有）][选中对勾（强调色，在文字之后）]`，`fixedSize(horizontal: true)` 让宽度随最长选项收紧，行高 38pt、无选中底色。选择胶囊：字号 15pt、上下内边距 6pt（视觉高约 30pt，原 44pt），左右内边距 18/11pt（原各 14pt，文字右移 4pt、提示符右缘内收 3pt），`chevron.up.chevron.down` 9pt、间距 5pt，`minimumScaleFactor(0.75)` 单行缩放，外层 44pt 命中区保留 | XCUITest 真实点按并截图：下载设置画质弹窗约 159pt 宽（原系统菜单约 248pt），选中项「1080P 高码率 [大] ✓」对勾在文字与徽标之后；首页「推荐来源」弹窗约 105pt 宽，选中项「App 推荐 ✓」；胶囊高度由 44pt 降到约 30pt、长标签「1080P 高码率 [大]」不溢出。深色模式与 Dynamic Type 大字号下未单独实测 |
| 11 | 下载管理空态横向与整屏纵向居中 | `DownloadsView.swift`：根因是 `GeometryReader` 默认把子视图放在左上角，原 `.frame(width: geo.width - 48, height: geo.height)` 整体左偏 24pt 且只按安全区居中；改为 `EmptyStateView.frame(width: max(geo.width - 48, 0)).frame(width: geo.width, height: geo.height, alignment: .center)`，并给 `GeometryReader` 加 `.ignoresSafeArea()`，以整屏（含导航栏下方与底部安全区）为基准居中 | 实测 `--screenshot-downloads`：空态图标/标题/说明水平中心在屏幕中线（1206px 宽截图中心 603px），内容块纵向中心约 y=1319px、屏幕中心 1311px（偏差约 2.7pt） |
| 12 | 下载设置「默认下载画质」胶囊不显示内容 | 根因：`DownloadSettingsView` 选项来自 `playStream.support_formats.new_description`（如「720P 准高清」），旧保存值是不带后缀的「720P」，`options.first { value == selection }` 匹配不到 → 空字符串；同时 `RootTabView` 按 label 匹配 qn 也会失配。`SettingsPages.swift`：`qualityOptions` 加载前回退 1080P/720P/480P/360P，且把当前保存值不在选项时补入列表；加载完成后若保存值仍不在真实名称里，按 `BiliService.qualityLabel(qn)` 反查规范 qn（127/126/125/120/116/112/80/74/64/32/16/6）并对齐到接口返回的同 qn 名称写回 `downloadQuality`。`SettingsComponents.swift` `PlainPickerRow.selectedLabel` 匹配不到时回显原值，任何选择行不再出现空胶囊 | 实测 `--screenshot-download-settings`：旧值「720P」自动迁移为接口真实名称「720P 准高清」并显示在胶囊中；模拟器截图可见结果。未登录模拟器上公开视频返回含 VIP 档的 6 档清晰度（4K 超高清/1080P 高码率/1080P 高清/720P 准高清/480P 标清/360P 流畅）；VIP 档真实下载未实测 |

### 本轮新增截图探针（全部包在 `#if DEBUG` 内，Release 不编译/不解析）

| 探针 | 作用 |
|---|---|
| `--screenshot-download-settings` | `RootTabView` 直接推入 设置 → 下载设置，用于核对胶囊与选择弹窗 |
| `--screenshot-home-settings` | 直接推入 设置 → 首页与推荐，用于核对多项选择胶囊 |
| `--screenshot-chat <talkerID>` + `--screenshot-chat-demo` | 仅 Debug：推入 `Route.chat(IMSession)` 并用固定三条样例（一条系统提示 + 对方气泡 + 己方气泡）展示私信排版，不联网、不读写真实消息；`loadDemoMessages` 整体包在 `#if DEBUG`，Release 的 `isDemoScreenshot` 恒为 false |
| `--screenshot-self-space` | 仅 Debug：把 mid 10000001 视作本人空间以显示本人头部「分享空间」圆钮，核对图标光学居中；Release 的 `isSelf` 只认真实账号 mid |

### 本轮已知边界

- 未发版：版本号仍为 `project.yml` 的 `0.2.3 (14)`；未构建 Release/IPA、未 push、未改 README。
- 模拟器未登录，四项依赖真实账号的实跑留待校核在有登录态的模拟器/真机验收：#4 稍后再看真实同步、#3 真实字幕轨道渲染、#7 真实私信系统提示与底部壁纸、#9 真实非会员账号徽标。
- #10 自绘 popover 在 Reduce Transparency / Increase Contrast / 深色 / 大字号下的回退未逐项截图核对；系统 popover 自带箭头锚定在胶囊右下角，若后续视觉验收希望无箭头气泡可再替换为自绘 overlay。


### 验收收尾小修（2026-12-26，校核意见）

| 项 | 改动与结果 | 验证 |
|---|---|---|
| #7 提示文字对比度 | `MessagesView.swift` `systemTip` 文字由 `.secondary` 改为 `Color.primary.opacity(0.75)`；胶囊填充、居中、底部壁纸透出均未改动 | 最终 Debug 包截图实测：浅色对比度 3.11:1 → **9.02:1**，深色 **10.56:1**；胶囊中心 x=602.5px（屏幕中心 603px），底部像素 (239,239,244) 仍为页面背景 |
| #6 小余量边界与结束态 | `VideoDetailView.swift` 首屏后 `relatedExhausted = false`，不因 `relatedPool.isEmpty` 提前结束；仅当追加结果为空时置 true，入口 guard 阻止后续请求 | 临时模拟构建（测后已还原并重编）：`pending=0` 时仍触发 `fetch seedAid=… returned=0 usable=0` → `exhausted total=8`，之后继续上滑 4 次无新 fetch/exhausted 日志 |
| #4 状态 getter 与 200 条上限 | `WatchLaterStore` 改按账号 mid 分桶字典，`state()` 纯读取不再改 observable 状态；写入只在 `setKnown/refresh/add/remove/toggle`；`watchLaterContains` 上限 10 页 → 100 页（2000 条）；状态 nil 时 `add/toggle` 返回失败提示，不调用加入/移出接口 | 代码核对 + Debug/Release 构建通过；真实账号同步仍需登录态验收 |
| 测试探针收口 | 本轮新增 `--screenshot-chat-demo`、`--screenshot-self-space`、`--screenshot-download-settings`、`--screenshot-home-settings` 全部包入 `#if DEBUG`；聊天样例注入函数整体仅在 Debug 编译 | Release 模拟器构建 **BUILD SUCCEEDED**；Release 二进制 `strings` 对四个参数命中均为 0，Debug 均为 1 |
| 构建 | Debug（iPhone 17 模拟器）与 Release（iphonesimulator，`CODE_SIGNING_ALLOWED=NO`）均 **BUILD SUCCEEDED**；未改版本号、未构建 IPA、未 push、未发版 | 最终 Debug 构建/安装后 `BiliPlus.debug.dylib` SHA-256 前缀 `6435b913e6d140d2` 一致；证据同步在 `~/.dsh/bot/workspace/verify/r7-evidence/`（含 `followup-evidence.txt`、两次构建日志） |

收尾后仍待登录态/真机补测：#3 真实字幕轨道、#4 真实稍后再看同步、#7 真实私信系统提示与自定义壁纸、#9 真实非会员账号徽标；#10 深色/大字号/增强对比回退未逐项截图。仍不建议直接发版，待校核复核收尾项并补测后再做 Release/发版确认。

## 2026-12-26 进度条画面预览（seek preview，未发版）

基线：`115ca68`（Release 0.2.4 (15)）；本轮改动在工作区，不改版本号、不构建 IPA、不 push、不发版。

| 项 | 规格 |
|---|---|
| 接口 | `/x/player/videoshot?bvid=<bvid>&cid=<cid>&index=1`（与 PiliPlus 上游 `lib/http/video.dart` `videoshot` 同源，不签名，带 `Referer: https://www.bilibili.com/video/<bvid>` 与浏览器 UA）。返回 `img_x_len`、`img_y_len`、`img_x_size`、`img_y_size`、`image`（雪碧图 URL 列表，统一转 https）、`index`（每格对应时间点，秒）。实测 `BV1xx411c7mD` / `cid=62131`：`grid=10x10`、`tile=160x90`、`images=2`（1600×900）、`index=150` 项、末项 2054s；第一张雪碧图 100 格、第二张前 50 格有画面，共 150 格。 |
| 时间 → 格子 | `tileIndex = last i where index[i] <= floor(seconds)`（二分查找；早于首个时间点取 0，超过末项取最后一格）；`sheet = tileIndex / (imgXLen*imgYLen)`，`column = (tileIndex % perSheet) % imgXLen`，`row = (tileIndex % perSheet) / imgXLen`。`tileCount = min(index.count, image.count * imgXLen * imgYLen)`，`index` 截断到 `tileCount`。上游 PiliPlus 用 `count(<=seconds) - 2`，实测其 `index` 首部含两个 0，本实现直接用最后一个 `<= seconds` 的格子，与末格 2054s→第二张雪碧图第 50 格（实际播放 34:16 画面一致）核对通过。 |
| 无数据/失败降级 | `code != 0`、字段缺失、`imgXLen/imgYLen/imgXSize/imgYSize <= 0`、`image` 或 `index` 为空、解码异常：返回 nil，不构造预览、不伪造封面/占位图；`SeekPreviewStore` 将 cid 标记 `unavailableCIDs`，进度条不显示预览。元数据失败后 30 秒冷却，期间拖动不重复请求。图片下载/解码失败（HTTP 非 2xx、网络错误、解码失败、URL 非法）只显示深色时间胶囊（不显示假画面）；失败 URL 进入 30 秒图片级冷却（`failedSheetsAt`，与元数据冷却一致），冷却期内拖动、预取及相邻图预取均直接返回 nil、不再发请求；冷却到期后再次需要时重试，成功后清除失败记录。 |
| 缓存与限频 | 元数据按 cid 缓存（`metadataByCID`），同一 cid 只成功请求一次；并发请求合并（`inFlightMetadata`）；进入视频/切分 P 时在后台预取一次元数据，并预取当前播放位置所在雪碧图及前后各一张（最多 3 张），拖动时直接命中缓存。雪碧图内存 `NSCache` 上限 12 张 / 64MB（按像素字节计费），URLSession 磁盘缓存 64MB；同一 URL 并发请求合并。雪碧图的下载与 `UIImage(data:)`/`preparingForDisplay()` 解码在 `Task.detached(priority: .userInitiated)` 后台任务执行，主 actor 只做请求合并、缓存发布、日志与失败冷却记录；日志 `sheet decoded ... main=false decodeMs=` 记录解码线程与耗时。裁剪后的单格画面 `NSCache` 上限 96 格。切 P/切换视频时元数据按 cid 独立，不复用错误 cid 的缓存；本地离线文件（`DownloadManager.localURL != nil`）不请求在线预览。 |
| UI（详情页） | `PlaybackProgressBar` 内 `previewTime/previewFingerX` 状态在 `DragGesture.onChanged`（`minimumDistance: 0`，点击即触发）更新，`onEnded` 清空并调用 `onCommit(target)` 正常 seek。预览气泡为 `PlaybackProgressBar` 的 overlay（`allowsHitTesting(false)`，不参与命中测试、不拦截进度条手势）：圆角 10pt 缩略图按接口宽高比（`img_x_size/img_y_size`，夹在 0.45–2.6）计算，详情页高度上限 50pt；底部居中深色时间胶囊（black 0.66 + 白字 caption2 semibold monospacedDigit）；加载中只显示带菊花的深色时间胶囊（black 0.62），元数据不可用则不显示。气泡水平中心跟随手指并夹在轨道宽度内（左右各留 4pt），垂直位于进度条上方 18pt（含高能波峰行 13pt，不叠进度条/波峰），在播放器 `.clipped()` 边界内。 |
| UI（全屏横屏） | `FullscreenPlayerView` 同一 `PlaybackProgressBar` 组件，缩略图高度上限 84pt，水平夹在横屏轨道宽度内；实测 iPhone 17 横屏（874×402pt，轨道 x=132..690、宽 558pt）：拖动到 23:01 时气泡在手指正上方，拖到最右 33:45 时气泡右缘约 685pt < 轨道右缘 690pt，未越界；底部时间胶囊与进度条胶囊不重叠。 |
| 设置 | `SettingsStore.showSeekPreview` 默认 true（`UserDefaults` 键 `showSeekPreview`，纳入 `backupKeys`）；设置 → 播放设置 → 「滑动跳转预览视频缩略图」开关；关闭时详情页与全屏 `seekPreviewContext` 为 nil，不请求元数据/图片、不显示预览。 |
| 改动文件 | 新增 `BiliPlus/Services/SeekPreviewStore.swift`（模型、`/x/player/videoshot` 请求、缓存/限频/裁剪）、`BiliPlus/Views/SeekPreviewView.swift`（预览气泡）；修改 `BiliPlus/Views/PlaybackProgressBar.swift`（预览状态/overlay/位置约束）、`BiliPlus/Views/PlayerView.swift`、`BiliPlus/Views/FullscreenPlayerView.swift`（传入上下文 + 预取）、`BiliPlus/Services/SettingsStore.swift`、`BiliPlus/Views/SettingsPages.swift`（设置开关）。 |

### 实测证据（Xcode 27.3，iPhone 17 模拟器 iOS 27.3，未登录，本地 Debug 构建 BUILD SUCCEEDED）

| 项 | 结果 |
|---|---|
| 元数据/雪碧图日志 | `[SeekPreview] metadata cid=62131 sheets=2 grid=10x10 tile=160x90 tiles=150 lastIndex=2054`；`sheet loaded file=62131.jpg pixels=1600x900`、`file=62131-1.jpg pixels=1600x900`（进入视频后预取一次，后续拖动无重复请求日志） |
| 详情页拖动预览 | 外部 `VerifyHarness` XCUITest（仓库外临时，未入库）按住拖动进度条并在按住期间截图：气泡显示真实雪碧图裁剪帧 + 时间「23:53」「31:53」；拖动到末尾后显示「34:16」缩略图；松手后预览消失、进度条位置与时间文本更新 |
| 详情页点击/拖动 seek | `testDetailTapAndDragCommit`：进度条 accessibilityValue `00:08 / 34:16` → 点击中点后 `17:11 / 34:16` → 普通拖动到 70% 后 `24:01 / 34:16`（含继续播放 2 秒）；按住拖动截图期间 onEnded 也正常提交 |
| 全屏横屏拖动预览 | `testFullscreenPreview`：`00:50 / 34:16` → 拖动中段松手 `23:02 / 34:16` → 拖到右侧松手 `33:47 / 34:16`；按住期间截图见真实缩略图 + 时间「23:01」「33:45」；最右位置缩略图右缘未超出轨道/屏幕 |
| 画面与时间对应 | 全屏拖到末尾松手后实际画面（34:16）与预览末格（index 2054s，第二张雪碧图第 50 格）内容一致；详情页 34:16 预览与松手后画面一致 |
| 未验证/边界 | ① 未在真实登录态/真机验证（接口本身匿名可用，模拟器未登录已实测成功）；② 接口失败/空数据的真实降级路径未物理触发（代码路径：nil → unavailable → 不显示，30 秒冷却）；③ 未验证竖屏视频、番剧 PGC、多 P 切换时的预览（按 cid 请求，切 P 会重新预取）；④ 真机 FPS 与真实弱网未量化；模拟器上解码已确认在后台线程（`main=false`，约 5–10ms），最终包拖动期间只命中预取缓存、无新解码；⑤ 深色/大字号/Reduce Motion 下气泡外观未逐项截图（气泡不参与布局与动画，仅 opacity 过渡未加动画）。 |

说明：本轮只修改代码与文档，`project.yml` 版本仍为 0.2.4 (15)，未构建 IPA、未提交、未推送、未发版。

### 验收后小修（主线程解码 + 图片级冷却）

验收通过后按校核意见修复两处体验遗留，改动集中在 `BiliPlus/Services/SeekPreviewStore.swift`。

| 项 | 规格 |
|---|---|
| 后台解码 | `loadSheet` 的网络请求、`UIImage(data:)?.preparingForDisplay()` 解码全部在 `Task.detached(priority: .userInitiated)` 中执行，不继承主 actor；主 actor 只接收结果、写入 `NSCache` 并打印日志。`Thread.isMainThread` 经同步辅助函数 `seekPreviewIsMainThread()` 读取，避免 noasync warning。日志格式：`[SeekPreview] sheet decoded file=<文件名> main=<是否主线程> decodeMs=<解码耗时> bytes=<数据量>`。 |
| 图片级冷却 | 新增 `failedSheetsAt: [String: Date]` 与 `sheetCooldown = 30` 秒，按规范化 URL 记录。`loadSheet` 失败（HTTP 非 2xx、网络错误、解码失败、URL 非法）后写入时间戳并打印 `sheet failed ... (degrade: time pill only; cooldown 30s)`；冷却期内再次调用直接返回 nil 并打印 `sheet cooldown skip ... remaining=<秒>s`，不发请求。拖动、播放器预取、相邻图预取都经过 `loadSheet`，因此都被冷却拦截；成功后清除失败记录；冷却到期后再次需要时重试一次。元数据冷却保持 30 秒不变。 |
| 验证（最终 Debug 包，iPhone 17 模拟器，未登录） | 干净构建 **BUILD SUCCEEDED**，warning 总数 59 与 0.2.4 基线持平，`SeekPreviewStore.swift` 0 warning；安装后 `BiliPlus.debug.dylib` SHA-256 前缀 `3e88ab3d04a3c15f` 与构建产物一致；最终包中临时探针标记命中 0。 |
| 解码线程证据 | 最终包日志：`sheet decoded file=62131.jpg main=false decodeMs=6.6 bytes=287938`、`sheet decoded file=62131-1.jpg main=false decodeMs=5.0 bytes=163285`（多次运行 4.1–10.4ms，均 `main=false`）；整次进程仅 1 次元数据 + 2 次解码/加载，后续 7 次拖动无新请求或解码。 |
| 主线程心跳（临时探针，已移除） | 独立启动（无 XCUITest 注入）下主 actor 每约 2ms 唤醒：后台解码 10.4ms 的窗口内主线程 3 次采样、最大间隔 5.0ms；解码 4.7ms 的窗口内最大间隔 14.1ms；之后 5 秒桶最大间隔 9.8–14.5ms（接近 60Hz 16.7ms 帧预算），稳态两桶 26.1 / 34.4ms；首桶 119.7ms 为启动+详情页首次渲染。带 XCUITest 注入的心跳含自动化快照/截图开销（31–59ms 尖峰），不代表真机帧率。 |
| 冷却自测（临时探针，已移除） | 对不存在的雪碧图 URL：call1（0.3s）404、`main=false`、`sheet failed ... cooldown 30s`；call2 立即 `cooldown skip remaining=30.0s`；call3（3.3s）`cooldown skip remaining=27.0s`；call4（31.3s）冷却到期后重新请求一次（再次 404）。 |
| 最终包拖动回归 | 仓库外 XCUITest 按住拖动截图见真实缩略图 +「18:51」，松手后进度条 `18:51 / 34:16`、预览消失；再连续 6 次拖动全部提交（25:41 → 23:59 → 22:17 → 20:35 → 18:52 → 17:10）。 |
| 证据位置 | `~/.dsh/bot/workspace/verify/r8-evidence/followup/`：`evidence.txt`、`final-debug-clean-build.log`、`final-run-logs.txt`、`xcuitest-final-detail.log`、`cooldown-logs.txt`、`heartbeat-standalone-clean.txt`、`01-detail-drag-hold-1851.jpg`、`02-detail-after-release-1851.jpg`、`03-detail-after-repeats.jpg`。 |
| 仍未验证 | 真机与真实弱网下的解码耗时/帧率；模拟器心跳仅作量化参考，未做真机 FPS 测量。 |

## 2026-12-26 交互与性能专项（6 项 + ProMotion 自适应，基线 0.2.5 (16)，未发版）

基线：`19f872e`；本轮改动在工作区，不改版本号、不构建 IPA、不 push、不发版。

| 项 | 规格与实现 |
|---|---|
| 1 输入胶囊高度 | `SettingsPages.swift` 9 处 `.glassField(.capsule)` 文本框纵向内边距 7pt → 5pt，外层补 `.frame(minHeight: 44)` 保留命中区；视觉高 32pt，与选择胶囊 30pt 协调（原 34–36pt）。CDN/WebDAV 输入框本来无胶囊底，不涉及。 |
| 2 用户主页分享图标 | `RootTabView.swift` `UserProfileView` 本人空间分享按钮 `square.and.arrow.up` 取 `offset(x: -0.1, y: -1.0)`。3x 截图像素量测（44×44pt 按钮，圆心 `(66,66)px`）：墨迹外接框中心偏差 `(-0.33, -0.17)pt`（≤0.5pt），质量加权重心偏差 `(-0.34, +0.82)pt`；上一轮 `offset(-0.5,1)` 外接框偏下 1.97pt、`offset(0.7,-2.3)` 偏上 1.33pt 均已修正。 |
| 3 设置项选择弹窗 | `BiliPlus/Views/PickerOverlay.swift` 新增 `PickerOverlayStore` + `PickerOverlay`：根视图 `.overlay` 承载，锚定胶囊通过 `PickerAnchorKey` preference 上报窗口坐标；无系统箭头、固定 14pt 圆角 `GlassCardSurface` + `appSurfaceBorder`、行高 38pt、宽度按最长选项文字收紧（含对勾/会员徽标位）、下方空间不足自动翻到上方、左右夹在屏幕 12pt 内；对勾在文字/徽标之后。下载设置画质弹窗实测 6 行、宽 159pt、行高 38pt；首页「推荐来源」、详情页弹窗同样规整。 |
| 4 UP 空间信息卡片 | `RootTabView.swift` `spaceInfoSection` 删除统计行下方 `Divider().opacity(0.35)`；其他位置分隔线未动。 |
| 5 横竖屏切换 / 弹幕 / 更多面板 | 见下文「性能与动画」条目；`OrientationManager.enterLandscape()` 在 `fullScreenCover` 呈现前调用（`PlayerView` 全屏按钮、`VideoDetailView` 重力横屏与 Debug 参数），`requestGeometryUpdate` 失败由 `drive` 统一 150ms 重试，不再叠加 `request` 内二次重试空转；`FullscreenPlayerView` 更多面板以 `fixedSize + maxHeight` 测量，去掉 Preference 回写 `@State` 的布局反馈循环。 |
| 6 高能进度条紧贴进度条 | `PlaybackProgressBar.swift` 吸收 `ViewPointWave`：`waveBottom = trackTop`（0pt 间隙）；有波峰时顶部只补 `max(0, 13+2 - (controlHeight/2 - height/2))` 容纳空间；预览气泡整体上移到波峰顶部上方（`previewGap=10pt`，无波峰维持 18pt）。详情页 `controlHeight=30`、全屏 `controlHeight=22`，两处一致；无看点数据时 `viewPoints` 为空、不绘制波形也不补空间，静默不伪造。 |
| A 弹幕 ≥60Hz / 必要时 120Hz | `BiliPlus/Views/DanmakuCanvas.swift` 单视图 `DanmakuCanvasView` + `CADisplayLink`：不触发 SwiftUI body 重算；`15Hz AVPlayer.addPeriodicTimeObserver` 缓存时钟，displayLink 内按 `player.rate` 插值，`draw()` 只读取缓存值（旋转瞬间 `player.currentTime()` 曾阻塞 58.2ms）；排班与 `NSAttributedString` 在 `DanmakuScheduleWorker` 后台串行队列构建，60ms 防抖后原子替换不可变 `Snapshot`，`draw()` / `layoutSubviews()` 零排班重建；整层一次阴影 + `NSAttributedString.draw`。`BiliPlus/Services/DanmakuFrameRate.swift` 只对弹幕画布的 displayLink 设 `preferredFrameRateRange`：稳态 60..120 pref 60，拖动/滑动/进出全屏时 boost 0.6s 到 pref 120；非 ProMotion 设备由系统自动钳到硬件上限。 |
| B 全 App ProMotion 自适应（方案 a） | 采用系统原生 ProMotion：`UIScrollView` / SwiftUI `ScrollView`（首页、动态、详情、评论、设置等）由 iOS 自身按滚动速度在 120Hz 与 60Hz/更低间自适应，App 不重复造控帧层、不全局钉死 120Hz；不再保留空转的 `interactionRange` / `adaptiveProMotionScroll` / `noteScrollOffset` 挂钩。本 App 仅对弹幕画布的 `CADisplayLink.preferredFrameRateRange` 做显式控制，并让进度条拖动与播放器手势触发 120Hz boost。 |
| 探针收口 | `--perf-probe`、`--main-beat`、`--inject-viewpoints`、`BiliService.injectViewPointsForTesting` 均包在 `#if DEBUG`；Release 模拟器二进制 `strings` 检查 `perf-probe/inject-viewpoints/main-beat/DanmakuBuild/DanmakuFPS` 命中 **0**。 |

### 量化验证（Xcode 27.3，iPhone 17 模拟器 iOS 27.3，`maxScreenFPS=60`，未登录，真实视频 `BV1xx411c7mD / cid=62131`）

| 项 | 结果 |
|---|---|
| 构建 | Debug（iPhone 17 模拟器 clean build）与 Release（iphonesimulator，`CODE_SIGNING_ALLOWED=NO`）均 **BUILD SUCCEEDED**；源码 warning 0（与基线 59 条归一化差异为 0，新增文件 0 warning）。 |
| 分享图标量测 | 3x 截图 `offset(x:-0.1,y:-1.0)` 外接框中心偏差 `(-0.33,-0.17)pt`、重心偏差 `(-0.34,+0.82)pt`，视觉居中。 |
| 弹幕稳态与旋转帧率（仓库外同探针独立测试） | 详情页与全屏稳态 `fps=60.0`（模拟上限 60Hz）；旋转窗口最低 **42.1fps**（校核上轮基线 28–48fps、返工前 25–30fps），旋转期 `drawAvgMs ≤ 0.64ms`、`drawMaxMs ≤ 2.71ms`（上轮 41.8–46.9ms、首次 98–107ms）；`DanmakuBuild` 后台构建 42.8–60.8ms（首次）/ 0.8–1.4ms（尺寸稳定后），主线程零重建。 |
| 主线程心跳（2ms 采样，含完整进出横屏） | 稳态 `maxGapMs` 中位 7.1–8.0ms、最大 17.2ms，`>33ms` 次数 0；全屏期间 `PlayerView`/`FullscreenPlayerView`/`DanmakuOverlay` body 重算 0 次/秒（上轮 64/128/120 次/2s）。 |
| 横竖屏切换 | `enterLandscape` → `reached landscape` 约 **0.735–0.835s**（原 0.84–1.117s），`exitPortrait` → `reached portrait` 约 0.009–0.126s；底层详情页 `AVPlayerLayer` 在全屏覆盖期摘掉 player，只保留一个活跃渲染层。 |
| 更多面板 | 全屏横屏实测面板在 874×402pt 屏内不越界，弹出/滚动流畅，Preference 反馈循环已移除。 |
| UI 回归截图 | 下载设置画质弹窗、首页推荐来源弹窗、自空间分享按钮、UP 空间信息卡片、详情页与全屏高能波形+预览气泡、全屏弹幕（正向清晰）均已截图核对。 |
| 证据位置 | `~/.dsh/bot/workspace/verify/r9-evidence/`：`final-debug-build.log`、`final-release-build.log`、`clock-summary.txt`、`clock-testCleanRotationWithoutPolling-logs.txt`、`clock-testCleanRotationWithBeat-logs.txt`、`dual-layer-summary.txt`、`final-rework-ui.log`、`final-wave-rework.log`、`baseline-probe-ticks.txt`、`final-probe-ticks.txt` 及对应截图。 |
| 未验证/边界 | ① 模拟器 `maxScreenFPS=60`，**真 120Hz ProMotion 帧率与真实滑动力度下的 120Hz 提升未实测**，需 ProMotion 真机验证；② 系统原生 ScrollView 的快滑/静止帧率差未作量化（模拟器上限 60Hz）；③ 旋转窗口弹幕最低 42.1fps 仍低于 60fps，但 `drawMaxMs ≤ 2.71ms` 且主线程心跳无 >33ms 停顿，剩余波动来自系统旋转动画与 XCUITest 注入，真机手指旋转未实测；④ 真实登录态、深色/大字号/Reduce Motion 组合未逐项实测；⑤ 未构建真机 Release/IPA，未发版。 |


## 2026-12-26 全屏字幕开关 / 状态栏残留 / 熄屏播放连续性 / 设置页卡片（基线 0.3 (17)，未发版）

基线：`c887f0c`；本轮改动在工作区，不改版本号、不构建 IPA、不 push、不发版。

| 项 | 规格与实现 |
|---|---|
| 1 全屏更多面板字幕开关 | `FullscreenPlayerView.swift` 更多面板「字幕设置」由打开 `SubtitleSettingsSheet` 改为直接 `Toggle(isOn: SettingsStore.shared.subtitleEnabled)`：仅显示开关（与设置页/详情更多面板/字幕叠加层共用同一持久化状态），无轨道单选/字号子项；移除 `showSubtitleSettings` 状态与 sheet。详情更多面板的字幕设置入口（`SubtitleSettingsSheet`）保持不变。XCUITest 实测开关值 `1 → 0 → 1`，`[FullscreenSubtitle] toggle=false/true`，无字幕 sheet 弹出；面板在 874×402pt 横屏内不越界。 |
| 2 横屏切换状态栏残留 | 根因：进全屏前先 `enterLandscape()` 时，底层 `VideoDetailView` 仍按竖屏显示系统状态栏；`requestGeometryUpdate` 多次失败重试期间状态栏内容重排滞后，导致横屏切换完成后左侧残留几秒旧状态栏内容。修复：`VideoDetailView` 增加 `.statusBarHidden(PlayerStore.shared.fullscreenPresented)` + `.persistentSystemOverlays(PlayerStore.shared.fullscreenPresented ? .hidden : .automatic)`；`OrientationManager` 在 `enterLandscape()` / `exitPortrait()` 调 `refreshStatusBarAppearance()` 递归 `setNeedsStatusBarAppearanceUpdate()`，让状态栏在旋转开始前同步隐藏，不靠延迟隐藏掩盖。连续帧证据：修复后 `after-frames/` 自旋转第一帧 `f06` 起横屏左上角始终无状态栏时间/图标（对比 `baseline-frames/`，修复前竖屏 `f01–f06` 持续显示 `15:56`）。模拟器未复现用户描述的多秒残留，真机需补测。 |
| 3 熄屏与播放连续性 | 新增 `BiliPlus/Services/PlaybackIdleTimer.swift`，由 `PlayerStore.syncRate()` 与 `audioOnly.didSet` 统一调用：播视频（`audioOnly == false`）且 `isPlaying && foreground` → `isIdleTimerDisabled = true`；听视频（`audioOnly == true`）始终 `false`（允许自动熄屏）；暂停、播放自然结束（`PlayerStore.finishPlayback()` 将 `isPlaying=false` 后 `syncRate()`）、离页（`PlayerStore.close()`）、进后台 → `false`。片尾无连播/下一 P 分支（含 `autoPlayNext` 关闭或已到最后一 P，以及听视频非定时退出自然结束）统一调用 `finishPlayback()`；有下一 P 的分支提前 `return` 走 `PlayerStore.play(current, pageID:)` 连播，不受影响。不因熄屏/锁屏 pause/停止播放器：`didEnterBackground` 保持后台音频会话激活，`willEnterForeground` 若 `isPlaying && player.rate == 0` 则恢复 `syncRate()`，`PlayerStore` 监听 `AVAudioSession.interruptionNotification` 结束后恢复会话与速率；全屏期底层 `AVPlayerLayer` 摘除只影响图层合成、不触碰 AVPlayer。Debug `--simulate-lock-cycle` 走查（模拟后台→前台通知）：播视频 `disabled=true`，`rate=1.0`、`position=1960.95→1961.95` 连续；听视频 `disabled=false`，`rate=1.0`、`position=1978.00→1979.98` 连续；暂停 `playing=false disabled=false`，恢复播放 `disabled=true`。 |
| 4 删除设置页个人信息卡片 | `SettingsView.swift` 删除 `accountCard`、`accountCardContent` 及仅供其使用的 `showLogin`/`LoginView` fullScreenCover；「我的」页用户信息展示与其他设置项/胶囊未动。截图确认搜索框紧接顶部工具栏下方（`searchFrame={{54.33,135},{321.67,22}}`），无多余空白或贴顶。 |

### 验证与边界

| 项 | 结果 |
|---|---|
| 构建 | Debug（iPhone 17 模拟器）与 Release（iphonesimulator，`CODE_SIGNING_ALLOWED=NO`）均 **BUILD SUCCEEDED**，新增/改动文件 0 warning（12 条 Swift warning 均为旧行）。 |
| 字幕开关 | XCUITest：`switch=true value=1` → tap → `0` → tap → `1`，`subtitle-sheet-visible=false`；截图 `r13-fullscreen-subtitle-on/off`。 |
| 切换连续帧 | `after-frames/f01–f70` 与 `baseline-frames/f01–f20` 对比；`[Orientation] enterLandscape` → `reached landscape` 约 0.735s；连续帧 `f06` 起横屏状态栏区域无内容。 |
| 熄屏双模式 | `[IdleTimer]` 日志见 `idle-video-logs.txt`、`idle-audio-logs.txt`；两模式均 `rate=1.0` 且位置连续，无停止/重置。 |
| 设置页 | `settings-account-card` 不存在、`settings-search-field` 存在；截图 `r13-settings-no-account-card`。 |
| 证据位置 | `~/.dsh/bot/workspace/verify/r13-evidence/`（构建日志、连续帧目录、XCUITest 日志、`verify-app-logs.txt`、`idle-video-logs.txt`、`idle-audio-logs.txt`、三张 UI 截图）。 |
| 未验证 | ① 真机（尤其带灵动岛设备）手动锁屏/横屏切换的状态栏残留与画面恢复未实测；② 模拟熄屏采用 Debug 通知序列 `--simulate-lock-cycle`，非真实硬件锁屏；③ 深色/大字号/Reduce Motion 组合未逐项截图；④ 未构建真机 IPA、未提交、未发版。 |


### 片尾自然结束 idleTimer 边界收尾（校核验收小项）

| 项 | 结果 |
|---|---|
| 改动文件 | `BiliPlus/Services/PlayerStore.swift`（新增 `finishPlayback()`）、`BiliPlus/Views/PlayerView.swift`（`handlePlaybackEnded()` 无连播分支调用 `finishPlayback()`，连播分支保持提前 `return`）、`BiliPlus/Views/AudioOnlyPlayerView.swift`（听视频非定时退出自然结束调用 `finishPlayback()`）。 |
| 构建 | Debug clean build（iPhone 17 模拟器）59 条 warning 与 0.3 基线持平、改动行 0 warning；Release（iphonesimulator，`CODE_SIGNING_ALLOWED=NO`）BUILD SUCCEEDED，`strings` 中 `--simulate-lock-cycle` 命中 **0**。 |
| 运行证据（`BV1xx411c7mD` 单 P 34:16，Seek 到 99.4% 自然播完） | `autoPlayNext=false`：进度 `34:06 → 34:15 / 34:15`、`playBtn=true pauseBtn=false`；日志 `[PlaybackEnd] finish isPlaying=true rate=0.0 position=2055.14` → `[IdleTimer] playing=false audioOnly=false foreground=true disabled=false`。`autoPlayNext=true`（该视频无下一 P）：同样 `finish` → `playing=false disabled=false`，`34:15 / 34:16`、恢复显示播放键。 |
| 未验证 | 多 P 且存在下一 P 时的连播跳转未用真实多 P 视频物理跑通（代码路径在有下一 P 时提前 `return` 调用 `PlayerStore.play(current, pageID:)`，不进入 `finishPlayback()`）。日志与测试输出保存在 `~/.dsh/bot/workspace/verify/r13-evidence/end-fix-*` 与 `end-autoplay-*.log`。 |

## 2026-12-26 播放器横竖屏交接、暂停弹幕与进度条修复（基线 0.3.1，已随 0.3.2 (19) 发版）

| 项 | 根因与修复 |
|---|---|
| 1 竖→横全屏黑帧 / 延迟 | 根因：全屏 cover 新建第二个 `AVPlayerLayer`，同时 `PlayerView` 的底层图层被 `suspendRendering` 摘掉 player；暂停时新层没有新帧可解码，会持续黑到恢复播放。修复：`SystemPlayerView.swift` 改为 `PlayerLayerHost` 持有唯一共享 `PlayerLayerView/AVPlayerLayer`，详情页与全屏容器通过挂载/移交同一 UIView 交接，不再新建或摘空图层；播放中每 0.2s 用 `AVPlayerItemVideoOutput` 缓存真实帧，交接时以静态帧覆盖重挂载间隙，播放恢复后约 0.25s 内淡出；全屏退场时在退场容器保留静态帧直到动画结束。`FullscreenPlayerView.swift` 传 `role: .fullscreen`，`PlayerView.swift` 传 `role: .detail`。 |
| 2 横屏后弹幕消失（含暂停） | 根因：`DanmakuCanvasView` 新建时把 `clockSeconds=0`、`renderTime=0`，且 `syncDisplayLink` 在 `player.rate == 0` 时直接暂停 displayLink；暂停状态下新画布既没有首帧时钟也没有主动重绘，快照就绪后也不会 `setNeedsDisplay`。修复：`DanmakuCanvas.swift` 初始化即读取 `player.currentTime()` 作为首帧时钟；暂停/不可见时同步当前时间并主动 `setNeedsDisplay`；后台排班快照完成后若暂停也刷新一次。 |
| 3 进度条当前进度不显示 | 根因：`PlaybackProgressBar.swift` 的已播放填充胶囊用 `.position(x: width/2)` 始终居中，填充只会在轨道正中显示成小点/居中段，而不是从左缘按比例增长。修复：填充宽度保持 `width * progress`，位置改为 `x: width * progress / 2`，左对齐增长；详情页与全屏共用同一组件。 |
| 构建与验收 | Xcode 27.3 / iPhone 17 模拟器 Debug `BUILD SUCCEEDED`；外部 XCUITest `PlayerFixTests` 3 项通过（播放中竖→横→竖、暂停竖→横→竖、进度播放/点击 seek）。`final2-tests.log`：`FS-EXIT-APPEARED 2.352s`、`FS-BACK-APPEARED 1.739s`（`waitForExistence` 含轮询/截图开销）；`PROGRESS-TICK 20:22→20:24`、`PROGRESS-SEEK 17:11 / 34:16`。最终录屏 `final2-transition.mov` 逐帧亮度检测仅有两段暗帧（53.9–59.2s、75.5–77.1s），逐帧核对均为视频内容本身为黑帧，期间全屏控件与弹幕仍可见，不是交接引入的黑屏。证据目录 `~/.dsh/bot/workspace/biliplus-player-evidence/`。 |
| 未完全验证 / 边界 | ① 系统横屏几何更新仍约 0.6–0.8s，XCUITest 等全屏退出按钮出现约 2.3s（含测试轮询开销），未证明“约 1 秒延迟”已完全消除，黑帧交接已消除；② 仅 iPhone 17 模拟器实测，真机物理旋转/高刷未测；③ 发版仅本地构建未签名真机 arm64 IPA，真机安装运行未实测。 |

## 2026-12-27 播放器七项修复与界面调整（随 0.3.4 (21) 发版，本地构建 + 模拟器验收）

| 项 | 根因与修复（文件） |
|---|---|
| 1 全屏横屏重力回竖黑一下 | `SystemPlayerView.swift`：`PlayerLayerHost` 交接时旧 cover 先注销、详情页容器尚未注册，原先 `guard let target else { layerView.removeFromSuperview() }` 会把唯一 AVPlayerLayer 摘出窗口树导致黑帧。改为空档期保留图层在 `lastContainer` 并以静帧覆盖；交接静帧淡出从 0.25s 延至 0.6s + 0.18s 淡出，`CIContext` 复用避免逐帧重建。 |
| 2 弹幕卡顿一顿一顿 | `DanmakuCanvas.swift`：原先 15Hz `periodicTimeObserver` 把 `clockSeconds` 台阶式重置，displayLink 按该采样点插值，弹幕每 66.7ms 微跳。改为 displayLink 回调直接读 `player.currentTime().seconds`，observer 降为 4Hz 兜底。 |
| 3 横向滚动弹幕偏中 | `DanmakuCanvas.swift`：`metrics()` 的 `topInset` 52 → 10，`scrollingTop = topInset + 4`，少弹幕时也贴近画面顶部。 |
| 4 看过视频进度未保存 | `PlayerStore.swift`：退后台/锁屏（`willResignActive`、`didEnterBackground`）、暂停、自然结束时立即 `saveProgress()`；`PlaybackProgressStore.swift`：`VideoWatchProgress.fraction(for:)` 取服务端历史与本地进度的较大值，避免封面显示未看过。 |
| 5 手势调节提示遮挡控件 | `PlayerGestureCatcher` 新增 `onDragChanged` / `onDragCancelled`，拖动中实时更新居中提示（亮度/音量）、临时隐藏播放控件，松手立即清除提示并恢复自动控件计时；`PlayerView.swift`、`FullscreenPlayerView.swift` 同步实现，水平滑动按 `swipeVolumeEnabled` 调音量、竖直滑动按 `swipeBrightnessEnabled` 调亮度。 |
| 6 竖屏视频高度遮挡点赞投币行 | `VideoDetailView.swift`：`playerSection` 计算 `height = min(contentWidth / playerAspectRatio, screen.height * 0.6)`、按真实宽高比等比收缩宽度，不破坏横屏贴边与自适应。 |
| 7 竖屏视频按钮全屏布局错乱 | `PlayerView.swift` 新增 `isHorizontalSource`（真实流宽高比优先，其次接口 dimension），竖屏视频点全屏不请求 `enterLandscape()`；`FullscreenPlayerView.swift` 新增 `allowsLandscape`，竖屏全屏跳过横屏旋转与重力回竖退出；`VideoDetailView.swift` 重力回竖退出仅对 `allowLandscape == true` 生效，退出后完整回到详情页布局。 |
| 构建与验收 | Xcode 27.3 / iPhone 17 模拟器 Debug `BUILD SUCCEEDED`（0 error）。外部 XCUITest `PlayerFixTests` 3 项回归通过；`PlayerSevenFixTests` 5 项中 4 项通过：横→竖交接逐帧截图 `portrait-return-00..11`、弹幕 `[DanmakuFPS] fps≈60 stepMs=16.7 drawAvgMs≈0.3–0.6`（`danmaku-top-lane`）、进度 `PROGRESS-INITIAL 25:57 → BEFORE 26:07 → AFTER 26:10`、`PORTRAIT-PLAYER-FRAME height=524.33 ≤ 524.4 (60%×874)`、`PORTRAIT-FULLSCREEN-SIZE 402.0x874.0` 且退出后 `全屏` 按钮恢复。手势提示以 `gesture-hint-center.png` / `gesture-hint-center-dismissed.png` 实图核对：居中「亮度 80%」、控件临时隐藏、松手消失；XCUITest 的 identifier 断言因 SwiftUI `.allowsHitTesting(false)` 未进 AX 树失败，已以截图与 `[GestureHint]` 日志核对，未作为自动化测试通过项。证据目录 `~/.dsh/bot/workspace/biliplus-player-evidence2/`。 |
| 未验证 / 边界 | ① 真机物理旋转与 ProMotion 120Hz 弹幕未实测（模拟器 60Hz）；② 用户后续要求「重新构建即可、不用实测」，最终居中提示版本仅重构建 + 截图核对，未重跑全套 XCUITest；③ 未构建 IPA 的真机安装运行实测说明见版本发布记录；本轮为未签名 arm64 IPA，真机自签安装未实测。 |

## 2026-12-27 播放器第二轮修复（用户实测 0.3.3 后反馈四项；随 0.3.4 (21) 发版，本地构建 + 模拟器验收）

| 项 | 根因与修复（文件） |
|---|---|
| 1 横屏全屏重力回竖仍黑一下 | 上一轮只覆盖了「容器交接」，漏了原地旋转：cover 未退场时 geometry 先旋转，`attachIfNeeded` 走 `superview === target` 分支只更新 frame，`AVPlayerLayer` 在新几何下渲染出新帧前显示黑帧（暂停时持续黑）。`SystemPlayerView.swift`：原地尺寸变化时同样抓最后一帧静帧覆盖过渡间隙、新帧渲染后淡出（与容器交接同一策略），`CIContext` 复用避免逐帧重建。 |
| 2 手势按新口径重做 | `PlayerGestureCatcher`（`PlayerView.swift`）回调扩展为 `(translation, location, startLocation)` 上报实时触摸点；`PlayerView.swift` / `FullscreenPlayerView.swift`：横向滑动 = 调进度（`swipeVolumeEnabled` 开关沿用，设置行文案改为「左右滑动跳转进度」），满屏步进 `clamp(duration*0.12, 8, 240)` 秒，乘以精细系数 `max(0.15, 1 - 0.85 * |触摸点y - 进度条锚点y| / 播放器高)`（离进度条越远步进越小，0.15x–1.0x），拖动中只更新预览位置（`dragSeekPreview` 进进度条与提示）不真正 seek，松手才 `seekTo` 提交；左半屏竖向 = 调亮度、右半屏 = 调音量（`swipeBrightnessEnabled` 沿用，设置行文案改为「竖向滑动调亮度/音量」），幅度 500pt 满程（上一版 400pt，稍小）。提示居中实时显示、调节期间临时隐藏自动控件、松手即清。双击分半改用播放器实际宽度（竖屏收起后的窄播放器同样正确）。 |
| 3 观看进度未保存/未同步 | 三处断点都修：① 多 P 视频进度统一存 `video.id`，看 P2 落盘的进度会错误套到 P1 的时间轴——`PlaybackProgressStore.swift` 改按分 P `cid` 独立记录（`p-<cid>` 键，旧键保留兼容）；② 本地从未看过、但服务端历史（网页/其他设备）有进度时不续播——`PlayerStore.resumableSeconds(for:cid:)` 本地无进度时回退服务端历史条目（cid 一致才用）；③ BiliPlus 从不上报观看进度——新增 `BiliService.reportHistoryProgress`（`/x/v2/history/report`，视频 type=3、番剧/影视 type=4+sid/epid），`PlayerStore.saveProgress(forceReport:)` 以调用瞬间 (video, cid, position) 快照上报，15s 节流，退出/暂停/后台/切集/离开详情页 force 上报，未登录与隐身模式跳过。 |
| 4 竖屏播放器随滚动收起 | `VideoDetailView.swift`：新增 `DetailScrollState`（@Observable）+ `DetailPlayerSection` 子视图，ScrollView `onScrollGeometryChange` 写入偏移，播放器高度在前 180pt 滚动内从 60% 线性收至 30% 屏高（直接映射滚动偏移 = 跟手连续无跳变），滚回顶部恢复；宽高比等比收缩不变。@Observable 隔离保证滚动逐帧只重算播放器区，不重算整页 body。 |
| 构建与验收 | Xcode 27.3 / iPhone 17 模拟器 Debug `BUILD SUCCEEDED`（0 error）。外部 XCUITest `PlayerRound2Tests` 4 项全部通过：① 横→竖交接逐帧截图（80ms 间隔 14 帧）中部区域平均亮度 134.6–189.9，无一帧接近黑（Swift + AppKit 逐帧取样，`luma.swift`）；② 重启续播 `PROGRESS-INITIAL 03:19 → BEFORE 03:29 → AFTER 03:28`；③ 播放器高度 `524.3 → 262.3`（30%×874=262.2）→ 滚回 `518.7`（截图 `player-expanded-60 / player-collapsed-scroll / player-restored-top`；测试脚本第一版拖动起点落在底部悬浮操作栏上导致页面未滚，改到滚动内容区后通过——悬浮栏上起始的拖动不滚动页面属既有行为）；④ 手势截图 `gesture-hint-center`：提示「亮度 74%」居中于播放器画面、控件临时隐藏、松手消失；横滑 seek 日志 `[GestureSeek] dx=43 scale=0.78 delta=21.7 target=01:27 … dx=203 scale=0.78 delta=102.1 target=02:47`（拖动中仅预览、松手提交），亮度手势日志 `[GestureHint] 亮度 74%`。 |
| 未验证 / 边界 | ① 服务端上报未用登录账号实测（测试模拟器未登录，`reportHistoryProgress` 未登录时静默跳过；接口形态与 PiliPlus 同源），网页端看到 BiliPlus 进度未验证；② 真机物理旋转与 ProMotion 弹幕帧率未测（模拟器 60Hz）；③ 提示为 `allowsHitTesting(false)` 视图，不进 XCUITest AX 树，提示验证以截图 + App 日志为准，无 identifier 断言；④ 多 P 视频分 P 续播未用真实多 P 视频实测（逻辑按 cid 隔离，单 P 链路已实测）；⑤ 竖屏视频按钮全屏保持竖屏、60% 上限等上一轮行为回归未重跑（本轮改动未触碰该路径的进入条件）。 |

## 2026-12-27 登录态实测（用户真实扫码登录，模拟器实时镜像可见；未改代码，随 0.3.4 (21) 发版）

| 项 | 结果 |
|---|---|
| 登录流程 | iPhone 17 模拟器启动 `--screenshot-login-qr` 直接进入扫码登录页；二维码生成即显示「等待扫码…」，用户用 B 站 App 扫码确认后 cover 自动 dismiss 回到主页，流程顺畅无卡顿（无窗口宿主的模拟器以实时镜像网页展示二维码，每 2s 刷新）。 |
| A 服务端进度心跳 | 真实登录态播放 BV1xx411c7mD 50s（15s 节流心跳 ≥3 次）→ 暂停 + 终止 App（后台 forceReport）→ 重启直进观看记录页。`AccountStore.record()` 只写内存不落盘，重启后条目只能来自服务端：历史条目精确显示「看到 15:27 / 34:15」，与终止前一致——`/x/v2/history/report` 上报与服务端历史读取端到端打通。 |
| B 多 P 分 P 独立续播 | BV1vy1kzGEnd（PS 教程 95P，P1 cid 44102125319 / P2 cid 44102125722）：P1 点按进度条 seek 至 00:57 播放 20s → 合集卡切 P2 seek 至 1:12:19 播放 20s → 暂停终止 → 重启。P1 续播至 01:27（+30s 连续播放），P2 续播至 1:12:38，各按自身 cid 恢复；P1 位置与 P2 保存位置差 >1h，反串台断言通过。备注：测试脚本首版断言容差 15s 过紧（续播后播放继续走），放宽为 [saved, saved+90s] 区间后通过。 |
| C 登录态账号页与封面进度 | 我的页显示登录态资料卡（昵称/LV6/硬币/关注粉丝）与四宫格入口；观看记录预览封面显示进度徽标「15:28/34:15」与已播进度条——封面进度与历史页（服务端 cursor API）同步一致。截图已脱敏（资料卡整卡涂色）。 |
| 多 P 进度键 | 上轮的按分 P cid 记录在真实多 P 视频上验证成立：P1/P2 各自保存与续播互不影响。 |
| 未验证 / 边界 | ① 服务端上报的 network 层抓包未做（以服务端历史接口返回为准）；② 用户其他设备/网页端看到 BiliPlus 进度未实测（同为服务端历史读取）；③ 登录态截图已脱敏存档 `biliplus-login-evidence/`，测试代码为外部 VerifyHarness 不入 BiliPlus 仓库。 |

## 2026-12-27 播放器手势与方向状态机对齐 PiliPlus（第三轮重写；随 0.3.5 (22) 发版，本地构建 + 模拟器验收）

用户批评前两轮手势/方向实现仍有问题并要求「直接抄 PiliPlus 的逻辑和做法，但是自己原生实现」。本轮逐条对齐 PiliPlus 行为规则，不再自创方案。

### PiliPlus 逻辑与本实现的逐条对应

| PiliPlus 源码 | 行为规则 | BiliPlus 原生实现 |
|---|---|---|
| view.dart 895–1090 `_onPanUpdate` | 手势类型用累计位移一次性定型：dx>3dy→横向 seek；dy>3dx→按实时触摸点 x 分三区（左 1/3 亮度、中 1/3 全屏手势、右 1/3 音量） | `PlayerPanGestureModel.panChanged`：同规则定型，GestureType 枚举等价 |
| controller.dart 489–495 `sliderScale` | seekLevel = sliderScale / maxWidth；默认绝对模式 sliderDuration=90s → 每滑满一屏宽走 90s | `PlayerPanGestureModel` `sliderDurationMs = 90*1000`；seekLevel = 90000 / viewWidth |
| view.dart `_onHorizontalDragUpdate` | 拖动中只更新 seekToPos/seekPosition（预览），松手才 seekTo + feedback | `seekPreviewSeconds` @Published，拖动中进度条实时预览；松手 seekCommit + UIImpactFeedbackGenerator(.light) |
| view.dart `_kDismissGestureHRatio = 0.125` | 顶部取消区：竖向距顶 12.5% 且横向在左右 12.5% 边缘内 → seekToPos = nil、hasToasted = true、显示「松开手指，取消进退」1.5s | `dismissGestureHRatio = 0.125`；取消区内 seekPreview = nil + hint「松开手指，取消进退」，离开恢复 seek |
| view.dart `_setBrightnessGesture` | _brightnessLevel = maxHeight × 3 | `brightnessLevelFactor = 3`；实测 level=842（视图高 280.7 × 3） |
| view.dart `_setVolumeGesture` | _volumeLevel = maxHeight × 0.5 | `volumeLevelFactor = 0.5`；实测 level=140（视图高 280.7 × 0.5） |
| view.dart EasyThrottle 20ms | 音量步进 20ms 节流 | `volumeThrottle = 0.02`s；累计位移计算保证最终值精确 |
| view.dart 中区手势 threshold = 2.5pt | 下滑退出全屏、上滑进入全屏，一次手势只触发一次 | `centerThreshold = 2.5`；centerDown/centerUp 单次触发 |
| controller.dart 600–680 `_onOrientationChanged` | 重力事件状态机：landscape→!isFullScreen 则进全屏(isManualFS:false)；portraitUp→isFullScreen && !isManualFS 则退全屏；手动全屏不被重力退出 | `PlayerOrientationCoordinator.onDeviceOrientation`：同状态机 + `setSuppressed`（听视频屏蔽） |
| controller.dart 1501–1545 `triggerFullScreen` | isFullScreen == status 直接 return；_fsProcessing 防重入；isManualFS 记录 | `PlayerOrientationCoordinator.triggerFullScreen`：同守卫 + 400ms 防抖窗口 |
| utils/fullscreen.dart | portraitUpMode/landscapeMode/fullMode/resetScreenRotation（horizontalScreen ? fullMode : portraitUpMode） | `OrientationManager` 新增同名 helper，由 coordinator 委托调用 |
| controller.dart `changeOrientation`（auto 模式） | 手动按钮：isVertical → portraitUpMode（竖屏视频不旋转）；否则 landscapeRightMode | `changeOrientation(isVertical:orientation:)`：orientation=nil && isVertical → portraitUpMode；否则 landscapeMode |

### 与旧实现的差异（为什么用户仍感知有问题）

| 旧实现问题 | PiliPlus 口径修正 |
|---|---|
| 手势类型按 dx/dy 比例 3:1 判定但拖动起点在播放器控件上时被按钮消费 | 状态机不变，但测试拖动坐标避开按钮区；真实用户手指在空白区域拖动正常触发 |
| 横向 seek 步进 0.12×duration（自创） | 改为 PiliPlus 默认 sliderDuration=90s/屏宽（绝对模式），一屏固定走 90 秒 |
| 顶部取消区不存在 | 新增 kDismissGestureHRatio=0.125 取消区 + 「松开手指，取消进退」提示 |
| 亮度/音量幅度按 400pt 满程（自创） | 改为 PiliPlus 原值：亮度 3×屏高、音量 0.5×屏高 |
| 中区全屏手势不存在 | 新增：中 1/3 上滑进全屏、下滑退全屏（2.5pt 阈值） |
| 横竖屏方向逻辑散落在 VideoDetailView/FullscreenPlayerView 各自的 onReceive 中，手动全屏会被重力退出 | 状态机集中到 PlayerOrientationCoordinator 单点分派；isManualFS 标记手动全屏不被重力退出；fsProcessing 防重入 |
| 竖屏视频按钮全屏的旋转决策散落在 PlayerView isHorizontalSource | coordinator.changeOrientation 统一：isVertical→portraitUpMode、否则 landscapeMode |

### 改动文件

| 文件 | 原因 |
|---|---|
| `BiliPlus/Services/PlayerOrientationCoordinator.swift` | 新增：PiliPlus 方向状态机原生等价（onDeviceOrientation 分派、triggerFullScreen 单一入口、changeOrientation、setSuppressed） |
| `BiliPlus/Views/PlayerPanGestureModel.swift` | 新增：PiliPlus 手势状态机原生等价（手势定型、三区分派、seek 预览/提交、取消区、亮度/音量/全屏触发、PiliPlus 常量） |
| `BiliPlus/Services/OrientationManager.swift` | 新增 portraitUpMode/portraitDownMode/landscapeMode/fullMode/resetScreenRotation 五个方向模式 helper（PiliPlus utils/fullscreen.dart 等价） |
| `BiliPlus/Views/SystemPlayerView.swift` | 新增 `eagerlyDetachFullscreen()`：退出全屏状态切换的同一拍把共享层从全屏容器移回详情页（两侧静帧覆盖），避免 cover 渐隐露出黑底 |
| `BiliPlus/Views/PlayerView.swift` | 手势接线改为 PlayerPanGestureModel；全屏按钮改为 coordinator.triggerFullScreen；displayedPosition/进度条读 seekPreviewSeconds；移除旧手势处理 |
| `BiliPlus/Views/FullscreenPlayerView.swift` | 同上；移除 allowsLandscape 参数/enteredLandscape/handleViewportChange/exitFullscreenForPortrait（方向由状态机统一管理）；退出按钮改走 coordinator |
| `BiliPlus/Views/VideoDetailView.swift` | 移除旧的 onReceive 方向分派和 onAppear 0.35s 探测；改为 coordinator.onFullScreenChanged 回调 + updateVertical 同步 + pollCurrentOrientation |
| `BiliPlus/Services/PlayerStore.swift` | audioOnly didSet 调 coordinator.setSuppressed（听视频屏蔽重力） |

### 验证

| 项 | 结果 |
|---|---|
| 构建 | Debug（iPhone 17 模拟器）BUILD SUCCEEDED，0 error |
| 横向 seek | XCUITest：拖动起点 (0.12, 0.28)、终点 (0.85, 0.28)（避开中央按钮行），滑过 0.55 屏宽 ≈ 90s/屏 × 0.55 ≈ 50s；实测 `04:48 → 05:52`（+64s，含播放 4s），`[GestureSeek] level=240.6 targetMs=314917…349810 commit=349810ms haptic=true` |
| 顶部取消区 | 先 seek 到 06:59，再拖入左上取消区 → `[GestureSeek] cancelled in dismiss zone`，`07:02` 不变（±8s 内），seek 被取消 |
| 左区亮度 | `[GestureBrightness] level=842` (=280.7×3)，值 51%→62% 连续变化 |
| 右区音量 | `[GestureVolume] level=140` (=280.7×0.5)，值 86%→100% |
| 中区全屏手势 | `[GestureCenter] up threshold crossed isFullScreen=false` → 进全屏；`down threshold crossed isFullScreen=true` → 退全屏；XCUITest 两步均通过 |
| 重力状态机 | XCUIDevice.orientation = .landscapeLeft → 全屏出现（isManualFS=false）；.portrait → 全屏退出；XCUITest 通过 |
| 竖屏视频按钮全屏 | --inject-portrait-video：402×874（竖屏），不请求旋转；截图 `portrait-fs` |
| 证据目录 | `~/.dsh/bot/workspace/biliplus-player-evidence4/`（测试日志、xcresult） |
| 未验证 / 边界 | ① 测试拖动起点必须避开播放控件按钮（中央按钮行/进度条/顶部控制行），控件上的触摸由按钮消费——与 PiliPlus 一致，非 bug；② 真机物理旋转与 ProMotion 未测；③ 未安装本机 profile、未发版；④ 取消区 1.5s 自动消失的时序未单独验证（提示由 hint(nil) 清除） |

### 2026-12-27 三项体验修复实测（iPhone 17 / iOS 27.3 模拟器）

| 项 | 修复 | 实测证据 |
| --- | --- | --- |
| 竖屏按全屏先竖后横 | `PlayerOrientationCoordinator.triggerFullScreen` 改为先完成方向旋转再切换 `fullscreenPresented`；`OrientationManager` 新增 `awaitLandscape()` / `awaitPortrait()` 并去掉 50ms 延迟；`--probe-fullscreen-transition` 探针 | 日志 `[Orientation] awaitLandscape done` → `[Fullscreen] present` 同毫秒（19:53:04.197），`[Orientation] reached landscape attempt=2`（+97ms）；稳态横屏 2622×1206 `after-fullscreen-stable.png`；退出 `awaitPortrait done` → `[Fullscreen] dismiss` 同毫秒（19:53:56.457），回竖屏无黑帧、状态栏正常；证据目录 `/tmp/biliplus-fix-20261227/` |
| 详情/评论胶囊滚动表现 | `tabPills` 从 `ScrollView` 内移到播放器下方固定头（ScrollView 外）吸顶，内容从胶囊下方滚走，对齐 PiliPlus `buildTabBar` | 修复前上滑时胶囊随内容上移并被播放器裁切（几乎立即消失）；修复后上滑时胶囊 y 恒定、标题卡从胶囊下沿滚走，点击「评论 22.9万」切换与底部评论栏正常（`after-detail-tabs-top.png` / `after-detail-tabs-scrolled.png`） |
| 长昵称「已关注」竖排 | `DynamicAuthorHeader` 关注按钮加 `lineLimit(1)` + `fixedSize` + `minWidth 68` + `layoutPriority(1)`，作者区 `maxWidth: .infinity` 可压缩、作者名 `lineLimit(1)` 省略号截断；LiveRoomView / VideoDetailView 关注按钮同步加防压缩；`--inject-long-author-name` 虚构长名探针 | 用户原图 `IMG_6333.png` 中「已关注」被挤成竖排窄条；修复后 `after-long-author.png` 三张卡胶囊等宽单行（约 66.7pt）、作者名省略号截断、徽章保留、不越界 |
| 未验证边界 | 真机物理旋转、重力方向流、中区竖滑手势、竖屏视频全屏、Dynamic Type 大字号与 Reduce Motion 本轮未逐项重跑（代码路径保留，上轮已测） | — |

### 2026-12-27 横竖屏切换卡顿与连续切换方向倒置复现及修复

| 项 | 复现证据 | 修复与验证 |
| --- | --- | --- |
| 手动切换卡顿 | 外部 XCUITest 计时：手动进/退全屏 1.91–2.35s（重力 1.05s）；App 日志 `awaitLandscape/awaitPortrait` 仅 0.08–0.14s，`present → cover appear` 0.03–0.11s；`drive` 每 80ms/150ms 重复 `requestGeometryUpdate`（`attempt=2`）、400ms 防抖窗口吞掉连续切换 | `withTransaction(disablesAnimations: true)` 让 cover 立即呈现/消失；`drive` 首次请求后等 250ms 避免重复请求打断系统旋转动画；去掉 `exitPortrait` 120ms 延迟与私有 API 兜底；400ms 防抖改 `pendingIntent` last-wins；`await` 轮询 10ms、超时 0.5s。修复后 App 内部 `trigger → cover appear` 约 0.13–0.27s，0 次 `request failed` / 超时，连续快速切换 5 轮全部通过 |
| 连续切换横屏方向倒置 | `XCUIDevice.shared.orientation = .landscapeLeft`（dev=3）→ 手动退出（窗口竖屏、设备仍左横）→ 手动全屏：修复前固定 `.landscapeRight`，窗口与设备方向相反（180° 倒置），见 `ui-repro-1/2/3-*.png` 与 `repro-app.log` | `OrientationManager.preferredLandscapeMask()` 跟随设备实际横屏方向（含当前窗口横屏方向），`PlayerOrientationCoordinator.changeOrientation` 手动按钮不再写死 `.landscapeRight`；移除私有 API 强改 `UIDevice` 方向。修复后同一序列 `awaitLandscape done` 0.102s、`reached landscape attempt=2` 在 0.011s 内到位、`geo=4` 与 `dev=3` 一致，见 `final-app.log` / `final-test.log` |
| 回归 | 外部 XCUITest `PlayerPiliPlusParityTests` 6 项全 passed（横向 seek、取消区、亮度/音量分区、中区竖滑进/退全屏、重力横竖屏状态机、竖屏视频按钮全屏）；`OrientationStressTests` 全 passed（手动 5 次、连续快速 5 轮、左横与右横）；`xcodebuild Debug iphonesimulator` BUILD SUCCEEDED；`scripts/check_sources.js` 103 个 Swift 文件通过 | 证据目录 `/tmp/biliplus-orient-20261227/`（脱敏，仅方向/耗时数据）。仍未验证：真机物理旋转与 ProMotion、听视频 `audioOnly` 下本轮未单独点测、真机自签安装 |

### 2026-12-27 连续切换横屏方向倒置真根因与修复（v0.3.7 后复现）

| 项 | 说明 |
| --- | --- |
| 真根因 | `UIDeviceOrientation` 与 `UIInterfaceOrientation` 的左右**命名相反**：设备左横 `dev=3` 对应界面右横 `geo=3`（mask `8`），设备右横 `dev=4` 对应界面左横 `geo=4`（mask `16`）。v0.3.7 把同名直接映射，`dev=3` 请求 `mask=16`、`dev=4` 请求 `mask=8`，窗口与设备物理方向正好相反 180°；且 `awaitLandscape()`/`drive()` 只看 `isLandscape`，窗口残留在相反横屏时直接 present，连续切换稳定倒置。复现日志：`/tmp/biliplus-orient-20261227-v2/before-app.log`（pid 89291） |
| 修复 | `OrientationManager.preferredLandscapeMask()` 改为正确映射（`.landscapeLeft → .landscapeRight`、`.landscapeRight → .landscapeLeft`、竖直/未知 → 双向 `.landscape`）；新增 `isLandscapeAligned()` 同时校验窗口与设备方向；`drive()` 进入时先按当前设备方向强制校正一次，每次重试取最新目标；重力与手动走同一入口；`[OrientDiag]` 打印 `mask/geo/dev/allow/fs` |
| 前后对比 | 修复前 `dev=3 → mask=16 → geo=4 dev=4`（倒置）；修复后 `dev=3 → mask=8 → geo=3 dev=3`、`dev=4 → mask=16 → geo=4 dev=4`（配对正确），`dev=1 → mask=24`（双向，系统自选）。`awaitLandscape` 中位 0.097s → 0.072s；高频截帧 `f005` 竖屏详情页 → `f006` 横屏全屏，无竖屏几何的全屏控件帧 |
| 回归 | 外部 XCUITest `OrientationV2Tests` 4/4 + `OrientationStressTests` 3/3 + `PlayerPiliPlusParityTests` 6/6 = **13/13 passed**；`xcodebuild Debug iphonesimulator` BUILD SUCCEEDED；`scripts/check_sources.js` 103 个 Swift 文件通过。未验证：真机物理旋转与 ProMotion、听视频 `audioOnly` 下方向切换、真机自签安装 |
