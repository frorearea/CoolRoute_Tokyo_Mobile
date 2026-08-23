import '../config/routing_config.dart';
import 'exposure_model.dart';
import 'graph_loader.dart';
import 'shade_context.dart';

class RouteMetrics {
  const RouteMetrics({
    required this.distanceMeters,
    required this.walkingTimeSeconds,
    required this.edgeCount,
    required this.averageHeatExposure,
    required this.modelledExposureLoad,
    required this.greenIndicator,
    required this.waterAccessIndicator,
    this.averageBuildingShadeScore,
    this.shadeAwareAverageHeatExposure,
    this.shadeAwareExposureLoad,
    this.modelledUnshadedDistance,
    this.shadeScenario,
  });

  final double distanceMeters;
  final double walkingTimeSeconds;
  final int edgeCount;
  final double averageHeatExposure;
  final double modelledExposureLoad;
  final double greenIndicator;
  final double waterAccessIndicator;

  /// 以下字段仅在传入 shadeContext 时计算；否则为 null。
  final double? averageBuildingShadeScore;
  final double? shadeAwareAverageHeatExposure;
  final double? shadeAwareExposureLoad;
  final double? modelledUnshadedDistance;
  final String? shadeScenario;
}

RouteMetrics calculateRouteMetrics(
  List<GraphEdge> edgeSequence, {
  RoutingConfig? overrides,
  ShadeContext? shadeContext,
}) {
  final config = overrides == null
      ? routingConfig
      : RoutingConfig(
          walkingSpeedMetersPerSecond: overrides.walkingSpeedMetersPerSecond,
          maximumSnapDistanceMeters: overrides.maximumSnapDistanceMeters,
          greenWeight: overrides.greenWeight,
          waterWeight: overrides.waterWeight,
          shadeContributionWeight: overrides.shadeContributionWeight,
          balancedLambda: overrides.balancedLambda,
          coolestLambda: overrides.coolestLambda,
          maximumExtraDistanceRatio: overrides.maximumExtraDistanceRatio,
        );
  if (!config.walkingSpeedMetersPerSecond.isFinite || config.walkingSpeedMetersPerSecond <= 0) {
    throw RangeError('步行速度必须是正数。');
  }

  var distanceMeters = 0.0;
  var modelledExposureLoad = 0.0;
  var weightedGreen = 0.0;
  var weightedWaterPenalty = 0.0;
  var weightedShade = 0.0;
  var shadeAwareExposureLoad = 0.0;
  var modelledUnshadedDistance = 0.0;
  for (final edge in edgeSequence) {
    if (!edge.length.isFinite || edge.length < 0) {
      throw RangeError('Edge ${edge.id} length 无效。');
    }
    final exposure = calculateEdgeHeatExposure(edge, overrides: config);
    distanceMeters += edge.length;
    modelledExposureLoad += edge.length * exposure;
    weightedGreen += edge.length * edge.greenScore;
    weightedWaterPenalty += edge.length * edge.waterPenalty;
    if (shadeContext != null) {
      final shadeScore = getEdgeShadeScore(shadeContext, edge.id);
      weightedShade += edge.length * shadeScore;
      modelledUnshadedDistance += edge.length * (1 - shadeScore);
      shadeAwareExposureLoad +=
          edge.length * calculateShadeAwareHeatExposure(edge, shadeContext, overrides: config);
    }
  }
  final hasDistance = distanceMeters > 0;
  final baseMetrics = RouteMetrics(
    distanceMeters: distanceMeters,
    walkingTimeSeconds: distanceMeters / config.walkingSpeedMetersPerSecond,
    edgeCount: edgeSequence.length,
    averageHeatExposure: hasDistance ? modelledExposureLoad / distanceMeters : 0,
    modelledExposureLoad: modelledExposureLoad,
    greenIndicator: hasDistance ? weightedGreen / distanceMeters : 0,
    waterAccessIndicator: hasDistance ? 1 - weightedWaterPenalty / distanceMeters : 0,
  );
  if (shadeContext == null) return baseMetrics;
  return RouteMetrics(
    distanceMeters: baseMetrics.distanceMeters,
    walkingTimeSeconds: baseMetrics.walkingTimeSeconds,
    edgeCount: baseMetrics.edgeCount,
    averageHeatExposure: baseMetrics.averageHeatExposure,
    modelledExposureLoad: baseMetrics.modelledExposureLoad,
    greenIndicator: baseMetrics.greenIndicator,
    waterAccessIndicator: baseMetrics.waterAccessIndicator,
    averageBuildingShadeScore: hasDistance ? weightedShade / distanceMeters : 0,
    shadeAwareAverageHeatExposure: hasDistance ? shadeAwareExposureLoad / distanceMeters : 0,
    shadeAwareExposureLoad: shadeAwareExposureLoad,
    modelledUnshadedDistance: modelledUnshadedDistance,
    shadeScenario: shadeContext.scenario,
  );
}
