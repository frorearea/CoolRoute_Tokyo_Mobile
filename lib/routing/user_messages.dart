import 'route_bundle.dart';
import 'dijkstra.dart';
import 'graph_loader.dart';
import 'nearest_node.dart';

String toUserRoutingMessage(Object error, {String context = 'interaction'}) {
  if (context == 'graph-load' || error is GraphLoadError || error is GraphSchemaError) {
    return '道路データの読み込みに失敗しました。';
  }
  if (error is PointOutsideDemoAreaError || error is NearestNodeError) {
    return '対象エリア内の道路付近を選択してください。';
  }
  if (error is RouteBundleError || error is RouteCalculationError) {
    return 'ルートを見つけることができませんでした。';
  }
  if (context == 'invalid-point') return '別の地点を選択してください。';
  return '処理に失敗しました。もう一度お試しください。';
}