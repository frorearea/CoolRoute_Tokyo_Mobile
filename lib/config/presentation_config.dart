import 'dart:ui';

class RoutePresentation {
  const RoutePresentation({
    required this.label,
    required this.shortLabel,
    required this.color,
    required this.dash,
    required this.backgroundWidth,
    required this.backgroundOpacity,
    required this.selectedWidth,
    required this.selectedOpacity,
  });

  final String label;
  final String shortLabel;
  final Color color;

  /// null 表示实线；否则为 [gap, gap] 的 dash 间隔。
  final List<double>? dash;
  final double backgroundWidth;
  final double backgroundOpacity;
  final double selectedWidth;
  final double selectedOpacity;
}

class RoutePresentationConfig {
  const RoutePresentationConfig({
    required this.fastest,
    required this.balanced,
    required this.coolest,
  });

  final RoutePresentation fastest;
  final RoutePresentation balanced;
  final RoutePresentation coolest;

  RoutePresentation byMode(String mode) {
    switch (mode) {
      case 'fastest':
        return fastest;
      case 'balanced':
        return balanced;
      case 'coolest':
        return coolest;
      default:
        throw ArgumentError('未知 Routing Mode：$mode');
    }
  }
}

const routePresentation = RoutePresentationConfig(
  fastest: RoutePresentation(
    label: '最短ルート',
    shortLabel: '最短',
    color: Color(0xFF1769AA),
    dash: null,
    backgroundWidth: 4,
    backgroundOpacity: 0.48,
    selectedWidth: 8,
    selectedOpacity: 0.96,
  ),
  balanced: RoutePresentation(
    label: 'バランスルート',
    shortLabel: 'バランス',
    color: Color(0xFFD97706),
    dash: [8, 6],
    backgroundWidth: 4.5,
    backgroundOpacity: 0.5,
    selectedWidth: 8.5,
    selectedOpacity: 0.96,
  ),
  coolest: RoutePresentation(
    label: '涼しさ優先ルート',
    shortLabel: '涼しさ優先',
    color: Color(0xFF6D4CC7),
    dash: [14, 7],
    backgroundWidth: 5,
    backgroundOpacity: 0.5,
    selectedWidth: 9,
    selectedOpacity: 0.96,
  ),
);

const routeModes = <String>['fastest', 'balanced', 'coolest'];

class ExposureLayerPresentation {
  const ExposureLayerPresentation({
    required this.opacity,
    required this.width,
    required this.lowColor,
    required this.middleColor,
    required this.highColor,
  });

  final double opacity;
  final double width;
  final Color lowColor;
  final Color middleColor;
  final Color highColor;
}

const exposureLayerPresentation = ExposureLayerPresentation(
  opacity: 0.38,
  width: 2.25,
  lowColor: Color(0xFF2A9D8F),
  middleColor: Color(0xFFF4A261),
  highColor: Color(0xFFC44536),
);

/// 与 Web 版 line-color interpolate 停止点一致：0 → low，0.7 → middle，1 → high。
Color heatExposureColor(double value) {
  const stops = 0.7;
  final clamped = value.clamp(0.0, 1.0);
  final low = exposureLayerPresentation.lowColor;
  final middle = exposureLayerPresentation.middleColor;
  final high = exposureLayerPresentation.highColor;
  if (clamped <= stops) {
    return Color.lerp(low, middle, clamped / stops)!;
  }
  return Color.lerp(middle, high, (clamped - stops) / (1 - stops))!;
}

const startMarkerColor = Color(0xFF13795B);
const destinationMarkerColor = Color(0xFFC2413B);
const drinkingStationColor = Color(0xFF0B7285);

class ShadeLayerPresentation {
  const ShadeLayerPresentation({
    required this.color,
    required this.width,
    required this.minimumOpacity,
    required this.maximumOpacity,
  });

  final Color color;
  final double width;
  final double minimumOpacity;
  final double maximumOpacity;
}

const shadeLayerPresentation = ShadeLayerPresentation(
  color: Color(0xFF334E5C),
  width: 5,
  minimumOpacity: 0.08,
  maximumOpacity: 0.58,
);