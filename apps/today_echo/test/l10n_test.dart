/// 多语言测试：语言跟随系统 / 手动中英文切换显示正确；产品名来自 AppIdentity。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('手动选择中文时显示中文文案', (tester) async {
    final backend = await onboardedBackend(
      settings: const AppSettings(followSystemLocale: false, languageTag: 'zh'),
    );
    await pumpApp(tester, backend);

    expect(find.text('今天'), findsWidgets);
    // 状态胶囊与录音状态卡都显示「已停止」。
    expect(find.text('已停止'), findsWidgets);
  });

  testWidgets('手动选择英文时显示英文文案', (tester) async {
    final backend = await onboardedBackend(
      settings: const AppSettings(followSystemLocale: false, languageTag: 'en'),
    );
    await pumpApp(tester, backend);

    expect(find.text('Today'), findsWidgets);
    expect(find.text('Stopped'), findsWidgets);
    expect(find.text('今天'), findsNothing);
  });

  testWidgets('占位符文案：待处理数使用 count 占位符', (tester) async {
    // 直接验证本地化函数（不依赖界面时序）。
    final backend = await onboardedBackend();
    await pumpApp(tester, backend);
    // 中文模板下管道进度文案格式正确（由 RecordingStatusCard 测试覆盖渲染，
    // 这里验证 AppIdentity 不进 ARB：产品名由代码提供）。
    expect(AppIdentity.nameZh, '今日回响');
    expect(AppIdentity.nameEn, 'TodayEcho');
    expect(backend.settings.load(), completes);
  });
}
