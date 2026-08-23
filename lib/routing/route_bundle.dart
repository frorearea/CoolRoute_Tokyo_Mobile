import '../config/routing_config.dart';
import 'dijkstra.dart';
import 'exposure_model.dart';
import 'graph_loader.dart';
import 'route_comparison.dart';
import 'route_geometry.dart';
import 'route_metrics.dart';
import 'shade_context.dart';

class RouteBundleError implements Exception {
  const RouteBundleError(this.message);
  final String message;

  @override
  String toString() => 'RouteBundleError: $message';
}

class RouteResult {
  const RouteResult({
    required this.mode,
    required this.result,
    required this.geometry,
    required this.metrics,
    required this.calculationTimeMs,
  });

  final String mode;
  final DijkstraResult result;
  final List<List<double>>? geometry;
  final RouteMetrics metrics;
  final double calculationTimeMs;
}

class RouteBundle {
  const RouteBundle({
    required this.routes,
    required this.comparisons,
    required this.shadeAwareComparisons,
    required this.totalCalculationTimeMs,
  });

  final Map<String, RouteResult> routes;
  final Map<String, RouteComparison> comparisons;

  /// shadeContext 存在时非 null，否则为 null。
  final Map<String, ShadeAwareRouteComparison>? shadeAwareComparisons;
  final double totalCalculationTimeMs;
}

RouteBundle calculateRouteBundle(
  RoadGraph graph,
  String startId,
  String destinationId, {
  RoutingConfig? overrides,
  ShadeContext? shadeContext,
}) {
  final config = overrides ?? routingConfig;
  final startedAt = DateTime.now();
  final routes = <String, RouteResult>{};
  for (final mode in RoutingModes.all) {
    final modeStartedAt = DateTime.now();
    final result = weightedDijkstra(
      graph,
      startId,
      destinationId,
      createEdgeWeightFunction(mode, overrides: config, shadeContext: shadeContext),
    );
    if (!result.found) {
      throw const RouteBundleError('所选两点之间找不到可通行路线。');
    }
    routes[mode] = RouteResult(
      mode: mode,
      result: result,
      geometry: buildRouteGeometry(result.edgeSequence),
      metrics: calculateRouteMetrics(
        result.edgeSequence,
        overrides: config,
        shadeContext: shadeContext,
      ),
      calculationTimeMs: DateTime.now().difference(modeStartedAt).inMicroseconds / 1000,
    );
  }

  for (final mode in [RoutingModes.balanced, RoutingModes.coolest]) {
    if (!passesDetourGuard(
      routes[mode]!.metrics.distanceMeters,
      routes[RoutingModes.fastest]!.metrics.distanceMeters,
      config.maximumExtraDistanceRatio,
    )) {
      throw RouteBundleError('$mode Route 超过 maximumExtraDistanceRatio。');
    }
  }

  final shadeAwareComparisons = shadeContext == null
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
    totalCalculationTimeMs: DateTime.now().difference(startedAt).inMicroseconds / 1000,
  );
}