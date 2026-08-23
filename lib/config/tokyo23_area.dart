/// 东京23区（Tokyo23）区域配置：唯一坐标源，与 Web 版 `config/tokyo23_area.json` 一致。
class Tokyo23AreaConfig {
  const Tokyo23AreaConfig({
    required this.id,
    required this.name,
    required this.center,
    required this.zoom,
    required this.boundingBox,
  });

  final String id;
  final String name;

  /// [lon, lat]
  final List<double> center;
  final double zoom;

  /// [west, south, east, north]
  final List<double> boundingBox;

  bool containsLonLat(double lon, double lat) {
    final west = boundingBox[0];
    final south = boundingBox[1];
    final east = boundingBox[2];
    final north = boundingBox[3];
    return lon >= west && lon <= east && lat >= south && lat <= north;
  }
}

/// 东京23区（重建后完整覆盖，2026-08-22 pipeline 产物）。
const tokyo23Area = Tokyo23AreaConfig(
  id: 'tokyo_23_wards',
  name: '東京23区',
  center: [139.758, 35.676],
  zoom: 10.4,
  boundingBox: [139.559, 35.528, 139.918, 35.818],
);
