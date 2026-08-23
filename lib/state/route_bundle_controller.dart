import 'package:flutter/foundation.dart';

import '../config/routing_config.dart';
import '../config/shade_config.dart';
import '../routing/exposure_layer.dart';
import '../routing/exposure_model.dart';
import '../routing/graph_loader.dart';
import '../routing/nearest_node.dart';
import '../routing/route_bundle.dart';
import '../routing/selection_machine.dart';
import '../routing/shade_context.dart';
import '../routing/shade_layer.dart';
import '../routing/shade_loader.dart';
import '../routing/user_messages.dart';
import 'route_controller.dart';

export 'route_controller.dart' show GraphStatus, ShadeStatus;

typedef ShadeLoader = Future<Map<String, dynamic>> Function();

class RouteBundleController extends ChangeNotifier implements RouteController {
  RouteBundleController({
    Future<GraphLoadResult> Function()? loadGraph,
    ShadeLoader? loadShade,
    RoutingConfig? config,
  }) : _loadGraph = loadGraph ?? (() => loadRoadGraph()),
       _loadShade = loadShade ?? (() => loadShadeData()),
       _config = config ?? routingConfig {
    _selection = createInitialSelectionState();
    _load();
  }

  final Future<GraphLoadResult> Function() _loadGraph;
  final ShadeLoader _loadShade;
  final RoutingConfig _config;

  RoadGraph? _graph;
  List<EdgeExposureFeature> _exposureFeatures = const [];
  GraphStatus _graphStatus = GraphStatus.loading;
  double? _graphLoadTimeMs;
  String? _graphError;
  SelectionState _selection = createInitialSelectionState();
  bool _isCalculating = false;
  bool _disposed = false;

  ShadeStatus _shadeStatus = ShadeStatus.idle;
  String? _shadeError;
  String _shadeScenario = shadeConfig.defaultScenario;
  ShadeContext? _shadeContext;
  List<EdgeShadeFeature> _shadeFeatures = const [];
  Map<String, dynamic>? _shadePayload;

  RoadGraph? get graph => _graph;

  @override
  GraphStatus get graphStatus => _graphStatus;

  double? get graphLoadTimeMs => _graphLoadTimeMs;

  @override
  List<EdgeExposureFeature> get exposureFeatures => _exposureFeatures;

  @override
  String? get error => _graphError ?? _selection.error;

  String? get graphError => _graphError;
  String? get selectionError => _selection.error;

  @override
  String get phase => _selection.phase;

  @override
  SnappedPoint? get start => _selection.start;

  @override
  SnappedPoint? get destination => _selection.destination;

  @override
  RouteBundle? get route => _selection.route;

  @override
  RouteResult? get selectedRoute => _selection.route?.routes[_selection.selectedMode];

  @override
  String get selectedMode => _selection.selectedMode;

  @override
  bool get isCalculating => _isCalculating;

  @override
  bool get isRouteReady => _selection.phase == RoutePhases.routeReady && _selection.route != null;

  @override
  ShadeStatus get shadeStatus => _shadeStatus;

  String? get shadeError => _shadeError;

  @override
  String get shadeScenario => _shadeScenario;

  @override
  List<EdgeShadeFeature> get shadeFeatures => _shadeFeatures;

  /// 'shade-aware' | 'base-only' | 'loading'；与原 Web 版 routingEnvironmentStatus 语义一致。
  @override
  String get routingEnvironmentStatus {
    if (_shadeContext != null) return 'shade-aware';
    if (_shadeStatus == ShadeStatus.error) return 'base-only';
    return 'loading';
  }

  @override
  String get prompt {
    if (_graphStatus == GraphStatus.loading) return '道路データを読み込んでいます…';
    if (_graphStatus == GraphStatus.error) return '道路データを利用できません。';
    if (_isCalculating) return 'ルートを計算しています…';
    return getSelectionPrompt(_selection.phase);
  }

  Future<void> _load() async {
    _graphStatus = GraphStatus.loading;
    _graph = null;
    _graphError = null;
    _graphLoadTimeMs = null;
    _safeNotifyListeners();
    try {
      final result = await _loadGraph();
      _graph = result.graph;
      _graphLoadTimeMs = result.loadTimeMs;
      _exposureFeatures = buildExposureFeatures(result.graph, overrides: _config);
      _graphStatus = GraphStatus.ready;
      _safeNotifyListeners();
    } catch (error) {
      _graph = null;
      _exposureFeatures = const [];
      _graphStatus = GraphStatus.error;
      _graphError = toUserRoutingMessage(error, context: 'graph-load');
      _safeNotifyListeners();
      return;
    }
    await _loadShadeData();
  }

  Future<void> _loadShadeData() async {
    _shadeStatus = ShadeStatus.loading;
    _shadeContext = null;
    _shadeFeatures = const [];
    _safeNotifyListeners();
    try {
      final payload = await _loadShade();
      final graph = _graph;
      if (graph == null) throw const ShadeLoadError('Road Graph 未就绪。');
      validateShadePayload(payload, graph);
      _shadePayload = payload;
      _shadeContext = createShadeContext(payload, _shadeScenario);
      _shadeFeatures = buildShadeFeatures(graph, payload, _shadeScenario);
      _shadeStatus = ShadeStatus.ready;
      _safeNotifyListeners();
      _recalculateWithShadeIfReady();
    } catch (error) {
      _shadeStatus = ShadeStatus.error;
      _shadeError = '日陰データを利用できません。';
      _safeNotifyListeners();
    }
  }

