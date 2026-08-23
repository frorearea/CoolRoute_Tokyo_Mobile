import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

class DrinkingStation {
  const DrinkingStation({
    required this.lon,
    required this.lat,
    required this.name,
    required this.address,
    required this.location,
    required this.type,
  });

  final double lon;
  final double lat;
  final String name;
  final String address;
  final String? location;
  final String? type;
}

class DrinkingStationLoadError implements Exception {
  const DrinkingStationLoadError(this.message);
  final String message;

  @override
  String toString() => 'DrinkingStationLoadError: $message';
}

Future<List<DrinkingStation>> loadDrinkingStations({
  Future<String> Function(String path)? readAsset,
  String url = 'assets/data/drinking_stations_tokyo23.geojson',
}) async {
  final reader = readAsset ?? rootBundle.loadString;
  final String source;
  try {
    source = await reader(url);
  } catch (error) {
    throw DrinkingStationLoadError('給水スポットの読み込みに失敗しました。', );
  }

  final Object? decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException {
    throw const DrinkingStationLoadError('給水スポットは有効な GeoJSON ではありません。');
  }
  if (decoded is! Map<String, dynamic> || decoded['type'] != 'FeatureCollection') {
    throw const DrinkingStationLoadError('給水スポットは有効な GeoJSON ではありません。');
  }
  final features = decoded['features'];
  if (features is! List) {
    throw const DrinkingStationLoadError('給水スポットは有効な GeoJSON ではありません。');
  }

  final stations = <DrinkingStation>[];
  for (final raw in features) {
    if (raw is! Map<String, dynamic>) continue;
    final geometry = raw['geometry'];
    final properties = raw['properties'];
    if (geometry is! Map<String, dynamic> || properties is! Map<String, dynamic>) continue;
    final coordinates = geometry['coordinates'];
    if (coordinates is! List || coordinates.length < 2) continue;
    final lon = coordinates[0];
    final lat = coordinates[1];
    if (lon is! num || lat is! num || !lon.isFinite || !lat.isFinite) continue;
    stations.add(DrinkingStation(
      lon: lon.toDouble(),
      lat: lat.toDouble(),
      name: properties['name']?.toString() ?? '',
      address: properties['address']?.toString() ?? '',
      location: properties['location']?.toString(),
      type: properties['type']?.toString(),
    ));
  }
  return stations;
}