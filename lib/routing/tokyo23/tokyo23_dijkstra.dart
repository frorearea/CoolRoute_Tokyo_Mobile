import 'dart:typed_data';

import 'tokyo23_graph.dart';

/// Tokyo23 有向加权 Dijkstra 结果：edge index 序列（起点 → 终点）。
class Tokyo23RouteResult {
  const Tokyo23RouteResult({
    required this.found,
    required this.edgeSequence,
    required this.totalWeight,
    required this.calculationTimeMs,
  });

  final bool found;

  /// 按顺序排列的 edge index（空列表表示未找到）。
  final Int32List edgeSequence;
  final double totalWeight;
  final double calculationTimeMs;
}

/// 简单二叉堆（索引最小堆）：keys 为距离，values 为节点 index。
class _BinaryHeap {
  _BinaryHeap(int capacity)
      : _keys = Float64List(capacity),
        _values = Int32List(capacity);

  final Float64List _keys;
  final Int32List _values;
  int _size = 0;

  bool get isEmpty => _size == 0;

  void push(double key, int value) {
    var i = _size++;
    _keys[i] = key;
    _values[i] = value;
    while (i > 0) {
      final parent = (i - 1) >> 1;
      if (_keys[parent] <= _keys[i]) break;
      _swap(i, parent);
      i = parent;
    }
  }

  (double, int) pop() {
    final minKey = _keys[0];
    final minValue = _values[0];
    _size--;
    if (_size > 0) {
      _keys[0] = _keys[_size];
      _values[0] = _values[_size];
      _siftDown(0);
    }
    return (minKey, minValue);
  }

  void _siftDown(int i) {
    while (true) {
      var smallest = i;
      final left = i * 2 + 1;
      final right = left + 1;
      if (left < _size && _keys[left] < _keys[smallest]) smallest = left;
      if (right < _size && _keys[right] < _keys[smallest]) smallest = right;
      if (smallest == i) return;
      _swap(i, smallest);
      i = smallest;
    }
  }

  void _swap(int a, int b) {
    final k = _keys[a];
    _keys[a] = _keys[b];
    _keys[b] = k;
    final v = _values[a];
    _values[a] = _values[b];
    _values[b] = v;
  }
}

/// 在紧凑图上跑加权 Dijkstra（应放入 isolate 执行）。
///
/// [weight] 对 edge index 返回非负代价；返回的 edgeSequence 首尾相连
/// 从 [start] 走到 [end]。
Tokyo23RouteResult tokyo23Dijkstra(
  Tokyo23Graph graph,
  int start,
  int end,
  double Function(int edgeIndex) weight,
) {
  final startedAt = DateTime.now();
  if (start < 0 || start >= graph.nodeCount || end < 0 || end >= graph.nodeCount) {
    throw RangeError('Tokyo23 Dijkstra 节点 index 越界。');
  }
  if (start == end) {
    return Tokyo23RouteResult(
      found: true,
      edgeSequence: Int32List(0),
      totalWeight: 0,
      calculationTimeMs: DateTime.now().difference(startedAt).inMicroseconds / 1000,
    );
  }

  final dist = Float64List(graph.nodeCount)..fillRange(0, graph.nodeCount, double.infinity);
  final prevEdge = Int32List(graph.nodeCount)..fillRange(0, graph.nodeCount, -1);
  final prevNode = Int32List(graph.nodeCount)..fillRange(0, graph.nodeCount, -1);
  final settled = Uint8List(graph.nodeCount);

  final heap = _BinaryHeap(graph.nodeCount);
  dist[start] = 0;
  heap.push(0, start);

  while (!heap.isEmpty) {
    final (d, node) = heap.pop();
    if (settled[node] != 0) continue;
    settled[node] = 1;
    if (node == end) break;

    final from = graph.outgoingStart(node);
    final to = graph.outgoingEnd(node);
    for (var position = from; position < to; position++) {
      final edge = graph.outgoingEdgeAt(position);
      final target = graph.edgeTarget[edge];
      if (settled[target] != 0) continue;
      final candidate = d + weight(edge);
      if (candidate < dist[target]) {
        dist[target] = candidate;
        prevEdge[target] = edge;
        prevNode[target] = node;
        heap.push(candidate, target);
      }
    }
  }

  if (dist[end].isInfinite) {
    return Tokyo23RouteResult(
      found: false,
      edgeSequence: Int32List(0),
      totalWeight: double.infinity,
      calculationTimeMs: DateTime.now().difference(startedAt).inMicroseconds / 1000,
    );
  }

  // 回溯重建边序列。
  final reversed = <int>[];
  var cursor = end;
  while (cursor != start) {
    final edge = prevEdge[cursor];
    if (edge < 0) {
      return Tokyo23RouteResult(
        found: false,
        edgeSequence: Int32List(0),
        totalWeight: double.infinity,
        calculationTimeMs: DateTime.now().difference(startedAt).inMicroseconds / 1000,
      );
    }
    reversed.add(edge);
    cursor = prevNode[cursor];
  }

  final sequence = Int32List(reversed.length);
  for (var i = 0; i < reversed.length; i++) {
    sequence[reversed.length - 1 - i] = reversed[i];
  }

  return Tokyo23RouteResult(
    found: true,
    edgeSequence: sequence,
    totalWeight: dist[end],
    calculationTimeMs: DateTime.now().difference(startedAt).inMicroseconds / 1000,
  );
}

