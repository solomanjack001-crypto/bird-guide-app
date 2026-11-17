# 数据管道

目标产物：App 专用数据包 v1 = `birds.sqlite` + `manifest.json` + 授权清单 `licenses.csv`

## 输入

1. huashu-bird-sticker：贴纸图、结构化 JSON（分类/多语言名/分布/体型/保护等级/eBird 编号）、中文辨识笔记
2. xeno-canto API v3（Key 已于 2026-11-17 存入 custom.xeno-canto 连接器并实测可用）：按拉丁名匹配叫声。注意 v3 只接受标签查询（如 `gen:Parus sp:major`），不支持自由文本；返回的 `lic` 是 CC 许可证 URL，须在本地筛掉 BY-NC / BY-NC-ND 等非商用授权，只留 CC BY 与 CC BY-SA（实测大山雀 9,486 条录音中靠前结果多为 NC，筛选是硬步骤）
3. iNaturalist 公开接口：补充叫声源（EP01 已验证可行）

## 处理规则（硬约束）

- 叫声授权口径（2026-11-17 泉改规矩）：个人 App、目前不收费，**叫声直接按质量匹配、不设商用门槛**；但每条仍记录许可证并打 `commercial_ok` 标记，将来若收费/接广告，一条查询即可筛出需替换的 NC/ND 条目（注：小红书短视频线是公开商用发布，仍按原口径只用 CC BY / BY-SA）
- 每条素材保留出处字段：source、recordist/author、license、url
- 音频统一处理：截取最响亮片段、统一响度（样片已验证流程）
- 贴纸图片统一尺寸/压缩，生成 CDN 路径表，不进 App 包

## 步骤

1. 拉贴纸库索引 → 生成 species 表（11,011 行）
2. 匹配叫声（xeno-canto 优先，iNaturalist 补充）→ calls 表
3. 合并中文辨识笔记 → notes 表（1,596 行，标注 BY-SA）
4. 产出 licenses.csv + 署名页文案
5. 先行子集：中国常见种（EP01 的 16 种 + 扩展）优先跑通，再扩全量
