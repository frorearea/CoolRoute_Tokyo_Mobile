import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;

import 'tokyo23_graph.dart';

class Tokyo23LoadError implements Exception {
  const Tokyo23LoadError(this.message);
  final String message;

  @override
  String toString() => 'Tokyo23LoadError: $message';
}

typedef Tokyo23AssetReader = Future<ByteData> Function(String path);

Future<ByteData> _defaultAssetReader(String path) => rootBundle.load(path);

/// 从 assets 加载 Tokyo23 二进制图（支持 .gz），在后台 isolate 中完成
/// gzip 解压与解析，避免阻塞 UI 线程。
Future<Tokyo23Graph> loadTokyo23Graph({
  Tokyo23AssetReader readAsset = _defaultAssetReader,
  String url = 'assets/data/graph_tokyo23.bin.gz',
}) async {
  final ByteData source;
  try {
    source = await readAsset(url);
  } catch (error) {
    throw Tokyo23LoadError('无法读取 Tokyo23 路网资源：$url');
  }

  final input = source.buffer.asUint8List(source.offsetInBytes, source.lengthInBytes);
  try {
    // 解压与解析都在 isolate 中执行；传入 gz 字节，返回解析后的图。
    return await Isolate.run(() {
      final bytes = url.endsWith('.gz') ? Uint8List.fromList(gzip.decode(input)) : input;
      return parseTokyo23Binary(bytes);
    });
  } catch (error) {
    if (error is Tokyo23LoadError) rethrow;
    throw Tokyo23LoadError('Tokyo23 二进制图解析失败。');
  }
}
