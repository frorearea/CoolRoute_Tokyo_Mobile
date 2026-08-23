import 'graph_loader.dart';

class RouteGeometryError implements Exception {
  const RouteGeometryError(this.message);
  final String message;

  @override
  String toString() => 'RouteGeometryError: $message';
}

const _coordinateTolerance = 1e-9;

bool _coordinatesMatch(List<double> first, List<double> second) {
  return (first[0] - second[0]).abs() <= _coordinateTolerance &&
      (first[1] - second[1]).abs() <= _coordinateTolerance;
}

/// 拼接 Edge 序列的真实 geometry，返回首尾连续、去重的 [[lon, lat], ...] 坐标序列。
/// 空序列返回 null。
List<List<double>>? buildRouteGeometry(List<GraphEdge> edgeSequence) {
  if (edgeSequence.isEmpty) return null;

  final coordinates = <List<double>>[];
  edgeSequence.asMap().forEach((index, edge) {
    if (edge.geometry.length < 2) {
      throw RouteGeometryError('Edge ${edge.id} 缺少有效 geometry。');
    }
    if (index > 0) {
      final previous = edgeSequence[index - 1];
      if (previous.target != edge.source) {
        throw RouteGeometryError('Edge ${previous.id} 与 ${edge.id} 的拓扑不连续。');
      }
      if (!_coordinatesMatch(coordinates.last, edge.geometry.first)) {
        throw RouteGeometryError('Edge ${previous.id} 与 ${edge.id} 的 geometry 不连续。');
      }
    }
    final points = index == 0 ? edge.geometry : edge.geometry.sublist(1);
    coordinates.addAll(points.map((point) => List<double>.of(point)));
  });

  return coordinates;
}