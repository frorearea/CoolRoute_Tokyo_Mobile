import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:coolroute_tokyo_mobile/routing/shade_loader.dart';

import '../helpers/synthetic_graph.dart';
import '../helpers/synthetic_shade.dart';

void main() {
  final graph = syntheticRoadGraph();

  group('validateShadePayload', () {
    test('合法 payload 通过并原样返回', () {
      final payload = syntheticShadePayload();
      expect(validateShadePayload(payload, graph), same(payload));
    });

    test('Edge ID 与 Road Graph 不一致时拒绝', () {
      final empty = syntheticShadePayload(scores: {});
      expect(() => validateShadePayload(empty, graph), throwsA(isA<ShadeSchemaError>()));

      final extra = syntheticShadePayload(scores: {
        ...syntheticShadeScores(),
        'unknown': [0, 0, 0],
      });
      expect(() => validateShadePayload(extra, graph), throwsA(isA<ShadeSchemaError>()));
    });

    test('拒绝非法 Shade Score', () {
      for (final invalid in [double.nan, double.infinity, -0.1, 1.1]) {
        final payload = syntheticShadePayload(scores: {
          'a-b': [invalid, 0.5, 0.9],
          for (final id in ['b-c', 'a-c', 'a-d', 'd-c', 'c-a', 'c-b', 'b-a', 'd-a', 'c-d'])
            id: [0.5, 0.5, 0.5],
        });
        expect(
          () => validateShadePayload(payload, graph),
          throwsA(isA<ShadeSchemaError>()),
          reason: 'invalid score $invalid',
        );
      }
    });

    test('场景列表或快照不匹配时拒绝', () {
      final badScenarios = syntheticShadePayload();
      (badScenarios['metadata'] as Map<String, dynamic>)['scenarios'] = ['09:00', '12:00'];
      expect(
        () => validateShadePayload(badScenarios, graph),
        throwsA(isA<ShadeSchemaError>()),
      );

      final badSnapshot = syntheticShadePayload();
      (badSnapshot['metadata'] as Map<String, dynamic>)['roadGraphGeneratedAt'] = 'other-time';
      expect(
        () => validateShadePayload(badSnapshot, graph),
        throwsA(isA<ShadeSchemaError>()),
      );
    });
  });

  group('loadShadeData', () {
    test('从注入的 AssetReader 读取并解析 payload', () async {
      final payload = await loadShadeData(
        readAsset: (path) async => jsonEncode(syntheticShadePayload()),
      );
      expect(payload['metadata'], containsPair('schemaVersion', '1.0.0'));
      expect(payload['edgeShadeScores'], hasLength(10));
    });

    test('AssetReader 失败时抛出 ShadeLoadError', () async {
      await expectLater(
        loadShadeData(readAsset: (path) async => throw Exception('boom')),
        throwsA(isA<ShadeLoadError>()),
      );
    });

    test('非法 JSON 时抛出 ShadeLoadError', () async {
      await expectLater(
        loadShadeData(readAsset: (path) async => 'not-json'),
        throwsA(isA<ShadeLoadError>()),
      );
    });
  });
}
