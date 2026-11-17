# 技术路线（已拍板 2026-11-17：SwiftUI + 只做 iOS）

## 决定

- **SwiftUI 原生**，只做 **iOS**，不做 Android（泉 2026-11-17 拍板，取代此前 Flutter 建议）
- 开发机：泉的 Mac + Xcode；免费 Apple ID（Personal Team）即可在模拟器和自己 iPhone 上跑，开发期不需要付费开发者账号
- 付费 Apple Developer Program 等 MVP 接近完成时再办（见 docs/appstore-checklist.md 的账号节奏）

## 关键技术决策

- **图片**：不打包 550MB 贴纸。App 内置索引（SQLite / SwiftData，几十 MB），图片走 CDN 按需加载 + 本地缓存；离线包按地区/分类打包下载
- **音频**：叫声文件同样 CDN 按需，物种页预加载；每条音频带 license + recordist + source_url 字段；播放用 AVFoundation
- **数据**：本地优先，无需账号系统（MVP 不做登录，降低审核与隐私成本）
- **CDN**：目标 Cloudflare R2（数据包、贴纸镜像、精选音频）；过渡期数据包走 GitHub Release、贴纸走 jsDelivr

## 后端（已拍板 2026-11-17：静态分发 + Workers 薄 API + D1）

- 不租传统服务器：数据包/图片/音频走静态分发（见上），动态需求只有每日一鸟、题库、反馈、远程配置
- API 层：Cloudflare Workers（TypeScript），骨架已建于仓库 `backend/`，接口 manifest / daily-bird / quiz / feedback，本地实测通过；部署需泉的 Cloudflare 登录（一次性）
- 动态数据：Cloudflare D1（托管 SQLite），只放排期/反馈/配置小表；物种大数据永远留在数据包里，App 离线可用、后端故障不影响核心功能
- 仓库 monorepo：`Birds/`（前端，骨架已建）+ `backend/` + `data/`

## 待定

- [x] 最低 iOS 版本：工程已按 iOS 17 建（2026-11-17 骨架），如需改在工程设置里调
- [x] Bundle ID：工程已用 com.solomanjack.birds，办开发者账号时定稿
