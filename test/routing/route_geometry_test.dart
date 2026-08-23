import 'package:flutter_test/flutter_test.dart';

import 'package:coolroute_tokyo_mobile/routing/route_geometry.dart';

import '../helpers/synthetic_graph.dart';

void main() {
  final graph = syntheticRoadGraph();

  test('空序列返回 null', () {
    expect(buildRouteGeometry(const []), isNull);
  });

  test('拼接两段 Edge 的 geometry 并去重', () {
    final sequence = [graph.edges['a-b']!, graph.edges['b-c']!];
    final geometry = buildRouteGeometry(sequence)!;
    expect(geometry.length, 3);
    expect(geometry.first, [139.75, 35.68]);
    expect(geometry.last, [139.752, 35.682]);
    expect(geometry[1], [139.752, 35.68]);
  });

  test('拓扑不连续抛出 RouteGeometryError', () {
    final sequence = [graph.edges['a-b']!, graph.edges['c-d']!];
    expect(
      () => buildRouteGeometry(sequence),
      throwsA(isA<RouteGeometryError>()),
    );
  });
}