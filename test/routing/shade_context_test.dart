import 'package:flutter_test/flutter_test.dart';

import 'package:coolroute_tokyo_mobile/config/routing_config.dart';
import 'package:coolroute_tokyo_mobile/routing/shade_context.dart';

Map<String, dynamic> _payload() {
  return {
    'metadata': {
      'schemaVersion': '1.0.0',
      'roadGraphSchemaVersion': '1.1.0',
      'roadGraphGeneratedAt': 'graph-time',
      'scenarios': ['09:00', '12:00', '15:00'],
    },
    'edgeShadeScores': {
      'a:b:0': [0.2, 0.5, 0.9],
    },
  };
}

void main() {
  group('createShadeContext', () {
    test('固定 Shade 环境贡献比例为 0.25', () {
      expect(routingConfig.shadeContributionWeight, 0.25);
    });

    test('按场景建立不可变的 Edge Shade Score 视图', () {
      final context = createShadeContext(_payload(), '12:00');
      expect(context.scenario, '12:00');
      expect(context.shadeWeight, 0.25);
      expect(getEdgeShadeScore(context, 'a:b:0'), 0.5);
      expect(context.scoreByEdgeId, isA<Map<String, double>>());
    });

    test('拒绝未知场景、非法权重和缺失 Edge', () {
      expect(() => createShadeContext(_payload(), '18:00'), throwsA(isA<ShadeContextError>()));
      expect(
        () => createShadeContext(_payload(), '12:00', shadeWeight: 0.5),
        throwsA(isA<ShadeContextError>()),
      );
      final context = createShadeContext(_payload(), '12:00');
      expect(
        () => getEdgeShadeScore(context, 'missing'),
        throwsA(isA<ShadeContextError>()),
      );
    });

    test('拒绝越界或非有限 Shade Score', () {
      final bad = _payload();
      (bad['edgeShadeScores'] as Map<String, dynamic>)['a:b:0'] = [0.1, 1.2, 0.9];
      expect(() => createShadeContext(bad, '12:00'), throwsA(isA<ShadeContextError>()));
    });
  });
}
