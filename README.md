# CoolRoute Tokyo（Flutter 移动版）

东京高温环境下步行路线推荐的 Android 应用。本目录是原 React Web 版
（`D:\Code\CoolRoute_Tokyo`）用 Flutter 重构的移动端版本，遵循原项目风格但采用移动端 UI 排版。

Demo 只比较三种路线意图：**Fastest Route**、**Balanced Route**、**Coolest Route**，
路线对比基于道路网各边的模型估计热暴露（**Heat Exposure Score / 热暴露评分**，非临床结果）。
Balanced/Coolest 已接入 **Building Shade**（建筑阴影）日陰场景（09:00/12:00/15:00），
Fastest 仍严格只用距离。

## 东京23区（Tokyo23）规模（2026-08-22 迁移）

移动端已从「皇居東側・丸の内・東京駅周辺」小 Demo 扩展为 **东京23区全域**：

| 项 | 值 |
|---|---|
| 路网 | **409,472 节点 / 1,206,772 有向边**（紧凑二进制 `graph_tokyo23.bin.gz` 28.7MB，CRGR v1） |
| 饮水点 | 东京23区官方 **567 点**（`drinking_stations_tokyo23.geojson`） |
| 底图 | 23 区 bbox **z10–15 离线瓦片 1595 张**（49.3MB，`tools/fetch_tiles_tokyo23.ps1`） |
| 热暴露图层 | **全城预渲染栅格热瓦片** 1582 张（z12–15，12.3MB，`tools/build_heat_tiles.py`） |
| **建筑阴影（日阴）** | **已接入**：bin 含 3 场景评分（09:00/12:00/15:00），shade-aware 路由+指标+场景切换；全城日阴瓦片 3 场景 z12–14（1278 张，19.8MB，`tools/build_shade_tiles.py`） |
| 数据来源 | pipeline 重建完整数据（`D:\Code\coolroute-data-pipeline\app\public`），非 Web 仓库旧缺陷数据 |

**城市级性能架构**：

- 图加载：gzip 解压 + CRGR 解析在 **后台 isolate** 完成（`lib/routing/tokyo23/`）
- 寻路：**常驻 worker isolate** 持图，三模式加权 Dijkstra（二叉堆）在 worker 中计算
  （Fastest=长度 / Balanced=λ1 / Coolest=λ3；有日阴时 Balanced/Coolest 使用
  `(1-w)×base + w×(1-shade)`，w=0.25，公式与原 Web 一致）
- 热暴露图层：全城 120 万边无法直接渲染 polyline，改为**预渲染栅格热瓦片**
  （`tools/build_heat_tiles.py` 从 CRGR bin 直接渲染，透明底叠加底图，全城显示）
- 日阴图层：`tools/build_shade_tiles.py` 按场景渲染（透明度随 shadeScore），
  场景切换即时换层；日阴指标（平均建物日陰スコア・日陰反映後曝露・日陰なし距離）
  在「ルート詳細」二级页展示，含 shade-aware 对比卡
- 地图范围：**限制在东京23区**（中心约束 + minZoom=初始适配缩放，与 Web 版一致，
  初始视野 23 区填满屏幕）；最大缩放 z15（原生瓦片，避免放大变形）
- 不同连通分量的点对会明确提示「ルートを見つけることができませんでした。」（不显示空路线）
- UI 与旧 Demo 共用 `RouteController` 抽象接口；旧图逻辑保留（`lib/routing/` 原文件 + 测试不变）

## 技术栈与约束

- Flutter 3.44.8 stable + Dart 3.12，`--platforms android,ios`
- 地图：`flutter_map` 8.3.1 + 离线 OSM 瓦片（`assets/tiles/`，23 区 z10–15，1595 张）——App 完全离线可显示底图
- 坐标：`latlong2`；外链：`url_launcher`
- 运行时完全静态：寻路、暴露模型、UI 全部在端上执行，数据打包为本地 assets
- UI 文案全日语（沿用原 M6 日语 UI 规格），面向东京都民暑さ対策便民场景

## 移动端 UI 布局（2026-08-21 重构）

- **地图全屏**：地图占满整页，底部操作面板与地图控件悬浮叠加，不挤压地图
- **地图范围**：初始视野即东京23区 bbox 铺满屏幕（随屏幕自适应），无法缩小到 23 区之外
- **缩放**：真机双指捏合缩放；模拟器鼠标滚轮缩放（需模拟器处于鼠标输入模式）；
  地图右侧另有 **+ / − 缩放按钮** 作为可靠兜底（滚轮被模拟器转成触摸拖拽时也可用）；
  最大 z15.5（z16 整区约 200MB 不可行，后续如需街道级可再评估）
