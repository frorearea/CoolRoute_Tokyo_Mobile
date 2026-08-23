import 'dart:async';
import 'dart:typed_data';

import 'package:coolroute_tokyo_mobile/routing/exposure_model.dart' show RoutingModes;
import 'package:coolroute_tokyo_mobile/routing/tokyo23/tokyo23_graph.dart';
import 'package:coolroute_tokyo_mobile/state/route_controller.dart' show GraphStatus, ShadeStatus;
import 'package:coolroute_tokyo_mobile/state/tokyo23_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'tokyo23_test.dart' show buildSyntheticTokyo23Binary, buildSyntheticTokyo23BinaryWithShade;

Future<void> waitFor(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException('waitFor 超时：条件未满足');
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

void main() {
  test('Tokyo23Controller：加载→双点选路→三路线与走廊热暴露（真实 worker isolate）', () async {
    final controller = Tokyo23Controller(
      loadGraph: () async => parseTokyo23Binary(buildSyntheticTokyo23Binary()),
    );

    await waitFor(() => controller.graphStatus == GraphStatus.ready);
    expect(controller.prompt, '地図上で出発地を選択してください');

    // 第一次点按：提交起点。
    controller.handleMapTap([139.7501, 35.6801]);
    await waitFor(() => controller.phase == 'awaiting-destination');
    expect(controller.start, isNotNull);

    // 第二次点按：触发 worker 三模式 Dijkstra。
    controller.handleMapTap([139.7521, 35.6821]);
    await waitFor(() => controller.isRouteReady);

    final route = controller.route!;
    expect(route.routes.length, 3);
    expect(route.routes[RoutingModes.fastest]!.metrics.distanceMeters, closeTo(400, 1e-6));
    expect(route.routes[RoutingModes.coolest]!.metrics.distanceMeters, closeTo(600, 1e-6));
    expect(controller.routingEnvironmentStatus, 'base-only');

    // worker 返回的走廊热暴露要素非空。
    expect(controller.exposureFeatures, isNotEmpty);

    // 切换模式不重算；重置恢复初始状态。
    controller.selectMode(RoutingModes.coolest);
    expect(controller.selectedMode, RoutingModes.coolest);
    controller.reset();
    await waitFor(() => controller.phase == 'awaiting-start');
    expect(controller.start, isNull);

    controller.dispose();
  });

  test('Tokyo23Controller：含日阴时为 shade-aware，可切换场景重算', () async {
    final controller = Tokyo23Controller(
      loadGraph: () async => parseTokyo23Binary(buildSyntheticTokyo23BinaryWithShade()),
    );

    await waitFor(() => controller.graphStatus == GraphStatus.ready);
    expect(controller.shadeStatus, ShadeStatus.ready);
    expect(controller.routingEnvironmentStatus, 'shade-aware');
    expect(controller.shadeScenario, '12:00');

    controller.handleMapTap([139.7501, 35.6801]);
    await waitFor(() => controller.phase == 'awaiting-destination');
    controller.handleMapTap([139.7521, 35.6821]);
    await waitFor(() => controller.isRouteReady);
    expect(controller.route!.shadeAwareComparisons, isNotNull);

    // 切换 09:00 场景后按新场景重算（仍 route-ready）。
    controller.changeShadeScenario('09:00');
    await waitFor(() => controller.shadeScenario == '09:00');
    await waitFor(() => !controller.isCalculating);
    expect(controller.isRouteReady, isTrue);
    expect(controller.route!.routes[RoutingModes.coolest]!.metrics.shadeScenario, '09:00');

    // 非法场景被忽略。
    controller.changeShadeScenario('99:99');
    expect(controller.shadeScenario, '09:00');

    controller.dispose();
  });

  test('Tokyo23Controller：不可路由的第二点提交标记+报错，可继续换点', () async {
    // 单边 a→b：b 无出边，b→a 不可达。
    final disconnected = parseTokyo23Binary(
      _disconnectedBinary(),
    );
    final controller = Tokyo23Controller(loadGraph: () async => disconnected);
    await waitFor(() => controller.graphStatus == GraphStatus.ready);

    // 先选 b 为起点，再选 a 为目的地（b→a 不可达）。
    controller.handleMapTap([139.751, 35.681]);
    await waitFor(() => controller.phase == 'awaiting-destination');
    controller.handleMapTap([139.75, 35.68]);
    await waitFor(() => !controller.isCalculating);

    // 目的地已提交（标记可见），错误明确，阶段不变可继续换点。
    expect(controller.destination, isNotNull);
    expect(controller.error, contains('見つけることができません'));
    expect(controller.phase, 'awaiting-destination');

    // 换一个可达的目的地：a→b 可达 → 正常生成路线。
    controller.handleMapTap([139.751, 35.681]);
    await waitFor(() => controller.isRouteReady);
    expect(controller.isRouteReady, isTrue);

    controller.dispose();
  });
}

/// 单边 a→b 的合成二进制（b 无出边 → b→a 不可达）。
Uint8List _disconnectedBinary() {
  final buffer = ByteData(24 + 2 * 8 + 1 * 20 + 2 * 4 + 2 * 8);
  var offset = 0;
  void w32(int v) {
    buffer.setUint32(offset, v, Endian.little);
    offset += 4;
  }

  void wi32(int v) {
    buffer.setInt32(offset, v, Endian.little);
    offset += 4;
  }

  void wf32(double v) {
    buffer.setFloat32(offset, v, Endian.little);
    offset += 4;
  }

  const scale = 10000000;
  w32(0x52434752); // magic
  w32(1); // version
  w32(2); // nodeCount
  w32(1); // edgeCount
  w32(2); // pointCount
  w32(0); // scenarioCount
  wi32((139.75 * scale).round()); // a.lon
  wi32((35.68 * scale).round()); // a.lat
  wi32((139.751 * scale).round()); // b.lon
  wi32((35.681 * scale).round()); // b.lat
  wi32(0); // edge.source = a
  wi32(1); // edge.target = b
  wf32(150); // length
  wf32(1.0); // green
  wf32(0.0); // water
  w32(0); // geometryOffset[0]
  w32(2); // geometryOffset[1]
  wi32((139.75 * scale).round());
  wi32((35.68 * scale).round());
  wi32((139.751 * scale).round());
  wi32((35.681 * scale).round());
  return buffer.buffer.asUint8List();
}
