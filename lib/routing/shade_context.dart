import '../config/routing_config.dart';

/// 不可变 Shade Context：按场景解析出的 Edge → shadeScore 只读视图。
class ShadeContext {
  ShadeContext._({
    required this.scenario,
    required this.shadeWeight,
    required Map<String, double> scores,
    required this.sourceMetadata,
  }) : scoreByEdgeId = Map.unmodifiable(scores);

  final String scenario;
  final double shadeWeight;
  final Map<String, double> scoreByEdgeId;
  final Map<String, dynamic> sourceMetadata;
}

class ShadeContextError implements Exception {
  const ShadeContextError(this.message);
  final String message;

  @override
  String toString() => 'ShadeContextError: $message';
}

double _fixedShadeWeight(double shadeWeight) {
  if (shadeWeight != routingConfig.shadeContributionWeight) {
    throw ShadeContextError('shadeWeight 必须固定为 ${routingConfig.shadeContributionWeight}。');
  }
  return shadeWeight;
}

/// 从 shade payload 创建当前场景的 Context；与 Web 版 `createShadeContext` 语义一致。
ShadeContext createShadeContext(
  Map<String, dynamic> payload,
  String scenario, {
  double? shadeWeight,
}) {
  final resolvedShadeWeight = _fixedShadeWeight(shadeWeight ?? routingConfig.shadeContributionWeight);
  final metadata = payload['metadata'];
  if (metadata is! Map<String, dynamic>) {
    throw const ShadeContextError('Shade 数据缺少 metadata。');
  }
  final scenarios = metadata['scenarios'];
  final scenarioIndex = scenarios is List ? scenarios.indexOf(scenario) : -1;
  if (scenarioIndex < 0) {
    throw ShadeContextError('不支持的 Shade 场景：$scenario');
  }
  _fixedShadeWeight(resolvedShadeWeight);
  final edgeShadeScores = payload['edgeShadeScores'];
  if (edgeShadeScores is! Map<String, dynamic>) {
    throw const ShadeContextError('Shade Context 需要 edgeShadeScores。');
  }
  final scores = <String, double>{};
  for (final entry in edgeShadeScores.entries) {
    final values = entry.value;
    if (values is! List || values.length <= scenarioIndex) {
      throw ShadeContextError('Edge ${entry.key} 的 Shade Score 无效。');
    }
    final score = values[scenarioIndex];
    if (score is! num || !score.isFinite || score < 0 || score > 1) {
      throw ShadeContextError('Edge ${entry.key} 的 Shade Score 无效。');
    }
    scores[entry.key] = score.toDouble();
  }
  return ShadeContext._(
    scenario: scenario,
    shadeWeight: resolvedShadeWeight,
    scores: scores,
    sourceMetadata: Map.unmodifiable({
      'shadeSchemaVersion': metadata['schemaVersion'],
      'roadGraphSchemaVersion': metadata['roadGraphSchemaVersion'],
      'roadGraphGeneratedAt': metadata['roadGraphGeneratedAt'],
    }),
  );
}

double getEdgeShadeScore(ShadeContext context, String edgeId) {
  final score = context.scoreByEdgeId[edgeId];
  if (score == null || !score.isFinite || score < 0 || score > 1) {
    throw ShadeContextError('Edge $edgeId 缺少有效 Shade Score。');
  }
  return score;
}
