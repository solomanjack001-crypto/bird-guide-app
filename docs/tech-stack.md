# 技术路线（已拍板 2026-11-17：SwiftUI + 只做 iOS）

## 决定

- **SwiftUI 原生**，只做 **iOS**，不做 Android（泉 2026-11-17 拍板，取代此前 Flutter 建议）
- 开发机：泉的 Mac + Xcode；免费 Apple ID（Personal Team）即可在模拟器和自己 iPhone 上跑，开发期不需要付费开发者账号
- 付费 Apple Developer Program 等 MVP 接近完成时再办（见 docs/appstore-checklist.md 的账号节奏）

## 关键技术决策

- **图片**：不打包 550MB 贴纸。App 内置索引（SQLite / SwiftData，几十 MB），图片走 CDN 按需加载 + 本地缓存；离线包按地区/分类打包下载
- **音频**：叫声文件同样 CDN 按需，物种页预加载；每条音频带 license + recordist + source_url 字段；播放用 AVFoundation
- **数据**：本地优先，无需账号系统（MVP 不做登录，降低审核与隐私成本）
- **CDN 候选**：Cloudflare R2 / jsDelivr（贴纸库已在 GitHub，可先走 jsDelivr 验证，后迁自有 CDN）

## 待定

- [ ] 最低 iOS 版本（建议 iOS 17，SwiftData 可用）
- [ ] CDN 选型（数据包 v1 时定）
- [ ] Bundle ID（建议 com.solomanjack.birds，办开发者账号时定稿）
