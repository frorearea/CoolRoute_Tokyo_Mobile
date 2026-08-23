import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../config/presentation_config.dart';
import '../config/shade_config.dart';
import '../config/tokyo23_area.dart';
import '../routing/route_bundle.dart';
import '../routing/selection_machine.dart';
import '../state/route_controller.dart';
import '../utils/drinking_stations.dart';
import 'fallback_tile_provider.dart';
import 'map_layer_controls.dart';

/// 东京23区最大缩放。底图/热瓦片仅打包到 z15；超过 z15 需要约 200MB 额外瓦片，
/// 且回退放大会出现切割变形 —— 因此最大缩放限制在 z15（原生瓦片，锐利不变形）。
const _maxZoom = 15.0;

List<LatLng> _toLatLngs(List<List<double>> coordinates) {
  return coordinates
      .map((point) => LatLng(point[1], point[0]))
      .toList(growable: false);
}

/// 地图视图：渲染底图、图层与路线，并承载顶部状态徽标与图层控件。
/// 图例已移入 MapLayerControls 的可折叠面板，地图上不再显示图例。
class MapView extends StatefulWidget {
  const MapView({
    super.key,
    required this.controller,
    required this.heatVisible,
    required this.drinkingVisible,
    required this.shadeVisible,
    required this.onHeatChanged,
    required this.onDrinkingChanged,
    required this.onShadeChanged,
    this.tileProvider,
  });

  final RouteController controller;
  final bool heatVisible;
  final bool drinkingVisible;
  final bool shadeVisible;
  final ValueChanged<bool> onHeatChanged;
  final ValueChanged<bool> onDrinkingChanged;
  final ValueChanged<bool> onShadeChanged;

