import 'package:flutter/material.dart';

import '../config/presentation_config.dart';
import '../routing/route_comparison.dart';
import '../routing/route_metrics.dart';
import '../utils/formatters.dart';

String _tradeoffText(RouteComparison? comparison) {
  final reduction = comparison?.modelledExposureLoadReductionPercent;
  if (reduction == null || !reduction.isFinite) return '比較不可';
  if (reduction <= 0) return '最短ルートとの差を確認してください。';
  final extraTime = formatExtraWalkingTime((comparison?.extraWalkingMinutes ?? 0) * 60)
      .replaceFirst(RegExp(r'^\+'), '');
  return '$extraTime多く歩くことで、モデル上の累積暑さ曝露を${formatPercent(reduction)}低減';
}

String _shadeTradeoffText(ShadeAwareRouteComparison? comparison) {
  final reduction = comparison?.shadeAwareLoadReductionPercent;
  if (reduction == null || !reduction.isFinite) return '比較不可';
  if (reduction <= 0) return '日陰を考慮しても最短ルートとの差は確認できません。';
  return '日陰反映後でも累積暑さ曝露を${formatPercent(reduction)}低減';
}

String _percentText(num? value) {
  if (value == null || !value.isFinite) return '比較不可';
  return formatPercent(value, signed: true);
}

/// 二级页面：某条路线的详细指标、与最短路线的比较（含日陰反映）。
class RouteDetailsScreen extends StatelessWidget {
  const RouteDetailsScreen({
    super.key,
    required this.mode,
    required this.metrics,
    this.comparison,
    this.shadeAwareComparison,
    this.shadeScenario,
  });

  final String mode;
  final RouteMetrics metrics;
  final RouteComparison? comparison;
  final ShadeAwareRouteComparison? shadeAwareComparison;
  final String? shadeScenario;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final presentation = routePresentation.byMode(mode);
    final isFastest = mode == 'fastest';

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ルート詳細', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            Text(
              presentation.label,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _SectionTitle(icon: Icons.speed_outlined, title: '基本指標'),
          const SizedBox(height: 8),
          _MetricCard(
            rows: [
              ('所要時間', formatWalkingTime(metrics.walkingTimeSeconds)),
              ('距離', formatDistance(metrics.distanceMeters)),
              ('平均暑さ曝露スコア', formatScore(metrics.averageHeatExposure)),
              (
                'モデル上の累積暑さ曝露',
                metrics.modelledExposureLoad.isFinite
                    ? metrics.modelledExposureLoad.toStringAsFixed(1)
                    : '—',
              ),
              ('緑の多さ', formatScore(metrics.greenIndicator)),
              ('給水スポットへのアクセス', formatScore(metrics.waterAccessIndicator)),
            ],
          ),
          if (metrics.shadeScenario != null) ...[
            const SizedBox(height: 16),
            _SectionTitle(icon: Icons.filter_hdr_outlined, title: '日陰（建物による推定）'),
            const SizedBox(height: 8),
            _MetricCard(
              rows: [
                ('日陰条件', metrics.shadeScenario!),
                ('平均建物日陰スコア', formatScore(metrics.averageBuildingShadeScore)),
                ('日陰反映後の暑さ曝露スコア', formatScore(metrics.shadeAwareAverageHeatExposure)),
                (
                  '日陰反映後の累積曝露',
                  (metrics.shadeAwareExposureLoad?.isFinite ?? false)
                      ? metrics.shadeAwareExposureLoad!.toStringAsFixed(1)
                      : '—',
                ),
                (
                  '日陰なし距離',
                  (metrics.modelledUnshadedDistance?.isFinite ?? false)
                      ? formatDistance(metrics.modelledUnshadedDistance)
                      : '—',
                ),
              ],
            ),
          ],
          if (!isFastest) ...[
            const SizedBox(height: 16),
            _SectionTitle(icon: Icons.compare_arrows_outlined, title: '最短ルートとの比較'),
            const SizedBox(height: 8),
            _ComparisonCard(
              headline: _tradeoffText(comparison),
              lines: [
                (
                  '平均暑さ曝露スコア',
                  _percentText(comparison?.averageHeatExposureReductionPercent),
                ),
                (
                  '追加距離',
                  formatDistance(comparison?.extraDistanceMeters),
                ),
                (
                  '追加時間',
                  formatExtraWalkingTime((comparison?.extraWalkingMinutes ?? 0) * 60),
                ),
              ],
            ),
            if (shadeAwareComparison != null && metrics.shadeScenario != null) ...[
              const SizedBox(height: 8),
              _ComparisonCard(
                highlighted: true,
                headline: _shadeTradeoffText(shadeAwareComparison),
                lines: [
                  (
                    '日陰反映後の平均曝露',
                    _percentText(shadeAwareComparison?.shadeAwareExposureReductionPercent),
                  ),
                  (
                    '日陰反映後の累積曝露',
                    _percentText(shadeAwareComparison?.shadeAwareLoadReductionPercent),
                  ),
                ],
              ),
            ],
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'すべての指標は公開データに基づくモデル上の推定値です。'
              '熱中症の発症確率や医学的リスクを予測するものではなく、'
              '実際の環境・天候・体調によって状況は異なります。',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 6),
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: rows.map((row) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(row.$1, style: theme.textTheme.bodySmall),
                ),
                const SizedBox(width: 12),
                Text(
                  row.$2,
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          );
        }).toList(growable: false),
      ),
    );
  }
}

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({
    required this.headline,
    required this.lines,
    this.highlighted = false,
  });

  final String headline;
  final List<(String, String)> lines;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: highlighted
            ? theme.colorScheme.secondaryContainer.withValues(alpha: 0.5)
            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            headline,
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(child: Text(line.$1, style: theme.textTheme.bodySmall)),
                  Text(
                    line.$2,
                    style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
