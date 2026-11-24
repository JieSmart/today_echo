/// 主题测试（环 3a + 环 13 清零 + 2026-11-24 主色换蓝）：Prism 主题
/// （蓝 seed、tinted、暖纸/夜墨底）与语义色 token 的迁入（UI.md §3 迁移表、
/// 拍板 3 + 拍板 2026-11-24）。混排期 Material 主题桥已删（环 13），不再有
/// EchoPalette/EchoTheme/buildMaterialBridgeTheme。
library;

import 'dart:math' show pow;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/today/calendar_panel.dart';
import 'package:today_echo/ui/pages/today/recording_status_card.dart';
import 'package:today_echo/ui/pages/today/today_page.dart';
import 'package:today_echo/ui/theme/theme.dart';

import 'helpers.dart';

void main() {
  test('Prism 主题：亮色暖纸底 / 暗色夜墨底，brightness 正确', () {
    final light = EchoPrismTheme.light();
    final dark = EchoPrismTheme.dark();
    expect(light.colorScheme.brightness, Brightness.light);
    expect(dark.colorScheme.brightness, Brightness.dark);
    expect(light.scaffoldBackgroundColor, EchoColors.paper);
    expect(dark.scaffoldBackgroundColor, EchoColors.night);
  });

  test('蓝 seed（2026-11-24 拍板 0xFF3B82F6）：主色落在蓝色区间（不是绿、也不是旧琥珀）', () {
    for (final theme in [EchoPrismTheme.light(), EchoPrismTheme.dark()]) {
      final hsl = HSLColor.fromColor(theme.colorScheme.primary);
      // 蓝：色相 200–240（0xFF3B82F6 HSL 217，暗色档 458AFE 217.6）；
      // 明确排除琥珀（30–50）与绿（60–180）。
      expect(hsl.hue, inInclusiveRange(200, 240), reason: '主色应落在蓝色区间');
    }
  });

  test('蓝亮色文本档 recordingInk：对暖纸底 ≥4.5:1（AA）', () {
    double lum(Color c) {
      double l(double v) => v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();
      return 0.2126 * l(c.r) + 0.7152 * l(c.g) + 0.0722 * l(c.b);
    }

    final ink = lum(EchoColors.recordingInk);
    final paper = lum(EchoColors.paper);
    final ratio = (ink > paper ? ink : paper) / (ink > paper ? paper : ink);
    expect(ratio, greaterThanOrEqualTo(4.5), reason: '亮色下蓝文本须达 AA（UI.md §6 口径）');
  });

  test('蓝 seed 精确色：亮色 primary 即种子本色 0xFF3B82F6，暗色 primary 0xFF458AFE', () {
    // tinted 的 tone clamp 35–60 对亮色种子原样返回（prism_ui color.dart
    // `_accent`），不做对比度适配——蓝文本对比度由消费点显式走 Ink 档
    // 保证（UI.md §2.4#6 / §3.1）；暗色在种子基础上抬 3 tone。
    expect(EchoPrismTheme.light().colorScheme.primary, const Color(0xFF3B82F6));
    expect(EchoPrismTheme.dark().colorScheme.primary, const Color(0xFF458AFE));
  });

  test('ColorStyle.tinted：与 tinted 种子方案一致、与默认 soft 不同', () {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final theme = brightness == Brightness.light ? EchoPrismTheme.light() : EchoPrismTheme.dark();
      final tinted = prism.seededColorScheme(
        seedColor: EchoColors.seed,
        brightness: brightness,
        style: prism.ColorStyle.tinted,
      );
      final soft = prism.seededColorScheme(
        seedColor: EchoColors.seed,
        brightness: brightness,
        style: prism.ColorStyle.soft,
      );
      expect(theme.colorScheme.primary, tinted.primary, reason: '主题应走 tinted 取色通道');
      expect(theme.colorScheme.primary, isNot(soft.primary), reason: '不是 fromSeed 默认 soft');
    }
  });

  test('迁入项 token 保留定义（UI.md §3.1）：蓝族/青瓷/青灰/危险/纸墨底/说话人五色', () {
    expect(EchoColors.seed, const Color(0xFF3B82F6));
    expect(EchoColors.recording, const Color(0xFF3B82F6));
    expect(EchoColors.jade, const Color(0xFF8FBBA9));
    expect(EchoColors.slate, const Color(0xFF97A1B2));
    expect(EchoColors.danger, const Color(0xFFB58585));
    expect(EchoColors.dangerInk, const Color(0xFF945151));
    expect(EchoColors.paper, const Color(0xFFF1EEE8));
    expect(EchoColors.night, const Color(0xFF0D1015));
    expect(EchoColors.speakerPalette, hasLength(5));
    expect(EchoColors.recordingDeep, const Color(0xFF2F6BD8));
    expect(EchoColors.recordingInk, const Color(0xFF1D4ED8));
    expect(EchoColors.recordingInkDark, const Color(0xFF60A5FA));
    expect(EchoColors.recordingOn, const Color(0xFFFFFFFF));
    expect(EchoColors.jadeDeep, const Color(0xFF477462));
    expect(EchoColors.slateInk, const Color(0xFF626C7D));
  });

  test('暗色文本档 recordingInkDark（换蓝复检 P2）：对暗色 card / block 双表面 ≥4.5:1（AA）', () {
    double lum(Color c) {
      double l(double v) => v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();
      return 0.2126 * l(c.r) + 0.7152 * l(c.g) + 0.0722 * l(c.b);
    }

    double ratio(Color a, Color b) {
      final la = lum(a), lb = lum(b);
      final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    final dark = EchoPrismTheme.dark().colorScheme;
    // 按钮落点表面（SurfaceLevel.card / .block，暗色 fromSeed 实测
    // surfaceContainer=0x22262F、surfaceContainerHigh=0x2F323C）。
    final card = prism.SurfaceLevel.card.colorOf(dark);
    final block = prism.SurfaceLevel.block.colorOf(dark);
    expect(
      ratio(EchoColors.recordingInkDark, card),
      greaterThanOrEqualTo(4.5),
      reason: '暗色 TextButton 卡片落点须 ≥4.5:1（recording 本色对 card 仅 4.12:1，不达标）',
    );
    expect(
      ratio(EchoColors.recordingInkDark, block),
      greaterThanOrEqualTo(4.5),
      reason: '暗色 TextButton 弹窗落点须 ≥4.5:1（recording 本色对 block 仅 3.48:1，不达标）',
    );
    // 「5.2:1 / 4.7:1」是 recording 本色对 scaffold 夜墨 / 菜单栏图标墨黑
    // 的比值，只适用那两个固定表面，不适用按钮落点。
    expect(ratio(EchoColors.recording, EchoColors.night), greaterThan(4.5));
  });

  testWidgets('亮色消费点走 Ink/Deep 档：日历今日数字 recordingInk、选中日 recordingDeep 实心底 + 白字', (tester) async {
    setWindowSize(tester, const Size(1000, 900));
    final backend = DemoBackend();
    final now = DateTime.now();
    // 固定一个非今天的选中日（1 号/2 号二选一，与运行日期无关），今天
    // 因此落在「今日环 + Ink 数字」分支（P2a 消费点）。
    final selectedDay = DateTime(now.year, now.month, now.day == 1 ? 2 : 1);
    await pumpPage(tester, EchoCalendarPanel(selectedDay: selectedDay), backend.overrides);

    Key dayKey(int day) => Key(
      'calendar-day-${now.year}-${now.month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}',
    );

    final todayText = tester.widget<Text>(
      find.descendant(of: find.byKey(dayKey(now.day)), matching: find.byType(Text)),
    );
    expect(
      todayText.style?.color,
      EchoColors.recordingInk,
      reason: '亮色今日数字须走 recordingInk 档（§2.4#6，scheme.primary 即种子本色 3.18:1 不达标）',
    );

    // 选中日 = recordingDeep 实心底 + 白字（P2b，白字 5.0:1）。
    final selectedCell = find.byKey(dayKey(selectedDay.day));
    final selectedSurface = tester.widget<prism.PressSurface>(selectedCell);
    expect(selectedSurface.fill, EchoColors.recordingDeep);
    final selectedText = tester.widget<Text>(
      find.descendant(of: selectedCell, matching: find.byType(Text)),
    );
    expect(selectedText.style?.color, EchoColors.recordingOn);
  });

  testWidgets('主按钮主题档（P2b）：FilledButton 解析出的底色 recordingDeep、白字', (tester) async {
    setWindowSize(tester, const Size(1000, 2400));
    final backend = DemoBackend();
    await pumpPage(tester, const TodayPage(), backend.overrides);

    final button = find.byKey(const Key('summary-today'));
    expect(button, findsOneWidget, reason: '今天页应有一个主按钮');
    // ButtonTheme.filled（EchoPrismTheme.buttonTheme）经 builder 注入后，
    // 按钮内 PressSurface 解析出的 fill 应为 recordingDeep（不是 scheme.primary）。
    final surface = tester.widget<prism.PressSurface>(
      find.descendant(of: button, matching: find.byType(prism.PressSurface)),
    );
    expect(
      surface.fill,
      EchoColors.recordingDeep,
      reason: '正文级白字实心底须 recordingDeep（白字对 scheme.primary 仅 3.68:1）',
    );
    expect(surface.foreground, EchoColors.recordingOn);
  });

  testWidgets(
    'TextButton 主题档（P2a）：无显式 style 的 TextButton 前景 = 亮色 recordingInk / 暗色 recordingInkDark',
    (tester) async {
      for (final (mode, expected) in [
        (prism.ThemeMode.light, EchoColors.recordingInk),
        (prism.ThemeMode.dark, EchoColors.recordingInkDark),
      ]) {
        final backend = DemoBackend();
        await pumpPage(
          tester,
          Center(
            child: prism.TextButton(
              key: const Key('p2a-text-button'),
              onPressed: () {},
              child: const Text('x'),
            ),
          ),
          backend.overrides,
          themeMode: mode,
        );
        final surface = tester.widget<prism.PressSurface>(
          find.descendant(
            of: find.byKey(const Key('p2a-text-button')),
            matching: find.byType(prism.PressSurface),
          ),
        );
        expect(
          surface.foreground,
          expected,
          reason:
              '无显式 style 的 TextButton 前景须走 ButtonTheme.text 槽（$mode，'
              '亮色 recordingInk 5.8:1 / 暗色 recordingInkDark 对 card 5.96:1、'
              '对 block 5.03:1；scheme.primary 亮色 3.18:1、recording 本色暗色 '
              '4.12:1/3.48:1 均不达正文 AA）',
        );
      }
    },
  );

  testWidgets('录音卡墨黑块内「立即处理」（P2 深底陷阱）：录音态显式走 recordingInkDark，非录音态走全局 Ink 档', (tester) async {
    setWindowSize(tester, const Size(1000, 900));
    final backend = DemoBackend();
    await pumpPage(tester, const RecordingStatusCard(), backend.overrides);
    // demo pipeline 的进度流是广播且无初始事件：订阅建立后补发待处理数，
    // 「立即处理」行才出现（非录音态也显示该行）。
    backend.pipeline.debugSetPending(2);
    await tester.pumpAndSettle();

    Color? foregroundOf() {
      final surface = tester.widget<prism.PressSurface>(
        find.descendant(
          of: find.byKey(const Key('process-now')),
          matching: find.byType(prism.PressSurface),
        ),
      );
      return surface.foreground;
    }

    // 非录音态（亮色主题、暖纸底卡面）：走全局 text 槽 = recordingInk。
    expect(foregroundOf(), EchoColors.recordingInk);

    // 录音态：卡面变墨黑深底（暗色 scheme 的 card 表面 0xFF121212），按钮
    // 须换暗色表面适用档 recordingInkDark（对卡面 7.37:1；全局亮色 Ink
    // 档深蓝对深底会过暗，换蓝复检 P2）。
    backend.recorder.debugSetStatus(
      RecorderStatus(
        phase: RecorderPhase.recording,
        currentRecordingId: 'r1',
        segmentStartedAt: DateTime.now(),
      ),
    );
    await tester.pumpAndSettle();
    expect(foregroundOf(), EchoColors.recordingInkDark);

    // 收尾回到 stopped：回全局档。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
    expect(foregroundOf(), EchoColors.recordingInk);
  });
}
