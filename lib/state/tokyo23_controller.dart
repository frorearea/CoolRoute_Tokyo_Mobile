import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

import '../config/routing_config.dart';
import '../config/shade_config.dart';
import '../routing/exposure_layer.dart' show EdgeExposureFeature;
import '../routing/exposure_model.dart' show RoutingModes;
import '../routing/route_bundle.dart'
    show RouteBundle, RouteBundleError, RouteResult;
import '../routing/selection_machine.dart';
import '../routing/shade_layer.dart' show EdgeShadeFeature;
import '../routing/tokyo23/tokyo23_corridor.dart';
import '../routing/tokyo23/tokyo23_dijkstra.dart';
import '../routing/tokyo23/tokyo23_graph.dart';
import '../routing/tokyo23/tokyo23_loader.dart';
import '../routing/tokyo23/tokyo23_materialize.dart';
import '../routing/tokyo23/tokyo23_nearest_node.dart';
import '../routing/user_messages.dart';
import 'route_controller.dart';

/// 路由 worker 初始化消息：把图传给常驻 isolate，之后只交换小请求。
class _Tokyo23WorkerInit {
  _Tokyo23WorkerInit(this.graph, this.readyPort, this.responsePort);

  final Tokyo23Graph graph;
  final SendPort readyPort;
  final SendPort responsePort;
}

class _Tokyo23RouteRequest {
  _Tokyo23RouteRequest(this.id, this.startIndex, this.endIndex, this.scenarioIndex);

  final int id;
  final int startIndex;
  final int endIndex;

  /// 日阴场景下标；无日阴数据时为 null（base-only）。
  final int? scenarioIndex;
}

class _Tokyo23RouteResponse {
  _Tokyo23RouteResponse(
    this.id,
    this.sequences,
    this.times, [
    this.error,
    this.found = const {},
    this.corridor = const [],
  ]);

  final int id;
  final Map<String, Int32List> sequences;
  final Map<String, double> times;
  final String? error;

  /// 各模式是否找到路线（找到但空序列=起终点相同，属合法）。
  final Map<String, bool> found;

  /// 路线走廊热暴露要素（worker 内提取，避免主线程卡顿）。
  final List<EdgeExposureFeature> corridor;
}

void _tokyo23RouteWorker(_Tokyo23WorkerInit init) {
  final graph = init.graph;
  final requestPort = ReceivePort();
  init.readyPort.send(requestPort.sendPort);
  requestPort.listen((message) {
    if (message is! _Tokyo23RouteRequest) return;
    try {
      final sequences = <String, Int32List>{};
      final times = <String, double>{};
      final found = <String, bool>{};
      for (final mode in RoutingModes.all) {
        final weight = tokyo23EdgeWeightForMode(
          graph,
          mode: mode,
          greenWeight: routingConfig.greenWeight,
          waterWeight: routingConfig.waterWeight,
          balancedLambda: routingConfig.balancedLambda,
          coolestLambda: routingConfig.coolestLambda,
          shadeContributionWeight: routingConfig.shadeContributionWeight,
          scenarioIndex: message.scenarioIndex,
        );
        final result = tokyo23Dijkstra(graph, message.startIndex, message.endIndex, weight);
        sequences[mode] = result.edgeSequence;
        times[mode] = result.calculationTimeMs;
        found[mode] = result.found;
      }
      final corridor = tokyo23CorridorFeatures(graph, sequences);
      init.responsePort.send(
        _Tokyo23RouteResponse(message.id, sequences, times, null, found, corridor),
      );
    } catch (error) {
      init.responsePort.send(
        _Tokyo23RouteResponse(message.id, const {}, const {}, '$error'),
      );
    }
  });
}

/// 东京23区控制器：加载紧凑二进制图（isolate），路由计算在常驻 worker
/// isolate 中执行；选择流程复用 [selectionReducer]。
class Tokyo23Controller extends ChangeNotifier implements RouteController {
  Tokyo23Controller({
    Future<Tokyo23Graph> Function()? loadGraph,
    RoutingConfig? config,
  })  : _loadGraph = loadGraph ?? (() => loadTokyo23Graph()),
        _config = config ?? routingConfig {
    _selection = createInitialSelectionState();
    _load();
  }

  final Future<Tokyo23Graph> Function() _loadGraph;
  final RoutingConfig _config;

