# data/ — 数据包生产线

前后端分离约定：**数据包不进 Git 历史**，以 GitHub Release 附件形式发布（tag `datapack-v*`），前端（iOS App）和后端服务按版本从 Release 下载 `birds.sqlite` + `manifest.json`。

## 目录

- `raw/`：上游原料（huashu-bird-sticker 的 species.json 等），不入库，构建脚本自动拉取
- `pack/`：产物。`birds.sqlite` 不入库（走 Release）；`manifest.json`、`licenses.csv` 入库作版本记录
- `build_pack.py`：原料 → 统一库 birds.sqlite（字段规范与来源归类见 `docs/data-sources.md`）
- `build_calls.py`：给 calls 表匹配叫声（xeno-canto 为主、iNaturalist 精选补充）
- `build_manifest.py`：由 birds.sqlite 生成 manifest.json + licenses.csv

## 重建顺序

```bash
python3 build_pack.py && python3 build_calls.py && python3 build_manifest.py
```
