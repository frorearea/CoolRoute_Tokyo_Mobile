import 'dart:typed_data';

import '../../config/routing_config.dart';
import '../../config/shade_config.dart';
import '../dijkstra.dart' show DijkstraResult;
import '../exposure_model.dart' show RoutingModes;
import '../graph_loader.dart' show GraphEdge, GraphNode;
import '../route_bundle.dart' show RouteBundle, RouteBundleError, RouteResult;
import '../route_comparison.dart'
    show ShadeAwareRouteComparison, compareRouteToFastest, compareShadeAwareRouteToFastest;
import '../route_geometry.dart' show buildRouteGeometry;
import '../route_metrics.dart' show RouteMetrics;
import 'tokyo23_graph.dart';

String _nodeId(int index) => 'n$index';

/// 把一条边从紧凑数组物化为 [GraphEdge]（复用现有指标/几何计算）。
GraphEdge materializeTokyo23Edge(Tokyo23Graph graph, int edgeIndex) {
  return GraphEdge(
    id: 'e$edgeIndex',
    source: _nodeId(graph.edgeSource[edgeIndex]),
    target: _nodeId(graph.edgeTarget[edgeIndex]),
    length: graph.edgeLength[edgeIndex],
    geometry: graph.edgeGeometry(edgeIndex),
    greenScore: graph.edgeGreen[edgeIndex],
    waterPenalty: graph.edgeWater[edgeIndex],
  );
}

List<GraphEdge> materializeTokyo23Edges(Tokyo23Graph graph, Int32List edgeIndices) {
  final edges = <GraphEdge>[];
  for (var i = 0; i < edgeIndices.length; i++) {
    edges.add(materializeTokyo23Edge(graph, edgeIndices[i]));
  }
  return edges;
}

/// 把节点 index 物化为 [GraphNode]（selection 状态复用）。
GraphNode tokyo23GraphNode(Tokyo23Graph graph, int nodeIndex) {
  return GraphNode(
    id: _nodeId(nodeIndex),
    lat: graph.nodeLat[nodeIndex],
    lon: graph.nodeLon[nodeIndex],
  );
}

DijkstraResult tokyo23DijkstraResult(
  Tokyo23Graph graph,
  Int32List edgeIndices,
  double totalWeight,
) {
  final edges = materializeTokyo23Edges(graph, edgeIndices);
  final totalDistance = edges.fold<double>(0, (sum, edge) => sum + edge.length);
  if (edgeIndices.isEmpty) {
    return DijkstraResult(
      found: true,
      totalDistance: 0,
      totalCost: 0,
      nodeSequence: const <String>[],
      edgeSequence: const <GraphEdge>[],
    );
  }
  final nodeSequence = <String>[edges.first.source];
  for (final edge in edges) {
    nodeSequence.add(edge.target);
  }
  return DijkstraResult(
    found: true,
    totalDistance: totalDistance,
    totalCost: totalWeight,
    nodeSequence: nodeSequence,
    edgeSequence: edges,
  );
}

/// 由三种模式的边序列组装 [RouteBundle]（复用现有 metrics/comparison 逻辑）。
///
/// [scenarioIndex] 非空且图含阴影段时，指标与比较为 shade-aware，
/// 并生成 [RouteBundle.shadeAwareComparisons]。
RouteBundle buildTokyo23RouteBundle(
  Tokyo23Graph graph,
  Map<String, Int32List> sequences,
  Map<String, double> calculationTimes, {
  RoutingConfig? overrides,
  int? scenarioIndex,
}) {
  final config = overrides ?? routingConfig;
  final shadeAware = scenarioIndex != null &&
      graph.scenarioCount > 0 &&
      scenarioIndex >= 0 &&
      scenarioIndex < graph.scenarioCount;
  final routes = <String, RouteResult>{};
  for (final mode in RoutingModes.all) {
    final sequence = sequences[mode] ?? Int32List(0);
    if (sequence.isEmpty && sequences[mode] == null) {
      throw RouteBundleError('Tokyo23 未返回 $mode 路线。');
    }
    final edges = materializeTokyo23Edges(graph, sequence);
    if (sequence.isNotEmpty && edges.isEmpty) {
      throw RouteBundleError('$mode 路线边序列为空。');
    }
    routes[mode] = RouteResult(
      mode: mode,
      result: tokyo23DijkstraResult(
        graph,
        sequence,
        _totalWeight(graph, sequence, mode, config, scenarioIndex),
      ),
      geometry: buildRouteGeometry(edges),
      metrics: calculateTokyo23Metrics(graph, sequence, config, scenarioIndex: scenarioIndex),
      calculationTimeMs: calculationTimes[mode] ?? 0,
    );
  }

  for (final mode in [RoutingModes.balanced, RoutingModes.coolest]) {
    final fastestDistance = routes[RoutingModes.fastest]!.metrics.distanceMeters;
    final candidateDistance = routes[mode]!.metrics.distanceMeters;
    final maximumExtra = config.maximumExtraDistanceRatio;
    if (maximumExtra != null &&
        candidateDistance > fastestDistance * (1 + maximumExtra)) {
      throw RouteBundleError('$mode Route 超过 maximumExtraDistanceRatio。');
    }
  }

  final shadeAwareComparisons = !shadeAware
      ? null
      : <String, ShadeAwareRouteComparison>{
          RoutingModes.balanced: compareShadeAwareRouteToFastest(
            routes[RoutingModes.balanced]!.metrics,
            routes[RoutingModes.fastest]!.metrics,
          ),
          RoutingModes.coolest: compareShadeAwareRouteToFastest(
            routes[RoutingModes.coolest]!.metrics,
            routes[RoutingModes.fastest]!.metrics,
          ),
        };

  return RouteBundle(
    routes: routes,
    comparisons: {
      RoutingModes.balanced: compareRouteToFastest(
        routes[RoutingModes.balanced]!.metrics,
        routes[RoutingModes.fastest]!.metrics,
      ),
      RoutingModes.coolest: compareRouteToFastest(
        routes[RoutingModes.coolest]!.metrics,
        routes[RoutingModes.fastest]!.metrics,
      ),
    },
    shadeAwareComparisons: shadeAwareComparisons,
    totalCalculationTimeMs: calculationTimes.values.fold<double>(0, (sum, value) => sum + value),
  );
}

