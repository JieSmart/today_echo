/// 页头/状态卡布局回归：页头「总结今天」按钮贴右缘、与日期同一行——防护
/// Wrap 折行后 spaceBetween 把按钮居中的旧 bug；状态卡麦克风按钮贴卡内
/// 右缘——防护 Flexible+Spacer 双 flex 对半分把按钮悬在卡片中间的旧 bug。
/// （均为 2026-10-15 截图反馈）
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/pages/today/today_page.dart';

import 'helpers.dart';

void main() {
  testWidgets('页头：总结按钮贴右缘且与日期同行（不折行居中）', (tester) async {
    setWindowSize(tester, const Size(759, 245));
    final backend = await onboardedBackend();
    await pumpPage(tester, const TodayPage(), backend.overrides);

    final date = find.textContaining('月').first;
    final button = find.byKey(const Key('summary-today'));
    expect(button, findsOneWidget);

    final dateRect = tester.getTopLeft(date);
    final buttonRect = tester.getTopRight(button);
    // 同一行：垂直中心差远小于行高（折行时按钮中心会下移一个行高以上）。
    expect((buttonRect.dy - dateRect.dy).abs(), lessThan(20));
    // 贴右缘：按钮右缘距内容区右缘 < 80（PagePadding 16 + 容差）。
    // 内容区限宽 720 居中，先取实际内容右缘而非窗口宽。
    final frame = find.byWidgetPredicate(
      (w) => w is ConstrainedBox && w.constraints.maxWidth == 720,
    );
    final contentRight = tester.getTopRight(frame).dx;
    final buttonRight = tester.getTopRight(button).dx;
    expect(contentRight - buttonRight, lessThan(80));
  });

  testWidgets('状态卡：麦克风按钮贴卡内右缘（不悬在中间）', (tester) async {
    setWindowSize(tester, const Size(759, 1200));
    final backend = await onboardedBackend();
    await pumpPage(tester, const TodayPage(), backend.overrides);

    final button = find.byKey(const Key('toggle-listening'));
    expect(button, findsOneWidget);

    // 卡片右缘 = 内容区右缘 - 卡内 Padding 20；按钮再留 20 内边距，
    // 正常贴右缘时按钮右缘距内容右缘 ≤ 40+ 容差；居中悬空时是数百。
    final frame = find.byWidgetPredicate(
      (w) => w is ConstrainedBox && w.constraints.maxWidth == 720,
    );
    final contentRight = tester.getTopRight(frame).dx;
    final buttonRight = tester.getTopRight(button).dx;
    expect(contentRight - buttonRight, lessThan(60));
  });
}
