import 'dart:typed_data';

/// Tokyo23 紧凑二进制图（与 Web 版 CRGR v1 格式一致）。
///
/// 布局（全部 little-endian）：
/// ```
/// Header 24B: magic u32='CRGR' | version u32=1 | nodeCount u32 |
///             edgeCount u32 | pointCount u32 | scenarioCount u32
/// Nodes   nodeCount*8B:  lonQ i32 (×1e7) | latQ i32 (×1e7)
/// Edges   edgeCount*20B: source i32 | target i32 | length f32 |
///             green f32 | water f32
/// GeoOffs (edgeCount+1)*4B: u32 geometry 起点偏移
/// Geometry pointCount*8B: lonQ i32 | latQ i32
/// Shade   edgeCount*scenarioCount*4B: f32（scenarioCount==0 时无此段）
/// ```
///
/// 全部数据用 TypedData 保存，避免 40 万节点 / 120 万边产生 Dart 对象开销。
class Tokyo23Graph {
  Tokyo23Graph({
    required this.nodeCount,
    required this.edgeCount,
    required this.pointCount,
    required this.scenarioCount,
    required this.nodeLon,
    required this.nodeLat,
    required this.edgeSource,
    required this.edgeTarget,
    required this.edgeLength,
    required this.edgeGreen,
    required this.edgeWater,
    required this.geometryOffset,
    required this.geomLon,
    required this.geomLat,
    required this.shade,
    required this._csrOffset,
    required this._csrEdges,
  });

  final int nodeCount;
  final int edgeCount;
  final int pointCount;
  final int scenarioCount;

  final Float64List nodeLon;
  final Float64List nodeLat;
  final Int32List edgeSource;
  final Int32List edgeTarget;
  final Float32List edgeLength;
  final Float32List edgeGreen;
  final Float32List edgeWater;
  final Uint32List geometryOffset;
  final Float64List geomLon;
  final Float64List geomLat;

  /// edgeCount × scenarioCount；scenarioCount==0 时为 null。
  final Float32List? shade;

  /// CSR 邻接表（按 source 节点聚合的出边）。
  final Uint32List _csrOffset;
  final Uint32List _csrEdges;

  /// 节点 index 的相邻出边（[from, to) 区间为 _csrOffset[i].._csrOffset[i+1]）。
  int outgoingStart(int nodeIndex) => _csrOffset[nodeIndex];
  int outgoingEnd(int nodeIndex) => _csrOffset[nodeIndex + 1];
  int outgoingEdgeAt(int position) => _csrEdges[position];

  double nodeLatitude(int nodeIndex) => nodeLat[nodeIndex];
  double nodeLongitude(int nodeIndex) => nodeLon[nodeIndex];

  /// 边 index 的 geometry 点列表（[[lon, lat], ...]，首尾对应 source → target）。
  List<List<double>> edgeGeometry(int edgeIndex) {
    final start = geometryOffset[edgeIndex];
    final end = geometryOffset[edgeIndex + 1];
    final points = <List<double>>[];
    for (var i = start; i < end; i++) {
      points.add(<double>[geomLon[i], geomLat[i]]);
    }
    return points;
  }

  /// 阴影评分（scenario 为 '09:00'/'12:00'/'15:00' 的下标）；无阴影数据返回 null。
  double? shadeScore(int edgeIndex, int scenarioIndex) {
    final values = shade;
    if (values == null) return null;
    return values[edgeIndex * scenarioCount + scenarioIndex];
  }

  double edgeHeatExposure(int edgeIndex,
      {required double greenWeight, required double waterWeight}) {
    return greenWeight * (1 - edgeGreen[edgeIndex]) +
        waterWeight * edgeWater[edgeIndex];
  }
}

