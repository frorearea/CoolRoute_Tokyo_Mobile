import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:coolroute_tokyo_mobile/screens/home_screen.dart';
import 'package:coolroute_tokyo_mobile/state/route_bundle_controller.dart';

import 'helpers/synthetic_graph.dart';
import 'helpers/synthetic_shade.dart';

/// 测试用 TileProvider：返回透明占位图，避免网络请求导致测试挂起。
class _TestTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return MemoryImage(TileProvider.transparentImage);
  }
}

void main() {
  final tileProvider = _TestTileProvider();

  RouteBundleController buildController() {
    return RouteBundleController(
      loadGraph: () async => loadRoadGraphFromSynthetic(),
      loadShade: () async => syntheticShadePayload(),
    );
  }

  Future<void> pumpHome(WidgetTester tester, RouteBundleController controller) async {
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(controller: controller, tileProvider: tileProvider),
    ));
    await tester.pump();
    await tester.pump();
  }

  Future<void> tearDownController(
      WidgetTester tester, RouteBundleController controller) async {
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  }

  testWidgets('Home 渲染品牌、提示与三路线卡片', (WidgetTester tester) async {
    final controller = buildController();
    await pumpHome(tester, controller);

    expect(find.text('CoolRoute Tokyo'), findsOneWidget);
    expect(find.text('地図上で出発地を選択してください'), findsOneWidget);
    expect(find.text('最短ルート'), findsOneWidget);
    expect(find.text('バランスルート'), findsOneWidget);
    expect(find.text('涼しさ優先ルート'), findsOneWidget);
    expect(find.text('選択中'), findsOneWidget);

    await tearDownController(tester, controller);
  });

  testWidgets('Bottom Sheet 可以收起和展开', (WidgetTester tester) async {
    final controller = buildController();
    await pumpHome(tester, controller);

    await tester.tap(find.byTooltip('ルートパネルを閉じる'));
    await tester.pumpAndSettle();
    expect(find.text('地図上で出発地を選択してください'), findsNothing);

    await tester.tap(find.byTooltip('ルートパネルを開く'));
    await tester.pumpAndSettle();
    expect(find.text('地図上で出発地を選択してください'), findsOneWidget);

    await tearDownController(tester, controller);
  });

  testWidgets('地图点击两次生成三路线比较，并可进入详细页面', (WidgetTester tester) async {
    final controller = buildController();
    await pumpHome(tester, controller);

    controller.handleMapTap([139.7501, 35.6801]);
    await tester.pump();
    expect(find.text('地図上で目的地を選択してください'), findsOneWidget);

    controller.handleMapTap([139.7521, 35.6821]);
    await tester.pump();
    expect(find.text('3つのルートを比較できます'), findsOneWidget);
    expect(find.text('400 m'), findsOneWidget);

    // 从路线卡片进入二级「詳細」页面。
    final detailsButton = find.byTooltip('バランスルートの詳細');
    await tester.ensureVisible(detailsButton);
    await tester.pumpAndSettle();
    await tester.tap(detailsButton);
    await tester.pumpAndSettle();
    expect(find.text('ルート詳細'), findsOneWidget);
    expect(find.text('基本指標'), findsOneWidget);
    expect(find.text('最短ルートとの比較'), findsOneWidget);

    // 返回首页。
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('ルート比較'), findsOneWidget);

    await tearDownController(tester, controller);
  });

  testWidgets('Shade 图层开关与日陰条件选择可用', (WidgetTester tester) async {
    final controller = buildController();
    await pumpHome(tester, controller);
    await tester.pumpAndSettle();
    expect(controller.shadeStatus, ShadeStatus.ready);

    // 图层控件默认收起，先展开「地図表示」面板。
    await tester.tap(find.text('地図表示'));
    await tester.pumpAndSettle();

    expect(find.text('建物による推定日陰'), findsOneWidget);
    expect(find.text('日陰条件'), findsOneWidget);

    // 切换日陰场景（直接驱动 controller，验证 UI 联动）。
    controller.changeShadeScenario('09:00');
    await tester.pumpAndSettle();
    expect(controller.shadeScenario, '09:00');
    expect(find.text('09:00'), findsWidgets);

    await tearDownController(tester, controller);
  });
}