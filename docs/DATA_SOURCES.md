# CoolRoute Tokyo 移动版 — 数据源登记表

本文档登记本 Flutter 移动端打包的所有运行时数据。本仓库**不重新获取原始数据**，而是把原 Web 项目
`D:\Code\CoolRoute_Tokyo` 处理后的静态产物直接复制到 `assets/`。因此来源、许可证与预处理说明以
原项目 [DATA_SOURCES.md](../DATA_SOURCES.md) 为准，本文档补充移动端特有的打包信息。

`ready` = 已接入并随 APK 发布；`not_started` = 未接入。

## 概览

| 数据 | 发布机构 | 许可证 | 状态 | 本地路径 |
|---|---:|---:|---|---|
| 道路步行网络 Browser Graph（旧 Demo） | OpenStreetMap contributors | ODbL | `ready` | `assets/data/graph.json` |
| **道路步行网络 Browser Graph（东京23区）** | OpenStreetMap contributors | ODbL | `ready` | `assets/data/graph_tokyo23.bin.gz` |
| 环境 metadata（绿色/饮水处理记录） | 东京都都市整备局 / 东京都水道局 | CC BY | `ready` | `assets/data/environment_metadata.json` |
| **环境 metadata（东京23区）** | 东京都都市整备局 / 东京都水道局 | CC BY | `ready` | `assets/data/environment_metadata_tokyo23.json` |
| Demo 内饮水点 GeoJSON | 东京都水道局 | CC BY | `ready` | `assets/data/drinking_stations.geojson` |
| **东京23区饮水点 GeoJSON** | 东京都水道局 | CC BY | `ready` | `assets/data/drinking_stations_tokyo23.geojson` |
| 建筑阴影 Sidecar（旧 Demo） | 国土交通省 Project PLATEAU | PLATEAU Site Policy | `ready` | `assets/data/shade.json` |
| **建筑阴影（东京23区，内嵌 bin）** | 国土交通省 Project PLATEAU | PLATEAU Site Policy | `ready` | `assets/data/graph_tokyo23.bin.gz`（scenarios=3） |
| **全城日阴栅格瓦片（3 场景 z12–14）** | 由 `graph_tokyo23.bin.gz` 派生 | — | `ready` | `assets/tiles_shade/` |
| 离线 OSM 底图瓦片（旧 Demo） | OpenStreetMap contributors | ODbL | `ready`（已并入 23 区集合） | `assets/tiles/` |
| **离线 OSM 底图瓦片（东京23区 z10–15）** | OpenStreetMap contributors | ODbL | `ready` | `assets/tiles/` |
| **全城热暴露栅格瓦片（东京23区 z12–15）** | 由 `graph_tokyo23.bin.gz` 派生 | — | `ready` | `assets/tiles_heat/` |
| 街路树 / PLATEAU / 气象 | 各发布机构 | — | `not_started` | — |

## 6. 东京23区数据（2026-08-22 迁移）

- **`assets/data/graph_tokyo23.bin.gz`（34.2 MB）**：CRGR v1 紧凑二进制图，
  **409,472 节点 / 1,206,772 有向边 / 3 个日阴场景**（shade[edge×3+scenario]，2026-08-22 发布），
  东京23区 bbox `[139.559, 35.528, 139.918, 35.818]` 全覆盖。
  来源为 pipeline 重建产物 `D:\Code\coolroute-data-pipeline\app\public\data\graph_tokyo23.bin.gz`
  （含 green/water/阴影；阴影质量：有效建筑 1,768,239，LOD2 31,727 + LOD1 兜底 1,736,512，失败 mesh 为空）。
  与 Web 仓库 `public/data/` 中**旧的 78MB 缺陷图（327,240 边、覆盖约一半 23 区）不同**，请勿混用。
- **`assets/data/drinking_stations_tokyo23.geojson`**：东京23区内 **567 个**官方饮水点
  （东京都水道局 Tokyowater Drinking Station，CC BY）。
- **`assets/data/environment_metadata_tokyo23.json`**：23 区 green/water 处理记录。
- **`assets/data/shade_metadata_tokyo23.json`**：阴影处理记录（671 mesh、LOD 统计、生成时间）。
- **日阴（23 区）**：已接入移动端——shade-aware 路由（Balanced/Coolest 用
  `(1-0.25)×base + 0.25×(1-shade)`）、日阴指标与 shade-aware 对比、场景切换（09:00/12:00/15:00）、
  全城日阴瓦片（`assets/tiles_shade/{场景}_{z}_{x}_{y}.png`，z12–14，`tools/build_shade_tiles.py` 生成，
  透明度随 shadeScore；z15 由 z14 回退放大）。
- **离线底图瓦片（23 区 z10–15）**：`assets/tiles/` 共 **1595 张**（约 49.3MB），
  获取源 `https://tile.openstreetmap.de/{z}/{x}/{y}.png`，抓取脚本 `tools/fetch_tiles_tokyo23.ps1`
  （bbox `[139.559, 35.528, 139.918, 35.818]`，z10–15）。
