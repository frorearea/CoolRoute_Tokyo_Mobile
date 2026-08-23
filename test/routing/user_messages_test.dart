import 'package:flutter_test/flutter_test.dart';

import 'package:coolroute_tokyo_mobile/routing/dijkstra.dart';
import 'package:coolroute_tokyo_mobile/routing/graph_loader.dart';
import 'package:coolroute_tokyo_mobile/routing/nearest_node.dart';
import 'package:coolroute_tokyo_mobile/routing/route_bundle.dart';
import 'package:coolroute_tokyo_mobile/routing/user_messages.dart';

void main() {
  group('toUserRoutingMessage', () {
    test('Graph 加载错误分类', () {
      expect(
        toUserRoutingMessage(const GraphLoadError('x'), context: 'graph-load'),
        '道路データの読み込みに失敗しました。',
      );
      expect(
        toUserRoutingMessage(const GraphSchemaError('x')),
        '道路データの読み込みに失敗しました。',
      );
    });

    test('吸附错误分类', () {
      expect(
        toUserRoutingMessage(const PointOutsideDemoAreaError()),
        '対象エリア内の道路付近を選択してください。',
      );
      expect(
        toUserRoutingMessage(const NearestNodeError('x')),
        '対象エリア内の道路付近を選択してください。',
      );
    });

    test('寻路错误分类', () {
      expect(
        toUserRoutingMessage(const RouteBundleError('x')),
        'ルートを見つけることができませんでした。',
      );
      expect(
        toUserRoutingMessage(const RouteCalculationError('x')),
        'ルートを見つけることができませんでした。',
      );
    });

    test('无效点与通用错误', () {
      expect(
        toUserRoutingMessage(StateError('x'), context: 'invalid-point'),
        '別の地点を選択してください。',
      );
      expect(
        toUserRoutingMessage(StateError('x')),
        '処理に失敗しました。もう一度お試しください。',
      );
    });

    test('不泄露技术 Exception message', () {
      final message = toUserRoutingMessage(const GraphLoadError('secret-technical-detail'));
      expect(message, isNot(contains('secret-technical-detail')));
    });
  });
}