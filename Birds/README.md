# Birds（iOS 前端）

SwiftUI 原生 App，显示名 **Birds**，Bundle ID `com.solomanjack.birds`，最低 iOS 17。

## 打开与运行

1. 需要 **Xcode 16 或更新版本**（工程用了 Xcode 16 的文件夹同步格式，`Birds/Birds/` 里新建的 Swift 文件会自动进工程，不用手动加引用）。
2. 双击 `Birds.xcodeproj` 打开，选一台 iOS 17+ 模拟器或真机，点 Run。
3. 签名：工程是自动签名。真机运行要在 Xcode 里登录你自己的 Apple ID（免费 Personal Team 即可），并在本机信任开发者证书。
4. 数据包已全量集成进 App（泉 2026-11-20 拍板）：首次启动直接解压内置的 birds.sqlite.gz（约 22MB），零等待、离线可用；之后每次启动会静默检查新版数据包并在后台热更新。内置包文件不进 git：Xcode 构建时有脚本阶段（Stage Bundled Datapack Seed）自动检查、缺失时跑 `scripts/fetch-bundled-pack.sh ios` 拉取验签（与 Android 的 Gradle fetchBundledPack 对齐）；也可以手动先跑一次该脚本。种子实在缺失时 App 自动回退到首启联网下载，不会卡住。

## 架构

前后端分离，后端不在 App 里：

| 层 | 内容 |
|---|---|
| 本地数据 | `BirdDatabase`（SQLite3 C API 只读封装）打开 Application Support 里的 `birds.sqlite`：图鉴浏览、搜索、物种页、署名页全部走本地，离线可用 |
| 数据包分发 | `DataPackManager` 向后端 `/v1/manifest` 查版本，从 GitHub Release 下载 gz，用 Compression 框架流式解压（gzip 头手工跳过 + raw DEFLATE 解码） |
| 后端 API | `BirdsAPI` 调 birds-api.solomanjack001.workers.dev：`/v1/manifest`、`/v1/daily-bird`、`/v1/quiz`、`/v1/feedback` |
| 本地状态 | `FavoritesStore`（收藏存 UserDefaults）、`AudioPlayer`（AVPlayer 单例，叫声与 quiz 共用） |

## 四个 Tab

- **图鉴**：目 → 科 → 物种三级浏览 + 顶部搜索（中文名 / 英文名 / 学名 / 拼音）。物种页含贴纸图（jsDelivr CDN 按需加载）、分类、辨识笔记（1,596 种有中文笔记）、体型生态、分布、叫声播放（带录音者与许可证）。
- **每日一鸟**：后端按日期排期或轮换出 species_id，App 在本地图鉴里解析展示。
- **猜叫声**：后端出题（4 选 1），播音频、判分、看成绩，可重开一组。
- **我的**：收藏列表、数据来源与授权（读数据包 sources 表）、反馈与纠错（提交到后端 D1）。

## 已知取舍（v0.1）

- 数据包下载没有进度条，只有阶段提示（检查 / 下载 / 解压）。
- 贴纸图走 jsDelivr CDN 在线加载，未做本地缓存；中国鸟种离线图包在后续版本。
- App 图标是占位（只有 1024 空槽），上架前要补正式图标。
- 代码在 Linux 环境编写，未经本机编译；第一次在 Xcode 打开如有个别编译报错，把报错发回给 Bodhi 修。
