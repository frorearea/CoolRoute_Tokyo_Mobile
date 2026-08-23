import 'package:flutter_test/flutter_test.dart';

import 'package:coolroute_tokyo_mobile/routing/graph_loader.dart';

import '../helpers/synthetic_graph.dart';

void main() {
  group('validateGraphPayload', () {
    test('接受 Schema 1.1.0 的合法合成图', () {
      final payload = syntheticGraphPayload();
      expect(() => validateGraphPayload(payload), returnsNormally);
    });

    test('拒绝缺少 metadata', () {
      final payload = syntheticGraphPayload()..remove('metadata');
      expect(
        () => validateGraphPayload(payload),
        throwsA(isA<GraphSchemaError>()),
      );
    });

    test('拒绝不支持的 graphVersion', () {
      final payload = syntheticGraphPayload();
      (payload['metadata'] as Map<String, dynamic>)['graphVersion'] = '2.0.0';
      expect(
        () => validateGraphPayload(payload),
        throwsA(isA<GraphSchemaError>()),
      );
    });

    test('拒绝 nodeCount 不一致', () {
      final payload = syntheticGraphPayload();
      (payload['metadata'] as Map<String, dynamic>)['nodeCount'] = 999;
      expect(
        () => validateGraphPayload(payload),
        throwsA(isA<GraphSchemaError>()),
      );
    });

    test('拒绝重复 Edge ID', () {
      final payload = syntheticGraphPayload();
      (payload['edges'] as List).add((payload['edges'] as List).first);
      expect(
        () => validateGraphPayload(payload),
        throwsA(isA<GraphSchemaError>()),
      );
    });

    test('拒绝 1.1.0 Edge 缺失 green_score', () {
      final payload = syntheticGraphPayload();
      ((payload['edges'] as List).first as Map<String, dynamic>).remove('green_score');
      expect(
        () => validateGraphPayload(payload),
        throwsA(isA<GraphSchemaError>()),
      );
    });

    test('拒绝 geometry 不遵循 source → target', () {
      final payload = syntheticGraphPayload();
      final first = ((payload['edges'] as List).first as Map<String, dynamic>);
      first['geometry'] = [
        [139.75, 35.682],
        [139.75, 35.68],
      ];
      expect(
        () => validateGraphPayload(payload),
        throwsA(isA<GraphSchemaError>()),
      );
    });

    test('拒绝越界 green_score', () {
      final payload = syntheticGraphPayload();
      ((payload['edges'] as List).first as Map<String, dynamic>)['green_score'] = 1.5;
      expect(
        () => validateGraphPayload(payload),
        throwsA(isA<GraphSchemaError>()),
      );
    });
  });

  group('prepareGraph', () {
    test('构建 nodes、edges 与 adjacency', () {
      final graph = syntheticRoadGraph();
      expect(graph.nodes, hasLength(4));
      expect(graph.edges, hasLength(10));
      expect(graph.adjacency['a'], hasLength(3));
      expect(graph.adjacency.keys.toSet(), graph.nodes.keys.toSet());
    });

    test('Edge 保留环境字段', () {
      final graph = syntheticRoadGraph();
      final edge = graph.edges['a-c']!;
      expect(edge.length, 400);
      expect(edge.greenScore, 0);
      expect(edge.waterPenalty, 1);
      expect(edge.geometry, hasLength(2));
    });
  });

  group('loadRoadGraph', () {
    test('使用注入的 AssetReader 加载并解析', () async {
      final result = await loadRoadGraph(
        readAsset: syntheticGraphJsonReader,
        url: 'assets/data/graph.json',
      );
      expect(result.graph.nodes, hasLength(4));
      expect(result.graph.edges, hasLength(10));
      expect(result.loadTimeMs, greaterThanOrEqualTo(0));
    });

    test('非法 JSON 抛出 GraphLoadError', () async {
      expect(
        () => loadRoadGraph(
          readAsset: (path) async => 'not-json',
        ),
        throwsA(isA<GraphLoadError>()),
      );
    });

    test('Reader 失败抛出 GraphLoadError', () async {
      expect(
        () => loadRoadGraph(
          readAsset: (path) async => throw Exception('io error'),
        ),
        throwsA(isA<GraphLoadError>()),
      );
    });
  });
}