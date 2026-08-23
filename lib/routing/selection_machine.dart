import 'exposure_model.dart';
import 'graph_loader.dart';
import 'route_bundle.dart';

abstract final class RoutePhases {
  static const awaitingStart = 'awaiting-start';
  static const awaitingDestination = 'awaiting-destination';
  static const routeReady = 'route-ready';
  static const selectingStart = 'selecting-start';
  static const selectingDestination = 'selecting-destination';
}

class SnappedPoint {
  const SnappedPoint({required this.node, required this.distanceMeters, required this.clickedPoint});

  final GraphNode node;
  final double distanceMeters;
  final List<double> clickedPoint;
}

class SelectionState {
  const SelectionState({
    required this.phase,
    required this.start,
    required this.destination,
    required this.route,
    required this.selectedMode,
    required this.error,
  });

  final String phase;
  final SnappedPoint? start;
  final SnappedPoint? destination;
  final RouteBundle? route;
  final String selectedMode;
  final String? error;

  SelectionState copyWith({
    String? phase,
    SnappedPoint? start,
    SnappedPoint? destination,
    RouteBundle? route,
    String? selectedMode,
    String? error,
    bool clearError = false,
  }) {
    return SelectionState(
      phase: phase ?? this.phase,
      start: start ?? this.start,
      destination: destination ?? this.destination,
      route: route ?? this.route,
      selectedMode: selectedMode ?? this.selectedMode,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

SelectionState createInitialSelectionState() {
  return const SelectionState(
    phase: RoutePhases.awaitingStart,
    start: null,
    destination: null,
    route: null,
    selectedMode: RoutingModes.balanced,
    error: null,
  );
}

String getSelectionPrompt(String phase) {
  switch (phase) {
    case RoutePhases.awaitingStart:
      return '地図上で出発地を選択してください';
    case RoutePhases.awaitingDestination:
      return '地図上で目的地を選択してください';
    case RoutePhases.routeReady:
      return '3つのルートを比較できます';
    case RoutePhases.selectingStart:
      return '新しい出発地を選択してください';
    case RoutePhases.selectingDestination:
      return '新しい目的地を選択してください';
    default:
      return '別の地点を選択してください。';
  }
}

typedef RouteCalculation = RouteBundle Function(
  String startId,
  String destinationId,
);

class SelectionEvent {
  const SelectionEvent._(this.type, [this.payload]);

  final String type;
  final Object? payload;

  const SelectionEvent.startCommitted(SnappedPoint start)
      : this._('START_COMMITTED', start);
  const SelectionEvent.destinationAndRouteCommitted(SnappedPoint destination, RouteBundle route)
      : this._('DESTINATION_AND_ROUTE_COMMITTED', (destination: destination, route: route));
  const SelectionEvent.startAndRouteCommitted(SnappedPoint start, RouteBundle route)
      : this._('START_AND_ROUTE_COMMITTED', (start: start, route: route));

  /// 目的地吸附成功但无法生成路线（如不同连通分量）：提交目的地标记并给出错误，
  /// 阶段保持不变，用户可继续换点。
  const SelectionEvent.destinationCommittedWithoutRoute(SnappedPoint destination, String error)
      : this._('DESTINATION_COMMITTED_WITHOUT_ROUTE', (destination: destination, error: error));

  /// 同 [destinationCommittedWithoutRoute]，用于更换起点时。
  const SelectionEvent.startCommittedWithoutRoute(SnappedPoint start, String error)
      : this._('START_COMMITTED_WITHOUT_ROUTE', (start: start, error: error));
  const SelectionEvent.routeRecalculated(RouteBundle route)
      : this._('ROUTE_RECALCULATED', route);
  const SelectionEvent.routeModeSelected(String mode)
      : this._('ROUTE_MODE_SELECTED', mode);
  const SelectionEvent.selectStartRequested()
      : this._('SELECT_START_REQUESTED');
  const SelectionEvent.selectDestinationRequested()
      : this._('SELECT_DESTINATION_REQUESTED');
  const SelectionEvent.candidateRejected(String error)
      : this._('CANDIDATE_REJECTED', error);
  const SelectionEvent.reset()
      : this._('RESET');
}

SelectionState selectionReducer(SelectionState state, SelectionEvent event) {
  switch (event.type) {
    case 'START_COMMITTED':
      if (state.phase != RoutePhases.awaitingStart) return state;
      return state.copyWith(
        phase: RoutePhases.awaitingDestination,
        start: event.payload as SnappedPoint,
        clearError: true,
      );
    case 'DESTINATION_AND_ROUTE_COMMITTED': {
      if (state.phase != RoutePhases.awaitingDestination && state.phase != RoutePhases.selectingDestination) {
        return state;
      }
      final payload = event.payload as ({SnappedPoint destination, RouteBundle route});
      return state.copyWith(
        phase: RoutePhases.routeReady,
        destination: payload.destination,
        route: payload.route,
        clearError: true,
      );
    }
    case 'START_AND_ROUTE_COMMITTED': {
      if (state.phase != RoutePhases.selectingStart) return state;
      final payload = event.payload as ({SnappedPoint start, RouteBundle route});
      return state.copyWith(
        phase: RoutePhases.routeReady,
        start: payload.start,
        route: payload.route,
        clearError: true,
      );
    }
    case 'DESTINATION_COMMITTED_WITHOUT_ROUTE': {
      if (state.phase != RoutePhases.awaitingDestination && state.phase != RoutePhases.selectingDestination) {
        return state;
      }
      final payload = event.payload as ({SnappedPoint destination, String error});
      return state.copyWith(destination: payload.destination, error: payload.error);
    }
    case 'START_COMMITTED_WITHOUT_ROUTE': {
      if (state.phase != RoutePhases.selectingStart) return state;
      final payload = event.payload as ({SnappedPoint start, String error});
      return state.copyWith(start: payload.start, error: payload.error);
    }
    case 'ROUTE_RECALCULATED':
      if (state.phase != RoutePhases.routeReady) return state;
      return state.copyWith(route: event.payload as RouteBundle, clearError: true);
    case 'ROUTE_MODE_SELECTED':
      if (!RoutingModes.contains(event.payload as String)) return state;
      return state.copyWith(selectedMode: event.payload as String, clearError: true);
    case 'SELECT_START_REQUESTED':
      if (state.phase != RoutePhases.routeReady || state.start == null || state.destination == null) {
        return state;
      }
      return state.copyWith(phase: RoutePhases.selectingStart, clearError: true);
    case 'SELECT_DESTINATION_REQUESTED':
      if (state.phase != RoutePhases.routeReady || state.start == null || state.destination == null) {
        return state;
      }
      return state.copyWith(phase: RoutePhases.selectingDestination, clearError: true);
    case 'CANDIDATE_REJECTED':
      return state.copyWith(error: event.payload as String);
    case 'RESET':
      return createInitialSelectionState();
    default:
      return state;
  }
}