import 'package:flutter_test/flutter_test.dart';

import 'package:coolroute_tokyo_mobile/routing/selection_machine.dart';
import 'package:coolroute_tokyo_mobile/routing/route_bundle.dart';

import '../helpers/synthetic_graph.dart';

void main() {
  final graph = syntheticRoadGraph();
  final start = SnappedPoint(
    node: graph.nodes['a']!,
    distanceMeters: 10,
    clickedPoint: [139.7501, 35.6801],
  );
  final destination = SnappedPoint(
    node: graph.nodes['c']!,
    distanceMeters: 10,
    clickedPoint: [139.7521, 35.6821],
  );

  RouteBundle bundle() => calculateRouteBundle(graph, 'a', 'c');

  group('selectionReducer', () {
    test('初始状态等待起点并默认 Balanced', () {
      final state = createInitialSelectionState();
      expect(state.phase, RoutePhases.awaitingStart);
      expect(state.selectedMode, 'balanced');
      expect(state.start, isNull);
      expect(state.destination, isNull);
    });

    test('提交起点进入等待目的地', () {
      final state = selectionReducer(
        createInitialSelectionState(),
        SelectionEvent.startCommitted(start),
      );
      expect(state.phase, RoutePhases.awaitingDestination);
      expect(state.start?.node.id, 'a');
    });

    test('提交目的地生成 Route Bundle', () {
      final state = selectionReducer(
        selectionReducer(
          createInitialSelectionState(),
          SelectionEvent.startCommitted(start),
        ),
        SelectionEvent.destinationAndRouteCommitted(destination, bundle()),
      );
      expect(state.phase, RoutePhases.routeReady);
      expect(state.route!.routes, hasLength(3));
      expect(state.destination?.node.id, 'c');
    });

    test('Route Card 切换只改选中模式不重算', () {
      final initial = selectionReducer(
        selectionReducer(
          createInitialSelectionState(),
          SelectionEvent.startCommitted(start),
        ),
        SelectionEvent.destinationAndRouteCommitted(destination, bundle()),
      );
      final selected = selectionReducer(
        initial,
        SelectionEvent.routeModeSelected('coolest'),
      );
      expect(selected.selectedMode, 'coolest');
      expect(identical(selected.route, initial.route), isTrue);
    });

    test('Reset 恢复初始状态', () {
      final state = selectionReducer(
        selectionReducer(
          createInitialSelectionState(),
          SelectionEvent.startCommitted(start),
        ),
        const SelectionEvent.reset(),
      );
      expect(state.phase, RoutePhases.awaitingStart);
      expect(state.selectedMode, 'balanced');
      expect(state.start, isNull);
    });

    test('重新选择时失败保留原 Route', () {
      final ready = selectionReducer(
        selectionReducer(
          createInitialSelectionState(),
          SelectionEvent.startCommitted(start),
        ),
        SelectionEvent.destinationAndRouteCommitted(destination, bundle()),
      );
      final failed = selectionReducer(
        ready,
        SelectionEvent.candidateRejected('対象エリア内の道路付近を選択してください。'),
      );
      expect(failed.phase, RoutePhases.routeReady);
      expect(failed.route, isNotNull);
      expect(failed.error, isNotNull);
    });

    test('非法模式选择被忽略', () {
      final state = selectionReducer(
        createInitialSelectionState(),
        const SelectionEvent.routeModeSelected('unknown'),
      );
      expect(state.selectedMode, 'balanced');
    });
  });

  group('getSelectionPrompt', () {
    test('日语提示文案', () {
      expect(getSelectionPrompt(RoutePhases.awaitingStart), '地図上で出発地を選択してください');
      expect(getSelectionPrompt(RoutePhases.awaitingDestination), '地図上で目的地を選択してください');
      expect(getSelectionPrompt(RoutePhases.routeReady), '3つのルートを比較できます');
      expect(getSelectionPrompt(RoutePhases.selectingStart), '新しい出発地を選択してください');
      expect(getSelectionPrompt(RoutePhases.selectingDestination), '新しい目的地を選択してください');
    });
  });
}