  /// 测试注入用；生产环境使用离线 AssetTileProvider。
  final TileProvider? tileProvider;

  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> {
  final MapController _mapController = MapController();
  List<DrinkingStation> _drinkingStations = const [];
  bool _drinkingLoadError = false;

  /// 最近一次有效的填满适配缩放（零尺寸首次 build 时的兜底）。
  double _cachedFitZoom = 11.0;

  /// 首次布局稳定后是否已把相机移到适配缩放（只应用一次，避免打断用户操作）。
  bool _cameraFitApplied = false;

  @override
  void initState() {
    super.initState();
    _loadDrinkingStations();
  }

  Future<void> _loadDrinkingStations() async {
    try {
      final stations = await loadDrinkingStations();
      if (!mounted) return;
      setState(() {
        _drinkingStations = stations;
        _drinkingLoadError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _drinkingLoadError = true;
      });
    }
  }

  List<Polyline> _routePolylines(RouteBundle? route, {required bool background}) {
    if (route == null) return const [];
    final polylines = <Polyline>[];
    for (final mode in routeModes) {
      final presentation = routePresentation.byMode(mode);
      final geometry = route.routes[mode]?.geometry;
      if (geometry == null) continue;
      polylines.add(
        Polyline(
          points: _toLatLngs(geometry),
          color: presentation.color.withValues(
            alpha: background ? presentation.backgroundOpacity : presentation.selectedOpacity,
          ),
          strokeWidth: background ? presentation.backgroundWidth : presentation.selectedWidth,
          pattern: presentation.dash == null
              ? const StrokePattern.solid()
              : StrokePattern.dashed(segments: presentation.dash!),
          borderStrokeWidth: 0,
        ),
      );
    }
    return polylines;
  }

  List<Polyline> _selectedRoutePolyline(RouteBundle? route, String selectedMode) {
    final result = route?.routes[selectedMode];
    if (result?.geometry == null) return const [];
    final presentation = routePresentation.byMode(selectedMode);
    return [
      Polyline(
        points: _toLatLngs(result!.geometry!),
        color: presentation.color.withValues(alpha: presentation.selectedOpacity),
        strokeWidth: presentation.selectedWidth,
        pattern: presentation.dash == null
            ? const StrokePattern.solid()
            : StrokePattern.dashed(segments: presentation.dash!),
        borderStrokeWidth: 0,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final route = controller.route;
        final start = controller.start;
        final destination = controller.destination;
        final interactionEnabled = controller.graphStatus == GraphStatus.ready &&
            controller.phase != RoutePhases.routeReady &&
            !controller.isCalculating;

        final markers = <Marker>[];
        if (start != null) {
          markers.add(Marker(
            point: LatLng(start.node.lat, start.node.lon),
            width: 18,
            height: 18,
            child: _MarkerDot(color: startMarkerColor),
          ));
        }
        if (destination != null) {
          markers.add(Marker(
            point: LatLng(destination.node.lat, destination.node.lon),
            width: 18,
            height: 18,
            child: _MarkerDot(color: destinationMarkerColor),
          ));
        }

        final children = <Widget>[
          TileLayer(
            urlTemplate: 'assets/tiles/{z}/{x}/{y}.png',
            userAgentPackageName: 'dev.coolroute.coolroute_tokyo_mobile',
            tileProvider: widget.tileProvider ?? FallbackTileProvider(),
            // 视野边缘超出已打包瓦片范围时，用透明占位图降级（避免 Asset not found 噪音）。
            errorImage: MemoryImage(TileProvider.transparentImage),
          ),
        ];

        // 全城热暴露：预渲染栅格热瓦片（assets/tiles_heat/），透明底叠加。
        if (widget.heatVisible) {
          children.add(TileLayer(
            urlTemplate: 'assets/tiles_heat/{z}/{x}/{y}.png',
            userAgentPackageName: 'dev.coolroute.coolroute_tokyo_mobile',
            tileProvider: FallbackTileProvider(assetPrefix: 'assets/tiles_heat'),
            errorImage: MemoryImage(TileProvider.transparentImage),
          ));
        }

        if (widget.drinkingVisible && _drinkingStations.isNotEmpty) {
          children.add(CircleLayer(
            circles: _drinkingStations
                .map((station) => CircleMarker(
                      point: LatLng(station.lat, station.lon),
                      radius: 6,
                      color: drinkingStationColor,
                      borderColor: Colors.white,
                      borderStrokeWidth: 2,
                    ))
                .toList(growable: false),
          ));
        }

        final backgroundRoutes = _routePolylines(route, background: true);
        if (backgroundRoutes.isNotEmpty) {
          children.add(PolylineLayer(polylines: backgroundRoutes));
        }

        // 全城推定日阴：预渲染栅格阴影瓦片（assets/tiles_shade/{场景}_{z}_{x}_{y}.png）。
        if (widget.shadeVisible && controller.shadeStatus == ShadeStatus.ready) {
          final scenarioIndex = shadeConfig.scenarios.indexOf(controller.shadeScenario);
          children.add(TileLayer(
            urlTemplate: 'assets/tiles_shade/{z}/{x}/{y}.png',
            userAgentPackageName: 'dev.coolroute.coolroute_tokyo_mobile',
            tileProvider: FallbackTileProvider(
              assetPrefix: 'assets/tiles_shade',
              maxNativeZoom: 14, // 阴影瓦片仅打包 z12–14（z15 回退放大，控体积）
              scenarioIndex: scenarioIndex >= 0 ? scenarioIndex : null,
            ),
            errorImage: MemoryImage(TileProvider.transparentImage),
          ));
        }

        final selectedRoute = _selectedRoutePolyline(route, controller.selectedMode);
        if (selectedRoute.isNotEmpty) {
          children.add(PolylineLayer(polylines: selectedRoute));
        }

        if (markers.isNotEmpty) {
          children.add(MarkerLayer(markers: markers));
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            // 初始/最小缩放：让东京23区 bbox 填满屏幕（随屏幕尺寸自适应）。
            final fitZoom = _fitZoomForSize(constraints.biggest);
            // 首次拿到有效尺寸后，把相机显式移到填满适配缩放（避免零尺寸
            // 首次 build 让 initialZoom 失效导致相机停在错误级别）。
            if (!_cameraFitApplied &&
                constraints.biggest.width > 0 &&
                constraints.biggest.height > 0) {
              _cameraFitApplied = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                _mapController.move(
                  LatLng(tokyo23Area.center[1], tokyo23Area.center[0]),
                  _cachedFitZoom,
                );
              });
            }
            return Stack(
              children: [
                Positioned.fill(
                  child: FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: LatLng(tokyo23Area.center[1], tokyo23Area.center[0]),
                      initialZoom: _cachedFitZoom,
                      // 中心约束：视野中心无法离开 23 区；minZoom = 适配缩放，
                      // 用户不能缩小到 23 区之外（地图被限制在东京23区，与 Web 一致）。
                      cameraConstraint: CameraConstraint.containCenter(
                        bounds: LatLngBounds(
                          LatLng(tokyo23Area.boundingBox[1], tokyo23Area.boundingBox[0]),
                          LatLng(tokyo23Area.boundingBox[3], tokyo23Area.boundingBox[2]),
                        ),
                      ),
                      minZoom: fitZoom,
                      maxZoom: _maxZoom,
                      onTap: interactionEnabled
                          ? (tapPosition, point) {
                              widget.controller.handleMapTap([point.longitude, point.latitude]);
                            }
                          : null,
                      // 交互：真机用双指捏合缩放（pinchZoom），模拟器用鼠标滚轮缩放
                      // （scrollWheelZoom，向上滚=放大、向下滚=缩小）；支持拖拽平移。
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.drag |
                            InteractiveFlag.pinchZoom |
                            InteractiveFlag.pinchMove |
                            InteractiveFlag.scrollWheelZoom |
                            InteractiveFlag.doubleTapZoom |
                            InteractiveFlag.flingAnimation,
                      ),
                    ),
                    children: children,
              ),
            ),
            MapLayerControls(
              drinkingVisible: widget.drinkingVisible,
              heatVisible: widget.heatVisible,
              shadeVisible: widget.shadeVisible,
              shadeStatus: controller.shadeStatus,
              shadeScenario: controller.shadeScenario,
              onDrinkingChanged: widget.onDrinkingChanged,
              onHeatChanged: widget.onHeatChanged,
              onShadeChanged: widget.onShadeChanged,
              onShadeScenarioChanged: controller.changeShadeScenario,
            ),
            _ZoomControls(
              onZoomIn: () => _zoomBy(1),
              onZoomOut: () => _zoomBy(-1),
            ),
            if (controller.graphStatus == GraphStatus.loading)
              const Positioned.fill(child: _LoadingOverlay()),
            if (widget.drinkingVisible && _drinkingLoadError)
              const Positioned(
                left: 16,
                bottom: 16,
                child: _OverlayMessage('給水スポットを読み込めませんでした。'),
              ),
          ],
        );
          },
        );
      },
    );
  }

  /// 计算东京23区 bbox **填满** [size] 所需的缩放级别。
  ///
  /// 取宽/高两个方向中需要更高缩放的那个（bbox 在另一方向溢出屏幕是允许的），
  /// 作为初始缩放与最小缩放 —— 保证地图最小的情况下也占满画面。
  /// 首次 build 约束可能为 0 尺寸，此时返回上次有效值（避免相机落在 maxZoom）。
  double _fitZoomForSize(Size size) {
    if (size.width <= 0 || size.height <= 0) return _cachedFitZoom;
    const west = 139.559;
    const east = 139.918;
    const north = 35.818;
    const south = 35.528;
    final usableWidth = size.width;
    final usableHeight = size.height;

    double mercatorY(double lat) {
      final radians = lat * 3.141592653589793 / 180;
      return (1 - (math.log(math.tan(radians) + 1 / math.cos(radians)) / 3.141592653589793)) /
          2;
    }

    // 使经度跨度覆盖可用宽度。
    final zoomForWidth = math.log(usableWidth / (256 * (east - west) / 360)) / math.ln2;
    // 使纬度跨度（Mercator y 差）覆盖可用高度。
    final ySpan = mercatorY(south) - mercatorY(north);
    final zoomForHeight = math.log(usableHeight / (256 * ySpan)) / math.ln2;
    // 填满屏幕需要两者都满足 → 取较大的缩放。
    final fill = math.max(zoomForWidth, zoomForHeight);
    _cachedFitZoom = fill.clamp(10.0, _maxZoom).toDouble();
    return _cachedFitZoom;
  }

  /// 缩放按钮：以当前中心为基准缩放一级，并限制在地图 min/max 内。
  void _zoomBy(int direction) {
    final camera = _mapController.camera;
    final minZoom = camera.minZoom ?? 10.0;
    final maxZoom = camera.maxZoom ?? _maxZoom;
    final next = (camera.zoom + direction).clamp(minZoom, maxZoom).toDouble();
    if (next == camera.zoom) return;
    _mapController.move(camera.center, next);
  }
}

