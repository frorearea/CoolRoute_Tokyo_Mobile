import 'graph_loader.dart';

class EdgeShadeFeature {
  const EdgeShadeFeature({
    required this.edgeId,
    required this.shadeScore,
    required this.geometry,
  });

  final String edgeId;
  final double shadeScore;
  final List<List<double>> geometry;
}

/// 将正式 Edge 与 shade payload 转换为当前场景的呈现数据；
/// shadeScore 的唯一来源是 shade payload，不在此处重新计算。
List<EdgeShadeFeature> buildShadeFeatures(
  RoadGraph graph,
  Map<String, dynamic> payload,
  String scenario,
) {
  final metadata = payload['metadata'];
  final scenarios = metadata is Map<String, dynamic> ? metadata['scenarios'] : null;
  final scenarioIndex = scenarios is List ? scenarios.indexOf(scenario) : -1;
  if (scenarioIndex < 0) {
    throw RangeError('不支持的 Shade 场景：$scenario');
  }
  final edgeShadeScores = payload['edgeShadeScores'];
  if (edgeShadeScores is! Map<String, dynamic>) {
    throw RangeError('Shade 数据缺少 edgeShadeScores。');
  }
  return graph.edges.values.map((edge) {
    final values = edgeShadeScores[edge.id];
    final score = values is List && values.length > scenarioIndex ? values[scenarioIndex] : null;
    if (score is! num || !score.isFinite || score < 0 || score > 1) {
      throw RangeError('Edge ${edge.id} 的 Shade Score 无效。');
    }
    return EdgeShadeFeature(
      edgeId: edge.id,
      shadeScore: score.toDouble(),
      geometry: edge.geometry,
    );
  }).toList(growable: false);
}
