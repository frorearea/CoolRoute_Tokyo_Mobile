import '../config/routing_config.dart';
import 'dijkstra.dart';
import 'graph_loader.dart';
import 'shade_context.dart';

abstract final class RoutingModes {
  static const fastest = 'fastest';
  static const balanced = 'balanced';
  static const coolest = 'coolest';

  static const all = <String>[fastest, balanced, coolest];

  static bool contains(String? mode) => all.contains(mode);
}

double _boundedEdgeField(GraphEdge edge, String field, double value) {
  if (!value.isFinite || value < 0 || value > 1) {
    throw RangeError('Edge ${edge.id} 的 $field 必须是 [0,1] 内有限数。');
  }
  return value;
}

double _edgeLength(GraphEdge edge) {
  if (!edge.length.isFinite || edge.length < 0) {
    throw RangeError('Edge ${edge.id} 的 length 必须是非负有限数。');
  }
  return edge.length;
}

RoutingConfig _mergedConfig(RoutingConfig? overrides) {
  if (overrides == null) return routingConfig;
  return RoutingConfig(
    walkingSpeedMetersPerSecond: overrides.walkingSpeedMetersPerSecond,
    maximumSnapDistanceMeters: overrides.maximumSnapDistanceMeters,
    greenWeight: overrides.greenWeight,
    waterWeight: overrides.waterWeight,
    shadeContributionWeight: overrides.shadeContributionWeight,
    balancedLambda: overrides.balancedLambda,
    coolestLambda: overrides.coolestLambda,
    maximumExtraDistanceRatio: overrides.maximumExtraDistanceRatio,
  );
}

double calculateEdgeHeatExposure(GraphEdge edge, {RoutingConfig? overrides}) {
  final config = _mergedConfig(overrides);
  if (!config.greenWeight.isFinite ||
      !config.waterWeight.isFinite ||
      config.greenWeight < 0 ||
      config.waterWeight < 0 ||
      (config.greenWeight + config.waterWeight - 1).abs() > 1e-12) {
    throw RangeError('Exposure weights 必须是非负有限数且总和为 1。');
  }
  final greenScore = _boundedEdgeField(edge, 'green_score', edge.greenScore);
  final waterPenalty = _boundedEdgeField(edge, 'water_penalty', edge.waterPenalty);
  final exposure = config.greenWeight * (1 - greenScore) + config.waterWeight * waterPenalty;
  if (!exposure.isFinite || exposure < -1e-12 || exposure > 1 + 1e-12) {
    throw RangeError('Edge ${edge.id} 的 Heat Exposure Score 无效。');
  }
  return exposure.clamp(0.0, 1.0);
}

double calculateShadeAwareHeatExposure(
  GraphEdge edge,
  ShadeContext shadeContext, {
  RoutingConfig? overrides,
}) {
  final config = _mergedConfig(overrides);
  if (shadeContext.shadeWeight != config.shadeContributionWeight) {
    throw RangeError('Shade Context weight 必须为 ${config.shadeContributionWeight}。');
  }
  final baseHeatExposure = calculateEdgeHeatExposure(edge, overrides: config);
  final shadeScore = getEdgeShadeScore(shadeContext, edge.id);
  final exposure = (1 - shadeContext.shadeWeight) * baseHeatExposure +
      shadeContext.shadeWeight * (1 - shadeScore);
  if (!exposure.isFinite || exposure < -1e-12 || exposure > 1 + 1e-12) {
    throw RangeError('Edge ${edge.id} 的 Shade-aware Heat Exposure Score 无效。');
  }
  return exposure.clamp(0.0, 1.0);
}

EdgeWeightFunction createEdgeWeightFunction(
  String mode, {
  RoutingConfig? overrides,
  ShadeContext? shadeContext,
}) {
  final config = _mergedConfig(overrides);
  final lambdas = <String, double>{
    RoutingModes.fastest: 0,
    RoutingModes.balanced: config.balancedLambda,
    RoutingModes.coolest: config.coolestLambda,
  };
  if (!lambdas.containsKey(mode)) {
    throw RangeError('未知 Routing Mode：$mode');
  }
  final lambda = lambdas[mode]!;
  if (!lambda.isFinite || lambda < 0) {
    throw RangeError('$mode lambda 必须是非负有限数。');
  }
  return (edge) {
    final length = _edgeLength(edge);
    if (lambda == 0) return length;
    // Route sum 等价于 distance + lambda × cumulative Modelled Exposure Load。
    final exposure = shadeContext == null
        ? calculateEdgeHeatExposure(edge, overrides: config)
        : calculateShadeAwareHeatExposure(edge, shadeContext, overrides: config);
    return length * (1 + lambda * exposure);
  };
}