class _MarkerDot extends StatelessWidget {
  const _MarkerDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
    );
  }
}

/// 图加载中的半透明遮罩（7 秒级加载期间给用户进度反馈）。
class _LoadingOverlay extends StatelessWidget {
  const _LoadingOverlay();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IgnorePointer(
      child: Container(
        color: Colors.white.withValues(alpha: 0.35),
        alignment: Alignment.center,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              const SizedBox(height: 10),
              Text(
                '道路データを読み込んでいます…',
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 地图右侧的缩放按钮组（+ / −），在滚轮/双指手势不可用时保证可缩放。
class _ZoomControls extends StatelessWidget {
  const _ZoomControls({required this.onZoomIn, required this.onZoomOut});

  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Positioned(
      right: 12,
      top: 72,
      child: Column(
        children: [
          _ZoomButton(
            icon: Icons.add,
            tooltip: '拡大',
            onPressed: onZoomIn,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 8),
          _ZoomButton(
            icon: Icons.remove,
            tooltip: '縮小',
            onPressed: onZoomOut,
            color: theme.colorScheme.primary,
          ),
        ],
      ),
    );
  }
}

class _ZoomButton extends StatelessWidget {
  const _ZoomButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    required this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.94),
      elevation: 2,
      shadowColor: Colors.black26,
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon, size: 22, color: color),
        tooltip: tooltip,
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        padding: EdgeInsets.zero,
      ),
    );
  }
}

class _OverlayMessage extends StatelessWidget {
  const _OverlayMessage(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Text(text, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}