  void _recalculateWithShadeIfReady() {
    if (_shadeContext == null ||
        _selection.start == null ||
        _selection.destination == null ||
        _selection.route == null) {
      return;
    }
    if (_selection.route!.routes[RoutingModes.fastest]?.metrics.shadeScenario == _shadeScenario) {
      return;
    }
    try {
      _dispatch(SelectionEvent.routeRecalculated(
        _calculate(_selection.start!.node.id, _selection.destination!.node.id),
      ));
    } catch (error) {
      _dispatch(SelectionEvent.candidateRejected(toUserRoutingMessage(error)));
    }
  }

  SnappedPoint _snapPoint(List<double> point) {
    final graph = _graph;
    if (graph == null) throw StateError('Road Graph is not ready.');
    final snapped = findNearestNode(
      graph,
      point,
      boundingBox: null,
      maximumDistanceMeters: _config.maximumSnapDistanceMeters,
    );
    return SnappedPoint(
      node: snapped.node,
      distanceMeters: snapped.distanceMeters,
      clickedPoint: List<double>.of(point),
    );
  }

  RouteBundle _calculate(String startId, String destinationId) {
    final graph = _graph;
    if (graph == null) throw StateError('Road Graph is not ready.');
    _isCalculating = true;
    _safeNotifyListeners();
    try {
      return calculateRouteBundle(
        graph,
        startId,
        destinationId,
        overrides: _config,
        shadeContext: _shadeContext,
      );
    } finally {
      _isCalculating = false;
    }
  }

  @override
  void handleMapTap(List<double> point) {
    if (_graphStatus != GraphStatus.ready || _selection.phase == RoutePhases.routeReady) return;
    if (_isCalculating) return;
    try {
      final candidate = _snapPoint(point);
      switch (_selection.phase) {
        case RoutePhases.awaitingStart:
          _dispatch(SelectionEvent.startCommitted(candidate));
          return;
        case RoutePhases.awaitingDestination:
          _dispatch(SelectionEvent.destinationAndRouteCommitted(
            candidate,
            _calculate(_selection.start!.node.id, candidate.node.id),
          ));
          return;
        case RoutePhases.selectingStart:
          _dispatch(SelectionEvent.startAndRouteCommitted(
            candidate,
            _calculate(candidate.node.id, _selection.destination!.node.id),
          ));
          return;
        case RoutePhases.selectingDestination:
          _dispatch(SelectionEvent.destinationAndRouteCommitted(
            candidate,
            _calculate(_selection.start!.node.id, candidate.node.id),
          ));
          return;
      }
    } catch (error) {
      _dispatch(SelectionEvent.candidateRejected(toUserRoutingMessage(error)));
    }
  }

  @override
  void selectStart() => _dispatch(const SelectionEvent.selectStartRequested());

  @override
  void selectDestination() => _dispatch(const SelectionEvent.selectDestinationRequested());

  @override
  void reset() => _dispatch(const SelectionEvent.reset());

  @override
  void selectMode(String mode) => _dispatch(SelectionEvent.routeModeSelected(mode));

  @override
  void recalculate() {
    if (_selection.start == null || _selection.destination == null || _graphStatus != GraphStatus.ready) return;
    if (_selection.phase != RoutePhases.routeReady) return;
    try {
      _dispatch(SelectionEvent.routeRecalculated(
        _calculate(_selection.start!.node.id, _selection.destination!.node.id),
      ));
    } catch (error) {
      _dispatch(SelectionEvent.candidateRejected(toUserRoutingMessage(error)));
    }
  }

  /// 切换日陰场景：先验证新场景的 Context 并重算已有路线，再提交。
  @override
  void changeShadeScenario(String nextScenario) {
    final graph = _graph;
    final payload = _shadePayload;
    if (graph == null || payload == null) {
      throw StateError('Shade 数据尚未就绪。');
    }
    final candidateContext = createShadeContext(payload, nextScenario);
    if (_selection.start != null &&
        _selection.destination != null &&
        _selection.route != null &&
        _graphStatus == GraphStatus.ready) {
      _shadeContext = candidateContext;
      try {
        _dispatch(SelectionEvent.routeRecalculated(
          _calculate(_selection.start!.node.id, _selection.destination!.node.id),
        ));
      } catch (error) {
        _dispatch(SelectionEvent.candidateRejected(toUserRoutingMessage(error)));
      }
    }
    _shadeContext = candidateContext;
    _shadeScenario = nextScenario;
    _shadeFeatures = buildShadeFeatures(graph, payload, nextScenario);
    _safeNotifyListeners();
  }

  void _dispatch(SelectionEvent event) {
    final next = selectionReducer(_selection, event);
    if (!identical(next, _selection)) {
      _selection = next;
      _safeNotifyListeners();
    }
  }

  void _safeNotifyListeners() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
