import 'package:coolroute_tokyo_mobile/routing/shade_context.dart';
import 'package:coolroute_tokyo_mobile/routing/shade_layer.dart';
import 'package:coolroute_tokyo_mobile/routing/shade_loader.dart';

import 'synthetic_graph.dart';

/// 测试用合成 Shade 数据：只用于单元测试，与正式 Demo 数据无关。
///
/// 与 [syntheticRoadGraph] 的 10 条 Edge 一一对应；三个场景均使用相同 shade 分数，
/// 保证 shade-aware 成本不会改变既有路线选择。
const syntheticShadeScenarios = ['09:00', '12:00', '15:00'];

/// 每条 Edge 的 [shadeScore]。默认全 0.5 以保持路线选择稳定。
Map<String, List<double>> syntheticShadeScores({double score = 0.5}) {
  return {
    for (final id in [
      'a-b', 'b-c', 'a-c', 'a-d', 'd-c',
      'c-a', 'c-b', 'b-a', 'd-a', 'c-d',
    ])
      id: [score, score, score],
  };
}

Map<String, dynamic> syntheticShadePayload({Map<String, List<double>>? scores}) {
  return {
    'metadata': {
      'schemaVersion': '1.0.0',
      'dataset': 'synthetic-shade-fixture',
      'provider': 'unit-test',
      'generatedAt': '2026-08-21T00:00:00Z',
      'referenceDate': '2026-09-23',
      'timezone': 'Asia/Tokyo',
      'scenarios': syntheticShadeScenarios,
      'roadGraphSchemaVersion': '1.1.0',
      'roadGraphGeneratedAt': '2026-08-17T14:00:23.753563Z',
      'edgeCount': syntheticRoadGraph().edges.length,
    },
    'edgeShadeScores': scores ?? syntheticShadeScores(),
  };
}

Map<String, dynamic> validatedSyntheticShadePayload() {
  final graph = syntheticRoadGraph();
  return validateShadePayload(syntheticShadePayload(), graph);
}

ShadeContext syntheticShadeContext({String scenario = '12:00'}) {
  return createShadeContext(syntheticShadePayload(), scenario);
}

List<EdgeShadeFeature> syntheticShadeFeatures() {
  return buildShadeFeatures(syntheticRoadGraph(), syntheticShadePayload(), '12:00');
}
