import '../config/routing_config.dart';
import 'exposure_model.dart';
import 'graph_loader.dart';

class EdgeExposureFeature {
  const EdgeExposureFeature({
    required this.edgeId,
    required this.heatExposure,
    required this.geometry,
  });

  final String edgeId;
  final double heatExposure;
  final List<List<double>> geometry;
}

/// 只承担正式 Graph 到呈现数据的转换，Heat Exposure 公式唯一来源是
/// `exposureModel.calculateEdgeHeatExposure`。
List<EdgeExposureFeature> buildExposureFeatures(RoadGraph graph, {RoutingConfig? overrides}) {
  return graph.edges.values.map((edge) {
    return EdgeExposureFeature(
      edgeId: edge.id,
      heatExposure: calculateEdgeHeatExposure(edge, overrides: overrides),
      geometry: edge.geometry,
    );
  }).toList();
}