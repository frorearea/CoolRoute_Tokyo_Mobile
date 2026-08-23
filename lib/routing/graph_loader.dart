import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

class GraphNode {
  const GraphNode({required this.id, required this.lat, required this.lon});

  final String id;
  final double lat;
  final double lon;
}

class GraphEdge {
  const GraphEdge({
    required this.id,
    required this.source,
    required this.target,
    required this.length,
    required this.geometry,
    required this.greenScore,
    required this.waterPenalty,
  });

  final String id;
  final String source;
  final String target;
  final double length;

  /// [[lon, lat], ...]；首尾与 source → target 坐标一致。
  final List<List<double>> geometry;

  /// Schema 1.1.0 环境字段。
  final double greenScore;
  final double waterPenalty;
}

class RoadGraph {
  const RoadGraph({
    required this.metadata,
    required this.nodes,
    required this.edges,
    required this.adjacency,
  });

  final Map<String, dynamic> metadata;
  final Map<String, GraphNode> nodes;
  final Map<String, GraphEdge> edges;
  final Map<String, List<GraphEdge>> adjacency;
}

class GraphLoadResult {
  const GraphLoadResult({required this.graph, required this.loadTimeMs});

  final RoadGraph graph;
  final double loadTimeMs;
}

class GraphSchemaError implements Exception {
  const GraphSchemaError(this.message);
  final String message;

  @override
  String toString() => 'GraphSchemaError: $message';
}

class GraphLoadError implements Exception {
  const GraphLoadError(this.message, [this.cause]);
  final String message;
  final Object? cause;

  @override
  String toString() => 'GraphLoadError: $message';
}

const _endpointCoordinateTolerance = 1e-7;
const _supportedGraphVersions = <String>['1.0.0', '1.1.0'];

bool _isFiniteCoordinate(num? lon, num? lat) {
  return lon is num && lat is num && lon.isFinite && lat.isFinite && lon >= -180 && lon <= 180 && lat >= -90 && lat <= 90;
}

bool _coordinatesMatch(List<double> first, List<double> second) {
  return (first[0] - second[0]).abs() <= _endpointCoordinateTolerance &&
      (first[1] - second[1]).abs() <= _endpointCoordinateTolerance;
}

Map<String, dynamic> _requireMap(Object? value, String label) {
  if (value is! Map<String, dynamic>) {
    throw GraphSchemaError('Road Graph $label 必须是 JSON 对象。');
  }
  return value;
}

/// 校验并返回已通过 schema 门禁的 payload；与 Web 版 graphLoader.js 语义一致。
Map<String, dynamic> validateGraphPayload(Map<String, dynamic> payload) {
  final metadata = _requireMap(payload['metadata'], 'metadata');
  final version = metadata['graphVersion'];
  if (version is! String || !_supportedGraphVersions.contains(version)) {
    throw GraphSchemaError('不支持的 Browser Graph Schema：${version ?? 'missing'}');
  }

  final nodesRaw = payload['nodes'];
  if (nodesRaw is! Map<String, dynamic>) {
    throw GraphSchemaError('Road Graph nodes 必须是对象。');
  }
  final edgesRaw = payload['edges'];
  if (edgesRaw is! List) {
    throw GraphSchemaError('Road Graph edges 必须是数组。');
  }

  final nodeCount = metadata['nodeCount'];
  final edgeCount = metadata['edgeCount'];
  if (nodeCount is! int || nodeCount != nodesRaw.length) {
    throw GraphSchemaError('metadata Node 数量与内容不一致。');
  }
  if (edgeCount is! int || edgeCount != edgesRaw.length) {
    throw GraphSchemaError('metadata Edge 数量与内容不一致。');
  }
  if (nodesRaw.isEmpty || edgesRaw.isEmpty) {
    throw GraphSchemaError('Road Graph 必须包含 Node 和 Edge。');
  }

  for (final entry in nodesRaw.entries) {
    final nodeId = entry.key;
    final node = _requireMap(entry.value, 'Node $nodeId');
    if (node['id'] != nodeId) {
      throw GraphSchemaError('Node $nodeId 的 ID 无效。');
    }
    final lat = node['lat'];
    final lon = node['lon'];
    if (!_isFiniteCoordinate(lon, lat)) {
      throw GraphSchemaError('Node $nodeId 的经纬度无效。');
    }
  }

  final edgeIds = <String>{};
  for (final raw in edgesRaw) {
    final edge = _requireMap(raw, 'Edge');
    final id = edge['id'];
    if (id is! String || id.isEmpty) {
      throw GraphSchemaError('Road Graph 存在无效 Edge ID。');
    }
    if (edgeIds.contains(id)) {
      throw GraphSchemaError('Road Graph 存在重复 Edge ID：$id');
    }
    edgeIds.add(id);

    final source = edge['source'];
    final target = edge['target'];
    if (source is! String || target is! String || !nodesRaw.containsKey(source) || !nodesRaw.containsKey(target)) {
      throw GraphSchemaError('Edge $id 引用了不存在的 Node。');
    }

    final length = edge['length'];
    if (length is! num || !length.isFinite || length <= 0) {
      throw GraphSchemaError('Edge $id 的 length 无效。');
    }

    final geometry = edge['geometry'];
    if (geometry is! List || geometry.length < 2) {
      throw GraphSchemaError('Edge $id 的 geometry 无效。');
    }
    for (final point in geometry) {
      if (point is! List || point.length != 2) {
        throw GraphSchemaError('Edge $id 的 geometry 无效。');
      }
      final lon = point[0];
      final lat = point[1];
      if (lon is! num || lat is! num || !_isFiniteCoordinate(lon, lat)) {
        throw GraphSchemaError('Edge $id 的 geometry 无效。');
      }
    }

    final sourceNode = _requireMap(nodesRaw[source], 'Node $source');
    final targetNode = _requireMap(nodesRaw[target], 'Node $target');
    final firstPoint = (geometry.first as List).cast<num>();
    final lastPoint = (geometry.last as List).cast<num>();
    if (!_coordinatesMatch([firstPoint[0].toDouble(), firstPoint[1].toDouble()], [sourceNode['lon'].toDouble(), sourceNode['lat'].toDouble()]) ||
        !_coordinatesMatch([lastPoint[0].toDouble(), lastPoint[1].toDouble()], [targetNode['lon'].toDouble(), targetNode['lat'].toDouble()])) {
      throw GraphSchemaError('Edge $id 的 geometry 未遵循 source → target。');
    }

    if (version == '1.1.0') {
      for (final field in ['green_score', 'water_penalty']) {
        final value = edge[field];
        if (value is! num || !value.isFinite || value < 0 || value > 1) {
          throw GraphSchemaError('Edge $id 的 $field 无效。');
        }
      }
    }
  }

  return payload;
}

