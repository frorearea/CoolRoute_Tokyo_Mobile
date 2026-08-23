import 'package:flutter/material.dart';

import '../routing/selection_machine.dart';
import '../screens/route_details_screen.dart';
import '../state/route_controller.dart';
import 'route_card.dart';

/// 底部面板展开区：按「出発地・目的地」「ルート比較」分区组织，
/// 详细指标通过二级页面（RouteDetailsScreen）查看，保持面板简洁。
class RouteControls extends StatelessWidget {
  const RouteControls({super.key, required this.controller});

  final RouteController controller;

  String _pointStatus(SnappedPoint? point) => point == null ? '未選択' : '選択済み';

  void _openDetails(BuildContext context, String mode) {
    final route = controller.route;
    if (route == null) return;
    final metrics = route.routes[mode]?.metrics;
    if (metrics == null) return;
    controller.selectMode(mode);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RouteDetailsScreen(
          mode: mode,
          metrics: metrics,
          comparison: route.comparisons[mode],
          shadeAwareComparison: route.shadeAwareComparisons?[mode],
          shadeScenario: metrics.shadeScenario,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final error = controller.error;
        final isReady = controller.isRouteReady;
        final route = controller.route;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionHeader(
              icon: Icons.place_outlined,
              title: '出発地・目的地',
            ),
            const SizedBox(height: 8),
            _LocationSummary(
              startStatus: _pointStatus(controller.start),
              destinationStatus: _pointStatus(controller.destination),
            ),
            const SizedBox(height: 8),
            Text(
              controller.prompt,
              key: const ValueKey('selection-prompt'),
              style: theme.textTheme.bodyMedium,
            ),
            if (error != null) ...[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    error,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ),
            ],
            if (controller.routingEnvironmentStatus == 'base-only') ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '日陰データを利用できないため、緑・給水のみで計算しています',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            const _SectionHeader(
              icon: Icons.route_outlined,
              title: 'ルート比較',
              trailing: 'タップで選択・詳細を表示',
            ),
            const SizedBox(height: 8),
            for (final mode in const ['fastest', 'balanced', 'coolest'])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: RouteCard(
                  mode: mode,
                  route: route?.routes[mode],
                  selected: controller.selectedMode == mode,
                  onSelect: () => controller.selectMode(mode),
                  onDetails: () => _openDetails(context, mode),
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: isReady && controller.graphStatus == GraphStatus.ready
                        ? controller.recalculate
                        : null,
                    icon: const Icon(Icons.refresh),
                    label: const Text('ルートを再計算'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: isReady ? controller.selectStart : null,
                    icon: const Icon(Icons.trip_origin, size: 18),
                    label: const Text('出発地を変更'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: isReady ? controller.selectDestination : null,
                    icon: const Icon(Icons.place_outlined, size: 18),
                    label: const Text('目的地を変更'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton.icon(
                onPressed: controller.reset,
                icon: const Icon(Icons.restart_alt, size: 18),
                label: const Text('リセット'),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.icon, required this.title, this.trailing});

  final IconData icon;
  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: theme.colorScheme.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 6),
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        if (trailing != null) ...[
          const Spacer(),
          Text(
            trailing!,
            style: theme.textTheme.labelSmall?.copyWith(color: theme.hintColor),
          ),
        ],
      ],
    );
  }
}

class _LocationSummary extends StatelessWidget {
  const _LocationSummary({
    required this.startStatus,
    required this.destinationStatus,
  });

  final String startStatus;
  final String destinationStatus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const _StatusDot(color: Color(0xFF13795B)),
              const SizedBox(width: 10),
              Text('出発地', style: theme.textTheme.bodyMedium),
              const Spacer(),
              Text(
                startStatus,
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const _StatusDot(color: Color(0xFFC2413B)),
              const SizedBox(width: 10),
              Text('目的地', style: theme.textTheme.bodyMedium),
              const Spacer(),
              Text(
                destinationStatus,
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
