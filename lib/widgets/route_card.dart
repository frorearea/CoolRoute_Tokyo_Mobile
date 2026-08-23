import 'package:flutter/material.dart';

import '../config/presentation_config.dart';
import '../routing/route_bundle.dart';
import '../utils/formatters.dart';

class RouteCard extends StatelessWidget {
  const RouteCard({
    super.key,
    required this.mode,
    required this.route,
    required this.selected,
    required this.onSelect,
    this.onDetails,
  });

  final String mode;
  final RouteResult? route;
  final bool selected;
  final VoidCallback onSelect;

  /// 打开该路线的详细指标二级页面。
  final VoidCallback? onDetails;

  @override
  Widget build(BuildContext context) {
    final presentation = routePresentation.byMode(mode);
    final metrics = route?.metrics;
    final theme = Theme.of(context);

    return Semantics(
      button: true,
      selected: selected,
      label: presentation.label,
      child: Material(
        color: selected ? theme.colorScheme.primaryContainer.withValues(alpha: 0.45) : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onSelect,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? presentation.color : theme.dividerColor,
                width: selected ? 2 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _Swatch(presentation: presentation),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        presentation.label,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (selected)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: presentation.color,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '選択中',
                          style: theme.textTheme.labelSmall?.copyWith(color: Colors.white),
                        ),
                      ),
                    if (route != null && onDetails != null) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        onPressed: onDetails,
                        icon: const Icon(Icons.chevron_right),
                        color: theme.hintColor,
                        tooltip: '${presentation.label}の詳細',
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                if (metrics != null)
                  Row(
                    children: [
                      Expanded(
                        child: _Metric(
                          label: '所要時間',
                          value: formatWalkingTime(metrics.walkingTimeSeconds),
                        ),
                      ),
                      Expanded(
                        child: _Metric(
                          label: '距離',
                          value: formatDistance(metrics.distanceMeters),
                        ),
                      ),
                      Expanded(
                        child: _Metric(
                          label: '平均暑さ曝露スコア',
                          value: formatScore(metrics.averageHeatExposure),
                        ),
                      ),
                    ],
                  )
                else
                  Text(
                    '地点を選択すると比較できます',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.presentation});

  final RoutePresentation presentation;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 8,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        color: presentation.dash == null ? presentation.color : Colors.transparent,
      ),
      child: presentation.dash == null
          ? null
          : CustomPaint(
              painter: _SwatchDashPainter(color: presentation.color, dash: presentation.dash!),
            ),
    );
  }
}

class _SwatchDashPainter extends CustomPainter {
  const _SwatchDashPainter({required this.color, required this.dash});

  final Color color;
  final List<double> dash;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height;
    final scale = size.width / dash.fold<double>(0, (sum, value) => sum + value);
    var offset = 0.0;
    var index = 0;
    // 只画一个缩放后的完整周期；浮点累积可能让 offset 略小于宽度，
    // 导致 while 循环多画一段超出容器、压到旁边文字的虚线。
    while (true) {
      final segment = dash[index] * scale;
      if (index.isEven) {
        final start = offset;
        final end = offset + segment > size.width ? size.width : offset + segment;
        if (end > start) {
          canvas.drawLine(
            Offset(start, size.height / 2),
            Offset(end, size.height / 2),
            paint,
          );
        }
      }
      offset += segment;
      index = (index + 1) % dash.length;
      if (index == 0) break;
    }
  }

  @override
  bool shouldRepaint(covariant _SwatchDashPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.dash != dash;
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(color: theme.hintColor),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}