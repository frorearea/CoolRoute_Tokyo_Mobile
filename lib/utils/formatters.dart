const _comparisonUnavailable = '比較不可';

String formatDistance(num? distanceMeters) {
  if (distanceMeters is! num || !distanceMeters.isFinite || distanceMeters < 0) return '—';
  if (distanceMeters < 1000) return '${distanceMeters.round()} m';
  final kilometers = distanceMeters / 1000;
  final text = kilometers >= 10 ? kilometers.toStringAsFixed(1) : kilometers.toStringAsFixed(2);
  return '${text.replaceAll(RegExp(r'\.0+$|(?<=\.[0-9])0$'), '')} km';
}

String formatWalkingTime(num? seconds) {
  if (seconds is! num || !seconds.isFinite || seconds < 0) return '—';
  return '${(seconds / 60).ceil()}分';
}

String formatExtraWalkingTime(num? seconds) {
  if (seconds is! num || !seconds.isFinite) return _comparisonUnavailable;
  final sign = seconds < 0 ? '−' : '+';
  final absoluteSeconds = seconds.abs();
  if (absoluteSeconds < 60) return '$sign${absoluteSeconds.round()}秒';
  return '$sign${(absoluteSeconds / 60).ceil()}分';
}

String formatScore(num? value) {
  if (value is! num || !value.isFinite) return '—';
  return value.toStringAsFixed(2);
}

String formatPercent(num? value, {bool signed = false}) {
  if (value is! num || !value.isFinite) return _comparisonUnavailable;
  final rounded = value.abs().round();
  if (!signed) return '${value.round()}%';
  final sign = value > 0 ? '+' : value < 0 ? '−' : '';
  return '$sign$rounded%';
}