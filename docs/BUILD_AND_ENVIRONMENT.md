# CoolRoute Tokyo 移动版 — 构建与环境

## 前置环境

| 项 | 值 | 位置 |
|---|---|---|
| Flutter | 3.44.8 stable（`D:\Code\tools\flutter`） | — |
| Android SDK | cmdline-tools / platform-tools / emulator | `D:\Android\Sdk` |
| AVD | Pixel_10 (Android 15) | `D:\Android\avd` |
| Gradle 用户缓存 | — | `D:\Android\.gradle` |
| pub 缓存 | — | `D:\Android\pub-cache` |

Android 相关环境变量（User 级已设置，但新 shell 会话需手动重设，见下）：

```powershell
$env:ANDROID_HOME    = "D:\Android\Sdk"
$env:ANDROID_SDK_ROOT= "D:\Android\Sdk"
$env:ANDROID_AVD_HOME= "D:\Android\avd"
$env:GRADLE_USER_HOME= "D:\Android\.gradle"
$env:PUB_CACHE       = "D:\Android\pub-cache"
$env:GRADLE_MAVEN_MIRROR = "https://mirrors.cloud.tencent.com/nexus/repository/maven-public/"
```

## 常用命令

```powershell
flutter pub get
flutter analyze
flutter test                 # 113/113 通过
flutter build apk --debug
flutter build apk --release
```

产物：`build/app/outputs/flutter-apk/app-debug.apk`（约 151 MB）、`app-release.apk`（约 60 MB）。

在模拟器上安装运行：

```powershell
$adb = "D:\Android\Sdk\platform-tools\adb.exe"
& $adb install -r build\app\outputs\flutter-apk\app-debug.apk
& $adb shell am start -n dev.coolroute.coolroute_tokyo_mobile/.MainActivity
```

## 本机网络限制与规避

本机开发网络对外部资源有选择性封锁，已接入以下规避措施（均不影响官方默认配置）：

1. **Maven / Gradle 依赖**：`maven.google.com`、`repo.maven.apache.org`、`plugins.gradle.org` 不可达。
   在 `android/settings.gradle.kts` 与 `android/build.gradle.kts` 中加入了 `GRADLE_MAVEN_MIRROR`
   环境变量门控：设置后走腾讯云镜像，不设置时仍使用官方仓库，行为与标准项目一致。
   `dl.google.com`（SDK 组件）可达。
2. **Kotlin 增量编译**：`android/gradle.properties` 设置 `kotlin.incremental=false`，
   规避 Windows 上 Gradle 守护进程 Kotlin 增量缓存目录锁导致的构建失败。
3. **OSM 瓦片**：`tile.openstreetmap.org` 在本机网络不可达（GET 全部返回同一张占位图），
   底图改为离线打包。下载源换成可达的 `tile.openstreetmap.de`，一次获取后写入 `assets/tiles/`
   （见 `docs/DATA_SOURCES.md` 第 4 节）。App 运行时不依赖网络。

> 真实数据获取失败时，本项目一律明确报告并保留 Loader，不会生成假数据或更换来源掩盖问题。

## C 盘迁移记录（2026-08-20）

原 Android 环境位于 C 盘导致 C 盘耗尽（剩余 0.1 GB），已将整套环境迁移到 D 盘：

| 原位置 | 新位置 |
|---|---|
| `C:\Users\FRORE\AppData\Local\Android` | `D:\Android\Sdk` |
| `C:\Users\FRORE\.android\avd` | `D:\Android\avd` |
| `C:\Users\FRORE\.gradle` | `D:\Android\.gradle` |
| `C:\Users\FRORE\AppData\Local\Pub\Cache` | `D:\Android\pub-cache` |

迁移后设置 User 级环境变量 `ANDROID_HOME`、`ANDROID_SDK_ROOT`、`ANDROID_AVD_HOME`、
`GRADLE_USER_HOME`、`PUB_CACHE`；更新 `android/local.properties` 的 `sdk.dir`，
以及 `Pixel_10.ini` / `config.ini` 中的绝对路径；执行 `flutter config --android-sdk D:\Android\Sdk`。
结果：C 盘可用空间恢复到约 25 GB。

