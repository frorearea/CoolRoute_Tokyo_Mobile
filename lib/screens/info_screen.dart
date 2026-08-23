import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/tokyo23_area.dart';

const _dataSources = <(String, String)>[
  (
    'OpenStreetMap',
    'https://www.openstreetmap.org/',
  ),
  (
    '東京都「緑のオープンデータ（GISデータ）」',
    'https://catalog.data.metro.tokyo.lg.jp/dataset/t000008d2000000024',
  ),
  (
    '東京都水道局「Tokyowater Drinking Station」',
    'https://catalog.data.metro.tokyo.lg.jp/dataset/t000019d0000000003',
  ),
  (
    '国土交通省「Project PLATEAU」（建物3Dモデル）',
    'https://www.mlit.go.jp/plateau/',
  ),
];

/// 二级页面：应用说明（対象エリア・使用データ・計算方法・免責）。
class InfoScreen extends StatelessWidget {
  const InfoScreen({super.key});

  Future<void> _open(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && context.mounted) {
        _showError(context);
      }
    } catch (_) {
      if (context.mounted) _showError(context);
    }
  }

  void _showError(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('リンクを開けませんでした。')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'アプリについて',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _SectionCard(
            icon: Icons.map_outlined,
            title: '対象エリア',
            child: Text(
              '${tokyo23Area.name}（東京23区全域）を対象にしたデモ版です。'
              '表示される道路・環境データは東京都の公開データに基づきます。',
              style: theme.textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 12),
          _SectionCard(
            icon: Icons.storage_outlined,
            title: '使用データ',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final source in _dataSources)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: InkWell(
                      onTap: () => _open(context, source.$2),
                      borderRadius: BorderRadius.circular(4),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text.rich(
                          TextSpan(
                            text: source.$1,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.primary,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  '© OpenStreetMap contributors（地図データ・底図）',
                  style: theme.textTheme.labelSmall?.copyWith(color: theme.hintColor),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _SectionCard(
            icon: Icons.calculate_outlined,
            title: '計算方法',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '道路距離・緑地データ・給水スポットへの近さ・建物による推定日陰を用いて、'
                  '道路ごとのモデル上の暑さ曝露指標を計算し、徒歩距離とのバランスを考慮して'
                  '「最短」「バランス」「涼しさ優先」の3ルートを探索します。',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Text(
                  '「暑さ曝露スコア」は公開データに基づくモデル上の環境指標であり、'
                  '熱中症の発症確率や医学的リスクを予測するものではありません。'
                  '実際の環境・天候・体調によって状況は異なります。',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '本アプリは東京都民向けの暑さ対策ナビゲーションのデモ実装です。'
              '公式の行政サービスではありません。',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
