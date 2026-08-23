import 'dart:typed_data';

import 'package:coolroute_tokyo_mobile/routing/exposure_model.dart' show RoutingModes;
import 'package:coolroute_tokyo_mobile/routing/nearest_node.dart';
import 'package:coolroute_tokyo_mobile/routing/tokyo23/tokyo23_corridor.dart';
import 'package:coolroute_tokyo_mobile/routing/tokyo23/tokyo23_dijkstra.dart';
import 'package:coolroute_tokyo_mobile/routing/tokyo23/tokyo23_graph.dart';
import 'package:coolroute_tokyo_mobile/routing/tokyo23/tokyo23_materialize.dart';
import 'package:coolroute_tokyo_mobile/routing/tokyo23/tokyo23_nearest_node.dart';
import 'package:flutter_test/flutter_test.dart';

/// 与 synthetic_graph.dart 相同的 A/B/C/D 拓扑，但写成 CRGR v1 二进制。
/// 坐标量化到 1e7。
const _scale = 1e7;

class _FixtureEdge {
  const _FixtureEdge(this.id, this.source, this.target, this.length, this.green, this.water);
  final int id;
  final int source;
  final int target;
  final double length;
  final double green;
  final double water;
}

Uint8List buildSyntheticTokyo23Binary() {
  const nodes = [
    ('a', 35.68, 139.75),
    ('b', 35.68, 139.752),
    ('c', 35.682, 139.752),
    ('d', 35.681, 139.7505),
  ];
  const edges = <_FixtureEdge>[
    _FixtureEdge(0, 0, 1, 300, 1.0, 0.0), // a-b
    _FixtureEdge(1, 1, 2, 300, 1.0, 0.0), // b-c
    _FixtureEdge(2, 0, 2, 400, 0.0, 1.0), // a-c
    _FixtureEdge(3, 0, 3, 225, 1.0, 1.0), // a-d
    _FixtureEdge(4, 3, 2, 225, 1.0, 1.0), // d-c
    _FixtureEdge(5, 2, 0, 400, 0.0, 1.0), // c-a
    _FixtureEdge(6, 2, 1, 300, 1.0, 0.0), // c-b
    _FixtureEdge(7, 1, 0, 300, 1.0, 0.0), // b-a
    _FixtureEdge(8, 3, 0, 225, 1.0, 1.0), // d-a
    _FixtureEdge(9, 2, 3, 225, 1.0, 1.0), // c-d
  ];

  return _buildFixtureBinary(nodes, edges, scenarioCount: 0, shadeByScenario: null);
}

/// 含 3 场景阴影评分的合成二进制（拓扑同上）。
/// shade[edgeIndex × 3 + scenario]：
/// - 场景 0（09:00）：a-c 直连 0.1（低阴），其余 0.9（高阴）
/// - 场景 1（12:00）：全部 0.5
/// - 场景 2（15:00）：a-b/b-c 0.9（高阴）、a-c/a-d/d-c 0.1（低阴）
Uint8List buildSyntheticTokyo23BinaryWithShade() {
  const nodes = [
    ('a', 35.68, 139.75),
    ('b', 35.68, 139.752),
    ('c', 35.682, 139.752),
    ('d', 35.681, 139.7505),
  ];
  const edges = <_FixtureEdge>[
    _FixtureEdge(0, 0, 1, 300, 1.0, 0.0),
    _FixtureEdge(1, 1, 2, 300, 1.0, 0.0),
    _FixtureEdge(2, 0, 2, 400, 0.0, 1.0),
    _FixtureEdge(3, 0, 3, 225, 1.0, 1.0),
    _FixtureEdge(4, 3, 2, 225, 1.0, 1.0),
    _FixtureEdge(5, 2, 0, 400, 0.0, 1.0),
    _FixtureEdge(6, 2, 1, 300, 1.0, 0.0),
    _FixtureEdge(7, 1, 0, 300, 1.0, 0.0),
    _FixtureEdge(8, 3, 0, 225, 1.0, 1.0),
    _FixtureEdge(9, 2, 3, 225, 1.0, 1.0),
  ];
  const shadeByScenario = [
    [0.9, 0.9, 0.1, 0.9, 0.9, 0.1, 0.9, 0.9, 0.9, 0.9], // 09:00
    [0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5], // 12:00
    [0.9, 0.9, 0.1, 0.1, 0.1, 0.5, 0.5, 0.5, 0.5, 0.5], // 15:00
  ];
  return _buildFixtureBinary(nodes, edges, scenarioCount: 3, shadeByScenario: shadeByScenario);
}

