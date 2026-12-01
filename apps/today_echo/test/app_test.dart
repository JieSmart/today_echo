/// App 级集成测试：onboarding 门控、今日 → 片段详情跳转。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/today/today_page.dart';
import 'package:today_echo/ui/theme/theme.dart';

import 'helpers.dart';

/// 设置仓储故障：用于驱动根 App 的 _ErrorPage。
final class _FailingSettings implements SettingsRepository {
  @override
  Future<AppSettings> load() async => throw StateError('settings db down');
  @override
  Future<void> save(AppSettings settings) async {}
  @override
  Stream<AppSettings> watch() => Stream<AppSettings>.error(StateError('settings db down'));
}

void main() {
  testWidgets('未完成引导 → 显示引导；完成后 → 主界面', (tester) async {
    setWindowSize(tester, const Size(1280, 900));
    final backend = DemoBackend();
    await pumpApp(tester, backend);
    expect(find.text('隐私说明'), findsWidgets);

    // 快速走完引导。
    await tester.tap(find.byKey(const Key('onboarding-next')).hitTestable().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('request-mic')).hitTestable().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-next')).hitTestable().first);
    await tester.pumpAndSettle();
    // 下载内容清单较长，开始/完成按钮可能要滚动后才能点到。
    await tapVisible(tester, find.byKey(const Key('model-start')));
    // 环 11 起进度条为 prism.LinearProgressIndicator（确定态无动画），
    // 无隐式动画替 pumpAndSettle 推进假时钟——显式给足时间收尾
    //（同 models_page_test「下载中间进度」口径）。
    await tester.pumpAndSettle(const Duration(seconds: 5));
    await tapVisible(tester, find.byKey(const Key('onboarding-finish')));
    await tester.pumpAndSettle();

    // 引导完成即开始监听（A0-2）：demo 300ms 后自动进入录音，胶囊与状态卡
    // 随之切到录制态。
    expect(find.text('录制中 · 实时转写'), findsWidgets);
    expect(find.text('录音中'), findsWidgets);
    // demo 录音机的周期定时器（电平/实时字幕）需显式 dispose，否则收尾
    // 触发「Timer 仍挂起」不变量失败。
    await backend.recorder.dispose();
    await tester.pump();
  });

  testWidgets('今日时间轴点击片段 → 展开文字稿', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(900, 1000));
    await pumpApp(tester, backend);

    // 点击时间轴第一个片段（09:00 开始、时长 3:12 的已转写片段）展开文字稿。
    await tester.tap(find.textContaining('09:00 – 09:03'));
    await tester.pumpAndSettle();
    expect(find.text('今天的站会先过一遍进展。'), findsOneWidget);
  });

  testWidgets('设置里残留的旧主题变体不再影响主题（拍板 3：旧主题全删）', (tester) async {
    setWindowSize(tester, const Size(1280, 900));
    final backend = await onboardedBackend();
    await pumpApp(tester, backend);

    // 默认亮色：Prism 主题（环 13 起无 Material 桥），主色是蓝 seed 族。
    final lampContext = tester.element(find.byType(TodayPage));
    var scheme = prism.ColorScheme.of(lampContext);
    expect(scheme.brightness, Brightness.light);
    expect(
      scheme.primary,
      EchoPrismTheme.light().colorScheme.primary,
      reason: '页面取色应解析到 Prism 主题（tinted 蓝）',
    );

    // 即便设置里仍存有旧变体值（moon），主题也不变——月浸靛青已随
    // 拍板 3 删除，Prism 主题无变体参数，只出灯下誊写一套。
    await backend.settings.save(
      (await backend.settings.load()).copyWith(themeVariant: AppThemeVariant.moon),
    );
    await tester.pumpAndSettle();

    final afterContext = tester.element(find.byType(TodayPage));
    scheme = prism.ColorScheme.of(afterContext);
    expect(scheme.primary, EchoPrismTheme.light().colorScheme.primary);
    expect(scheme.brightness, Brightness.light);

    await backend.recorder.dispose();
    await tester.pump();
  });

  testWidgets('设置加载失败：根 App 显示明确错误页，不白屏', (tester) async {
    final backend = DemoBackend(settingsRepository: _FailingSettings());
    await pumpApp(tester, backend);

    expect(find.textContaining('settings db down'), findsOneWidget);
    expect(find.text('隐私说明'), findsNothing);
  });
}
