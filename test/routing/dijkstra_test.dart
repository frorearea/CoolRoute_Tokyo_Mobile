import 'package:flutter_test/flutter_test.dart';

import 'package:coolroute_tokyo_mobile/routing/dijkstra.dart';

import '../helpers/synthetic_graph.dart';

void main() {
  final graph = syntheticRoadGraph();

  group('weightedDijkstra (长度权重)', () {
    test('找到 Fastest 直连路径 a → c', () {
      final result = weightedDijkstra(graph, 'a', 'c', (edge) => edge.length);
      expect(result.found, isTrue);
      expect(result.edgeSequence.map((e) => e.id), ['a-c']);
      expect(result.totalDistance, 400);
      expect(result.nodeSequence, ['a', 'c']);
    });

    test('起终点相同返回空路径', () {
      final result = weightedDijkstra(graph, 'a', 'a', (edge) => edge.length);
      expect(result.found, isTrue);
      expect(result.edgeSequence, isEmpty);
      expect(result.nodeSequence, ['a']);
    });

    test('不可达返回 found=false', () {
      final single = graphFromEdges([
        {
          'id': 'a-b',
          'source': 'a',
          'target': 'b',
          'length': 100,
          'geometry': [
            [139.75, 35.68],
            [139.752, 35.68],
          ],
          'green_score': 1.0,
          'water_penalty': 0.0,
        },
      ]);
      final result = weightedDijkstra(single, 'a', 'c', (edge) => edge.length);
      expect(result.found, isFalse);
      expect(result.totalDistance, double.infinity);
    });

    test('未知 Node 抛出 RouteCalculationError', () {
      expect(
        () => weightedDijkstra(graph, 'a', 'zzz', (edge) => edge.length),
        throwsA(isA<RouteCalculationError>()),
      );
    });

    test('非法 weightFunction 结果抛出 RouteCalculationError', () {
      expect(
        () => weightedDijkstra(graph, 'a', 'c', (edge) => -1),
        throwsA(isA<RouteCalculationError>()),
      );
    });
  });

  group('findShortestPath', () {
    test('等价于长度加权 Dijkstra', () {
      final result = findShortestPath(graph, 'a', 'c');
      expect(result.edgeSequence.map((e) => e.id), ['a-c']);
      expect(result.totalDistance, 400);
    });
  });
}