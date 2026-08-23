import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:coolroute_tokyo_mobile/state/route_bundle_controller.dart';

import '../helpers/synthetic_graph.dart';
import '../helpers/synthetic_shade.dart';

Future<void> waitForStatus(
  RouteBundleController controller,
  GraphStatus expected,
) async {
  final completer = Completer<void>();
  void listener() {
    if (controller.graphStatus == expected) completer.complete();
  }

  controller.addListener(listener);
  listener();
  await completer.future.timeout(const Duration(seconds: 5));
  controller.removeListener(listener);
}

Future<void> waitForShade(
  RouteBundleController controller,
  ShadeStatus expected,
) async {
  final completer = Completer<void>();
  void listener() {
    if (controller.shadeStatus == expected) completer.complete();
  }

  controller.addListener(listener);
  listener();
  await completer.future.timeout(const Duration(seconds: 5));
  controller.removeListener(listener);
}

RouteBundleController buildController() {
  return RouteBundleController(
    loadGraph: () async => loadRoadGraphFromSynthetic(),
    loadShade: () async => syntheticShadePayload(),
  );
}

void main() {
  test('加载合成图后进入 ready 并生成 Exposure Features', () async {
    final controller = buildController();
    await waitForStatus(controller, GraphStatus.ready);
    expect(controller.graph, isNotNull);
    expect(controller.graphStatus, GraphStatus.ready);
    expect(controller.exposureFeatures, hasLength(10));
    expect(controller.phase, 'awaiting-start');
    expect(controller.selectedMode, 'balanced');
    controller.dispose();
  });

  test('Shade 加载完成后进入 shade-aware 并生成 Shade Features', () async {
    final controller = buildController();
    await waitForShade(controller, ShadeStatus.ready);
    expect(controller.shadeStatus, ShadeStatus.ready);
    expect(controller.routingEnvironmentStatus, 'shade-aware');
    expect(controller.shadeFeatures, hasLength(10));
    expect(controller.shadeScenario, '12:00');
    controller.dispose();
  });

  test('Shade 加载失败时进入 base-only', () async {
    final controller = RouteBundleController(
      loadGraph: () async => loadRoadGraphFromSynthetic(),
      loadShade: () async => throw Exception('boom'),
    );
    await waitForShade(controller, ShadeStatus.error);
    expect(controller.routingEnvironmentStatus, 'base-only');
    expect(controller.shadeError, '日陰データを利用できません。');
    controller.dispose();
  });

  test('切换日陰场景会重算路线', () async {
    final controller = buildController();
    await waitForShade(controller, ShadeStatus.ready);
    controller.handleMapTap([139.7501, 35.6801]);
    controller.handleMapTap([139.7521, 35.6821]);
    expect(controller.isRouteReady, isTrue);
    final before = controller.route;

    controller.changeShadeScenario('09:00');
    expect(controller.shadeScenario, '09:00');
    expect(identical(controller.route, before), isFalse);
    expect(controller.selectedRoute?.metrics.shadeScenario, '09:00');
    controller.dispose();
  });

  test('加载失败进入 error 并给出日语消息', () async {
    final controller = RouteBundleController(
      loadGraph: () async => throw Exception('boom'),
    );
    await waitForStatus(controller, GraphStatus.error);
    expect(controller.graphStatus, GraphStatus.error);
    expect(controller.error, '道路データの読み込みに失敗しました。');
    controller.dispose();
  });

  test('两次地图点击完成三路线比较', () async {
    final controller = buildController();
    await waitForShade(controller, ShadeStatus.ready);

    controller.handleMapTap([139.7501, 35.6801]);
    expect(controller.phase, 'awaiting-destination');

    controller.handleMapTap([139.7521, 35.6821]);
    expect(controller.phase, 'route-ready');
    expect(controller.isRouteReady, isTrue);
    expect(controller.route?.routes, hasLength(3));
    expect(controller.route?.routes['fastest']?.metrics.distanceMeters, 400);

    controller.dispose();
  });

  test('切换 Route Mode 不重算 Route Bundle', () async {
    final controller = buildController();
    await waitForShade(controller, ShadeStatus.ready);
    controller.handleMapTap([139.7501, 35.6801]);
    controller.handleMapTap([139.7521, 35.6821]);
    final before = controller.route;

    controller.selectMode('coolest');
    expect(controller.selectedMode, 'coolest');
    expect(identical(controller.route, before), isTrue);

    controller.dispose();
  });

  test('Reset 恢复初始状态', () async {
    final controller = buildController();
    await waitForShade(controller, ShadeStatus.ready);
    controller.handleMapTap([139.7501, 35.6801]);
    controller.handleMapTap([139.7521, 35.6821]);
    controller.reset();
    expect(controller.phase, 'awaiting-start');
    expect(controller.start, isNull);
    expect(controller.selectedMode, 'balanced');
    controller.dispose();
  });

  test('区域外点击被拒绝且不改变状态', () async {
    final controller = buildController();
    await waitForShade(controller, ShadeStatus.ready);
    controller.handleMapTap([140.0, 35.0]);
    expect(controller.phase, 'awaiting-start');
    expect(controller.error, '対象エリア内の道路付近を選択してください。');
    controller.dispose();
  });
}