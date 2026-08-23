import 'dart:math' as math;

import '../../config/tokyo23_area.dart';
import 'tokyo23_graph.dart';
import '../nearest_node.dart' show PointOutsideDemoAreaError, NearestNodeError, distanceMeters, isPointInDemoArea;

class Tokyo23NearestNodeResult {
  const Tokyo23NearestNodeResult({required this.nodeIndex, required this.distanceMeters});

  final int nodeIndex;
  final double distanceMeters;
}

/// 在 Tokyo23 紧凑图中查找距离 [point] 最近的节点 index。
/// 默认按东京23区 bbox 校验；超出范围抛 [PointOutsideDemoAreaError]。
Tokyo23NearestNodeResult tokyo23FindNearestNode(
  Tokyo23Graph graph,
  List<double> point, {
  List<double>? boundingBox,
  double maximumDistanceMeters = 200,
}) {
  final box = boundingBox ?? tokyo23Area.boundingBox;
  if (!isPointInDemoArea(point, box)) {
    throw const PointOutsideDemoAreaError();
  }
  if (graph.nodeCount == 0) {
    throw const NearestNodeError('Tokyo23 图没有可用于吸附的 Node。');
  }

  var nearestIndex = -1;
  var nearestDistance = double.infinity;
  final lon = point[0];
  final lat = point[1];
  final cosLat = math.cos(lat * math.pi / 180);
  for (var i = 0; i < graph.nodeCount; i++) {
    final dLon = (graph.nodeLon[i] - lon) * cosLat;
    final dLat = graph.nodeLat[i] - lat;
    final squared = dLon * dLon + dLat * dLat;
    if (squared < nearestDistance) {
      nearestDistance = squared;
      nearestIndex = i;
    }
  }

  final meters = distanceMeters(point, [graph.nodeLon[nearestIndex], graph.nodeLat[nearestIndex]]);
  if (nearestIndex < 0 || meters > maximumDistanceMeters) {
    throw NearestNodeError('附近 $maximumDistanceMeters m 内没有可用的步行道路节点。');
  }
  return Tokyo23NearestNodeResult(nodeIndex: nearestIndex, distanceMeters: meters);
}
