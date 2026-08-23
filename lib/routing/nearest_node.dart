import 'dart:math' as math;

import '../config/demo_area.dart';
import 'graph_loader.dart';

const _earthRadiusMeters = 6371008.8;

class PointOutsideDemoAreaError implements Exception {
  const PointOutsideDemoAreaError([this.message = '所选位置超出当前 Demo Area。']);
  final String message;

  @override
  String toString() => 'PointOutsideDemoAreaError: $message';
}

class NearestNodeError implements Exception {
  const NearestNodeError(this.message);
  final String message;

  @override
  String toString() => 'NearestNodeError: $message';
}

bool _isCoordinate(List<double> point) {
  return point.length == 2 && point[0].isFinite && point[1].isFinite;
}

bool isPointInDemoArea(List<double> point, [List<double>? boundingBox]) {
  final box = boundingBox ?? demoArea.boundingBox;
  if (!_isCoordinate(point) || box.length != 4) return false;
  final lon = point[0];
  final lat = point[1];
  return lon >= box[0] && lon <= box[2] && lat >= box[1] && lat <= box[3];
}

double distanceMeters(List<double> first, List<double> second) {
  double toRadians(double degrees) => degrees * math.pi / 180;
  final lat1 = toRadians(first[1]);
  final lat2 = toRadians(second[1]);
  final deltaLat = lat2 - lat1;
  final deltaLon = toRadians(second[0] - first[0]);
  final sinLat = math.sin(deltaLat / 2);
  final sinLon = math.sin(deltaLon / 2);
  final a = sinLat * sinLat + math.cos(lat1) * math.cos(lat2) * sinLon * sinLon;
  return 2 * _earthRadiusMeters * math.asin(math.min(1, math.sqrt(a)));
}

class NearestNodeResult {
  const NearestNodeResult({required this.node, required this.distanceMeters});

  final GraphNode node;
  final double distanceMeters;
}

NearestNodeResult findNearestNode(
  RoadGraph graph,
  List<double> point, {
  List<double>? boundingBox,
  double? maximumDistanceMeters,
}) {
  if (!isPointInDemoArea(point, boundingBox)) {
    throw const PointOutsideDemoAreaError();
  }
  if (graph.nodes.isEmpty) {
    throw const NearestNodeError('Road Graph 没有可用于吸附的 Node。');
  }

  GraphNode? nearestNode;
  var nearestDistance = double.infinity;
  for (final node in graph.nodes.values) {
    final candidateDistance = distanceMeters(point, [node.lon, node.lat]);
    if (candidateDistance < nearestDistance) {
      nearestNode = node;
      nearestDistance = candidateDistance;
    }
  }

  if (nearestNode == null || nearestDistance > maximumDistanceMeters!) {
    throw NearestNodeError('附近 $maximumDistanceMeters m 内没有可用的步行道路节点。');
  }

  return NearestNodeResult(node: nearestNode, distanceMeters: nearestDistance);
}