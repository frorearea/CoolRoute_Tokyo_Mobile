import 'package:flutter_test/flutter_test.dart';

import 'package:coolroute_tokyo_mobile/routing/shade_layer.dart';

import '../helpers/synthetic_graph.dart';
import '../helpers/synthetic_shade.dart';

void main() {
  final graph = syntheticRoadGraph();

  group('buildShadeFeatures', () {
    test('为每个 Edge 生成当前场景的 Shade Feature', () {
      final features = syntheticShadeFeatures();
      expect(features, hasLength(10));
      for (final feature in features) {
        expect(feature.shadeScore, 0.5);
        expect(feature.geometry.length, greaterThanOrEqualTo(2));
      }
    });

    test('不同场景返回不同分数', () {
      final payload = syntheticShadePayload(scores: {
        for (final id in syntheticShadeScores().keys) id: [0.2, 0.5, 0.9],
      });
      final morning = buildShadeFeatures(graph, payload, '09:00');
      final noon = buildShadeFeatures(graph, payload, '12:00');
      expect(morning.first.shadeScore, 0.2);
      expect(noon.first.shadeScore, 0.5);
    });

    test('未知场景抛出 RangeError', () {
      expect(
        () => buildShadeFeatures(graph, syntheticShadePayload(), '18:00'),
        throwsA(isA<RangeError>()),
      );
    });
  });
}
