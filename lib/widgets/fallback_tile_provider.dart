import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

/// 读取拍平离线瓦片，并在请求缩放超过已打包范围时回退到最近可用级别
/// （低级别瓦片放大渲染），保证放大地图不会因缺失瓦片而消失。
///
/// 底图与热暴露/阴影瓦片仅打包到 z15；当 map 缩放 round 到更高级别时，
/// 把请求映射到对应的 z15 瓦片。
/// [scenarioIndex] 非空时路径带场景前缀（如 `0_12_3635_1610.png`），
/// 用于多场景阴影瓦片（assets/tiles_shade/）。
class FallbackTileProvider extends TileProvider {
  FallbackTileProvider({
    super.headers,
    this.assetPrefix = 'assets/tiles',
    this.maxNativeZoom = 15,
    this.scenarioIndex,
  });

  final String assetPrefix;

  /// 实际已打包的最大瓦片级别。
  final int maxNativeZoom;

  /// 可选场景下标（阴影瓦片用）。
  final int? scenarioIndex;

  String _path(int z, int x, int y) {
    final prefix = scenarioIndex == null ? '' : '${scenarioIndex}_';
    return '$assetPrefix/$prefix${z}_${x}_$y.png';
  }

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    final z = coordinates.z;
    if (z <= maxNativeZoom) {
      return AssetImage(_path(z, coordinates.x, coordinates.y));
    }
    final diff = z - maxNativeZoom;
    return AssetImage(_path(maxNativeZoom, coordinates.x >> diff, coordinates.y >> diff));
  }
}