/// 三种模式的边权重函数（与 M5/M7 公式一致；Fastest 严格用长度）。
///
/// 传入有效的 [scenarioIndex] 且 [shadeContributionWeight] > 0 时，
/// Balanced/Coolest 使用日阴反映后的暴露
/// `(1-w)×base + w×(1-shadeScore)`（w = shadeContributionWeight，固定 0.25）。
double Function(int edgeIndex) tokyo23EdgeWeightForMode(
  Tokyo23Graph graph, {
  required String mode,
  required double greenWeight,
  required double waterWeight,
  required double balancedLambda,
  required double coolestLambda,
  double shadeContributionWeight = 0,
  int? scenarioIndex,
}) {
  final shadeAware = shadeContributionWeight > 0 &&
      scenarioIndex != null &&
      graph.scenarioCount > 0 &&
      scenarioIndex >= 0 &&
      scenarioIndex < graph.scenarioCount;
  switch (mode) {
    case 'fastest':
      return (edge) => graph.edgeLength[edge];
    case 'balanced':
      return shadeAware
          ? (edge) => graph.edgeLength[edge] *
              (1 +
                  balancedLambda *
                      _shadeAwareExposure(
                        graph,
                        edge,
                        scenarioIndex,
                        greenWeight,
                        waterWeight,
                        shadeContributionWeight,
                      ))
          : (edge) => graph.edgeLength[edge] *
              (1 + balancedLambda * _exposure(graph, edge, greenWeight, waterWeight));
    case 'coolest':
      return shadeAware
          ? (edge) => graph.edgeLength[edge] *
              (1 +
                  coolestLambda *
                      _shadeAwareExposure(
                        graph,
                        edge,
                        scenarioIndex,
                        greenWeight,
                        waterWeight,
                        shadeContributionWeight,
                      ))
          : (edge) => graph.edgeLength[edge] *
              (1 + coolestLambda * _exposure(graph, edge, greenWeight, waterWeight));
    default:
      throw ArgumentError('未知 Routing Mode：$mode');
  }
}

double _exposure(Tokyo23Graph graph, int edge, double greenWeight, double waterWeight) {
  return greenWeight * (1 - graph.edgeGreen[edge]) + waterWeight * graph.edgeWater[edge];
}

double _shadeAwareExposure(
  Tokyo23Graph graph,
  int edge,
  int scenarioIndex,
  double greenWeight,
  double waterWeight,
  double shadeContributionWeight,
) {
  final base = _exposure(graph, edge, greenWeight, waterWeight);
  final shade = graph.shadeScore(edge, scenarioIndex) ?? 0;
  return (1 - shadeContributionWeight) * base + shadeContributionWeight * (1 - shade);
}
