import 'graph_loader.dart';

class RouteCalculationError implements Exception {
  const RouteCalculationError(this.message);
  final String message;

  @override
  String toString() => 'RouteCalculationError: $message';
}

class _HeapEntry {
  _HeapEntry({required this.nodeId, required this.cost});

  final String nodeId;
  final double cost;
}

class _MinHeap {
  _MinHeap();

  final List<_HeapEntry> _items = [];

  void push(_HeapEntry value) {
    _items.add(value);
    var index = _items.length - 1;
    while (index > 0) {
      final parent = (index - 1) >> 1;
      if (_items[parent].cost <= value.cost) break;
      _items[index] = _items[parent];
      index = parent;
    }
    _items[index] = value;
  }

  _HeapEntry? pop() {
    if (_items.isEmpty) return null;
    final first = _items.first;
    final last = _items.removeLast();
    if (_items.isEmpty) return first;

    var index = 0;
    while (true) {
      final left = index * 2 + 1;
      final right = left + 1;
      if (left >= _items.length) break;
      var child = left;
      if (right < _items.length && _items[right].cost < _items[left].cost) {
        child = right;
      }
      if (_items[child].cost >= last.cost) break;
      _items[index] = _items[child];
      index = child;
    }
    _items[index] = last;
    return first;
  }

  bool get isEmpty => _items.isEmpty;
}

typedef EdgeWeightFunction = double Function(GraphEdge edge);

class DijkstraResult {
  const DijkstraResult({
    required this.found,
    required this.totalDistance,
    required this.totalCost,
    required this.nodeSequence,
    required this.edgeSequence,
  });

  final bool found;
  final double totalDistance;
  final double totalCost;
  final List<String> nodeSequence;
  final List<GraphEdge> edgeSequence;
}

DijkstraResult _unreachable() => const DijkstraResult(
  found: false,
  totalDistance: double.infinity,
  totalCost: double.infinity,
  nodeSequence: <String>[],
  edgeSequence: <GraphEdge>[],
);

DijkstraResult weightedDijkstra(
  RoadGraph graph,
  String startId,
  String destinationId,
  EdgeWeightFunction weightFunction,
) {
  if (!graph.nodes.containsKey(startId) || !graph.nodes.containsKey(destinationId)) {
    throw const RouteCalculationError('Start 或 Destination Node 不存在。');
  }
  if (startId == destinationId) {
    return DijkstraResult(
      found: true,
      totalDistance: 0,
      totalCost: 0,
      nodeSequence: <String>[startId],
      edgeSequence: <GraphEdge>[],
    );
  }

  final distances = <String, double>{startId: 0};
  final predecessors = <String, ({String nodeId, GraphEdge edge})>{};
  final queue = _MinHeap()..push(_HeapEntry(nodeId: startId, cost: 0));

  while (!queue.isEmpty) {
    final current = queue.pop()!;
    if (current.cost != distances[current.nodeId]) continue;
    if (current.nodeId == destinationId) break;

    for (final edge in graph.adjacency[current.nodeId] ?? const <GraphEdge>[]) {
      if (!edge.length.isFinite || edge.length < 0) {
        throw RouteCalculationError('Edge ${edge.id} 的 length 必须是非负有限数。');
      }
      final edgeCost = weightFunction(edge);
      if (!edgeCost.isFinite || edgeCost < 0) {
        throw RouteCalculationError('Edge ${edge.id} 的 cost 必须是非负有限数。');
      }
      final candidateCost = current.cost + edgeCost;
      final knownCost = distances[edge.target] ?? double.infinity;
      if (candidateCost < knownCost) {
        distances[edge.target] = candidateCost;
        predecessors[edge.target] = (nodeId: current.nodeId, edge: edge);
        queue.push(_HeapEntry(nodeId: edge.target, cost: candidateCost));
      }
    }
  }

  if (!distances.containsKey(destinationId)) return _unreachable();

  final nodeSequence = <String>[destinationId];
  final edgeSequence = <GraphEdge>[];
  var cursor = destinationId;
  while (cursor != startId) {
    final predecessor = predecessors[cursor];
    if (predecessor == null) return _unreachable();
    edgeSequence.add(predecessor.edge);
    cursor = predecessor.nodeId;
    nodeSequence.add(cursor);
  }
  final reversedNodeSequence = nodeSequence.reversed.toList();
  final reversedEdgeSequence = edgeSequence.reversed.toList();

  final totalDistance = reversedEdgeSequence.fold<double>(0, (sum, edge) => sum + edge.length);

  return DijkstraResult(
    found: true,
    totalDistance: totalDistance,
    totalCost: distances[destinationId]!,
    nodeSequence: reversedNodeSequence,
    edgeSequence: reversedEdgeSequence,
  );
}

DijkstraResult findShortestPath(RoadGraph graph, String startId, String destinationId) {
  return weightedDijkstra(graph, startId, destinationId, (edge) => edge.length);
}