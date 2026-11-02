/// 设置页测试：各项修改调用 SettingsRepository.save / SecretStore.write。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/settings/settings_page.dart';

import 'helpers.dart';

void main() {
  final saved = <AppSettings>[];

  setUp(saved.clear);

  Future<void> pumpHarness(WidgetTester tester, DemoBackend backend) async {
    // 很高的窗口让 ListView 全部子项都构建出来。
    setWindowSize(tester, const Size(600, 4000));
    await pumpPage(tester, const SettingsPage(), backend.overrides);
  }

  testWidgets('静音停止时长 stepper：+ 调整后调用 save', (tester) async {
    final backend = DemoBackend(settingsRepository: _CaptureRepo(saved));
    await pumpHarness(tester, backend);

    // 默认 3 分钟，+ 一步 → 4。
    await tester.tap(find.byKey(const Key('silence-timeout-plus')));
    await tester.pumpAndSettle();

    expect(saved, isNotEmpty);
    expect(saved.last.silenceTimeoutMinutes, 4);
  });

  testWidgets('飞书开关切换后调用 save', (tester) async {
    final backend = DemoBackend(settingsRepository: _CaptureRepo(saved));
    await pumpHarness(tester, backend);

    await tester.tap(find.byKey(const Key('feishu-enabled')));
    await tester.pumpAndSettle();

    expect(saved.last.feishuEnabled, isTrue);
  });

  testWidgets('仅充电时处理 / 开机自启 / 语言跟随系统开关均调用 save', (tester) async {
    final backend = DemoBackend(settingsRepository: _CaptureRepo(saved));
    await pumpHarness(tester, backend);

    await tester.tap(find.byKey(const Key('charge-only')));
    await tester.pumpAndSettle();
    expect(saved.last.processOnlyWhenCharging, isTrue);

    await tester.tap(find.byKey(const Key('launch-at-startup')));
    await tester.pumpAndSettle();
    expect(saved.last.launchAtStartup, isFalse);

    await tester.tap(find.byKey(const Key('follow-system-locale')));
    await tester.pumpAndSettle();
    expect(saved.last.followSystemLocale, isFalse);
  });

  testWidgets('保留天数与最小剩余空间 stepper 调整后调用 save', (tester) async {
    final backend = DemoBackend(settingsRepository: _CaptureRepo(saved));
    await pumpHarness(tester, backend);

    // 原始音频保留默认 30 天，+ 一步（15）→ 45。
    await tester.tap(find.byKey(const Key('keep-original-days-plus')));
    await tester.pumpAndSettle();
    expect(saved.last.rawRetentionDays, 45);

    // 降噪音频保留默认 90 天，− 一步（15）→ 75。
    await tester.tap(find.byKey(const Key('keep-denoised-days-minus')));
    await tester.pumpAndSettle();
    expect(saved.last.denoisedRetentionDays, 75);

    // 磁盘阈值默认 2048 MB，+ 一步（256）→ 2304。
    await tester.tap(find.byKey(const Key('min-free-space-plus')));
    await tester.pumpAndSettle();
    expect(saved.last.minFreeSpaceMb, 2304);
  });

  testWidgets('最近删除保留 stepper：+/- 调整并写入设置', (tester) async {
    final backend = DemoBackend(
      settingsRepository: _CaptureRepo(saved)..put(const AppSettings(trashRetentionDays: 5)),
    );
    await pumpHarness(tester, backend);

    await tester.tap(find.byKey(const Key('trash-retention-plus')));
    await tester.pumpAndSettle();
    expect(saved.last.trashRetentionDays, 10);

    await tester.tap(find.byKey(const Key('trash-retention-minus')));
    await tester.pumpAndSettle();
    expect(saved.last.trashRetentionDays, 5);
  });

  testWidgets('最近删除保留 stepper：上限 90（到顶后加号禁用）', (tester) async {
    final backend = DemoBackend(
      settingsRepository: _CaptureRepo(saved)..put(const AppSettings(trashRetentionDays: 88)),
    );
    await pumpHarness(tester, backend);

    await tester.tap(find.byKey(const Key('trash-retention-plus')));
    await tester.pumpAndSettle();
    expect(saved.last.trashRetentionDays, 90);

    // 到顶后加号禁用。
    expect(
      tester.widget<IconButton>(find.byKey(const Key('trash-retention-plus'))).onPressed,
      isNull,
    );
  });

  testWidgets('最近删除保留 stepper：下限 1（到底后减号禁用）', (tester) async {
    final backend = DemoBackend(
      settingsRepository: _CaptureRepo(saved)..put(const AppSettings(trashRetentionDays: 3)),
    );
    await pumpHarness(tester, backend);

    await tester.tap(find.byKey(const Key('trash-retention-minus')));
    await tester.pumpAndSettle();
    expect(saved.last.trashRetentionDays, 1);

    // 到底后减号禁用。
    expect(
      tester.widget<IconButton>(find.byKey(const Key('trash-retention-minus'))).onPressed,
      isNull,
    );
  });

  testWidgets('隐私分组渲染隐私流向图，LLM 分组标题与端点说明更新', (tester) async {
    final backend = await onboardedBackend();
    await pumpHarness(tester, backend);

    expect(find.byKey(const Key('privacy-flow')), findsOneWidget);
    expect(find.text('麦克风'), findsOneWidget);
    expect(find.text('你配置的大模型'), findsOneWidget);
    // 大模型接口分组：标题去掉「仅总结时使用」限定，说明改为「判定与总结共用」。
    expect(find.text('大模型接口'), findsOneWidget);
    expect(find.text('判定与总结共用，只发送文字'), findsOneWidget);
    expect(find.text('Anthropic Messages 协议兼容端点，地址需带 /v1'), findsOneWidget);
  });

  testWidgets('宽屏隐私流向图横排整行展示：三节点完整落在页面内，不横向滚动', (tester) async {
    final backend = await onboardedBackend();
    // 隐私分组在设置页是通栏（不在双列之一）：1200 宽下可用约 1072，
    // 三节点横排要完整可见，不能再出现横向滚动或右侧被裁。
    setWindowSize(tester, const Size(1200, 4000));
    await pumpPage(tester, const SettingsPage(), backend.overrides);

    // 全页任何横向滚动容器都不应有（流向图不再靠滚动藏内容）。
    expect(
      find.byWidgetPredicate(
        (w) => w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);

    // 三张节点都渲染，且最右侧节点（大模型）的右边界不超过页面内容宽。
    final remote = find.text('你配置的大模型');
    expect(remote, findsOneWidget);
    expect(find.text('麦克风'), findsOneWidget);
    expect(find.text('本机'), findsOneWidget);
    final page = tester.getRect(find.byKey(const Key('privacy-flow')));
    expect(tester.getRect(remote).right, lessThanOrEqualTo(page.right));
    // 横排版每条说明按整行宽排版，段落宽度明显大于 150。
    final paragraph = tester.renderObject<RenderParagraph>(find.text('监听环境音，检测到人声才开始录，触发前 5 秒已预录'));
    expect(paragraph.size.width, greaterThan(150));
  });

  testWidgets('窄屏隐私流向图纵向版式：向下箭头 + 紧凑文案，无横向裁切', (tester) async {
    final backend = await onboardedBackend();
    // 600 宽下通栏可用约 536 < 716：改纵向堆叠。
    setWindowSize(tester, const Size(600, 4000));
    await pumpPage(tester, const SettingsPage(), backend.overrides);

    expect(find.byKey(const Key('privacy-flow')), findsOneWidget);
    expect(find.byIcon(LucideIcons.arrowDown), findsWidgets);
    expect(find.textContaining('在本机完成'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
      ),
      findsNothing,
    );
    // 纵向版三节点等宽且横向不超出流图容器。
    final flow = tester.getRect(find.byKey(const Key('privacy-flow')));
    expect(tester.getRect(find.text('你配置的大模型')).right, lessThanOrEqualTo(flow.right));
    expect(tester.takeException(), isNull);
  });

  testWidgets('textScaler 2.0 下隐私流向图改纵向，文字不被截断', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 4000));
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpPage(tester, const SettingsPage(), backend.overrides);
    await tester.pumpAndSettle();

    // 字号翻倍后横排阈值抬高，改走纵向；纵向箭头出现说明版式已切换。
    expect(find.byIcon(LucideIcons.arrowDown), findsWidgets);
    // 页面不溢出（裁切会先以 RenderFlex / 断言形式暴露）。
    expect(tester.takeException(), isNull);
  });

  testWidgets('API Key 输入提交后写入 SecretStore 且输入框遮挡', (tester) async {
    final backend = await onboardedBackend();
    await pumpHarness(tester, backend);

    final field = find.byKey(const Key('llm-api-key'));
    final textField = tester.widget<TextField>(field);
    expect(textField.obscureText, isTrue);

    await tester.enterText(field, 'sk-test-123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(backend.secrets.debugPeek(SecretKeys.llmApiKey), 'sk-test-123');
  });

  testWidgets('飞书 App Secret 写入 SecretStore', (tester) async {
    final backend = await onboardedBackend();
    await pumpHarness(tester, backend);

    await tester.enterText(find.byKey(const Key('feishu-app-secret')), 'feishu-secret');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(backend.secrets.debugPeek(SecretKeys.feishuAppSecret), 'feishu-secret');
  });

  testWidgets('LLM baseUrl / 模型名失焦后调用 save', (tester) async {
    final backend = DemoBackend(settingsRepository: _CaptureRepo(saved));
    await pumpHarness(tester, backend);

    await tester.enterText(find.byKey(const Key('llm-base-url')), 'https://api.example.com/v1');
    // 移开焦点触发提交。
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    expect(saved.last.llmBaseUrl, 'https://api.example.com/v1');
  });

  testWidgets('术语表：添加与删除 chip', (tester) async {
    final backend = DemoBackend(settingsRepository: _CaptureRepo(saved));
    await pumpHarness(tester, backend);

    await tester.tap(find.byKey(const Key('add-term')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('glossary-input')), 'GLM-5');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(saved.last.glossary, contains('GLM-5'));
    expect(find.text('GLM-5'), findsOneWidget);

    // 删除 chip（点击 chip 的删除图标）。
    await tester.tap(find.byTooltip('删除'));
    await tester.pumpAndSettle();
    expect(saved.last.glossary, isNot(contains('GLM-5')));
  });

  testWidgets('已有术语时显示 chip 且可删除', (tester) async {
    final backend = DemoBackend(
      settingsRepository: _CaptureRepo(saved)..put(const AppSettings(glossary: ['sherpa-onnx'])),
    );
    await pumpHarness(tester, backend);

    expect(find.text('sherpa-onnx'), findsOneWidget);
    await tester.tap(find.byTooltip('删除'));
    await tester.pumpAndSettle();
    expect(saved.last.glossary, isEmpty);
  });

  testWidgets('设置行窄宽度与大字号下折行，不右溢出（_SettingsRow SplitRow 回归）', (tester) async {
    final backend = await onboardedBackend();
    // 窄宽度 + 1.4 倍字号：LLM 行的 240px 输入框与长 label 同行放不下，
    // 应折为上下两行而不是 RenderFlex 溢出。
    setWindowSize(tester, const Size(360, 4000));
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpPage(tester, const SettingsPage(), backend.overrides);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('设置行左右分置：label 贴左、控件贴右（不随内容居中）', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(700, 4000));
    await pumpPage(tester, const SettingsPage(), backend.overrides);

    final row = tester.getRect(find.byKey(const Key('silence-timeout')));
    final label = tester.getRect(find.text('静音停止时长'));
    final plus = tester.getRect(find.byKey(const Key('silence-timeout-plus')));
    // 行内边距 18：label 起点贴左内边，控件终点贴右内边（Stepper 自带 1px 描边）。
    expect(label.left, closeTo(row.left + 18, 0.5));
    expect(plus.right, closeTo(row.right - 18, 1.5));
    // 同行：label 与控件纵向区间有重叠。
    expect(label.top < plus.bottom && plus.top < label.bottom, isTrue);
  });

  group('总结只在点击时发生', () {
    testWidgets('总结分组不再提供「总结时间」定时入口', (tester) async {
      final backend = DemoBackend(settingsRepository: _CaptureRepo(saved));
      await pumpHarness(tester, backend);

      // 自动定时总结已删除（隐私红线）：没有时间选择行，只有一句说明。
      expect(find.byKey(const Key('summary-time')), findsNothing);
      expect(find.byKey(const Key('summary-on-click')), findsOneWidget);
      expect(find.text('只在你点击时生成'), findsOneWidget);
      expect(saved, isEmpty);
    });
  });

  group('外观 · 主色调', () {
    testWidgets('默认选中「灯下誊写」，切换「月浸靛青」后写入设置', (tester) async {
      final backend = DemoBackend(settingsRepository: _CaptureRepo(saved));
      await pumpHarness(tester, backend);

      // 两档都在，默认灯下誊写。
      expect(find.text('灯下誊写'), findsOneWidget);
      expect(find.text('月浸靛青'), findsOneWidget);
      expect((await backend.settings.load()).themeVariant, AppThemeVariant.lamp);

      await tester.tap(find.byKey(const Key('theme-moon')));
      await tester.pumpAndSettle();

      expect(saved.last.themeVariant, AppThemeVariant.moon);
      expect((await backend.settings.load()).themeVariant, AppThemeVariant.moon);
    });

    testWidgets('切回「灯下誊写」同样写入设置', (tester) async {
      final backend = DemoBackend(
        settingsRepository: _CaptureRepo(saved)
          ..put(const AppSettings(themeVariant: AppThemeVariant.moon)),
      );
      await pumpHarness(tester, backend);

      await tester.tap(find.byKey(const Key('theme-lamp')));
      await tester.pumpAndSettle();

      expect(saved.last.themeVariant, AppThemeVariant.lamp);
    });
  });

  testWidgets('开关保存后弹出「已保存」SnackBar 反馈', (tester) async {
    final backend = DemoBackend(settingsRepository: _CaptureRepo(saved));
    await pumpHarness(tester, backend);

    await tester.tap(find.byKey(const Key('feishu-enabled')));
    await tester.pump(); // SnackBar 出现的第一帧
    expect(find.text('已保存'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('重看引导按钮：点击后 onboardingDone 置回 false', (tester) async {
    final backend = await onboardedBackend();
    expect((await backend.settings.load()).onboardingDone, isTrue); // 前置

    await pumpHarness(tester, backend);
    await tester.tap(find.byKey(const Key('replay-onboarding')));
    await tester.pumpAndSettle();

    expect((await backend.settings.load()).onboardingDone, isFalse);
  });

  testWidgets('API Key 清空提交后写 null（清除已存密钥）', (tester) async {
    final backend = await onboardedBackend();
    await pumpHarness(tester, backend);

    // 先写入再清空。
    await tester.enterText(find.byKey(const Key('llm-api-key')), 'sk-test-123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(backend.secrets.debugPeek(SecretKeys.llmApiKey), 'sk-test-123');

    await tester.enterText(find.byKey(const Key('llm-api-key')), '');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(backend.secrets.debugPeek(SecretKeys.llmApiKey), isNull);
  });

  testWidgets('术语表对话框：取消不添加；空输入不添加', (tester) async {
    final backend = DemoBackend(settingsRepository: _CaptureRepo(saved));
    await pumpHarness(tester, backend);

    // 取消路径。
    await tester.tap(find.byKey(const Key('add-term')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('glossary-input')), 'GLM-5');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);

    // 空输入路径。
    await tester.tap(find.byKey(const Key('add-term')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('glossary-input')), '   ');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(saved.where((s) => s.glossary.isNotEmpty), isEmpty);
  });
}

/// 包装 DemoSettingsRepository，记录每次 save 的值。
final class _CaptureRepo implements SettingsRepository {
  _CaptureRepo(this._saved) : _inner = DemoSettingsRepository();

  final DemoSettingsRepository _inner;
  final List<AppSettings> _saved;

  /// 预置设置（演示数据种子）。
  void put(AppSettings settings) => _inner.put(settings);

  @override
  Future<AppSettings> load() => _inner.load();

  @override
  Future<void> save(AppSettings settings) async {
    _saved.add(settings);
    await _inner.save(settings);
  }

  @override
  Stream<AppSettings> watch() => _inner.watch();
}
