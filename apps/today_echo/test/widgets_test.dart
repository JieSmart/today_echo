/// 界面小部件的单测：format.dart 格式化函数与 TriageBadge 四态文案。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/l10n/app_ui_localizations.dart';
import 'package:today_echo/ui/theme/theme.dart';
import 'package:today_echo/ui/widgets/format.dart';
import 'package:today_echo/ui/widgets/triage_badge.dart';

/// l10n + Prism 主题壳（TriageBadge 是 Prism Chip，需要 PrismApp）。
Widget _l10nWrap(Widget child) => prism.PrismApp(
  locale: const Locale('zh'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    AppUiLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ],
  theme: EchoPrismTheme.light(),
  darkTheme: EchoPrismTheme.dark(),
  home: Center(child: child),
);

void main() {
  setUpAll(initializeDateFormatting);

  group('formatDuration', () {
    test('m:ss 秒补零', () {
      expect(formatDuration(const Duration(seconds: 5)), '0:05');
      expect(formatDuration(const Duration(minutes: 2, seconds: 5)), '2:05');
    });

    test('整分钟', () {
      expect(formatDuration(const Duration(minutes: 3)), '3:00');
      expect(formatDuration(Duration.zero), '0:00');
    });

    test('超过 1 小时走 h:mm:ss（分钟也补零）', () {
      expect(formatDuration(const Duration(hours: 1)), '1:00:00');
      expect(formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
      expect(formatDuration(const Duration(hours: 2, minutes: 59, seconds: 59)), '2:59:59');
    });

    test('负时长取绝对值', () {
      expect(formatDuration(const Duration(seconds: -5)), '0:05');
      expect(formatDuration(const Duration(minutes: -1, seconds: -30)), '1:30');
    });
  });

  group('formatClock / formatDate 跟随 locale', () {
    test('中文：HH:mm 与 M月d日 EEE（含星期）', () {
      final t = DateTime(2026, 10, 12, 9, 5);
      expect(formatClock(t, locale: 'zh'), '09:05');
      // 2026-10-12 是周一；zh 的 MMMEd 形如「10月12日周一」。
      final formatted = formatDate(DateTime(2026, 10, 12), locale: 'zh');
      expect(formatted, contains('10月12日'));
      expect(formatted, contains('周一'));
    });

    test('英文 locale 产出英文格式（不混排）', () {
      final t = DateTime(2026, 10, 12, 9, 5);
      expect(formatClock(t, locale: 'en'), '09:05');
      expect(
        formatDate(DateTime(2026, 10, 12), locale: 'en'),
        DateFormat.MMMEd('en').format(DateTime(2026, 10, 12)),
      );
    });
  });

  group('TriageBadge 四态', () {
    testWidgets('四种状态渲染对应中文文案', (tester) async {
      await tester.pumpWidget(
        _l10nWrap(
          const Column(
            children: [
              TriageBadge(status: TriageStatus.processing),
              TriageBadge(status: TriageStatus.pending),
              TriageBadge(status: TriageStatus.confirmed),
              TriageBadge(status: TriageStatus.rejected),
            ],
          ),
        ),
      );

      expect(find.text('处理中'), findsOneWidget);
      expect(find.text('待确认'), findsOneWidget);
      expect(find.text('已确认 · 正事'), findsOneWidget);
      expect(find.text('最近删除'), findsOneWidget);
    });

    testWidgets('small 变体渲染同文案（更紧凑）', (tester) async {
      await tester.pumpWidget(
        _l10nWrap(const TriageBadge(status: TriageStatus.pending, small: true)),
      );
      expect(find.text('待确认'), findsOneWidget);
    });

    testWidgets('Semantics label 可被辅助技术读到', (tester) async {
      await tester.pumpWidget(_l10nWrap(const TriageBadge(status: TriageStatus.confirmed)));
      // 默认测试管线不构建语义树，直接找带 label 的 Semantics widget。
      final labels = find
          .byType(Semantics)
          .evaluate()
          .map((e) => (e.widget as Semantics).properties.label)
          .whereType<String>()
          .toList();
      expect(labels, contains('已确认 · 正事'));
    });
  });
}