Uint8List _buildFixtureBinary(
  List<(String, double, double)> nodes,
  List<_FixtureEdge> edges, {
  required int scenarioCount,
  List<List<double>>? shadeByScenario,
}) {

  const nodeCount = 4;
  final edgeCount = edges.length;
  final pointCount = edges.length * 2;
  final shadeCount = edgeCount * scenarioCount;

  final buffer = ByteData(
      24 + nodeCount * 8 + edgeCount * 20 + (edgeCount + 1) * 4 + pointCount * 8 + shadeCount * 4);
  var offset = 0;
  void writeU32(int value) {
    buffer.setUint32(offset, value, Endian.little);
    offset += 4;
  }

  void writeI32(int value) {
    buffer.setInt32(offset, value, Endian.little);
    offset += 4;
  }

  void writeF32(double value) {
    buffer.setFloat32(offset, value, Endian.little);
    offset += 4;
  }

  writeU32(0x52434752);
  writeU32(1);
  writeU32(nodeCount);
  writeU32(edgeCount);
  writeU32(pointCount);
  writeU32(scenarioCount);

  for (final (_, lat, lon) in nodes) {
    writeI32((lon * _scale).round());
    writeI32((lat * _scale).round());
  }
  for (final edge in edges) {
    writeI32(edge.source);
    writeI32(edge.target);
    writeF32(edge.length);
    writeF32(edge.green);
    writeF32(edge.water);
  }
  for (var i = 0; i <= edgeCount; i++) {
    writeU32(i * 2);
  }
  for (final edge in edges) {
    final sourceNode = nodes[edge.source];
    final targetNode = nodes[edge.target];
    writeI32((sourceNode.$3 * _scale).round());
    writeI32((sourceNode.$2 * _scale).round());
    writeI32((targetNode.$3 * _scale).round());
    writeI32((targetNode.$2 * _scale).round());
  }
  if (shadeCount > 0) {
    // 与 CRGR 格式一致：shade[edgeIndex × scenarioCount + scenarioIndex]（edge-major）。
    for (var edge = 0; edge < edgeCount; edge++) {
      for (var scenario = 0; scenario < scenarioCount; scenario++) {
        writeF32(shadeByScenario![scenario][edge]);
      }
    }
  }

  return buffer.buffer.asUint8List();
}