  Tokyo23Graph? _graph;
  GraphStatus _graphStatus = GraphStatus.loading;
  SelectionState _selection = createInitialSelectionState();
  bool _isCalculating = false;
  bool _disposed = false;

  SendPort? _workerRequestPort;
  ReceivePort? _workerResponsePort;
  int _requestId = 0;
  final Map<int, Completer<_Tokyo23RouteResponse>> _pending = {};

  // ---- RouteController 接口 ----

  @override
  GraphStatus get graphStatus => _graphStatus;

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
  String? get error => _selection.error;

  @override
  String get routingEnvironmentStatus {
    final graph = _graph;
    if (graph != null && graph.scenarioCount > 0) return 'shade-aware';
    return 'base-only';
  }

  @override
  String get prompt {
    if (_graphStatus == GraphStatus.loading) return '道路データを読み込んでいます…';
    if (_graphStatus == GraphStatus.error) return '道路データを利用できません。';
    if (_isCalculating) return 'ルートを計算しています…';
    return getSelectionPrompt(_selection.phase);
  }

  @override
  List<EdgeExposureFeature> get exposureFeatures => _corridorFeatures;

  @override
  ShadeStatus get shadeStatus {
    final graph = _graph;
    if (graph == null || graph.scenarioCount == 0) return ShadeStatus.idle;
    return ShadeStatus.ready;
  }

  @override
  String get shadeScenario => _shadeScenario;

  @override
  List<EdgeShadeFeature> get shadeFeatures => const [];

  // ---- 内部状态 ----

  List<EdgeExposureFeature> _corridorFeatures = const [];
  String _shadeScenario = shadeConfig.defaultScenario;

  // ---- 加载 ----

  Future<void> _load() async {
    _graphStatus = GraphStatus.loading;
    _safeNotifyListeners();
    try {
      final graph = await _loadGraph();
      if (_disposed) return;
      _graph = graph;
      _graphStatus = GraphStatus.ready;
      await _spawnWorker(graph);
      if (_disposed) return;
      _safeNotifyListeners();
    } catch (error) {
      if (_disposed) return;
      _graph = null;
      _graphStatus = GraphStatus.error;
      _safeNotifyListeners();
    }
  }

  Future<void> _spawnWorker(Tokyo23Graph graph) async {
    final readyPort = ReceivePort();
    final responsePort = ReceivePort();
    await Isolate.spawn(
      _tokyo23RouteWorker,
      _Tokyo23WorkerInit(graph, readyPort.sendPort, responsePort.sendPort),
    );
    final requestPort = await readyPort.first as SendPort;
    _workerRequestPort = requestPort;
    _workerResponsePort = responsePort;
    responsePort.listen((message) {
      if (message is! _Tokyo23RouteResponse) return;
      final completer = _pending.remove(message.id);
      if (completer != null && !completer.isCompleted) {
        completer.complete(message);
      }
    });
  }

  // ---- 交互 ----

  @override
  void handleMapTap(List<double> point) {
    final graph = _graph;
    if (graph == null ||
        _graphStatus != GraphStatus.ready ||
        _selection.phase == RoutePhases.routeReady ||
        _isCalculating) {
      return;
    }
    unawaited(_handleMapTapAsync(graph, point));
  }

  Future<void> _handleMapTapAsync(Tokyo23Graph graph, List<double> point) async {
    try {
      final nearest = tokyo23FindNearestNode(
        graph,
        point,
        maximumDistanceMeters: _config.maximumSnapDistanceMeters,
      );
      final snapped = SnappedPoint(
        node: tokyo23GraphNode(graph, nearest.nodeIndex),
        distanceMeters: nearest.distanceMeters,
        clickedPoint: List<double>.of(point),
      );
      switch (_selection.phase) {
        case RoutePhases.awaitingStart:
          _dispatch(SelectionEvent.startCommitted(snapped));
          return;
        case RoutePhases.awaitingDestination:
          await _calculateAndDispatch(snapped, _selection.start!.node.id);
          return;
        case RoutePhases.selectingStart:
          await _calculateAndDispatch(snapped, _selection.destination!.node.id, isStart: true);
          return;
        case RoutePhases.selectingDestination:
          await _calculateAndDispatch(snapped, _selection.start!.node.id);
          return;
      }
    } catch (error) {
      _dispatch(SelectionEvent.candidateRejected(toUserRoutingMessage(error)));
    }
  }

