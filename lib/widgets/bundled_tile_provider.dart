import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

/// 从 assets/ 读取拍平的离线瓦片（默认 assets/tiles/{z}_{x}_{y}.png，
/// 可指定前缀如 assets/tiles_heat）。
///
/// 说明：Flutter pubspec 的目录资产不递归包含子目录，因此瓦片以单层文件名打包。
/// 底图瓦片为 OpenStreetMap 贡献者数据，须保留 attribution。
class BundledTileProvider extends TileProvider {
  BundledTileProvider({super.headers, this.assetPrefix = 'assets/tiles'});

  final String assetPrefix;

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return AssetImage(
      '$assetPrefix/${coordinates.z}_${coordinates.x}_${coordinates.y}.png',
    );
  }
}