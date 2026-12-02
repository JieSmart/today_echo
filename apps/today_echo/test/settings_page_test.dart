/// 设置页测试：各项修改调用 SettingsRepository.save / SecretStore.write。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:record/record.dart' show InputDevice;
import 'package:today_echo/services/ui_prefs.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/settings/settings_page.dart';
import 'package:today_echo/ui/providers/providers.dart';
import 'package:today_echo/ui/providers/ui_prefs_provider.dart';

import 'helpers.dart';

void main() {
  final saved = <AppSettings>[];

  setUp(saved.clear);

  Future<void> pumpHarness(
    WidgetTester tester,
    DemoBackend backend, {
    ({ConnectionTester tester, ModelListFetcher fetcher})? clientActions,
    List<Override> extraOverrides = const [],
  }) async {
    // 很高的窗口让 ListView 全部子项都构建出来（行式列表换 ListRow 后
    // 行高略增，6000 保证最深的「隐私」分组也在视口内）。
    setWindowSize(tester, const Size(600, 6000));
    await pumpPage(tester, const SettingsPage(), [
      ...backend.overrides,
      ...extraOverrides,
      if (clientActions != null) llmClientActionsProvider.overrideWithValue(clientActions),
    ]);
  }

  testWidgets('窄屏：滚动能看到 5 个类目标题', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(600, 800));
    await pumpPage(tester, const SettingsPage(), backend.overrides);

    for (final category in const ['capture', 'summary', 'data', 'appearance', 'about']) {
      final header = find.byKey(Key('settings-group-$category'));
      await tester.scrollUntilVisible(header, 300, scrollable: find.byType(Scrollable).first);
      expect(header, findsOneWidget);
    }
  });

  testWidgets('静音停止时长 stepper：+ 调整后调用 save', (tester) async {
    final backend = DemoBackend(settingsRepository: _CaptureRepo(saved));
    await pumpHarness(tester, backend);

    // 默认 3 分钟，+ 一步 → 4。
    await tester.tap(find.byKey(const Key('silence-timeout-plus')));
    await tester.pumpAndSettle();

    expect(saved, isNotEmpty);
    expect(saved.last.silenceTimeoutMinutes, 4);
  });

  testWidgets('麦克风行：刷新枚举设备并保存所选设备', (tester) async {
    final backend = DemoBackend(settingsRepository: _CaptureRepo(saved));
    await pumpHarness(
      tester,
      backend,
      extraOverrides: [
        inputDeviceListerProvider.overrideWithValue(
          () async => const [
            InputDevice(id: 'usb-1', label: 'USB 麦克风'),
            InputDevice(id: 'builtin', label: '内置麦克风'),
          ],
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('input-device-refresh')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('input-device-anchor')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('USB 麦克风'));
    await tester.pumpAndSettle();

    expect(saved.last.inputDeviceId, 'usb-1');
    expect(saved.last.inputDeviceLabel, 'USB 麦克风');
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
      tester.widget<prism.IconButton>(find.byKey(const Key('trash-retention-plus'))).onPressed,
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
      tester.widget<prism.IconButton>(find.byKey(const Key('trash-retention-minus'))).onPressed,
      isNull,
    );
  });

  testWidgets('隐私分组渲染隐私流向图，LLM 分组标题与端点说明更新', (tester) async {
    final backend = await onboardedBackend();
    await pumpHarness(tester, backend);

    expect(find.byKey(const Key('privacy-flow')), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const Key('privacy-flow')), matching: find.text('麦克风')),
      findsOneWidget,
    );
    expect(find.text('你配置的大模型'), findsOneWidget);
    // 大模型接口分组：供应商域管理（指派两行 + 添加供应商按钮 + 供应商行）。
    expect(find.text('大模型接口'), findsOneWidget);
    expect(find.text('总结模型'), findsOneWidget);
    expect(find.text('判定模型'), findsOneWidget);
    expect(find.byKey(const Key('llm-add-provider')), findsOneWidget);
    // demo 种子供应商在列表中（演示端点）。
    expect(find.byKey(const Key('llm-provider-demo')), findsOneWidget);
    // 旧三行（baseUrl/模型名/API Key）已整体迁入供应商详情，设置页不再出现。
    expect(find.byKey(const Key('llm-base-url')), findsNothing);
    expect(find.byKey(const Key('llm-model')), findsNothing);
    expect(find.byKey(const Key('llm-api-key')), findsNothing);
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
    expect(
      find.descendant(of: find.byKey(const Key('privacy-flow')), matching: find.text('麦克风')),
      findsOneWidget,
    );
    expect(find.text('本机'), findsOneWidget);
    final page = tester.getRect(find.byKey(const Key('privacy-flow')));
    expect(tester.getRect(remote).right, lessThanOrEqualTo(page.right));
    // 横排版每条说明按整行宽排版，段落宽度明显大于 150。
    final paragraph = tester.renderObject<RenderParagraph>(find.text('监听环境音，检测到人声才开始录，触发前 5 秒已预录'));
    expect(paragraph.size.width, greaterThan(150));
  });

  testWidgets('窄屏隐私流向图纵向版式：向下箭头 + 紧凑文案，无横向裁切', (tester) async {
    final backend = await onboardedBackend();
    // 600 宽下通栏可用约 536 < 716：改纵向堆叠（行高换 ListRow 后整体更高，
    // 6000 保证通栏隐私分组在视口内）。
    setWindowSize(tester, const Size(600, 6000));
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

  testWidgets('飞书 App Secret 写入 llm.json 根字段（不经 SecretStore）', (tester) async {
    final backend = await onboardedBackend();
    await pumpHarness(tester, backend);

    await tester.enterText(find.byKey(const Key('feishu-app-secret')), 'feishu-secret');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    final file = await backend.llmConfig.load();
    expect(file.feishuAppSecret, 'feishu-secret');
    // 旧写路径（SecretStore 的飞书键）已删除：不再有值写入。
    expect(backend.secrets.debugPeek(SecretKeys.feishuAppSecret), isNull);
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

    // 删除 chip（prism.Chip 整颗即删除目标，无独立删除图标 tooltip）。
    await tester.tap(find.byKey(const Key('glossary-term-GLM-5')));
    await tester.pumpAndSettle();
    expect(saved.last.glossary, isNot(contains('GLM-5')));
  });

  testWidgets('术语表：重复术语（大小写/空白不同）不写回，提示已在列表', (tester) async {
    final backend = DemoBackend(settingsRepository: _CaptureRepo(saved));
    await pumpHarness(tester, backend);

    await tester.tap(find.byKey(const Key('add-term')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('glossary-input')), 'GLM-5');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(saved.last.glossary, ['GLM-5']);
    final savedCount = saved.length;

    // 等第一次保存的「已保存」info Banner 自动退场：BannerHost 单条栈，
    // 前一条未退时新 warning 会排队（不是不显示）。
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    // 大小写 + 前后空白都不同，但按 trim + lowercase 口径算重复。
    await tester.tap(find.byKey(const Key('add-term')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('glossary-input')), ' glm-5 ');
    await tester.tap(find.text('确定'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('这个术语已经在列表里了'), findsOneWidget);

    // 不写回设置、页面仍只有一颗 GLM-5 chip，且给出 warning 提示。
    expect(saved.length, savedCount);
    expect(saved.last.glossary, ['GLM-5']);
    expect(find.text('GLM-5'), findsOneWidget);
  });

  testWidgets('已有术语时显示 chip 且可删除', (tester) async {
    final backend = DemoBackend(
      settingsRepository: _CaptureRepo(saved)..put(const AppSettings(glossary: ['sherpa-onnx'])),
    );
    await pumpHarness(tester, backend);

    expect(find.text('sherpa-onnx'), findsOneWidget);
    await tester.tap(find.byKey(const Key('glossary-term-sherpa-onnx')));
    await tester.pumpAndSettle();
    expect(saved.last.glossary, isEmpty);
  });

  testWidgets('设置行窄宽度与大字号下折行，不右溢出（_SettingsRow ListRow 回归）', (tester) async {
    final backend = await onboardedBackend();
    // 窄宽度 + 1.4 倍字号：LLM 行的 240px 输入框与长 label 同行放不下，
    // 应折为上下两行而不是 RenderFlex 溢出。
    setWindowSize(tester, const Size(360, 6000));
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

  testWidgets('实时字幕引擎行分段控件宽度有界，标题与说明正常横排（ListRow trailing 回归）', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(600, 6000));
    await pumpPage(tester, const SettingsPage(), backend.overrides);

    // SegmentedControl 的 intrinsic 宽是极小值（内部 Stack + Row(全
    // Expanded)，tight flex 子在 intrinsic 测量里贡献近 0），ListRow 的
    // trailing 槽据此误判为「小控件」并按宽松约束布局 → 撑满整行、标题拿
    // 0 宽（用户报障：说明文字竖排成一列）。修复 = SizedBox 给确定宽 220，
    // 回归断言：控件宽不超过设定值、标题段落有正宽。
    final control = find.descendant(
      of: find.byKey(const Key('live-asr-source')),
      matching: find.byType(prism.SegmentedControl<String>),
    );
    expect(control, findsOneWidget);
    expect(tester.getSize(control).width, lessThanOrEqualTo(220));

    final title = tester.renderObject<RenderParagraph>(find.text('实时字幕引擎'));
    expect(title.size.width, greaterThan(0));
    // 说明在标题列内按宽换行（不是被压成 0 宽的竖排）。
    final desc = tester.renderObject<RenderParagraph>(find.textContaining('录制中字幕的识别来源'));
    expect(desc.size.width, greaterThan(200));
  });

  testWidgets('实时字幕引擎行窄宽度 + textScaler 1.6：分段控件收缩省略、不溢出', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(360, 6000));
    // 系统 2.0 → PrismApp 钳到 1.6（与 text_scale 验收同口径）。
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpPage(tester, const SettingsPage(), backend.overrides);
    await tester.pumpAndSettle();

    // 窄屏下行宽不够 220：控件按 ListRow 的半行规则收缩（标签省略），
    // 标题仍拿得到正宽，整行不溢出。
    expect(tester.takeException(), isNull);
    final control = find.descendant(
      of: find.byKey(const Key('live-asr-source')),
      matching: find.byType(prism.SegmentedControl<String>),
    );
    final controlSize = tester.getSize(control);
    expect(controlSize.width, greaterThan(0));
    expect(controlSize.width, lessThanOrEqualTo(220));
    final title = tester.renderObject<RenderParagraph>(find.text('实时字幕引擎'));
    expect(title.size.width, greaterThan(0));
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

  group('外观 · 玻璃档位与文字大小', () {
    testWidgets('玻璃档位默认 standard；切「超清」即时生效并落盘', (tester) async {
      final backend = DemoBackend(settingsRepository: _CaptureRepo(saved));
      await pumpHarness(tester, backend);

      // 三档都在，默认 standard（拍板 2：双端默认标准）。
      expect(find.text('关'), findsOneWidget);
      expect(find.text('标准'), findsWidgets); // 玻璃「标准」+ 文字大小「标准」两处
      expect(find.text('超清'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byKey(const Key('glass-mode'))),
      );
      expect(container.read(glassModeProvider), GlassMode.standard);

      await tester.tap(find.text('超清'));
      await tester.pumpAndSettle();

      expect(container.read(glassModeProvider), GlassMode.ultra);
      // 落盘（save 是 fire-and-forget 异步写：轮询等文件 IO 完成）。
      await _waitForSaved(
        tester,
        () => backend.uiPrefsService.loadSync().glassMode == GlassMode.ultra,
      );
    });

    testWidgets('文字大小默认跟随系统；选「较大」即时生效并落盘', (tester) async {
      final backend = DemoBackend(settingsRepository: _CaptureRepo(saved));
      await pumpHarness(tester, backend);

      // 锚点显示当前值「跟随系统」。
      expect(
        find.descendant(of: find.byKey(const Key('text-size-anchor')), matching: find.text('跟随系统')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('text-size-anchor')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('较大').last);
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byKey(const Key('text-size'))),
      );
      expect(container.read(uiTextScaleProvider), 1.25);
      await _waitForSaved(tester, () => backend.uiPrefsService.loadSync().textScale == 1.25);
    });

    testWidgets('文字大小重置：再选「跟随系统」回 null 并持久化（不残留旧值）', (tester) async {
      final backend = DemoBackend(settingsRepository: _CaptureRepo(saved));
      await pumpHarness(tester, backend);
      final container = ProviderScope.containerOf(
        tester.element(find.byKey(const Key('text-size'))),
      );
      // 先设成「较大」并等落盘成功，再重置回跟随系统（copyWith null 语义
      // 绕开：provider 直接构造 UiPrefs(glassMode:…, textScale: null) 落盘）。
      container.read(uiTextScaleProvider.notifier).set(1.25);
      await _waitForSaved(tester, () => backend.uiPrefsService.loadSync().textScale == 1.25);

      await tester.tap(find.byKey(const Key('text-size-anchor')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('跟随系统').last);
      await tester.pumpAndSettle();

      expect(container.read(uiTextScaleProvider), isNull);
      await _waitForSaved(
        tester,
        () =>
            backend.uiPrefsService.loadSync().textScale == null &&
            backend.uiPrefsService.loadSync().glassMode == GlassMode.standard,
      );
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
  group('大模型接口 · 供应商管理', () {
    testWidgets('添加供应商：生成配置并进入详情（名称/协议/地址/密钥可编辑）', (tester) async {
      final backend = await onboardedBackend();
      await pumpHarness(tester, backend);

      await tester.tap(find.byKey(const Key('llm-add-provider')));
      await tester.pumpAndSettle();

      // 详情视图出现（返回按钮 + 名称输入），配置里已有 demo 种子 + 新供应商。
      expect(find.byKey(const Key('llm-back-to-list')), findsOneWidget);
      final file = await backend.llmConfig.load();
      expect(file.providers, hasLength(2));
      expect(file.providers.last.protocol, LlmProtocol.anthropic);
      expect(file.providers.last.enabled, isTrue);

      // 返回列表：行显示（名称空 → 显示 host 占位「—」）。
      await tester.tap(find.byKey(const Key('llm-back-to-list')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('llm-provider-empty')), findsNothing);
    });

    testWidgets('供应商详情：baseUrl 与名称失焦后写入 llm.json', (tester) async {
      final backend = await onboardedBackend();
      await pumpHarness(tester, backend);

      await tester.tap(find.byKey(const Key('llm-add-provider')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('llm-provider-base-url')),
        'https://api.example.com/v1',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('llm-provider-name')), '我的端点');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      final file = await backend.llmConfig.load();
      expect(file.providers.last.baseUrl, 'https://api.example.com/v1');
      expect(file.providers.last.name, '我的端点');
    });

    testWidgets('API Key 掩码回显：默认遮挡、眼睛切换明文、保存进配置', (tester) async {
      final backend = await onboardedBackend();
      await pumpHarness(tester, backend);

      await tester.tap(find.byKey(const Key('llm-add-provider')));
      await tester.pumpAndSettle();

      // 默认掩码（SecretTextFormField 内部 TextField obscureText）。
      final field = find.byKey(const Key('llm-provider-api-key'));
      Finder innerField() => find.descendant(of: field, matching: find.byType(prism.TextField));
      expect(tester.widget<prism.TextField>(innerField()).obscureText, isTrue);

      await tester.enterText(field, 'sk-test-123456');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      final file = await backend.llmConfig.load();
      expect(file.providers.last.apiKey, 'sk-test-123456');
      // 掩码尾巴 = 后 4 位。
      expect(find.text('已保存（••••3456）'), findsOneWidget);

      // 眼睛切换明文（SecretTextFormField 内置，tooltip 来自
      // UiLocalizations.showPassword = 「显示密码」；飞书 Secret 同款字段
      // 也有该 tooltip，作用域限定到本字段）：输入框不再遮挡，且回显已存 key。
      await tester.tap(find.descendant(of: field, matching: find.byTooltip('显示密码')));
      await tester.pumpAndSettle();
      expect(tester.widget<prism.TextField>(innerField()).obscureText, isFalse);
      expect(tester.widget<prism.TextField>(innerField()).controller!.text, 'sk-test-123456');
    });

    testWidgets('切明文但无已存 key：输入框保持空', (tester) async {
      final backend = await onboardedBackend();
      await pumpHarness(tester, backend);

      await tester.tap(find.byKey(const Key('llm-add-provider')));
      await tester.pumpAndSettle();

      final field = find.byKey(const Key('llm-provider-api-key'));
      await tester.tap(find.descendant(of: field, matching: find.byTooltip('显示密码')));
      await tester.pumpAndSettle();
      final inner = find.descendant(of: field, matching: find.byType(prism.TextField));
      expect(tester.widget<prism.TextField>(inner).controller!.text, isEmpty);
    });

    testWidgets('协议切换：两档分段控件写入 protocol', (tester) async {
      final backend = await onboardedBackend();
      await pumpHarness(tester, backend);

      await tester.tap(find.byKey(const Key('llm-add-provider')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('OpenAI 兼容'));
      await tester.pumpAndSettle();
      var file = await backend.llmConfig.load();
      // demo 种子供应商在首位，新加的供应商在末尾。
      expect(file.providers.last.protocol, LlmProtocol.openaiCompatible);

      await tester.tap(find.text('Anthropic'));
      await tester.pumpAndSettle();
      file = await backend.llmConfig.load();
      expect(file.providers.last.protocol, LlmProtocol.anthropic);
    });

    testWidgets('供应商详情协议行分段控件宽度有界，标题不被压塌（ListRow trailing 回归）', (tester) async {
      final backend = await onboardedBackend();
      await pumpHarness(tester, backend);

      await tester.tap(find.byKey(const Key('llm-add-provider')));
      await tester.pumpAndSettle();

      // 同「实时字幕引擎」行：SegmentedControl intrinsic 极小，裸放 trailing
      // 槽会撑满整行把标题压到 0 宽；修复 = SizedBox 给确定宽 300（两段标签
      // 「Anthropic」「OpenAI 兼容」在 1× 字号下不省略）。
      final control = find.byType(prism.SegmentedControl<LlmProtocol>);
      expect(control, findsOneWidget);
      expect(tester.getSize(control).width, lessThanOrEqualTo(300));
      final title = tester.renderObject<RenderParagraph>(find.text('协议'));
      expect(title.size.width, greaterThan(0));
    });

    testWidgets('手动添加模型与删除模型写入配置', (tester) async {
      final backend = await onboardedBackend();
      await pumpHarness(tester, backend);

      await tester.tap(find.byKey(const Key('llm-add-provider')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('llm-add-model')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('llm-model-id-input')), 'claude-sonnet-4');
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();

      var file = await backend.llmConfig.load();
      expect(file.providers.last.models.map((m) => m.id), contains('claude-sonnet-4'));

      await tester.tap(find.byKey(const Key('llm-delete-model-claude-sonnet-4')));
      await tester.pumpAndSettle();
      file = await backend.llmConfig.load();
      expect(file.providers.last.models, isEmpty);
    });

    testWidgets('指派持久化：总结/判定选择器写入 assignments 四字段', (tester) async {
      final provider = LlmProviderConfig(
        id: 'prov-1',
        name: '测试端点',
        baseUrl: 'https://api.example.com/v1',
        apiKey: 'sk-x',
        models: const [LlmModelEntry(id: 'glm-5.3')],
      );
      final backend = DemoBackend(
        llmConfigRepository: DemoLlmConfigRepository(LlmConfigFile(providers: [provider])),
      );
      await onboard(backend);
      await pumpHarness(tester, backend);

      // 打开总结指派菜单并选择。
      await tester.tap(find.byKey(const Key('llm-assign-summary')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('测试端点 · glm-5.3').last);
      await tester.pumpAndSettle();

      var file = await backend.llmConfig.load();
      expect(file.assignments.summaryProviderId, 'prov-1');
      expect(file.assignments.summaryModelId, 'glm-5.3');

      // 判定指派同样写入。
      await tester.tap(find.byKey(const Key('llm-assign-judge')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('测试端点 · glm-5.3').last);
      await tester.pumpAndSettle();

      file = await backend.llmConfig.load();
      expect(file.assignments.judgeProviderId, 'prov-1');
      expect(file.assignments.judgeModelId, 'glm-5.3');
    });

    testWidgets('删除模型：被总结/判定指派的模型删除后指派同步清空', (tester) async {
      final provider = LlmProviderConfig(
        id: 'prov-1',
        name: '测试端点',
        baseUrl: 'https://api.example.com/v1',
        apiKey: 'sk-x',
        models: const [
          LlmModelEntry(id: 'glm-5.3'),
          LlmModelEntry(id: 'glm-4.7'),
        ],
      );
      final backend = DemoBackend(
        llmConfigRepository: DemoLlmConfigRepository(
          LlmConfigFile(
            providers: [provider],
            assignments: const LlmAssignments(
              summaryProviderId: 'prov-1',
              summaryModelId: 'glm-5.3',
              judgeProviderId: 'prov-1',
              judgeModelId: 'glm-5.3',
            ),
          ),
        ),
      );
      await onboard(backend);
      await pumpHarness(tester, backend);

      // 进详情删除被指派的 glm-5.3。
      await tester.tap(find.byKey(const Key('llm-provider-prov-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('llm-delete-model-glm-5.3')));
      await tester.pumpAndSettle();

      final file = await backend.llmConfig.load();
      expect(file.providers.first.models.map((m) => m.id), ['glm-4.7']);
      // 指派模型段清空（供应商还在，供应商 id 保留）。
      expect(file.assignments.summaryProviderId, 'prov-1');
      expect(file.assignments.summaryModelId, isEmpty);
      expect(file.assignments.judgeProviderId, 'prov-1');
      expect(file.assignments.judgeModelId, isEmpty);

      // 删另一个未被指派的模型：指派保持原样（无副作用）。
      await tester.tap(find.byKey(const Key('llm-delete-model-glm-4.7')));
      await tester.pumpAndSettle();
      final file2 = await backend.llmConfig.load();
      expect(file2.providers.first.models, isEmpty);
      expect(file2.assignments.summaryProviderId, 'prov-1');
      expect(file2.assignments.judgeProviderId, 'prov-1');
    });

    testWidgets('删除供应商：确认后删除，被指派时指派清空', (tester) async {
      final provider = LlmProviderConfig(
        id: 'prov-1',
        name: '测试端点',
        baseUrl: 'https://api.example.com/v1',
        apiKey: 'sk-x',
        models: const [LlmModelEntry(id: 'glm-5.3')],
      );
      final backend = DemoBackend(
        llmConfigRepository: DemoLlmConfigRepository(
          LlmConfigFile(
            providers: [provider],
            assignments: const LlmAssignments(
              summaryProviderId: 'prov-1',
              summaryModelId: 'glm-5.3',
              judgeProviderId: 'prov-1',
              judgeModelId: 'glm-5.3',
            ),
          ),
        ),
      );
      await onboard(backend);
      await pumpHarness(tester, backend);

      // 进详情删除。
      await tester.tap(find.byKey(const Key('llm-provider-prov-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('llm-delete-provider')));
      await tester.pumpAndSettle();
      // 确认对话框。
      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();

      final file = await backend.llmConfig.load();
      expect(file.providers, isEmpty);
      expect(file.assignments.summaryProviderId, isEmpty);
      expect(file.assignments.summaryModelId, isEmpty);
      expect(file.assignments.judgeProviderId, isEmpty);
      expect(file.assignments.judgeModelId, isEmpty);
    });

    testWidgets('测试连接 / 拉取模型：fake 客户端成功路径', (tester) async {
      var tested = false;
      var fetched = false;
      final provider = LlmProviderConfig(
        id: 'prov-1',
        name: '测试端点',
        baseUrl: 'https://api.example.com/v1',
        apiKey: 'sk-x',
        models: const [LlmModelEntry(id: 'glm-5.3')],
      );
      final backend = DemoBackend(
        llmConfigRepository: DemoLlmConfigRepository(LlmConfigFile(providers: [provider])),
      );
      await onboard(backend);
      await pumpHarness(
        tester,
        backend,
        clientActions: (
          tester: _RecordingTester(() => tested = true),
          fetcher: _FakeFetcher(const [
            LlmModelEntry(id: 'glm-5.3'),
            LlmModelEntry(id: 'glm-4.7'),
          ], () => fetched = true),
        ),
      );

      await tester.tap(find.byKey(const Key('llm-provider-prov-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('llm-test-connection')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('llm-action-result')), findsOneWidget);
      expect(find.text('连接成功'), findsOneWidget);
      expect(tested, isTrue);

      await tester.tap(find.byKey(const Key('llm-fetch-models')));
      await tester.pumpAndSettle();
      expect(fetched, isTrue);
      final file = await backend.llmConfig.load();
      // 合并去重：原 1 个 + 新 1 个（glm-5.3 重复）。
      expect(file.providers.first.models.map((m) => m.id), ['glm-5.3', 'glm-4.7']);
    });

    testWidgets('测试连接失败：显示 LlmConnectionException 的人话文案', (tester) async {
      final provider = LlmProviderConfig(
        id: 'prov-1',
        name: '测试端点',
        baseUrl: 'https://api.example.com/v1',
        apiKey: 'sk-x',
        models: const [LlmModelEntry(id: 'glm-5.3')],
      );
      final backend = DemoBackend(
        llmConfigRepository: DemoLlmConfigRepository(LlmConfigFile(providers: [provider])),
      );
      await onboard(backend);
      await pumpHarness(
        tester,
        backend,
        clientActions: (
          tester: _FailingTester(const LlmConnectionException('HTTP 401：鉴权失败', statusCode: 401)),
          fetcher: _FakeFetcher(const [], () {}),
        ),
      );

      await tester.tap(find.byKey(const Key('llm-provider-prov-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('llm-test-connection')));
      await tester.pumpAndSettle();
      expect(find.textContaining('HTTP 401'), findsOneWidget);
    });
  });
}

/// 预置完成引导（onboardedBackend 的就地版：backend 已构造时用）。
Future<void> onboard(DemoBackend backend) async {
  await backend.settings.save(const AppSettings().copyWith(onboardingDone: true));
}

/// 轮询直到落盘内容满足条件。落盘是 fire-and-forget 异步写且走真实文件
/// IO——testWidgets 的 FakeAsync 不推进真实事件循环，必须 runAsync 让 IO
/// 完成（storage_path_row_test 同款做法）。
Future<void> _waitForSaved(WidgetTester tester, bool Function() ok) async {
  for (var i = 0; i < 100; i++) {
    if (ok()) {
      return;
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump();
  }
  fail('ui_prefs.json 未在超时内落盘');
}

/// 测试 fake：连接测试（成功时打标）。
final class _RecordingTester implements ConnectionTester {
  _RecordingTester(this.onTest);

  final void Function() onTest;

  @override
  Future<void> testConnection({
    required String baseUrl,
    required String apiKey,
    required LlmProtocol protocol,
    required String modelId,
  }) async => onTest();
}

/// 测试 fake：连接测试（恒抛给定异常）。
final class _FailingTester implements ConnectionTester {
  _FailingTester(this.error);

  final LlmConnectionException error;

  @override
  Future<void> testConnection({
    required String baseUrl,
    required String apiKey,
    required LlmProtocol protocol,
    required String modelId,
  }) async => throw error;
}

/// 测试 fake：拉模型列表（返回预置条目并打标）。
final class _FakeFetcher implements ModelListFetcher {
  _FakeFetcher(this.models, this.onFetch);

  final List<LlmModelEntry> models;
  final void Function() onFetch;

  @override
  Future<List<LlmModelEntry>> fetchModels({
    required String baseUrl,
    required String apiKey,
    required LlmProtocol protocol,
  }) async {
    onFetch();
    return models;
  }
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