  Future<void> _calculateAndDispatch(
    SnappedPoint point,
    String otherNodeId, {
    bool isStart = false,
  }) async {
    _isCalculating = true;
    _safeNotifyListeners();
    try {
      final startIndex = isStart ? _nodeIndex(point.node.id) : _nodeIndex(otherNodeId);
      final endIndex = isStart ? _nodeIndex(otherNodeId) : _nodeIndex(point.node.id);
      final bundle = await _calculateBundle(startIndex, endIndex);
      _dispatch(isStart
          ? SelectionEvent.startAndRouteCommitted(point, bundle)
          : SelectionEvent.destinationAndRouteCommitted(point, bundle));
    } on RouteBundleError catch (error) {
      // 点已吸附但不可路由（如不同连通分量）：提交该点标记 + 明确报错，
      // 阶段不变，用户可继续换点（避免"选不中"的错觉）。
      _dispatch(isStart
          ? SelectionEvent.startCommittedWithoutRoute(point, toUserRoutingMessage(error))
          : SelectionEvent.destinationCommittedWithoutRoute(point, toUserRoutingMessage(error)));
    } catch (error) {
      _dispatch(SelectionEvent.candidateRejected(toUserRoutingMessage(error)));
    } finally {
      _isCalculating = false;
      _safeNotifyListeners();
    }
  }

  Future<RouteBundle> _calculateBundle(int startIndex, int endIndex) async {
    final graph = _graph;
    final requestPort = _workerRequestPort;
    if (graph == null || requestPort == null) {
      throw const RouteBundleError('Tokyo23 路由尚未就绪。');
    }
    final id = _requestId++;
    final completer = Completer<_Tokyo23RouteResponse>();
    _pending[id] = completer;
    final scenarioIndex = graph.scenarioCount > 0
        ? shadeConfig.scenarios.indexOf(_shadeScenario)
        : null;
    requestPort.send(
      _Tokyo23RouteRequest(id, startIndex, endIndex, scenarioIndex),
    );
    final response = await completer.future;
    if (response.error != null) {
      throw RouteBundleError(response.error!);
    }
    // 任一模式未找到路线（不同连通分量等）→ 整组不可路由，报错而非空路线。
    if (response.found.values.any((found) => !found)) {
      throw const RouteBundleError('所选两点之间找不到可通行路线。');
    }
    _corridorFeatures = response.corridor;
    return buildTokyo23RouteBundle(
      graph,
      response.sequences,
      response.times,
      scenarioIndex: scenarioIndex,
    );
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
    final graph = _graph;
    if (graph == null ||
        _selection.start == null ||
        _selection.destination == null ||
        _graphStatus != GraphStatus.ready ||
        _selection.phase != RoutePhases.routeReady ||
        _isCalculating) {
      return;
    }
    unawaited(_recalculateAsync());
  }

  Future<void> _recalculateAsync() async {
    _isCalculating = true;
    _safeNotifyListeners();
    try {
      final startIndex = _nodeIndex(_selection.start!.node.id);
      final endIndex = _nodeIndex(_selection.destination!.node.id);
      final bundle = await _calculateBundle(startIndex, endIndex);
      _dispatch(SelectionEvent.routeRecalculated(bundle));
    } catch (error) {
      _dispatch(SelectionEvent.candidateRejected(toUserRoutingMessage(error)));
    } finally {
      _isCalculating = false;
      _safeNotifyListeners();
    }
  }

  @override
  void changeShadeScenario(String scenario) {
    final graph = _graph;
    if (graph == null || graph.scenarioCount == 0) return;
    if (!shadeConfig.scenarios.contains(scenario)) return;
    if (_shadeScenario == scenario) return;
    _shadeScenario = scenario;
    // 已有路线时按新场景重算（worker 使用新场景的阴影评分）。
    if (_selection.start != null &&
        _selection.destination != null &&
        _selection.phase == RoutePhases.routeReady &&
        !_isCalculating) {
      unawaited(_recalculateAsync());
    } else {
      _safeNotifyListeners();
    }
  }

  int _nodeIndex(String nodeId) {
    // node id 形如 'n123'，其中 123 是节点 index。
    if (!nodeId.startsWith('n')) {
      throw ArgumentError('非法 Tokyo23 节点 ID：$nodeId');
    }
    return int.parse(nodeId.substring(1));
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
    _workerResponsePort?.close();
    super.dispose();
  }
}
