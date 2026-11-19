# 技术路线（已拍板 2026-11-17：SwiftUI + 只做 iOS）

## 决定

- **SwiftUI 原生**，只做 **iOS**，不做 Android（泉 2026-11-17 拍板，取代此前 Flutter 建议）
- 开发机：泉的 Mac + Xcode；免费 Apple ID（Personal Team）即可在模拟器和自己 iPhone 上跑，开发期不需要付费开发者账号
- 付费 Apple Developer Program 等 MVP 接近完成时再办（见 docs/appstore-checklist.md 的账号节奏）

## 关键技术决策

- **图片**：不打包 550MB 贴纸。App 内置索引（SQLite / SwiftData，几十 MB），图片走 CDN 按需加载 + 本地缓存；离线包按地区/分类打包下载
- **音频**：叫声文件同样 CDN 按需，物种页预加载；每条音频带 license + recordist + source_url 字段；播放用 AVFoundation
- **数据**：本地优先，无需账号系统（MVP 不做登录，降低审核与隐私成本）
- **分发**：全部自有服务器（tangoai.club，2026-11-19 泉拍板）：数据包、贴纸、精选音频、照片均从 tangoai.club/birds/ 静态分发；GitHub Release + Worker 代理保留为旧版 App 的兼容通道；R2 方案搁置

## 播放与数据分工（已拍板 2026-11-18）

泉提出「物种分类放前端、图片音频放后端」，讨论后定为以下分工（即现行架构，补齐缓存与播放器完整度）：

- **播放器**：系统 **AVPlayer 自研引擎**，不用第三方库（AVAudioPlayer 不能播远程流；AudioKit 过重）。待补齐清单：锁屏/线控（MPNowPlayingInfoCenter + MPRemoteCommandCenter）、录音列表队列连播、边播边缓存（已播录音落本地）、音频打断恢复、加载失败自动重试一次。注：原型团队警告的浏览器 ORB 拦截是网页端问题，原生 AVPlayer 直放远程音频不受影响。
- **物种/分类数据**：**不打包进 App**，维持可下载数据包（birds.sqlite，现行 66MB / gz 20MB）：下载后即本地 SQLite、全程离线可用，且数据修订（如 v1.3）可热更新、不走 App 发版审核。内置精简种子包是后续可选优化，非现在。
- **图片**：贴纸已自托管（2026-11-19，数据包 v1.4.1 起 cdn_url 指向 tangoai.club/birds/stickers/），不再走花叔仓库的 jsDelivr；App 按需加载，磁盘缓存待补。
- **音频**：现阶段 **直连 xeno-canto 流式播放 + 本地缓存**，不全量镜像（精选约 2.9 万条、全量数 GB，R2 未开通）；后端代理仅作兜底选项；将来做离线包/精选镜像时按数据包内记录的来源与许可迁移。已知硬限制：XC 上 163 个物种录音被禁下载（无 file_url），任何架构下都不可播，App 内播放钮置灰处理。

## 后端（2026-11-17 拍板静态分发 + 薄 API；2026-11-19 泉改定 API 自托管）

- 数据包/图片/音频走静态分发（见上），动态需求只有每日一鸟、题库、反馈、远程配置
- API 层：**自托管在 tangoai.club 服务器**（2026-11-19 迁移完成）：Python 3 标准库服务 `backend/selfhost/server.py`，systemd 单元 `birds-api` 监听 127.0.0.1:8737，nginx 扩展配置反代 `/v1/` 与 `/health`；接口 daily-bird / quiz / feedback 与原 Worker 逐字兼容（每日一鸟轮转结果已与 Worker 对照一致）
- 动态数据：服务器本地 SQLite（`/opt/birds-api/birds-api.sqlite`），只放排期/反馈小表；物种大数据永远留在数据包里，App 离线可用、后端故障不影响核心功能
- Cloudflare Worker + D1 保留为旧版 App 的兼容通道（manifest/pack 代理、daily-bird/quiz/feedback 旧实现），不再是主路径
- 仓库 monorepo：`Birds/`（前端）+ `backend/`（Worker 旧实现 + `selfhost/` 自托管服务）+ `data/`

## 待定

- [x] 最低 iOS 版本：工程已按 iOS 17 建（2026-11-17 骨架），如需改在工程设置里调
- [x] Bundle ID：工程已用 com.solomanjack.birds，办开发者账号时定稿