/// 解析 CRGR v1 二进制图并构建 CSR 邻接表。应在后台 isolate 中调用。
Tokyo23Graph parseTokyo23Binary(Uint8List bytes) {
  final view = ByteData.sublistView(bytes);
  var offset = 0;

  int readU32() {
    final v = view.getUint32(offset, Endian.little);
    offset += 4;
    return v;
  }

  int readI32() {
    final v = view.getInt32(offset, Endian.little);
    offset += 4;
    return v;
  }

  double readF32() {
    final v = view.getFloat32(offset, Endian.little);
    offset += 4;
    return v;
  }

  final magic = readU32();
  if (magic != 0x52434752) {
    throw FormatException('不是有效的 CoolRoute 二进制图（magic 不匹配）。');
  }
  final version = readU32();
  if (version != 1) {
    throw FormatException('不支持的二进制图版本：$version');
  }
  final nodeCount = readU32();
  final edgeCount = readU32();
  final pointCount = readU32();
  final scenarioCount = readU32();

  const coordinateScale = 1e7;

  final nodeLon = Float64List(nodeCount);
  final nodeLat = Float64List(nodeCount);
  for (var i = 0; i < nodeCount; i++) {
    nodeLon[i] = readI32() / coordinateScale;
    nodeLat[i] = readI32() / coordinateScale;
  }

  final edgeSource = Int32List(edgeCount);
  final edgeTarget = Int32List(edgeCount);
  final edgeLength = Float32List(edgeCount);
  final edgeGreen = Float32List(edgeCount);
  final edgeWater = Float32List(edgeCount);
  for (var i = 0; i < edgeCount; i++) {
    edgeSource[i] = readI32();
    edgeTarget[i] = readI32();
    edgeLength[i] = readF32();
    edgeGreen[i] = readF32();
    edgeWater[i] = readF32();
  }

  final geometryOffset = Uint32List(edgeCount + 1);
  for (var i = 0; i <= edgeCount; i++) {
    geometryOffset[i] = readU32();
  }

  final geomLon = Float64List(pointCount);
  final geomLat = Float64List(pointCount);
  for (var i = 0; i < pointCount; i++) {
    geomLon[i] = readI32() / coordinateScale;
    geomLat[i] = readI32() / coordinateScale;
  }

  final shadeCount = edgeCount * scenarioCount;
  final Float32List? shade =
      shadeCount > 0 ? Float32List(shadeCount) : null;
  for (var i = 0; i < shadeCount; i++) {
    shade![i] = readF32();
  }

  final expectedSize = 24 +
      nodeCount * 8 +
      edgeCount * 20 +
      (edgeCount + 1) * 4 +
      pointCount * 8 +
      shadeCount * 4;
  if (offset != expectedSize || offset != bytes.lengthInBytes) {
    throw FormatException('二进制图大小与头部声明不一致。');
  }

  // CSR 邻接表：按 source 聚合出边。
  final degree = Uint32List(nodeCount + 1);
  for (var i = 0; i < edgeCount; i++) {
    degree[edgeSource[i] + 1] += 1;
  }
  for (var i = 0; i < nodeCount; i++) {
    degree[i + 1] += degree[i];
  }
  final csrOffset = degree;
  final csrEdges = Uint32List(edgeCount);
  final cursor = Uint32List(nodeCount);
  for (var i = 0; i < edgeCount; i++) {
    final source = edgeSource[i];
    csrEdges[degree[source] + cursor[source]] = i;
    cursor[source] += 1;
  }

  return Tokyo23Graph(
    nodeCount: nodeCount,
    edgeCount: edgeCount,
    pointCount: pointCount,
    scenarioCount: scenarioCount,
    nodeLon: nodeLon,
    nodeLat: nodeLat,
    edgeSource: edgeSource,
    edgeTarget: edgeTarget,
    edgeLength: edgeLength,
    edgeGreen: edgeGreen,
    edgeWater: edgeWater,
    geometryOffset: geometryOffset,
    geomLon: geomLon,
    geomLat: geomLat,
    shade: shade,
    csrOffset: csrOffset,
    csrEdges: csrEdges,
  );
}