- **全城热暴露瓦片（23 区 z12–15）**：`assets/tiles_heat/` 共 **1582 张**（约 12.3MB），
  由 `tools/build_heat_tiles.py` 直接从 CRGR bin 渲染（每条边按 Heat Exposure 颜色绘制到
  透明底瓦片），叠加到底图上实现全城热暴露图层。边颜色与 `exposureLayerPresentation`
  渐变（低 #2A9D8F → 中 #F4A261 → 高 #C44536，0.7 分界）一致。
  重新生成：`conda-env\python.exe tools/build_heat_tiles.py assets/data/graph_tokyo23.bin assets/tiles_heat`。

## 1. 道路步行网络 `assets/data/graph.json`

- **来源：** 原 Web 项目 `public/data/graph.json`（M2/M4 产物，Browser Graph Schema `1.1.0`）
- **结构：** `metadata` + `nodes{id:{id,lat,lon}}` + `edges[{id,source,target,length,geometry,green_score,water_penalty}]`
- **规模：** 5,350 Node / 16,046 条有向 Edge，EPSG:4326
- **覆盖：** 边界 `[139.744, 35.672, 139.771, 35.694]`（皇居東側・丸の内・東京駅周辺）
- **许可证：** ODbL（OSM 数据派生），须显示 attribution
- **获取时间：** 原项目 2026-08-17（OSM）～ 2026-08-18（环境 enrichment）
- **打包时间：** 2026-08-19 复制进本仓库
- **处理方法：** 原项目 OSMnx `network_type="walk"` 获取 + 离线绿色/饮水 enrichment；本仓库不修改文件

## 2. 环境 metadata `assets/data/environment_metadata.json`

- **来源：** 原 Web 项目 `public/data/environment_metadata.json`
- **内容：** 绿色覆盖、饮水点处理的统计记录与数据源 SHA-256 摘要
- **许可证：** 派生自 CC BY 官方数据（緑のオープンデータ / Tokyowater Drinking Station）

## 3. 饮水点 `assets/data/drinking_stations.geojson`

- **来源：** 原 Web 项目 `public/data/drinking_stations.geojson`
- **内容：** Demo 内 5 个官方饮水点（东京都水道局 Tokyowater Drinking Station，CC BY）
- **注意：** 站点数量不代表路线经过；站点开放时间/可达性未建模

## 4. 建筑阴影 `assets/data/shade.json`

- **来源：** 原 Web 项目 `public/data/shade.json`（M10 产物）
- **数据集：** Project PLATEAU Chiyoda-ku 2023（国土交通省 Project PLATEAU，PLATEAU Site Policy）
- **schemaVersion：** `1.0.0`；`edgeCount` 16046，与 `graph.json` 的 `roadGraphSchemaVersion`/`roadGraphGeneratedAt` 严格匹配
- **获取时间：** 原项目 2026-08-21 生成；本仓库 2026-08-21 复制
- **内容：** `edgeShadeScores` 为每条 Edge 在 `09:00`/`12:00`/`15:00` 三个场景的 `shadeScore`
  （固定 `2026-09-23` JST 离线投影计算，范围 `[0,1]`）
- **处理：** LOD2 优先、完整 LOD1 兜底；高度取 `max(Z)-min(Z)`；详细见 [METHODOLOGY.md](METHODOLOGY.md)
- **加载：** `lib/routing/shade_loader.dart` + `shade_context.dart`；加载失败时回退 `base-only`（绿・給水のみ），不伪造数据

## 5. 离线底图瓦片 `assets/tiles/`

模拟器/真机无网络或官方 OSM 瓦片服务器不可达时，App 仍可显示底图。

- **数据：** OpenStreetMap 标准样式栅格瓦片，数据源自 OSM contributors（ODbL）
- **获取源：** `https://tile.openstreetmap.de/{z}/{x}/{y}.png`
  （官方 `tile.openstreetmap.org` 在本机网络不可达，GET 被中间网络统一替换为占位图；`tile.openstreetmap.de` 可达且同为标准 OSM 样式）
- **获取时间：** 2026-08-20
- **空间覆盖：** 按 Demo 边界 `[139.744, 35.672, 139.771, 35.694]` 每侧扩展 2 张瓦片
- **缩放级别：** z12–z17；App `MapOptions.maxZoom = 17`、`minZoom = 12`
- **规模：** 510 张 PNG，约 14.4 MB
- **文件名：** 拍平为 `{z}_{x}_{y}.png`（Flutter pubspec 目录资产不递归，嵌套 `{z}/{x}/{y}` 目录不会被打包）
- **加载：** `lib/widgets/bundled_tile_provider.dart` 拼接路径，`AssetImage` 读取
- **归属：** 地图右下角显示「© OpenStreetMap contributors」
- **重新打包脚本：** `C:\Users\FRORE\AppData\Local\Temp\opencode\fetch_tiles.ps1`（更换 URL 基址后重跑）

### 许可说明

离线瓦片仅供黑客松 Demo 本地演示使用，并非 OSM 官方离线分发渠道。正式发布如需离线底图，应改用
有明确离线许可的地图服务或自建瓦片服务。

## 数据获取失败时的统一行为

```text
官方数据源 -> 尝试获取 -> 失败时明确报告（如 OSM 官方瓦片不可达）
                 -> 保留 Loader -> 要求人工提供官方文件
```

禁止生成假数据、将 `synthetic` 数据说成真实数据、悄悄切换到 Kaggle/第三方博客/无法验证来源的数据，
或为了让程序运行而硬编码看似合理的数值。