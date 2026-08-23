import 'package:flutter_test/flutter_test.dart';

import 'package:coolroute_tokyo_mobile/utils/formatters.dart';

void main() {
  group('formatDistance', () {
    test('小于 1 km 显示整数 m', () {
      expect(formatDistance(450), '450 m');
    });

    test('大于等于 1 km 显示紧凑 km', () {
      expect(formatDistance(1200), '1.2 km');
      expect(formatDistance(1500), '1.5 km');
      expect(formatDistance(25000), '25 km');
    });

    test('缺失或非法显示 —', () {
      expect(formatDistance(null), '—');
      expect(formatDistance(double.nan), '—');
      expect(formatDistance(-1), '—');
    });
  });

  group('formatWalkingTime', () {
    test('向上取整为分', () {
      expect(formatWalkingTime(60), '1分');
      expect(formatWalkingTime(90), '2分');
      expect(formatWalkingTime(10), '1分');
    });

    test('非法显示 —', () {
      expect(formatWalkingTime(null), '—');
    });
  });

  group('formatExtraWalkingTime', () {
    test('不足一分钟使用秒', () {
      expect(formatExtraWalkingTime(30), '+30秒');
      expect(formatExtraWalkingTime(-20), '−20秒');
    });

    test('一分钟以上使用分', () {
      expect(formatExtraWalkingTime(90), '+2分');
    });

    test('非法显示比較不可', () {
      expect(formatExtraWalkingTime(double.nan), '比較不可');
    });
  });

  group('formatScore', () {
    test('两位小数', () {
      expect(formatScore(0.35), '0.35');
      expect(formatScore(0.5), '0.50');
    });

    test('非法显示 —', () {
      expect(formatScore(null), '—');
    });
  });

  group('formatPercent', () {
    test('普通百分比', () {
      expect(formatPercent(16), '16%');
      expect(formatPercent(12.4), '12%');
    });

    test('带符号百分比', () {
      expect(formatPercent(-5, signed: true), '−5%');
      expect(formatPercent(5, signed: true), '+5%');
      expect(formatPercent(0, signed: true), '0%');
    });

    test('非法显示比較不可', () {
      expect(formatPercent(double.nan), '比較不可');
      expect(formatPercent(null), '比較不可');
    });
  });
}