import 'package:flutter_test/flutter_test.dart';

import 'package:coolroute_tokyo_mobile/config/routing_config.dart';
import 'package:coolroute_tokyo_mobile/routing/route_bundle.dart';
import 'package:coolroute_tokyo_mobile/routing/exposure_model.dart';

import '../helpers/synthetic_graph.dart';
import '../helpers/synthetic_shade.dart';

void main() {
  final graph = syntheticRoadGraph();

  group('calculateRouteBundle', () {
    test('三种模式生成不同候选路线', () {
      final bundle = calculateRouteBundle(graph, 'a', 'c');
      final fastest = bundle.routes[RoutingModes.fastest]!;
      final balanced = bundle.routes[RoutingModes.balanced]!;
      final coolest = bundle.routes[RoutingModes.coolest]!;

      // Fastest 走直连 400 m。
      expect(fastest.metrics.distanceMeters, 400);
      expect(fastest.metrics.averageHeatExposure, closeTo(1, 1e-12));
      expect(fastest.geometry!.first, [139.75, 35.68]);

      // Balanced 选择中暴露绕行（450 m）。
      expect(balanced.metrics.distanceMeters, 450);
      expect(balanced.metrics.averageHeatExposure, closeTo(0.3, 1e-9));

      // Coolest 选择低暴露绕行（600 m）。
      expect(coolest.metrics.distanceMeters, 600);
      expect(coolest.metrics.averageHeatExposure, closeTo(0, 1e-12));
      expect(coolest.metrics.averageHeatExposure, lessThan(balanced.metrics.averageHeatExposure));

      expect(bundle.comparisons.containsKey('balanced'), isTrue);
      expect(bundle.comparisons.containsKey('coolest'), isTrue);
      expect(bundle.shadeAwareComparisons, isNull);
      expect(bundle.totalCalculationTimeMs, greaterThanOrEqualTo(0));
    });

    test('注入 Shade Context 时只影响 Balanced/Coolest，比较保持兼容', () {
      final base = calculateRouteBundle(graph, 'a', 'c');
      final shaded = calculateRouteBundle(
        graph,
        'a',
        'c',
        shadeContext: syntheticShadeContext(),
      );

      expect(
        shaded.routes[RoutingModes.fastest]!.result.edgeSequence.map((e) => e.id).toList(),
        base.routes[RoutingModes.fastest]!.result.edgeSequence.map((e) => e.id).toList(),
      );
      expect(shaded.routes[RoutingModes.balanced]!.metrics.shadeScenario, '12:00');
      expect(shaded.comparisons[RoutingModes.balanced]!.extraDistanceMeters, isA<num>());
      expect(shaded.shadeAwareComparisons, isNotNull);
      expect(
        shaded.shadeAwareComparisons![RoutingModes.balanced]!.shadeAwareExposureChange,
        isA<num>(),
      );
    });

    test('Detour Guard 生效时抛出 RouteBundleError', () {
      expect(
        () => calculateRouteBundle(
          graph,
          'a',
          'c',
          overrides: const RoutingConfig(maximumExtraDistanceRatio: 0.05),
        ),
        throwsA(isA<RouteBundleError>()),
      );
    });
  });
}