void main() {
  final graph = parseTokyo23Binary(buildSyntheticTokyo23Binary());

  group('parseTokyo23Binary', () {
    test('解析节点/边/几何与 CSR', () {
      expect(graph.nodeCount, 4);
      expect(graph.edgeCount, 10);
      expect(graph.pointCount, 20);
      expect(graph.scenarioCount, 0);
      expect(graph.shade, isNull);
      // 节点坐标反量化
      expect(graph.nodeLon[0], closeTo(139.75, 1e-6));
      expect(graph.nodeLat[2], closeTo(35.682, 1e-6));
      // 边 a-c（index 2）几何首尾
      final geometry = graph.edgeGeometry(2);
      expect(geometry.first, [139.75, 35.68]);
      expect(geometry.last, [139.752, 35.682]);
      // CSR：节点 0 的出边包含 index 0(a-b)、2(a-c)、3(a-d)
      final outgoing = <int>[];
      for (var p = graph.outgoingStart(0); p < graph.outgoingEnd(0); p++) {
        outgoing.add(graph.outgoingEdgeAt(p));
      }
      expect(outgoing, containsAll([0, 2, 3]));
    });

    test('拒绝错误 magic', () {
      final bytes = buildSyntheticTokyo23Binary();
      bytes[0] = 0;
      expect(() => parseTokyo23Binary(bytes), throwsFormatException);
    });
  });

  group('tokyo23Dijkstra', () {
    test('Fastest 选最短直连 a→c（400m）', () {
      final result = tokyo23Dijkstra(
        graph,
        0,
        2,
        (edge) => graph.edgeLength[edge],
      );
      expect(result.found, isTrue);
      expect(result.totalWeight, closeTo(400, 1e-6));
      expect(result.edgeSequence.toList(), [2]); // a-c
    });

    test('Coolest 选低暴露绕行 a→b→c（600m）', () {
      final weight = tokyo23EdgeWeightForMode(
        graph,
        mode: RoutingModes.coolest,
        greenWeight: 0.7,
        waterWeight: 0.3,
        balancedLambda: 1,
        coolestLambda: 3,
      );
      final result = tokyo23Dijkstra(graph, 0, 2, weight);
      expect(result.found, isTrue);
      expect(result.edgeSequence.toList(), [0, 1]); // a-b, b-c
      expect(result.totalWeight, closeTo(600, 1e-6));
    });

    test('起终点相同返回空序列', () {
      final result = tokyo23Dijkstra(graph, 1, 1, (edge) => graph.edgeLength[edge]);
      expect(result.found, isTrue);
      expect(result.edgeSequence.length, 0);
    });

    test('节点 index 越界抛出 RangeError', () {
      expect(
        () => tokyo23Dijkstra(graph, 0, 999, (edge) => graph.edgeLength[edge]),
        throwsRangeError,
      );
    });

    test('不可达（不同连通分量）返回 found=false', () {
      // 单边 a→b：b 无出边，b→a 不可达。
      final isolated = parseTokyo23Binary(_buildFixtureBinary(
        const [
          ('a', 35.68, 139.75),
          ('b', 35.681, 139.751),
        ],
        const [
          _FixtureEdge(0, 0, 1, 300, 1.0, 0.0),
        ],
        scenarioCount: 0,
        shadeByScenario: null,
      ));
      final result = tokyo23Dijkstra(isolated, 1, 0, (edge) => isolated.edgeLength[edge]);
      expect(result.found, isFalse);
      expect(result.edgeSequence.length, 0);
    });
  });

  group('tokyo23FindNearestNode', () {
    test('吸附到最近的节点', () {
      final result = tokyo23FindNearestNode(graph, [139.7501, 35.6801]);
      expect(result.nodeIndex, 0); // a
      expect(result.distanceMeters, lessThan(30));
    });

    test('超出区域抛出 PointOutsideDemoAreaError', () {
      expect(
        () => tokyo23FindNearestNode(graph, [139.0, 35.0]),
        throwsA(isA<PointOutsideDemoAreaError>()),
      );
    });

    test('超出吸附距离抛出 NearestNodeError', () {
      // [139.749, 35.68] 距节点 a 约 90m，吸附半径 1m 必然失败。
      expect(
        () => tokyo23FindNearestNode(graph, [139.749, 35.68], maximumDistanceMeters: 1),
        throwsA(isA<NearestNodeError>()),
      );
    });
  });

  group('tokyo23CorridorFeatures', () {
    test('路线走廊提取非空且限量', () {
      final sequences = <String, Int32List>{
        RoutingModes.fastest: Int32List.fromList([2]),
        RoutingModes.balanced: Int32List.fromList([2]),
        RoutingModes.coolest: Int32List.fromList([0, 1]),
      };
      final features = tokyo23CorridorFeatures(graph, sequences, maxEdges: 100);
      expect(features, isNotEmpty);
      expect(features.length, lessThanOrEqualTo(100));
      // 覆盖路线自身（a-c 边 index 2 的 heatExposure = 0.7*1 + 0.3*1 = 1.0）
      final direct = features.firstWhere((f) => f.edgeId == 'e2');
      expect(direct.heatExposure, closeTo(1.0, 1e-6));
    });
  });

  group('buildTokyo23RouteBundle', () {
    test('由三模式边序列装配 RouteBundle 且指标正确', () {
      final sequences = <String, Int32List>{
        RoutingModes.fastest: Int32List.fromList([2]),
        RoutingModes.balanced: Int32List.fromList([2]),
        RoutingModes.coolest: Int32List.fromList([0, 1]),
      };
      final bundle = buildTokyo23RouteBundle(graph, sequences, {
        RoutingModes.fastest: 1,
        RoutingModes.balanced: 1,
        RoutingModes.coolest: 1,
      });
      expect(bundle.routes.length, 3);
      expect(bundle.routes[RoutingModes.fastest]!.metrics.distanceMeters, closeTo(400, 1e-6));
      expect(bundle.routes[RoutingModes.coolest]!.metrics.distanceMeters, closeTo(600, 1e-6));
      expect(bundle.comparisons[RoutingModes.coolest]!.extraDistanceMeters, closeTo(200, 1e-6));
      expect(bundle.shadeAwareComparisons, isNull);
      // 几何首尾连接正确
      final geometry = bundle.routes[RoutingModes.coolest]!.geometry!;
      expect(geometry.first, [139.75, 35.68]);
      expect(geometry.last, [139.752, 35.682]);
    });
  });

  group('shade-aware（日阴）', () {
    final shadeGraph = parseTokyo23Binary(buildSyntheticTokyo23BinaryWithShade());

    test('解析场景数与阴影评分', () {
      expect(shadeGraph.scenarioCount, 3);
      expect(shadeGraph.shade, isNotNull);
      expect(shadeGraph.shadeScore(2, 0), closeTo(0.1, 1e-6)); // a-c 09:00 低阴
      expect(shadeGraph.shadeScore(0, 0), closeTo(0.9, 1e-6)); // a-b 09:00 高阴
    });

    test('shade-aware 权重与 base 不同（a-c 边，09:00）', () {
      final baseWeight = tokyo23EdgeWeightForMode(
        shadeGraph,
        mode: RoutingModes.coolest,
        greenWeight: 0.7,
        waterWeight: 0.3,
        balancedLambda: 1,
        coolestLambda: 3,
      );
      final shadeWeight = tokyo23EdgeWeightForMode(
        shadeGraph,
        mode: RoutingModes.coolest,
        greenWeight: 0.7,
        waterWeight: 0.3,
        balancedLambda: 1,
        coolestLambda: 3,
        shadeContributionWeight: 0.25,
        scenarioIndex: 0,
      );
      expect(baseWeight(2), closeTo(1600, 1e-6)); // 400×(1+3×1.0)
      expect(shadeWeight(2), closeTo(1570, 1e-6)); // shadeAware=0.975 → 400×3.925
    });

    test('场景 2（15:00）Coolest 选高阴绕行 a→b→c', () {
      final weight = tokyo23EdgeWeightForMode(
        shadeGraph,
        mode: RoutingModes.coolest,
        greenWeight: 0.7,
        waterWeight: 0.3,
        balancedLambda: 1,
        coolestLambda: 3,
        shadeContributionWeight: 0.25,
        scenarioIndex: 2,
      );
      final result = tokyo23Dijkstra(shadeGraph, 0, 2, weight);
      // a-b/b-c 高阴（shadeAware=0.025→成本 300×1.075×2=645）
      // a-d-c 低阴（shadeAware=0.45→225×2.35×2=1057.5），a-c 低阴（shadeAware=0.975→1570）
      expect(result.found, isTrue);
      expect(result.edgeSequence.toList(), [0, 1]);
    });

    test('Bundle 含阴影指标与 shadeAwareComparisons', () {
      final sequences = <String, Int32List>{
        RoutingModes.fastest: Int32List.fromList([2]),
        RoutingModes.balanced: Int32List.fromList([2]),
        RoutingModes.coolest: Int32List.fromList([0, 1]),
      };
      final bundle = buildTokyo23RouteBundle(
        shadeGraph,
        sequences,
        {RoutingModes.fastest: 1, RoutingModes.balanced: 1, RoutingModes.coolest: 1},
        scenarioIndex: 0,
      );
      expect(bundle.shadeAwareComparisons, isNotNull);
      final metrics = bundle.routes[RoutingModes.coolest]!.metrics;
      expect(metrics.shadeScenario, '09:00');
      expect(metrics.averageBuildingShadeScore, isNotNull);
      expect(metrics.shadeAwareExposureLoad, isNotNull);
      expect(metrics.modelledUnshadedDistance, isNotNull);
    });
  });
}
