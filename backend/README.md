# Birds API — backend

**已上线（2026-11-17）：https://birds-api.solomanjack001.workers.dev**（经 Cloudflare 控制台部署，D1 birds-db 已绑定，feedback 实测可写）。仓库代码为源码真相，控制台里是打包后的单文件版；后续更新优先用 wrangler 部署，控制台粘贴为备选。

薄 API 层，跑在 Cloudflare Workers 上。设计原则：**App 离线要用的数据全部在数据包里**（`data/pack/birds.sqlite`，按版本从 Release / R2 下载），后端只管小而动态的东西。后端挂了，App 查鸟、听叫声不受影响。

## 分层

| 层 | 载体 | 内容 |
|---|---|---|
| 数据分发 | GitHub Release → 后迁 Cloudflare R2 | `birds.sqlite.gz` + `manifest.json`（版本化数据包）；贴纸先走 jsDelivr，后镜像 R2 |
| API | 本目录的 Worker（TypeScript） | 下表 4 个接口 |
| 动态数据 | Cloudflare D1（托管 SQLite） | `daily_bird` 排期、`feedback`、`app_config`，见 `schema.sql` |

## 接口（v1 最小集）

| 方法与路径 | 说明 |
|---|---|
| `GET /health` | 存活检查 |
| `GET /v1/manifest` | 当前数据包版本、下载地址、sha256、计数（App 启动时查更新用） |
| `GET /v1/daily-bird` | 今日一鸟：先查 D1 排期表，无排期则按日期确定性轮换（全球同日同鸟）。只返回 species_id，详情由 App 在本地库里查 |
| `GET /v1/quiz?count=5` | 听声猜鸟：从 `src/data/quiz_seed.json`（数据包 calls 表优选，每种一条）组题，4 选 1，带录音出处与许可证 |
| `POST /v1/feedback` | 反馈/纠错入 D1：`{type, species_id?, message, contact?, app_version?, platform?}` |

无 D1 时所有接口优雅降级（daily-bird 走轮换、feedback 返回已接收未入库），方便先跑通再接库。

## 本地跑

```bash
cd backend
npm install
npm run dev            # 本地 Worker + 本地 D1，无需登录 Cloudflare
npm run db:schema:local  # 另开终端：给本地 D1 建表
npm run typecheck
```

## 上线（需要泉的 Cloudflare 账号，一次性）

部署要登录 Cloudflare，这一步只能在泉的 Mac 上做（或由泉经安全录入给 API Token）：

```bash
npx wrangler login        # 浏览器 OAuth 登录泉的 Cloudflare 账号
npm run db:create         # 建 D1，把返回的 database_id 填进 wrangler.toml
npm run db:schema:remote  # 建表
npm run deploy            # 发布到 birds-api.<账号子域名>.workers.dev
```

免费层：Workers 10 万次请求/天、D1 免费额度、R2 10GB 存储 + 出口免费，个人 App 阶段成本 0 元。

## 已知取舍与待办

- quiz 的答案随题目一起下发、App 本地判对错（休闲题库可接受；将来若做排行榜再改服务端判定）。
- quiz 种子为 EP01 的 16 种 featured 集（iNaturalist，全部 CC BY 4.0、带音频直链；数据包 v1.1 起）。注意黄鹂（Oriolus chinensis）在 xeno-canto 被禁下载，只能用这条 iNaturalist 录音。叫声覆盖扩到中国常见种后，改由数据生产线生成 `quiz_seed.json`。
- 数据包下载走 Worker 代理 `GET /v1/pack/<file>`（2026-11-18 改）：仓库是私有的，Release 附件匿名下载是 404，App 下不到。Worker 用密钥 GH_TOKEN（细粒度令牌、只读 bird-guide-app 的 Contents）向 GitHub API 取附件并流式转发；manifest 里的 downloads 已改为本站地址，App 无需改动。R2 公开镜像原为首选方案，但开通 R2 必须绑卡且支付处理失败（2026-11-18 实测），暂缓；将来 R2 开通后可把 downloads 切回直链。
