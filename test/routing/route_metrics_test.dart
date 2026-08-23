import 'package:flutter_test/flutter_test.dart';

import 'package:coolroute_tokyo_mobile/config/routing_config.dart';
import 'package:coolroute_tokyo_mobile/routing/route_metrics.dart';
import 'package:coolroute_tokyo_mobile/routing/shade_context.dart';

import '../helpers/synthetic_graph.dart';

void main() {
  final graph = syntheticRoadGraph();

  test('累计距离、时间、暴露 Load 与指标', () {
    final edgeSequence = [graph.edges['a-b']!, graph.edges['b-c']!];
    final metrics = calculateRouteMetrics(edgeSequence);
    expect(metrics.distanceMeters, 600);
    expect(metrics.walkingTimeSeconds, closeTo(600 / 1.4, 1e-9));
    expect(metrics.edgeCount, 2);
    expect(metrics.averageHeatExposure, closeTo(0, 1e-12));
    expect(metrics.modelledExposureLoad, closeTo(0, 1e-12));
    expect(metrics.greenIndicator, closeTo(1, 1e-12));
    expect(metrics.waterAccessIndicator, closeTo(1, 1e-12));
  });

  test('高暴露直连路径 Load 为正', () {
    final metrics = calculateRouteMetrics([graph.edges['a-c']!]);
    expect(metrics.averageHeatExposure, closeTo(1, 1e-12));
    expect(metrics.modelledExposureLoad, closeTo(400, 1e-9));
    expect(metrics.greenIndicator, closeTo(0, 1e-12));
    expect(metrics.waterAccessIndicator, closeTo(0, 1e-12));
  });

  test('空序列返回零值', () {
    final metrics = calculateRouteMetrics(const []);
    expect(metrics.distanceMeters, 0);
    expect(metrics.walkingTimeSeconds, 0);
    expect(metrics.edgeCount, 0);
    expect(metrics.averageHeatExposure, 0);
  });

  test('非法步行速度抛出 RangeError', () {
    expect(
      () => calculateRouteMetrics(
        [graph.edges['a-c']!],
        overrides: const RoutingConfig(walkingSpeedMetersPerSecond: 0),
      ),
      throwsA(isA<RangeError>()),
    );
  });

  test('无 Shade Context 时不产生 Shade 指标', () {
    final metrics = calculateRouteMetrics([graph.edges['a-c']!]);
    expect(metrics.shadeScenario, isNull);
    expect(metrics.averageBuildingShadeScore, isNull);
    expect(metrics.shadeAwareAverageHeatExposure, isNull);
  });

  test('传入 Shade Context 时计算距离加权建筑日阴与日阴反映指标', () {
    // a-b (300m) 全阴、b-c (300m) 无阴。
    final shadeContext = createShadeContext({
      'metadata': {
        'schemaVersion': '1.0.0',
        'roadGraphSchemaVersion': '1.1.0',
        'roadGraphGeneratedAt': 'graph-time',
        'scenarios': ['09:00', '12:00', '15:00'],
      },
      'edgeShadeScores': {
        for (final id in ['b-c', 'a-d', 'd-c', 'c-b', 'b-a', 'd-a', 'c-d']) id: [1.0, 1.0, 1.0],
        for (final id in ['a-b', 'a-c', 'c-a']) id: [0.0, 0.0, 0.0],
      },
    }, '09:00');
    final edgeSequence = [graph.edges['a-b']!, graph.edges['b-c']!];
    final metrics = calculateRouteMetrics(edgeSequence, shadeContext: shadeContext);

    expect(metrics.shadeScenario, '09:00');
    expect(metrics.averageBuildingShadeScore, closeTo(0.5, 1e-9));
    expect(metrics.modelledUnshadedDistance, closeTo(300, 1e-9));
    // edge a-b: base=0, shade=0 → shadeAware=0.25；edge b-c: base=0, shade=1 → shadeAware=0。
    expect(metrics.shadeAwareExposureLoad, closeTo(75, 1e-9));
    expect(metrics.shadeAwareAverageHeatExposure, closeTo(0.125, 1e-9));
  });
}