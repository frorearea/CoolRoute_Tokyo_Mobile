import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../config/shade_config.dart';
import 'graph_loader.dart';

class ShadeSchemaError implements Exception {
  const ShadeSchemaError(this.message);
  final String message;

  @override
  String toString() => 'ShadeSchemaError: $message';
}

class ShadeLoadError implements Exception {
  const ShadeLoadError(this.message, [this.cause]);
  final String message;
  final Object? cause;

  @override
  String toString() => 'ShadeLoadError: $message';
}

/// 校验 shade payload 与已加载 Road Graph 的一致性；与 Web 版 `validateShadePayload` 语义一致。
Map<String, dynamic> validateShadePayload(Map<String, dynamic> payload, RoadGraph graph) {
  final metadata = payload['metadata'];
  if (metadata is! Map<String, dynamic>) {
    throw const ShadeSchemaError('Shade 数据缺少 metadata。');
  }
  if (metadata['schemaVersion'] != '1.0.0') {
    throw ShadeSchemaError('不支持的 Shade Schema：${metadata['schemaVersion'] ?? 'missing'}');
  }
  final scenarios = metadata['scenarios'];
  var scenariosMatch = scenarios is List && scenarios.length == shadeConfig.scenarios.length;
  if (scenariosMatch) {
    for (var index = 0; index < shadeConfig.scenarios.length; index++) {
      if (scenarios[index] != shadeConfig.scenarios[index]) {
        scenariosMatch = false;
        break;
      }
    }
  }
  if (!scenariosMatch) {
    throw const ShadeSchemaError('Shade 场景必须严格为 09:00、12:00、15:00。');
  }
  final graphVersion = graph.metadata['graphVersion'];
  if (metadata['roadGraphSchemaVersion'] != graphVersion) {
    throw const ShadeSchemaError('Shade 与 Road Graph Schema Version 不匹配。');
  }
  if (metadata['roadGraphGeneratedAt'] != graph.metadata['generatedAt']) {
    throw const ShadeSchemaError('Shade 与当前 Road Graph 数据快照不匹配。');
  }
  final edgeShadeScores = payload['edgeShadeScores'];
  if (edgeShadeScores is! Map<String, dynamic>) {
    throw const ShadeSchemaError('Shade 数据缺少 edgeShadeScores。');
  }
  if (metadata['edgeCount'] != graph.edges.length) {
    throw const ShadeSchemaError('Shade metadata Edge 数量不匹配。');
  }
  final graphIds = graph.edges.keys.toSet();
  final scoreIds = edgeShadeScores.keys.toSet();
  if (scoreIds.length != graphIds.length ||
      !scoreIds.containsAll(graphIds) ||
      !graphIds.containsAll(scoreIds)) {
    throw const ShadeSchemaError('Shade Edge ID 与 Road Graph 不一致。');
  }
  for (final entry in edgeShadeScores.entries) {
    final values = entry.value;
    if (values is! List ||
        values.length != shadeConfig.scenarios.length ||
        values.any((value) => value is! num || !value.isFinite || value < 0 || value > 1)) {
      throw ShadeSchemaError('Edge ${entry.key} 的 Shade Score 无效。');
    }
  }
  return payload;
}

typedef ShadeAssetReader = Future<String> Function(String path);

Future<String> _defaultShadeAssetReader(String path) => rootBundle.loadString(path);

/// 从 Flutter Asset Bundle 读取离线 shade 静态资源。
Future<Map<String, dynamic>> loadShadeData({
  ShadeAssetReader readAsset = _defaultShadeAssetReader,
  String url = 'assets/data/shade.json',
}) async {
  String source;
  try {
    source = await readAsset(url);
  } catch (error) {
    throw ShadeLoadError('无法连接 Shade 静态资源。', error);
  }
  try {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const ShadeLoadError('Shade 静态资源不是有效 JSON。');
    }
    return decoded;
  } on FormatException catch (error) {
    throw ShadeLoadError('Shade 静态资源不是有效 JSON。', error);
  }
}
