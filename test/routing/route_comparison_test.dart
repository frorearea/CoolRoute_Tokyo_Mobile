import 'package:flutter_test/flutter_test.dart';

import 'package:coolroute_tokyo_mobile/routing/route_comparison.dart';
import 'package:coolroute_tokyo_mobile/routing/route_metrics.dart';

RouteMetrics _metrics({
  required double distance,
  required double average,
  required double load,
  double time = 0,
}) {
  return RouteMetrics(
    distanceMeters: distance,
    walkingTimeSeconds: time == 0 ? distance / 1.4 : time,
    edgeCount: 1,
    averageHeatExposure: average,
    modelledExposureLoad: load,
    greenIndicator: 0,
    waterAccessIndicator: 0,
  );
}

void main() {
  group('compareRouteToFastest', () {
    final fastest = _metrics(distance: 1000, average: 0.5, load: 500);
    final coolest = _metrics(distance: 1200, average: 0.35, load: 420);

    test('计算额外距离、时间与暴露减少', () {
      final comparison = compareRouteToFastest(coolest, fastest);
      expect(comparison.extraDistanceMeters, 200);
      expect(comparison.extraDistancePercent, closeTo(20, 1e-9));
      expect(comparison.extraWalkingMinutes, closeTo(200 / 1.4 / 60, 1e-9));
      expect(comparison.modelledExposureLoadReductionPercent, closeTo(16, 1e-9));
      expect(comparison.averageHeatExposureReductionPercent, closeTo(30, 1e-9));
      expect(comparison.averageHeatExposureReduction, closeTo(0.15, 1e-9));
    });

    test('Fastest 距离为 0 时百分比为 null', () {
      final zero = _metrics(distance: 0, average: 0, load: 0);
      final comparison = compareRouteToFastest(zero, zero);
      expect(comparison.extraDistancePercent, isNull);
      expect(comparison.modelledExposureLoadReductionPercent, isNull);
    });
  });

  group('compareShadeAwareRouteToFastest', () {
    RouteMetrics shadeMetrics({
      required double distance,
      required double average,
      required double load,
      required double shadeAverage,
      required double shadeLoad,
    }) {
      return RouteMetrics(
        distanceMeters: distance,
        walkingTimeSeconds: distance / 1.4,
        edgeCount: 1,
        averageHeatExposure: average,
        modelledExposureLoad: load,
        greenIndicator: 0,
        waterAccessIndicator: 0,
        shadeAwareAverageHeatExposure: shadeAverage,
        shadeAwareExposureLoad: shadeLoad,
        modelledUnshadedDistance: 0,
        shadeScenario: '12:00',
      );
    }

    test('Shade-aware 比较独立于 M5 比较契约', () {
      final fastest = shadeMetrics(
        distance: 1000,
        average: 0.6,
        load: 600,
        shadeAverage: 0.5,
        shadeLoad: 500,
      );
      final candidate = shadeMetrics(
        distance: 1100,
        average: 0.55,
        load: 605,
        shadeAverage: 0.4,
        shadeLoad: 440,
      );

      final comparison = compareShadeAwareRouteToFastest(candidate, fastest);
      expect(comparison.shadeAwareExposureChange, closeTo(-0.1, 1e-9));
      expect(comparison.shadeAwareExposureReductionPercent, closeTo(20, 1e-9));
      expect(comparison.shadeAwareLoadChange, closeTo(-60, 1e-9));
      expect(comparison.shadeAwareLoadReductionPercent, closeTo(12, 1e-9));
    });

    test('缺少 Shade 指标时抛出 RangeError', () {
      final base = _metrics(distance: 1000, average: 0.5, load: 500);
      expect(
        () => compareShadeAwareRouteToFastest(base, base),
        throwsA(isA<RangeError>()),
      );
    });
  });

  group('passesDetourGuard', () {
    test('null 上限关闭检查', () {
      expect(passesDetourGuard(2000, 1000, null), isTrue);
    });

    test('超过上限被拒绝', () {
      expect(passesDetourGuard(1300, 1000, 0.25), isFalse);
      expect(passesDetourGuard(1250, 1000, 0.25), isTrue);
    });

    test('非法参数抛出 RangeError', () {
      expect(
        () => passesDetourGuard(double.nan, 1000, 0.25),
        throwsA(isA<RangeError>()),
      );
    });
  });
}