- **左上角「地図表示」可折叠面板**：默认收起为胶囊按钮，展开后包含图层开关
  （暑さ曝露 / 建物日陰 + 日陰条件 09:00・12:00・15:00 / 給水スポット）、
  地图图例（路线颜色・暑さ曝露渐变・推定日陰）与 OSM 版权说明
- **底部悬浮面板**：头部品牌 + 应用说明入口 + 收起/展开；主体按
  「出発地・目的地」「ルート比較」分区，路线卡片支持一键选中与进入详情
- **详细信息在二级页面**：路线卡片 `>` 进入「ルート詳細」（基本指標・日陰指标・
  与最短路线的比较，含日陰反映后对比）；头部 ℹ 进入「アプリについて」
  （対象エリア・使用データ・計算方法・免责声明）
- 地图上不再常驻状态/対象エリア提示，保持界面干净；相关说明全部在二级页面

## 快速开始

```bash
flutter pub get
flutter test          # 132 通过（routing/state/widget + tokyo23，含日阴）
flutter analyze       # No issues
flutter build apk --release   # 产物 build/app/outputs/flutter-apk/app-release.apk（约 125MB，含离线数据）
```

## 文档索引

| 文档 | 内容 |
|---|---|
| [docs/DATA_SOURCES.md](docs/DATA_SOURCES.md) | 运行时数据源登记表（状态、许可证、瓦片打包说明） |
| [docs/METHODOLOGY.md](docs/METHODOLOGY.md) | 寻路与 Heat Exposure 模型公式、参数与限制 |
| [docs/BUILD_AND_ENVIRONMENT.md](docs/BUILD_AND_ENVIRONMENT.md) | 构建命令、网络受限规避、C 盘迁移记录、验证清单 |

模型公式与原 Web 项目一致，唯一配置源为 `lib/config/routing_config.dart`。
本目录不重新获取原始数据，直接使用原项目 `D:\Code\CoolRoute_Tokyo` 处理后的静态产物
（Tokyo23 使用 pipeline 重建产物 `D:\Code\coolroute-data-pipeline\app\public\data`）。

## 项目结构

```
lib/
  config/            唯一坐标/参数来源（demo_area、tokyo23_area、routing、presentation、shade_config）
  routing/           Dart 版寻路与模型（graph_loader、dijkstra、exposure_model、shade_context、
                     shade_loader、shade_layer、route_metrics、route_comparison、route_geometry、
                     nearest_node、route_bundle、exposure_layer、selection_machine、user_messages）
  routing/tokyo23/   Tokyo23 紧凑图栈（tokyo23_graph、tokyo23_loader（isolate 解析）、
                     tokyo23_dijkstra（二叉堆）、tokyo23_nearest_node、tokyo23_materialize、
                     tokyo23_corridor（路线走廊热暴露））
  state/             RouteController（UI 抽象接口）、RouteBundleController（旧 Demo）、
                     Tokyo23Controller（isolate 加载 + worker 路由）
  utils/             formatters、drinking_stations
  widgets/           地图与悬浮组件（map_view、map_layer_controls（可折叠+图例）、
                     bottom_sheet_panel、route_controls、route_card、bundled_tile_provider）
  screens/           home_screen（首页）、route_details_screen（路线详情二级页）、
                     info_screen（应用说明二级页）
  main.dart          应用入口
assets/data/         graph.json（旧 Demo）、graph_tokyo23.bin.gz（23区紧凑图）、
                     drinking_stations_tokyo23.geojson、environment_metadata_tokyo23.json、…
assets/tiles/        离线底图瓦片（{z}_{x}_{y}.png，23 区 z10–15，见 DATA_SOURCES.md 第 5 节）
tools/               fetch_tiles_tokyo23.ps1（23区瓦片抓取脚本）
test/                单元测试 + widget 测试（fixture 均为 synthetic）+ tokyo23/ 专项测试
```

> 注：`.vscode/launch.json` 提供 Flutter 运行与测试的调试配置（需安装官方 Dart 扩展）。

## 术语与声明

- Heat Exposure Score 是用于比较路线的模型估计，不是中暑概率、医疗风险或经临床验证的风险降低比例；
  不得宣称某条路线能预防疾病或保证安全。
- 面向用户的文案会说明数据缺口，并提示实际环境可能与模型估计不同。