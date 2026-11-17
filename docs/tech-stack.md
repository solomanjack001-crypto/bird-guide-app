# 技术路线（待拍板，Bodhi 建议 Flutter）

## 建议：Flutter

- 一套代码出 iOS + Android，泉是 Android 开发，后续自己能维护、改得动
- 先只上架 iOS 也行，Android 随时跟，不用重写
- 图鉴类 App 主要是列表、详情、音频播放，Flutter 性能完全够

## 备选：SwiftUI 原生

- iOS 体验上限更高，但泉要新学，且只有 iOS 一端，Android 要再写一遍

## 关键技术决策

- **图片**：不打包 550MB 贴纸。App 内置索引（SQLite，几十 MB），图片走 CDN 按需加载 + 本地缓存；离线包按地区/分类打包下载
- **音频**：叫声文件同样 CDN 按需，物种页预加载；每条音频带 license + recordist + source_url 字段
- **数据**：本地 SQLite 为主，无需账号系统（MVP 不做登录，降低审核与隐私成本）
- **CDN 候选**：Cloudflare R2 / jsDelivr（贴纸库已在 GitHub，可先走 jsDelivr 验证，后迁自有 CDN）

## 待定

- [ ] Flutter vs SwiftUI（泉拍板）
- [ ] 先 iOS vs 双端（泉拍板）
- [ ] CDN 选型（数据包 v1 时定）
