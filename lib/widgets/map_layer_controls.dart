import 'package:flutter/material.dart';

import '../config/presentation_config.dart';
import '../config/shade_config.dart';
import '../state/route_bundle_controller.dart';

/// 左上角的「地図表示」图层控制：默认收起为一个小按钮，展开后显示
/// 图层开关、日陰条件选择与地图图例（路线・暑さ曝露・日陰）。
class MapLayerControls extends StatefulWidget {
  const MapLayerControls({
    super.key,
    required this.heatVisible,
    required this.drinkingVisible,
    required this.shadeVisible,
    required this.shadeStatus,
    required this.shadeScenario,
    required this.onHeatChanged,
    required this.onDrinkingChanged,
    required this.onShadeChanged,
    required this.onShadeScenarioChanged,
  });

  final bool heatVisible;
  final bool drinkingVisible;
  final bool shadeVisible;
  final ShadeStatus shadeStatus;
  final String shadeScenario;
  final ValueChanged<bool> onHeatChanged;
  final ValueChanged<bool> onDrinkingChanged;
  final ValueChanged<bool> onShadeChanged;
  final ValueChanged<String> onShadeScenarioChanged;

  @override
  State<MapLayerControls> createState() => _MapLayerControlsState();
}

class _MapLayerControlsState extends State<MapLayerControls> {
  bool _expanded = false;

  void _toggle() => setState(() => _expanded = !_expanded);

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 12,
      left: 16,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topLeft,
        child: _expanded ? _buildPanel(context) : _buildCollapsedButton(context),
      ),
    );
  }

  Widget _buildCollapsedButton(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.white.withValues(alpha: 0.94),
      elevation: 2,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: _toggle,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.layers_outlined, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              Text(
                '地図表示',
                style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPanel(BuildContext context) {
    final theme = Theme.of(context);
    final shadeReady = widget.shadeStatus == ShadeStatus.ready;
    return Container(
      width: 232,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.layers_outlined, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '地図表示',
                  style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                onPressed: _toggle,
                icon: const Icon(Icons.close),
                iconSize: 18,
                tooltip: '地図表示レイヤーを閉じる',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 2),
          _LayerToggle(
            label: '暑さ曝露レイヤー',
            value: widget.heatVisible,
            onChanged: widget.onHeatChanged,
          ),
          const SizedBox(height: 2),
          _LayerToggle(
            label: shadeConfig.layerLabel,
            value: widget.shadeVisible,
            enabled: shadeReady,
            onChanged: widget.onShadeChanged,
          ),
          Padding(
            // 与上层开关的「文字」对齐（20 宽复选框 + 6 间距），而非复选框。
            padding: const EdgeInsets.only(top: 2, left: 26),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(shadeConfig.scenarioLabel, style: theme.textTheme.bodySmall),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: shadeReady ? widget.shadeScenario : null,
                  hint: const Text('—'),
                  items: [
                    for (final scenario in shadeConfig.scenarios)
                      DropdownMenuItem(value: scenario, child: Text(scenario)),
                  ],
                  onChanged: shadeReady
                      ? (value) {
                          if (value != null) widget.onShadeScenarioChanged(value);
                        }
                      : null,
                  isDense: true,
                  underline: const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          if (widget.shadeStatus == ShadeStatus.error)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '日陰データを利用できません',
                style: theme.textTheme.labelSmall?.copyWith(color: Colors.red.shade700),
              ),
            ),
          const SizedBox(height: 2),
          _LayerToggle(
            label: '給水スポット',
            value: widget.drinkingVisible,
            onChanged: widget.onDrinkingChanged,
          ),
          const SizedBox(height: 8),
          const Divider(height: 1),
          const SizedBox(height: 8),
          _LegendSection(
            heatVisible: widget.heatVisible,
            shadeVisible: widget.shadeVisible && shadeReady,
            shadeScenario: widget.shadeScenario,
          ),
        ],
      ),
    );
  }
}

class _LayerToggle extends StatelessWidget {
  const _LayerToggle({
    required this.label,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String label;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? () => onChanged(!value) : null,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: Checkbox(
                value: enabled ? value : false,
                onChanged: enabled ? (next) => onChanged(next ?? false) : null,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: enabled ? null : Theme.of(context).hintColor,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 地图图例：路线颜色、暑さ曝露渐变、推定日陰。
class _LegendSection extends StatelessWidget {
  const _LegendSection({
    required this.heatVisible,
    required this.shadeVisible,
    required this.shadeScenario,
  });

  final bool heatVisible;
  final bool shadeVisible;
  final String shadeScenario;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '凡例',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.hintColor,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        for (final mode in routeModes) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _LegendLine(presentation: routePresentation.byMode(mode)),
                const SizedBox(width: 8),
                Text(
                  routePresentation.byMode(mode).label,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
        if (heatVisible) ...[
          const SizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('低い', style: TextStyle(fontSize: 11)),
              const SizedBox(width: 6),
              Container(
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  gradient: LinearGradient(colors: [
                    exposureLayerPresentation.lowColor,
                    exposureLayerPresentation.middleColor,
                    exposureLayerPresentation.highColor,
                  ]),
                ),
              ),
              const SizedBox(width: 6),
              const Text('高い', style: TextStyle(fontSize: 11)),
            ],
          ),
        ],
        if (shadeVisible) ...[
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 28,
                height: 5,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: shadeLayerPresentation.color
                      .withValues(alpha: shadeLayerPresentation.maximumOpacity),
                ),
              ),
              const SizedBox(width: 8),
              Text('推定日陰 $shadeScenario', style: theme.textTheme.bodySmall),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Text(
          '© OpenStreetMap contributors',
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 10,
            color: theme.hintColor,
          ),
        ),
      ],
    );
  }
}

class _LegendLine extends StatelessWidget {
  const _LegendLine({required this.presentation});

  final RoutePresentation presentation;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 5,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        color: presentation.dash == null ? presentation.color : Colors.transparent,
      ),
      child: presentation.dash == null
          ? null
          : CustomPaint(
              painter: _DashPainter(color: presentation.color, dash: presentation.dash!),
            ),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter({required this.color, required this.dash});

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
  bool shouldRepaint(covariant _DashPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.dash != dash;
}
