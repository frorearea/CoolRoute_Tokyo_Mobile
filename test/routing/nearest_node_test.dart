import 'package:flutter_test/flutter_test.dart';

import 'package:coolroute_tokyo_mobile/config/demo_area.dart';
import 'package:coolroute_tokyo_mobile/routing/nearest_node.dart';

import '../helpers/synthetic_graph.dart';

void main() {
  final graph = syntheticRoadGraph();

  group('isPointInDemoArea', () {
    test('范围内点返回 true', () {
      expect(isPointInDemoArea([139.75, 35.68]), isTrue);
    });

    test('范围外点返回 false', () {
      expect(isPointInDemoArea([140.0, 35.0]), isFalse);
    });

    test('非法坐标返回 false', () {
      expect(isPointInDemoArea([double.nan, 35.0]), isFalse);
      expect(isPointInDemoArea([1.0]), isFalse);
    });
  });

  group('findNearestNode', () {
    test('吸附到最近 Node', () {
      final result = findNearestNode(
        graph,
        [139.7501, 35.6801],
        maximumDistanceMeters: 200,
      );
      expect(result.node.id, 'a');
      expect(result.distanceMeters, greaterThan(0));
    });

    test('区域外抛出 PointOutsideDemoAreaError', () {
      expect(
        () => findNearestNode(
          graph,
          [140.0, 35.0],
          maximumDistanceMeters: 200,
        ),
        throwsA(isA<PointOutsideDemoAreaError>()),
      );
    });

    test('超出吸附距离抛出 NearestNodeError', () {
      expect(
        () => findNearestNode(
          graph,
          [139.751, 35.681],
          maximumDistanceMeters: 1,
        ),
        throwsA(isA<NearestNodeError>()),
      );
    });
  });

  group('distanceMeters', () {
    test('相同点距离为 0', () {
      expect(distanceMeters([139.75, 35.68], [139.75, 35.68]), 0);
    });

    test('已知距离近似正确', () {
      // 0.01 度经度在纬度 35.68 处约 904 m。
      final meters = distanceMeters([139.75, 35.68], [139.76, 35.68]);
      expect(meters, closeTo(904, 20));
    });
  });

  test('demoArea 边界一致', () {
    expect(demoArea.boundingBox, [139.744, 35.672, 139.771, 35.694]);
    expect(demoArea.containsLonLat(139.75, 35.68), isTrue);
    expect(demoArea.containsLonLat(139.8, 35.68), isFalse);
  });
}