**注意：** opencode/CI 等由旧环境继承出来的 shell 不会自动看到新的 User 级环境变量，
在单条命令里重设上述变量即可。

## 验证清单

- `flutter analyze`：No issues
- `flutter test`：126/126 通过（routing/state/widget 114 + tokyo23 专项 12）
- APK 内资产：解压后 `assets/flutter_assets/assets/` 应含
  `data/graph_tokyo23.bin.gz`（28.7MB）、`tiles/` 1595 张（23 区 z10–15，49.3MB）、
  `tiles_heat/` 1582 张（全城热暴露 z12–15，12.3MB）
- 模拟器冒烟（2026-08-22 Tokyo23 迁移后）：
  - 地图全屏，初始视野即东京23区 bbox **填满**屏幕（minZoom=填满适配缩放，
    无法缩小到 23 区之外）；底部面板悬浮收起/展开正常
  - 加载期（约 7s）显示半透明「道路データを読み込んでいます…」遮罩
  - **缩放**：+− 按钮 / 双指捏合 / 滚轮均可用；最大 **z15**（原生瓦片，锐利不变形；
    z16 整区需约 200MB 瓦片且回退放大会切割变形，故不开放）
  - 左上角「地図表示」胶囊按钮可展开：图层开关、图例（路线颜色・暑さ曝露渐变）、OSM 版权；
    23 区日阴未接入，日阴开关禁用且面板提示 base-only
  - 路线卡片 `>` 可进入「ルート詳細」二级页；头部 ℹ 可进入「アプリについて」（対象エリア=東京23区）
  - 双点选路：提示「3つのルートを比較できます」，三卡片出现真实指标
    （23 区 120 万边 Dijkstra 在 worker isolate 中计算，模拟器约 2–10s）
  - **热暴露图层为全城瓦片**（开启后整城上色）；饮水点 567 点图层可用
  - 启动无 `FATAL EXCEPTION`；边界外瓦片缺失会打 `Asset not found` 日志（非致命，透明占位降级）
- GitHub Pages 资源路径：本移动版不使用 GitHub Pages 部署（原生 App），无此项约束

## Tokyo23 数据更新（当 Web pipeline 发布新产物时）

1. 从 `D:\Code\coolroute-data-pipeline\app\public\data\` 拷贝
   `graph_tokyo23.bin.gz` / `drinking_stations_tokyo23.geojson` / `environment_metadata_tokyo23.json`
   / `shade_metadata_tokyo23.json` 到 `assets/data/`（保留同名）；
2. **日阴已接入**：新 bin 含 3 场景（scenarios=3）后，`tokyo23_graph.shadeScore`、
   shade-aware 权重/指标/场景切换/日阴瓦片全部生效，无需再改代码；
3. 瓦片变更：修改 `tools/fetch_tiles_tokyo23.ps1` 后重跑（默认 bbox z10–15）。
   注意抓取脚本会跳过已存在文件，改范围前先清理 `assets/tiles/`；
4. 热暴露瓦片：`conda-env\python.exe tools/build_heat_tiles.py assets/data/graph_tokyo23.bin assets/tiles_heat`；
5. 日阴瓦片：`conda-env\python.exe tools/build_shade_tiles.py assets/data/graph_tokyo23.bin assets/tiles_shade`
   （3 场景 z12–14；bin 需与 gz 同源）。

## VSCode 开发（可选）

- 需安装官方 **Dart 扩展**（发布者 `Dart-Code`，自带 Flutter 支持）后才有
  `Flutter: Launch Emulator` / `Flutter: Run` / F5 调试等命令
- 环境变量以 **User 级**持久化（见上文表格）；若 VSCode 是在 C 盘迁移前或旧终端里启动的，
  进程内仍是旧环境，需**完全退出后从开始菜单重新启动**，或在设置中指定
  `"dart.flutterSdkPath": "D:\\Code\\tools\\flutter"`
- 项目内已提供 `.vscode/launch.json`（运行 + 测试两个调试配置）