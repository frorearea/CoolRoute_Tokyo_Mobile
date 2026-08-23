# CoolRoute Tokyo 移动版 — 方法说明

本文档说明移动端 `lib/routing/` 的路由与 Heat Exposure 模型。模型公式与原 Web 项目一致，
唯一配置源为 `lib/config/routing_config.dart`。本 App 展示的是 **Modelled Heat Exposure（模型热暴露指标）**，
用于比较路线，不是中暑概率、医疗风险概率或经医学验证的安全保证。

## Edge Heat Exposure

```text
edgeHeatExposure = 0.7 × (1 - green_score) + 0.3 × water_penalty
```

- `green_score`：Edge 15m Buffer 内官方实际绿色覆盖 Polygon 的覆盖比例代理值，`[0,1]`
- `water_penalty`：Edge Geometry 到最近官方 Drinking Station 的距离映射，`[0,1]`
- `edgeHeatExposure ∈ [0,1]`

模型没有直接使用气温、湿度、太阳辐射、实时树冠阴影、个人生理条件或医学观测，只适合在当前
Demo 数据覆盖内做相对路线比较。

## Average Heat Exposure 与 Modelled Exposure Load

```text
averageHeatExposure = Σ(edge.length × edgeHeatExposure) / Σ(edge.length)
modelledExposureLoad = Σ(edge.length × edgeHeatExposure)
```

前者是路线单位距离的平均模型热暴露强度（`[0,1]`，描述路线环境质量）；后者是计入路线长度后的
累计代理量，**没有物理或医疗单位**。平均强度低不等于累计 Load 低：绕行较长时平均可下降而 Load 上升。
二者必须在 UI 分开呈现，不得混用。

## 三种路线成本

```text
Fastest  = Σ length
Balanced = Σ [length × (1 + λ_balanced × edgeHeatExposure)]     # λ = 1
Coolest  = Σ [length × (1 + λ_coolest  × edgeHeatExposure)]     # λ = 3
```

Balanced/Coolest 的总成本等价于 `totalDistance + lambda × modelledExposureLoad`。因此算法权衡
步行距离与累计模型热暴露负载。`Coolest` 是更偏好低模型热暴露的折中路线，**不是无条件全局最低
Heat Exposure 路线**。三种模式共用同一个 `weightedDijkstra`，只替换权重函数；Fastest 仍严格用 `edge.length`。

## Green / Water Indicator

```text
greenIndicator        = Σ(length × green_score) / Σ(length)
waterAccessIndicator  = 1 - Σ(length × water_penalty) / Σ(length)
```

Water Access Indicator 表示路线沿途对饮水点接近度的长度加权平均指标，不代表路线附近有几个饮水点，
也不表示用户一定经过某个站点。

## 路线比较

所有比较以 Fastest 为基准。`reduction = Fastest − Candidate`，正值表示降低。基准值为 0 时百分比为
`null`，不除零。UI 中「熱曝露軽減」只使用 `modelledExposureLoadReductionPercent`；平均值下降必须
明确写作「平均熱曝露スコア軽減」。无法计算的百分比显示 `比較不可`，不得用 0% 掩盖缺失。

## Detour Guard

配置项 `maximumExtraDistanceRatio`：`0.25` 表示候选路线最多比 Fastest 多走 25%。当前默认 `null`
即关闭，无强制阈值。

## M10 / M10.5 Building Shade（建筑阴影）

Building Shade 是独立 Sidecar（`assets/data/shade.json`），**不写入 `graph.json`**。数据来源为
Project PLATEAU 3D 建筑（只使用完整 LOD2，否则整栋完整 LOD1；高度 = `max(Z)-min(Z)`，
`measuredHeight` 不参与正式计算）。

固定 `2026-09-23` JST 的 `09:00` / `12:00` / `15:00` 三个场景离线计算太阳几何与建筑表面阴影。
每条 Edge 的 `shadeScore(t)` 是 EPSG:6677 投影下道路真实中心线与该场景 Shadow union 的相交长度
除以投影道路长度，范围 `[0,1]`。它是道路中心线的**模型建筑阴影比例**，不是实时日阴、整个人行道
遮阴、树荫、实测温度或健康效应。

M5 Base Exposure 保持不变，用于原 Route Metrics：

```text
baseHeatExposure = 0.7 × (1-green_score) + 0.3 × water_penalty
```

M10.5 仅为 Balanced/Coolest Cost 和新增指标计算：

```text
shadeAwareHeatExposure(t)
  = 0.75 × baseHeatExposure + 0.25 × (1 - shadeScore(t))
```

`shadeContributionWeight = 0.25` 是固定的环境因素贡献比例，不是阴影强度参数。Fastest Cost 不读取
Shade，仍严格使用 `edge.length`；`compareRouteToFastest()` 保持 M5/M7 结构，Shade-aware 变化由独立
的 `shadeAwareComparisons` 输出。

新增指标（仅传入 Shade Context 时存在）：

- `averageBuildingShadeScore`：距离加权平均 `shadeScore`
- `shadeAwareAverageHeatExposure`：单位距离上的 `shadeAwareHeatExposure` 平均
- `shadeAwareExposureLoad`：距离加权的累计 Shade-aware 暴露代理量
- `modelledUnshadedDistance`：`Σ(length × (1 - shadeScore))`

Shade 数据与 Road Graph 共享 Schema/快照校验：`roadGraphSchemaVersion`、`roadGraphGeneratedAt`
与 `graph.json` 完全一致才加载，否则回退 `base-only`（绿・給水のみ）并给出日语提示。

## 移动端参数（`lib/config/routing_config.dart`）

| 参数 | 值 |
|---|---|
| `walkingSpeedMetersPerSecond` | 1.4 |
| `maximumSnapDistanceMeters` | 200 |
| `greenWeight` / `waterWeight` | 0.7 / 0.3 |
| `shadeContributionWeight` | 0.25 |
| `balancedLambda` / `coolestLambda` | 1 / 3 |
| `maximumExtraDistanceRatio` | `null`（关闭） |

## 数据与模型限制

- Demo 只覆盖皇居東側・丸の内・東京駅周辺约 2–3 km
- Green 只用官方白名单实际绿色覆盖 Polygon，不等于完整植被或实际遮阴
- 饮水点 proximity 不代表开放时间、可达性或路线实际经过
- Building Shade 只代表建筑阴影比例，不含树荫、实时日阴、实际温度或健康效应
- weights 与 lambda 是 Demo 初始参数，未经人体健康或行为研究验证
- OSM 可通行性与官方环境数据会随时间变化
- 实际环境、天气和个人反应可能与模型估计不同