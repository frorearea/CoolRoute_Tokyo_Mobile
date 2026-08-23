class RoutingConfig {
  const RoutingConfig({
    this.walkingSpeedMetersPerSecond = 1.4,
    this.maximumSnapDistanceMeters = 300,
    this.greenWeight = 0.7,
    this.waterWeight = 0.3,
    this.shadeContributionWeight = 0.25,
    this.balancedLambda = 1,
    this.coolestLambda = 3,
    this.maximumExtraDistanceRatio,
  });

  final double walkingSpeedMetersPerSecond;
  final double maximumSnapDistanceMeters;
  final double greenWeight;
  final double waterWeight;

  /// 固定环境因素贡献比例：shadeAwareHeatExposure =
  /// (1 - shadeContributionWeight) × baseHeatExposure + shadeContributionWeight × (1 - shadeScore)。
  final double shadeContributionWeight;
  final double balancedLambda;
  final double coolestLambda;

  /// null 表示关闭；0.25 表示候选路线最多比 Fastest 多走 25%。
  final double? maximumExtraDistanceRatio;
}

const routingConfig = RoutingConfig();