/// 由紧凑图数组直接计算 [RouteMetrics]（含阴影字段，与 Web M5/M10.5 公式一致）。
RouteMetrics calculateTokyo23Metrics(
  Tokyo23Graph graph,
  Int32List edgeIndices,
  RoutingConfig config, {
  int? scenarioIndex,
}) {
  final shadeAware = scenarioIndex != null &&
      graph.scenarioCount > 0 &&
      scenarioIndex >= 0 &&
      scenarioIndex < graph.scenarioCount;
  var distance = 0.0;
  var load = 0.0;
  var weightedGreen = 0.0;
  var weightedWater = 0.0;
  var weightedShade = 0.0;
  var shadeAwareLoad = 0.0;
  var unshadedDistance = 0.0;
  for (var i = 0; i < edgeIndices.length; i++) {
    final edge = edgeIndices[i];
    final length = graph.edgeLength[edge];
    final exposure = _exposure(graph, edge, config);
    distance += length;
    load += length * exposure;
    weightedGreen += length * graph.edgeGreen[edge];
    weightedWater += length * graph.edgeWater[edge];
    if (shadeAware) {
      final shade = graph.shadeScore(edge, scenarioIndex) ?? 0;
      weightedShade += length * shade;
      unshadedDistance += length * (1 - shade);
      shadeAwareLoad +=
          length * _shadeAwareExposure(graph, edge, scenarioIndex, config);
    }
  }
  final hasDistance = distance > 0;
  final base = RouteMetrics(
    distanceMeters: distance,
    walkingTimeSeconds: distance / config.walkingSpeedMetersPerSecond,
    edgeCount: edgeIndices.length,
    averageHeatExposure: hasDistance ? load / distance : 0,
    modelledExposureLoad: load,
    greenIndicator: hasDistance ? weightedGreen / distance : 0,
    waterAccessIndicator: hasDistance ? 1 - weightedWater / distance : 0,
  );
  if (!shadeAware) return base;
  return RouteMetrics(
    distanceMeters: base.distanceMeters,
    walkingTimeSeconds: base.walkingTimeSeconds,
    edgeCount: base.edgeCount,
    averageHeatExposure: base.averageHeatExposure,
    modelledExposureLoad: base.modelledExposureLoad,
    greenIndicator: base.greenIndicator,
    waterAccessIndicator: base.waterAccessIndicator,
    averageBuildingShadeScore: hasDistance ? weightedShade / distance : 0,
    shadeAwareAverageHeatExposure: hasDistance ? shadeAwareLoad / distance : 0,
    shadeAwareExposureLoad: shadeAwareLoad,
    modelledUnshadedDistance: unshadedDistance,
    shadeScenario: shadeConfig.scenarios[scenarioIndex],
  );
}

double _totalWeight(
  Tokyo23Graph graph,
  Int32List sequence,
  String mode,
  RoutingConfig config,
  int? scenarioIndex,
) {
  final shadeAware = scenarioIndex != null &&
      graph.scenarioCount > 0 &&
      scenarioIndex >= 0 &&
      scenarioIndex < graph.scenarioCount;
  var sum = 0.0;
  for (var i = 0; i < sequence.length; i++) {
    final edge = sequence[i];
    final length = graph.edgeLength[edge];
    switch (mode) {
      case RoutingModes.fastest:
        sum += length;
      case RoutingModes.balanced:
        sum += length *
            (1 +
                config.balancedLambda *
                    (shadeAware
                        ? _shadeAwareExposure(graph, edge, scenarioIndex, config)
                        : _exposure(graph, edge, config)));
      case RoutingModes.coolest:
        sum += length *
            (1 +
                config.coolestLambda *
                    (shadeAware
                        ? _shadeAwareExposure(graph, edge, scenarioIndex, config)
                        : _exposure(graph, edge, config)));
    }
  }
  return sum;
}

double _exposure(Tokyo23Graph graph, int edge, RoutingConfig config) {
  return config.greenWeight * (1 - graph.edgeGreen[edge]) +
      config.waterWeight * graph.edgeWater[edge];
}

double _shadeAwareExposure(Tokyo23Graph graph, int edge, int scenarioIndex, RoutingConfig config) {
  final shade = graph.shadeScore(edge, scenarioIndex) ?? 0;
  return (1 - config.shadeContributionWeight) * _exposure(graph, edge, config) +
      config.shadeContributionWeight * (1 - shade);
}
