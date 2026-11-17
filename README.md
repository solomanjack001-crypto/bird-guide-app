# Birds

能听叫声的世界鸟类图鉴 — World Bird Guide with Calls（仓库名 bird-guide-app，App 名 Birds）

介绍全世界 11,011 种鸟类的图鉴 App：每种有图、有中文名、有分类与分布，还能听叫声、练听声辨鸟。目标上架 Apple App Store，与小红书「史前巨兽」鸟叫短视频系列共用数据底座、互相导流。

> 状态：规划阶段（2026-11-17 立项）。仓库为 Private。

## 定位与差异化

- **叫声是核心**：能听、能猜、能测验，不只是看图
- **中文优先**：中文名覆盖 10,947 种，中文辨识笔记 1,596 种，中国鸟种做深
- **短视频导流**：小红书「一分钟认识 16 种鸟叫」系列为 App 蓄水

对标花叔 birdalbum（同贴纸库做的网站）：他有图鉴+地图，没有叫声、没有中文深度、没有短视频入口。

## 数据底座

| 资产 | 内容 | 授权 |
|---|---|---|
| huashu-bird-sticker 贴纸 | 11,011 种，每种一张 AI 白边贴纸 | CC BY 4.0，可商用须署名 |
| 结构化数据 | AviList v2026 分类（45 目 249 科）、43 语言名、分布、体型、保护等级、eBird 编号 | MIT |
| 中文辨识笔记 | 1,596 种野外辨识要点 | CC BY-SA 4.0，上架前单独评估 |
| 叫声 xeno-canto | 全球鸟声库，按种匹配，新版 API 需 Key | 逐条过滤，只收可商用（BY / BY-SA） |
| 叫声 iNaturalist | 公开接口，EP01 样片已跑通 | 逐条过滤，只收可商用 |

贴纸全量约 550MB，不打包进 App：索引打包 + 图片 CDN 按需加载 + 中国鸟类离线包。

## 仓库结构（规划）

```
bird-guide-app/
├── README.md
├── docs/
│   ├── product-plan.md      # 产品方案（功能、差异化、变现）
│   ├── tech-stack.md        # 技术路线决策
│   ├── data-pipeline.md     # 数据管道：贴纸+叫声 -> App 数据库
│   ├── appstore-checklist.md # 上架清单（账号、审核、隐私政策）
│   └── roadmap.md           # 里程碑与排期
├── Birds/                   # SwiftUI 工程（Xcode，待数据包 v1 后初始化）
└── data-pipeline/           # 数据合成脚本（待数据包 v1 启动）
```

## 已拍板（泉，2026-11-17）

1. App 名字：**Birds**（注意：App Store 上架名须全球唯一，「Birds」单名大概率已被占，上架时用加长唯一名如「Birds · 世界鸟类图鉴」，App 内显示名仍为 Birds）
2. 技术路线：**SwiftUI 原生**
3. 平台：**只做 iOS**
4. 账号节奏：xeno-canto 现在就办（免费、解锁数据）；Apple Developer Program 等 MVP 接近完成时再办（$99/年从付款起算，开发期用免费 Apple ID 即可跑模拟器和真机）

第一步：Bodhi 建 App 专用数据包 v1（全量索引 + 中国常见种叫声先行）。

## 关联

- 产品方案全文：docs/product-plan.md
- 小红书样片 EP01：《清晨叫醒你的 16 种鸟叫》（已交付待验收）
- 空间：鸟类图鉴 App
