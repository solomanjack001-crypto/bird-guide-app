# App Store / Google Play 上架清单

状态：2026-11-20 启动上架准备。**名字已定（泉 2026-11-20 晚）：Alcedo，中文「翠语」，副标题 Bird Sound ID & Field Guide**——已全量落地（启动页字标、双端桌面名：中文翠语/繁体翠語/其他 Alcedo、App 内文案、隐私页）。开发者账号生效当天先建 App Store Connect 记录抢注「Alcedo」（备选组合名「翠语 Alcedo」）。

## 已就绪

- [x] 隐私政策页（中英双语）：https://tangoai.club/birds/privacy.html
- [x] App 内署名页（数据来源与许可：AviList / IOC / AVONET / xeno-canto / iNaturalist / Wikimedia Commons / Tierstimmenarchiv / 花叔贴纸库）
- [x] App 图标定版（双端已装）、启动页 + 欢迎页定版
- [x] 数据包 v1.5.3（内置 + 后台热更新）、双端功能完整（发现 / 图鉴 / 猜叫声 / 我的）
- [x] 27 语种 UI（上架时商店页本地化优先 15–20 个主力语种——泉 2026-11-20 定）

## 定价与付费（泉 2026-11-22 拍板）

- 模式：免费下载 + IAP 一次性买断解锁全库（非订阅）。**首发价 $4.99，后续涨到 $9.99**。市场对照（2026-11-22 查）：图鉴买断标杆 Sibley Birds $19.99、iBird Pro 订阅 $9.99/年、AI 识别类订阅 $30–60/年、Merlin 等机构系全免费。
- 免费层：30+ 个常见物种（名单送审前定稿）照片 + 全部录音完整开放；其余物种贴纸与基本资料可见，照片/录音触发付费墙；猜叫声用免费池出题。
- 第一版不做账号系统：IAP 凭证本地校验 + 恢复购买。跨平台权益同步（如需）留待账号系统立项后再议。

## 须泉本人办（Bodhi 代办不了）

### Apple Developer Program 注册步骤
1. 备一张能付美元的 Visa/Mastercard 实体卡（国际卡在 Oracle/AWS 多次被拒，提前确认可用）。
2. 用已有 Apple ID 打开 developer.apple.com → Account → 加入 Apple Developer Program（个人身份注册，按提示完成身份验证，可能要求身份证件与人脸核验）。
3. 付款 $99/年；审核通常数天，最长预留 1–2 周。
4. 账号生效当天告诉 Bodhi：先在 App Store Connect 建 App 记录抢注商店名（名字须已定），再配证书与 TestFlight。

### Google Play 注册步骤
1. play.google.com/console 注册开发者账号，$25 一次性，身份验证。
2. 注意：新个人账号上架正式版前，必须先做封闭测试（≥12 名测试者、持续 14 天）——注册完成后尽早建封闭测试轨道，把周期跑起来。
3. 目标 API：现工程 target SDK 36，满足现行要求。

## Bodhi 准备（送审前）

- [ ] 商店截图：双端各尺寸（iPhone 6.9"/6.5"、Android 手机），取景：发现页 / 图鉴 / 详情画廊 / 全屏看图 / 猜叫声 / 详情录音
- [ ] 商店文案定稿（草稿见下，名字定了再收口）
- [ ] 年龄分级问卷（双端）：无暴力/无赌博/无用户生成内容外发，反馈功能如实申报 → 预期 4+ / Everyone
- [ ] 付费墙 + IAP 接入（双端 StoreKit / Play Billing）：买断 $4.99（首发）解锁全库、恢复购买、30+ 物种免费池名单定稿并落地
- [ ] 日志管理：App 本地滚动日志 + 崩溃/报错时上传 birds-api 新端点 `/v1/logs`，后台可查
- [ ] 闪退分析：用商店自带通道（App Store Connect 崩溃报告 + MetricKit / Play Console Android vitals），零第三方 SDK，送审后开通查看
- [ ] 隐私页改口径：现行「不收集任何数据」须随日志上传与 IAP 上线同步修订（中英双语）
- [ ] App 隐私问卷（App Store「App 隐私」+ Play「数据安全」）：日志按「诊断数据」申报；反馈内容按「用户内容」申报（用户主动提交）；购买由商店处理、无账号无标识符收集
- [ ] 第三方素材授权文件包（贴纸 CC BY 署名、数据 MIT/CC、叫声逐条授权清单 licenses.csv）— 审核问 IP 时直接交

## 商店文案草稿（名字待定，先备内容）

### 中文
- 副标题（30 字内）：11,011 种鸟 · 98 万条真实录音
- 描述要点：全球 11,011 种鸟类图鉴（AviList v2026 分类体系）；9,972 种可听真实野外录音；52,000+ 张实拍照片（摄影师署名与许可逐张标注）；按目/科浏览、中文/英文/拉丁名搜索；每日一鸟、猜叫声；收藏与收听历史；数据包内置、离线可用、后台自动更新；27 种界面语言。

### English
- Subtitle: 11,011 species · 980k real recordings
- Description points: a field guide to all 11,011 bird species of the world (AviList v2026 taxonomy); real field recordings for 9,972 species; 52,000+ real photos, each credited with its license; browse by order and family, search in English / Chinese / Latin; Daily Bird and a guess-the-call quiz; favorites and listening history; data bundled for offline use with background updates; UI in 27 languages.

### 关键词（100 字符内，中/英各一份，送审前定稿）
鸟类图鉴,观鸟,鸟叫,鸟鸣,认鸟,世界鸟类,bird guide,bird calls,birdsong,field guide,ornithology

## 干净安装验收（送审前必做，双端各走一遍）

1. 删除 App 后重新安装（iOS 模拟器或真机、Android 真机各一遍）。
2. 首启：启动页（页脚文案随系统语言）→ 欢迎页封面 → 引导 3 页 → 进入发现页，全程不联网下载数据包（内置包本地解压）。
3. 发现页：每日一鸟可播；生境标签横滑正常。
4. 图鉴：切换目时左侧选中不丢；点物种进详情；从详情返回仍在原目。
5. 详情：照片画廊滑动、点图进全屏看图（左右切换、双指放大、双击还原）、署名行正确；录音点播（精选秒开）、加载更多分页；翼长等数据完整显示；无贴纸来源字样。
6. 猜叫声：题目加载、音频可播、答完出结果卡。
7. 我的：收藏/历史计数真实、反馈能提交。
8. 切系统语言（如 English）重开：UI 与鸟名跟随切换。
9. 断网冷启动：图鉴与已镜像录音离线可用。

## 风险提示

- 国际卡付款在 Oracle/AWS 等平台多次被拒，开发者账号付款提前备好可用卡。
- 辨识笔记为 CC BY-SA 4.0（传染性），App 内使用方式上架前单独评估，必要时只用数据不用笔记全文。
- 图标造型源自一张无明确授权的飞姿照片、经 AI 全幅重绘（泉 2026-11-20 知情后定版）；如审核或权利方问询，备选方案是改用 CC BY-SA 的 F2 造型重做图标。
- App Store 审核常见问询：第三方内容（录音/照片）的授权证明 → 用授权文件包回应；账号删除条款不适用（无账号系统）。