RoadGraph prepareGraph(Map<String, dynamic> payload) {
  validateGraphPayload(payload);
  final metadata = _requireMap(payload['metadata'], 'metadata');
  final nodesRaw = payload['nodes'] as Map<String, dynamic>;
  final edgesRaw = payload['edges'] as List;

  final nodes = <String, GraphNode>{};
  for (final entry in nodesRaw.entries) {
    final node = _requireMap(entry.value, 'Node ${entry.key}');
    nodes[entry.key] = GraphNode(
      id: entry.key,
      lat: (node['lat'] as num).toDouble(),
      lon: (node['lon'] as num).toDouble(),
    );
  }

  final edges = <String, GraphEdge>{};
  final adjacency = <String, List<GraphEdge>>{
    for (final nodeId in nodes.keys) nodeId: <GraphEdge>[],
  };
  for (final raw in edgesRaw) {
    final edge = _requireMap(raw, 'Edge');
    final geometry = (edge['geometry'] as List)
        .map((point) => (point as List).map((value) => (value as num).toDouble()).toList())
        .toList();
    final parsed = GraphEdge(
      id: edge['id'] as String,
      source: edge['source'] as String,
      target: edge['target'] as String,
      length: (edge['length'] as num).toDouble(),
      geometry: geometry,
      greenScore: (edge['green_score'] as num?)?.toDouble() ?? 0,
      waterPenalty: (edge['water_penalty'] as num?)?.toDouble() ?? 0,
    );
    edges[parsed.id] = parsed;
    adjacency[parsed.source]!.add(parsed);
  }

  return RoadGraph(metadata: metadata, nodes: nodes, edges: edges, adjacency: adjacency);
}

typedef AssetReader = Future<String> Function(String path);

/// 默认从 Flutter Asset Bundle 读取静态图资源。
Future<String> _defaultAssetReader(String path) => rootBundle.loadString(path);

Future<GraphLoadResult> loadRoadGraph({
  AssetReader readAsset = _defaultAssetReader,
  String url = 'assets/data/graph.json',
}) async {
  final start = DateTime.now();
  final source = await _readAsset(readAsset, url);
  Map<String, dynamic> payload;
  try {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const GraphLoadError('Road Graph 不是有效 JSON。');
    }
    payload = decoded;
  } on FormatException catch (error) {
    throw GraphLoadError('Road Graph 不是有效 JSON。', error);
  }

  final graph = prepareGraph(payload);
  return GraphLoadResult(
    graph: graph,
    loadTimeMs: DateTime.now().difference(start).inMilliseconds.toDouble(),
  );
}

Future<String> _readAsset(AssetReader reader, String url) async {
  try {
    return await reader(url);
  } on GraphLoadError {
    rethrow;
  } catch (error) {
    throw GraphLoadError('无法连接 Road Graph 静态资源。', error);
  }
}