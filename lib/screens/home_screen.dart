import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../state/route_controller.dart';
import '../state/tokyo23_controller.dart';
import '../widgets/bottom_sheet_panel.dart';
import '../widgets/map_view.dart';

/// 首页：地图尽量占满全屏，底部操作面板与地图控件悬浮叠加在地图之上。
/// 地图图例与版权信息位于左上角可折叠的「地図表示」面板内，不会被底部面板遮挡。
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.controller, this.tileProvider});

  final RouteController? controller;

  /// 测试注入用；生产环境使用离线 BundledTileProvider。
  final TileProvider? tileProvider;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final RouteController _controller;
  late final bool _ownsController;
  bool _sheetExpanded = true;
  bool _heatVisible = false;
  bool _drinkingVisible = false;
  bool _shadeVisible = false;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    // 默认使用东京23区控制器；测试可注入 RouteBundleController（同接口）。
    _controller = widget.controller ?? Tokyo23Controller();
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: MapView(
                controller: _controller,
                tileProvider: widget.tileProvider,
                heatVisible: _heatVisible,
                drinkingVisible: _drinkingVisible,
                shadeVisible: _shadeVisible,
                onHeatChanged: (value) => setState(() => _heatVisible = value),
                onDrinkingChanged: (value) => setState(() => _drinkingVisible = value),
                onShadeChanged: (value) => setState(() => _shadeVisible = value),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: BottomSheetPanel(
                controller: _controller,
                expanded: _sheetExpanded,
                onToggle: () => setState(() => _sheetExpanded = !_sheetExpanded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
