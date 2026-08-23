import 'dart:convert';

import 'package:coolroute_tokyo_mobile/routing/graph_loader.dart';

/// 测试用合成图：只用于单元测试，与正式 Demo 数据无关。
///
/// 拓扑（含两条 A→C 候选路径）：
/// - A → B → C：较长的低暴露绕行（Fastest 不使用）
/// - A → C（直连）：最短但高暴露
/// - A → D → C：中等暴露、接近最短
const syntheticA = ('a', 35.68, 139.75);
const syntheticB = ('b', 35.68, 139.752);
const syntheticC = ('c', 35.682, 139.752);
const syntheticD = ('d', 35.681, 139.7505);

Map<String, dynamic> syntheticGraphPayload() {
  final nodes = <String, dynamic>{};
  for (final (id, lat, lon) in [syntheticA, syntheticB, syntheticC, syntheticD]) {
    nodes[id] = {'id': id, 'lat': lat, 'lon': lon};
  }

  Map<String, dynamic> edge(
    String id,
    String source,
    String target,
    double length,
    double green,
    double water,
  ) {
    final sourceNode = nodes[source] as Map<String, dynamic>;
    final targetNode = nodes[target] as Map<String, dynamic>;
    return {
      'id': id,
      'source': source,
      'target': target,
      'length': length,
      'geometry': [
        [sourceNode['lon'], sourceNode['lat']],
        [targetNode['lon'], targetNode['lat']],
      ],
      'green_score': green,
      'water_penalty': water,
    };
  }

  final edges = <dynamic>[
    edge('a-b', 'a', 'b', 300, 1.0, 0.0),
    edge('b-c', 'b', 'c', 300, 1.0, 0.0),
    edge('a-c', 'a', 'c', 400, 0.0, 1.0),
    edge('a-d', 'a', 'd', 225, 1.0, 1.0),
    edge('d-c', 'd', 'c', 225, 1.0, 1.0),
    edge('c-a', 'c', 'a', 400, 0.0, 1.0),
    edge('c-b', 'c', 'b', 300, 1.0, 0.0),
    edge('b-a', 'b', 'a', 300, 1.0, 0.0),
    edge('d-a', 'd', 'a', 225, 1.0, 1.0),
    edge('c-d', 'c', 'd', 225, 1.0, 1.0),
  ];

  return {
    'metadata': {
      'dataset': 'synthetic-fixture',
      'provider': 'unit-test',
      'generatedAt': '2026-08-17T14:00:23.753563Z',
      'demoArea': {
        'id': 'synthetic',
        'name': '合成テストエリア',
        'center': [139.751, 35.681],
        'zoom': 15,
        'boundingBox': [139.744, 35.672, 139.771, 35.694],
      },
      'boundingBox': [139.744, 35.672, 139.771, 35.694],
      'nodeCount': nodes.length,
      'edgeCount': edges.length,
      'graphVersion': '1.1.0',
    },
    'nodes': nodes,
    'edges': edges,
  };
}

RoadGraph syntheticRoadGraph() => prepareGraph(syntheticGraphPayload());

Future<GraphLoadResult> loadRoadGraphFromSynthetic() async =>
    GraphLoadResult(graph: syntheticRoadGraph(), loadTimeMs: 0);

Future<String> syntheticGraphJsonReader(String path) async =>
    jsonEncode(syntheticGraphPayload());

RoadGraph graphFromEdges(List<Map<String, dynamic>> edges) {
  final nodes = <String, dynamic>{};
  for (final (id, lat, lon) in [syntheticA, syntheticB, syntheticC, syntheticD]) {
    nodes[id] = {'id': id, 'lat': lat, 'lon': lon};
  }
  final payload = syntheticGraphPayload();
  payload['edges'] = edges;
  payload['metadata']['edgeCount'] = edges.length;
  return prepareGraph(payload);
}