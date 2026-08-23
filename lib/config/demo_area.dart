class DemoAreaConfig {
  const DemoAreaConfig({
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

/// 与 config/demo_area.json 相同的唯一坐标源。
const demoArea = DemoAreaConfig(
  id: 'temporary_demo_area',
  name: '皇居東側・丸の内・東京駅周辺',
  center: [139.7575, 35.683],
  zoom: 14.2,
  boundingBox: [139.744, 35.672, 139.771, 35.694],
);