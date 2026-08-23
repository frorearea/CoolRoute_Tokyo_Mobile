import 'dart:typed_data';

import '../../config/routing_config.dart';
import '../exposure_layer.dart' show EdgeExposureFeature;
import 'tokyo23_graph.dart';

/// 从已计算路线的走廊提取热暴露图层要素。
///
/// 全城 120 万边无法直接渲染 polyline，只取路线途经节点向外扩展
/// [depth] 层的边（去重、限量），用于「暑さ曝露レイヤー」的路线走廊级展示。
List<EdgeExposureFeature> tokyo23CorridorFeatures(
  Tokyo23Graph graph,
  Map<String, Int32List> sequences, {
  RoutingConfig? overrides,
  int maxEdges = 4000,
  int depth = 3,
}) {
  final config = overrides ?? routingConfig;
  if (sequences.values.every((sequence) => sequence.isEmpty)) {
    return const [];
  }

  final routeNodes = <int>{};
  for (final sequence in sequences.values) {
    for (var i = 0; i < sequence.length; i++) {
      routeNodes.add(graph.edgeSource[sequence[i]]);
      routeNodes.add(graph.edgeTarget[sequence[i]]);
    }
  }

  final collectedEdges = <int>{};
  final visitedNodes = <int>{...routeNodes};
  var frontier = routeNodes.toList();
  for (var depthIndex = 0;
      depthIndex < depth && collectedEdges.length < maxEdges;
      depthIndex++) {
    final next = <int>[];
    for (final node in frontier) {
      for (var position = graph.outgoingStart(node);
          position < graph.outgoingEnd(node);
          position++) {
        final edge = graph.outgoingEdgeAt(position);
        collectedEdges.add(edge);
        final target = graph.edgeTarget[edge];
        if (!visitedNodes.contains(target)) {
          visitedNodes.add(target);
          next.add(target);
        }
      }
      if (collectedEdges.length >= maxEdges) break;
    }
    frontier = next;
  }

  final features = <EdgeExposureFeature>[];
  for (final edge in collectedEdges) {
    features.add(EdgeExposureFeature(
      edgeId: 'e$edge',
      heatExposure: config.greenWeight * (1 - graph.edgeGreen[edge]) +
          config.waterWeight * graph.edgeWater[edge],
      geometry: graph.edgeGeometry(edge),
    ));
  }
  return features;
}
