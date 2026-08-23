import 'package:flutter/foundation.dart';

import '../routing/exposure_layer.dart';
import '../routing/route_bundle.dart';
import '../routing/selection_machine.dart';
import '../routing/shade_layer.dart';

/// 路网加载状态。
enum GraphStatus { loading, ready, error }

/// 日阴数据状态。
enum ShadeStatus { idle, loading, ready, error }

/// 地图/面板 UI 依赖的控制器公共接口。
///
/// [RouteBundleController]（旧 Demo 图）与 [Tokyo23Controller]
/// （东京23区紧凑图）都实现该接口，使 UI 组件与具体图实现解耦。
abstract class RouteController extends ChangeNotifier {
  GraphStatus get graphStatus;

  /// 选择流程阶段（见 [RoutePhases]）。
  String get phase;

  SnappedPoint? get start;
  SnappedPoint? get destination;
  RouteBundle? get route;
  RouteResult? get selectedRoute;
  String get selectedMode;
  bool get isCalculating;
  bool get isRouteReady;
  String? get error;

  /// 'shade-aware' | 'base-only' | 'loading'
  String get routingEnvironmentStatus;
  String get prompt;

  /// 热暴露图层要素（旧图=全图；Tokyo23=路线走廊）。
  List<EdgeExposureFeature> get exposureFeatures;

  ShadeStatus get shadeStatus;
  String get shadeScenario;
  List<EdgeShadeFeature> get shadeFeatures;

  void handleMapTap(List<double> point);
  void selectMode(String mode);
  void selectStart();
  void selectDestination();
  void reset();
  void recalculate();
  void changeShadeScenario(String scenario);
}
