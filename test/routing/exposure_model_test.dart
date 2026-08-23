import 'package:flutter_test/flutter_test.dart';

import 'package:coolroute_tokyo_mobile/config/routing_config.dart';
import 'package:coolroute_tokyo_mobile/routing/exposure_model.dart';
import 'package:coolroute_tokyo_mobile/routing/graph_loader.dart';
import 'package:coolroute_tokyo_mobile/routing/shade_context.dart';

import '../helpers/synthetic_graph.dart';
import '../helpers/synthetic_shade.dart';

void main() {
  final graph = syntheticRoadGraph();

  group('calculateEdgeHeatExposure', () {
    test('公式 0.7×(1-green)+0.3×water', () {
      const edge = GraphEdge(
        id: 'x',
        source: 'a',
        target: 'b',
        length: 100,
        geometry: [],
        greenScore: 0.5,
        waterPenalty: 1.0,
      );
      expect(calculateEdgeHeatExposure(edge), closeTo(0.7 * 0.5 + 0.3, 1e-12));
    });

    test('完全绿色暴露最低', () {
      final edge = graph.edges['a-b']!;
      expect(calculateEdgeHeatExposure(edge), closeTo(0, 1e-12));
    });

    test('无绿色且无给水暴露最高', () {
      final edge = graph.edges['a-c']!;
      expect(calculateEdgeHeatExposure(edge), closeTo(1, 1e-12));
    });

    test('越界 green_score 抛出 RangeError', () {
      const edge = GraphEdge(
        id: 'x',
        source: 'a',
        target: 'b',
        length: 100,
        geometry: [],
        greenScore: 2.0,
        waterPenalty: 0,
      );
      expect(() => calculateEdgeHeatExposure(edge), throwsA(isA<RangeError>()));
    });

    test('权重和不为 1 抛出 RangeError', () {
      const edge = GraphEdge(
        id: 'x',
        source: 'a',
        target: 'b',
        length: 100,
        geometry: [],
        greenScore: 0.5,
        waterPenalty: 0.5,
      );
      expect(
        () => calculateEdgeHeatExposure(
          edge,
          overrides: const RoutingConfig(greenWeight: 0.8, waterWeight: 0.1),
        ),
        throwsA(isA<RangeError>()),
      );
    });
  });

  group('createEdgeWeightFunction', () {
    test('Fastest 只使用长度', () {
      final weight = createEdgeWeightFunction(RoutingModes.fastest);
      final edge = graph.edges['a-c']!;
      expect(weight(edge), edge.length);
    });

    test('Balanced 加入 1×Exposure Load', () {
      final weight = createEdgeWeightFunction(RoutingModes.balanced);
      final edge = graph.edges['a-c']!;
      final expected = edge.length * (1 + calculateEdgeHeatExposure(edge));
      expect(weight(edge), closeTo(expected, 1e-12));
    });

    test('Coolest 使用 3×Exposure Load', () {
      final weight = createEdgeWeightFunction(RoutingModes.coolest);
      final edge = graph.edges['a-c']!;
      final expected = edge.length * (1 + 3 * calculateEdgeHeatExposure(edge));
      expect(weight(edge), closeTo(expected, 1e-12));
    });

    test('未知模式抛出 RangeError', () {
      expect(
        () => createEdgeWeightFunction('unknown'),
        throwsA(isA<RangeError>()),
      );
    });
  });

  group('Shade-aware Heat Exposure', () {
    final shadeContext = syntheticShadeContext();

    test('组合原 Base Exposure 与 Building Shade', () {
      final edge = graph.edges['a-b']!;
      final base = calculateEdgeHeatExposure(edge);
      final expected = 0.75 * base + 0.25 * (1 - getEdgeShadeScore(shadeContext, edge.id));
      expect(
        calculateShadeAwareHeatExposure(edge, shadeContext),
        closeTo(expected, 1e-12),
      );
    });

    test('Fastest 不读取 Shade Context', () {
      final edge = graph.edges['a-c']!;
      final weight = createEdgeWeightFunction(
        RoutingModes.fastest,
        shadeContext: shadeContext,
      );
      expect(weight(edge), edge.length);
    });

    test('Balanced 和 Coolest 使用 Shade-aware Exposure', () {
      final edge = graph.edges['a-c']!;
      final exposure = calculateShadeAwareHeatExposure(edge, shadeContext);
      final balanced = createEdgeWeightFunction(
        RoutingModes.balanced,
        shadeContext: shadeContext,
      );
      final coolest = createEdgeWeightFunction(
        RoutingModes.coolest,
        shadeContext: shadeContext,
      );
      expect(balanced(edge), closeTo(edge.length * (1 + exposure), 1e-9));
      expect(coolest(edge), closeTo(edge.length * (1 + 3 * exposure), 1e-9));
    });

    test('缺失 Shade Score 明确失败且不产生 NaN', () {
      const missingEdge = GraphEdge(
        id: 'missing',
        source: 'a',
        target: 'b',
        length: 100,
        geometry: [],
        greenScore: 0.5,
        waterPenalty: 0.2,
      );
      expect(
        () => calculateShadeAwareHeatExposure(missingEdge, shadeContext),
        throwsA(isA<ShadeContextError>()),
      );
    });
  });
}