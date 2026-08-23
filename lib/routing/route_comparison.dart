import 'route_metrics.dart';

class RouteComparison {
  const RouteComparison({
    required this.extraDistanceMeters,
    required this.extraDistancePercent,
    required this.extraWalkingMinutes,
    required this.averageHeatExposureChange,
    required this.averageHeatExposureReduction,
    required this.averageHeatExposureReductionPercent,
    required this.modelledExposureLoadChange,
    required this.modelledExposureLoadReduction,
    required this.modelledExposureLoadReductionPercent,
  });

  final double extraDistanceMeters;
  final double? extraDistancePercent;
  final double extraWalkingMinutes;
  final double averageHeatExposureChange;
  final double averageHeatExposureReduction;
  final double? averageHeatExposureReductionPercent;
  final double modelledExposureLoadChange;
  final double modelledExposureLoadReduction;
  final double? modelledExposureLoadReductionPercent;
}

class ShadeAwareRouteComparison {
  const ShadeAwareRouteComparison({
    required this.shadeAwareExposureChange,
    required this.shadeAwareExposureReductionPercent,
    required this.shadeAwareLoadChange,
    required this.shadeAwareLoadReductionPercent,
  });

  final double shadeAwareExposureChange;
  final double? shadeAwareExposureReductionPercent;
  final double shadeAwareLoadChange;
  final double? shadeAwareLoadReductionPercent;
}

double _finiteMetric(RouteMetrics metrics, double value, String field) {
  if (!value.isFinite || value < 0) throw RangeError('$field 必须是非负有限数。');
  return value;
}

double? _reductionPercent(double reduction, double baseline) {
  return baseline == 0 ? null : (reduction / baseline) * 100;
}

RouteComparison compareRouteToFastest(RouteMetrics candidate, RouteMetrics fastest) {
  final candidateDistance = _finiteMetric(candidate, candidate.distanceMeters, 'distanceMeters');
  final fastestDistance = _finiteMetric(fastest, fastest.distanceMeters, 'distanceMeters');
  final candidateTime = _finiteMetric(candidate, candidate.walkingTimeSeconds, 'walkingTimeSeconds');
  final fastestTime = _finiteMetric(fastest, fastest.walkingTimeSeconds, 'walkingTimeSeconds');
  final candidateAverage = _finiteMetric(candidate, candidate.averageHeatExposure, 'averageHeatExposure');
  final fastestAverage = _finiteMetric(fastest, fastest.averageHeatExposure, 'averageHeatExposure');
  final candidateLoad = _finiteMetric(candidate, candidate.modelledExposureLoad, 'modelledExposureLoad');
  final fastestLoad = _finiteMetric(fastest, fastest.modelledExposureLoad, 'modelledExposureLoad');
  final averageReduction = fastestAverage - candidateAverage;
  final loadReduction = fastestLoad - candidateLoad;

  return RouteComparison(
    extraDistanceMeters: candidateDistance - fastestDistance,
    extraDistancePercent: fastestDistance == 0
        ? null
        : ((candidateDistance - fastestDistance) / fastestDistance) * 100,
    extraWalkingMinutes: (candidateTime - fastestTime) / 60,
    averageHeatExposureChange: candidateAverage - fastestAverage,
    averageHeatExposureReduction: averageReduction,
    averageHeatExposureReductionPercent: _reductionPercent(averageReduction, fastestAverage),
    modelledExposureLoadChange: candidateLoad - fastestLoad,
    modelledExposureLoadReduction: loadReduction,
    modelledExposureLoadReductionPercent: _reductionPercent(loadReduction, fastestLoad),
  );
}

ShadeAwareRouteComparison compareShadeAwareRouteToFastest(
  RouteMetrics candidate,
  RouteMetrics fastest,
) {
  final candidateAverage =
      _finiteMetric(candidate, candidate.shadeAwareAverageHeatExposure ?? double.nan, 'shadeAwareAverageHeatExposure');
  final fastestAverage =
      _finiteMetric(fastest, fastest.shadeAwareAverageHeatExposure ?? double.nan, 'shadeAwareAverageHeatExposure');
  final candidateLoad =
      _finiteMetric(candidate, candidate.shadeAwareExposureLoad ?? double.nan, 'shadeAwareExposureLoad');
  final fastestLoad =
      _finiteMetric(fastest, fastest.shadeAwareExposureLoad ?? double.nan, 'shadeAwareExposureLoad');
  final averageReduction = fastestAverage - candidateAverage;
  final loadReduction = fastestLoad - candidateLoad;
  return ShadeAwareRouteComparison(
    shadeAwareExposureChange: candidateAverage - fastestAverage,
    shadeAwareExposureReductionPercent: _reductionPercent(averageReduction, fastestAverage),
    shadeAwareLoadChange: candidateLoad - fastestLoad,
    shadeAwareLoadReductionPercent: _reductionPercent(loadReduction, fastestLoad),
  );
}

bool passesDetourGuard(
  double candidateDistance,
  double fastestDistance,
  double? maximumExtraDistanceRatio,
) {
  if (maximumExtraDistanceRatio == null) return true;
  if (!candidateDistance.isFinite ||
      !fastestDistance.isFinite ||
      !maximumExtraDistanceRatio.isFinite ||
      candidateDistance < 0 ||
      fastestDistance < 0 ||
      maximumExtraDistanceRatio < 0) {
    throw RangeError('Detour Guard 参数必须是非负有限数或 null。');
  }
  return candidateDistance <= fastestDistance * (1 + maximumExtraDistanceRatio);
}