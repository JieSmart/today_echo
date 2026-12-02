/// 桌面设置弹窗测试：左右双栏结构、initialSection 直达、窄宽降级、
/// 「本机语音模型」入口先关弹窗再 push /models。
library;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:record/record.dart' show InputDevice;
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/models/models_page.dart';
import 'package:today_echo/ui/pages/settings/settings_dialog.dart';
import 'package:today_echo/ui/pages/settings/settings_sections.dart';
import 'package:today_echo/ui/providers/providers.dart';

import 'helpers.dart';

void main() {
  /// pump 弹窗面板本体（不套弹窗 route——结构断言只关心双栏与内容）。
  /// 环 10 起一律 pumpPage（PrismApp 壳，TECH §6.1）。
  Future<DemoBackend> pumpPanel(
    WidgetTester tester, {
    required Size size,
    SettingsGroupId? initialSection,
    List<Override> extra = const [],
  }) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, size);
    await pumpPage(tester, SettingsDialogPanel(initialSection: initialSection), [
      ...backend.overrides,
      ...extra,
    ]);
    return backend;
  }

  testWidgets('1536 宽（新桌面默认）：左列导航 + 右栏内容，默认第一组「录音」', (tester) async {
    await pumpPanel(tester, size: const Size(1536, 1050));

    expect(find.byKey(const Key('settings-nav-recording')), findsOneWidget);
    expect(find.byKey(const Key('settings-nav-llm')), findsOneWidget);
    expect(find.byKey(const Key('settings-nav-privacy')), findsOneWidget);
    // 5 个类目标题都在（左列收拢为「类目 + 子项」）。
    for (final category in const ['capture', 'summary', 'data', 'appearance', 'about']) {
      expect(find.byKey(Key('settings-group-$category')), findsOneWidget);
    }
    // 右栏渲染录音组内容。
    expect(find.byKey(const Key('settings-dialog-content')), findsOneWidget);
    expect(find.text('静音停止时长'), findsOneWidget);
    // 麦克风行与 Android 设置页共用同一构建函数。
    expect(find.byKey(const Key('input-device')), findsOneWidget);
    // 左列不渲染右栏分组的内容（只渲染选中组）。
    expect(find.text('飞书应用 ID'), findsNothing);
  });

  testWidgets('initialSection 直达大模型接口：右栏是供应商管理（指派 + 添加按钮）', (tester) async {
    await pumpPanel(tester, size: const Size(1536, 1050), initialSection: SettingsGroupId.llm);

    expect(find.text('总结模型'), findsOneWidget);
    expect(find.text('判定模型'), findsOneWidget);
    expect(find.byKey(const Key('llm-add-provider')), findsOneWidget);
    // demo 种子供应商在列表中。
    expect(find.byKey(const Key('llm-provider-demo')), findsOneWidget);
    // 不是默认组的内容。
    expect(find.text('静音停止时长'), findsNothing);
  });

  testWidgets('远程转写分组：实时字幕引擎行标题横排，分段控件不撑满行宽（用户报障回归）', (tester) async {
    // 用户截图报障点：弹窗「远程转写」分组说明文字被压成竖排一列。根因是
    // SegmentedControl intrinsic 极小、裸放 ListRow trailing 槽会撑满整行。
    await pumpPanel(
      tester,
      size: const Size(1536, 1050),
      initialSection: SettingsGroupId.asrRemote,
    );

    final control = find.descendant(
      of: find.byKey(const Key('live-asr-source')),
      matching: find.byType(prism.SegmentedControl<String>),
    );
    expect(control, findsOneWidget);
    expect(tester.getSize(control).width, lessThanOrEqualTo(220));
    // 标题（「实时字幕引擎」）与说明都拿得到正宽，正常横向换行。
    final title = tester.renderObject<RenderParagraph>(find.text('实时字幕引擎'));
    expect(title.size.width, greaterThan(0));
    final desc = tester.renderObject<RenderParagraph>(find.textContaining('录制中字幕的识别来源'));
    expect(desc.size.width, greaterThan(200));
    expect(tester.takeException(), isNull);
  });

  testWidgets('切换分组：点左列「存储」右栏换内容', (tester) async {
    await pumpPanel(tester, size: const Size(1536, 1050));

    await tester.tap(find.byKey(const Key('settings-nav-storage')));
    await tester.pumpAndSettle();
    expect(find.text('原始音频保留天数'), findsOneWidget);
    expect(find.text('静音停止时长'), findsNothing);
  });

  testWidgets('切换分组：点类目「总结与推送」下的大模型接口，右栏是供应商管理', (tester) async {
    await pumpPanel(tester, size: const Size(1536, 1050));

    await tester.tap(find.byKey(const Key('settings-nav-llm')));
    await tester.pumpAndSettle();
    expect(find.text('总结模型'), findsOneWidget);
    expect(find.text('判定模型'), findsOneWidget);
    expect(find.byKey(const Key('llm-add-provider')), findsOneWidget);
    expect(find.text('静音停止时长'), findsNothing);
  });

  testWidgets('700 窄宽（旧默认高度级）：弹窗内容按约束收缩不溢出', (tester) async {
    // 700 宽 < 840 断点：弹窗仍可用（Dialog insetPadding 收缩宽度），
    // 结构不变、无 RenderFlex 溢出。
    await pumpPanel(tester, size: const Size(700, 640));

    expect(find.byKey(const Key('settings-nav-recording')), findsOneWidget);
    expect(find.byKey(const Key('settings-dialog-content')), findsOneWidget);
    expect(find.text('静音停止时长'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('隐私分组在弹窗右栏完整渲染（流向图不裁切）', (tester) async {
    await pumpPanel(tester, size: const Size(1536, 1050), initialSection: SettingsGroupId.privacy);

    expect(find.byKey(const Key('privacy-flow')), findsOneWidget);
    expect(find.text('麦克风'), findsOneWidget);
    expect(find.text('你配置的大模型'), findsOneWidget);
  });

  testWidgets('「本机语音模型」入口：先关弹窗再 push ModelsPage（CardPageRoute）', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1536, 1050));
    // 主页占位（设置页本体也渲染 llm 分组，会与弹窗内的同名入口重复，
    // 无法唯一定位弹窗中的 key）。
    await pumpPage(tester, const Center(child: Text('主页')), backend.overrides);

    // 通过真实入口弹出设置弹窗（环 10 起 = Prism showFloatingDialog，
    // 不是 Material Dialog）。
    // ignore: unawaited_futures
    showSettingsDialog(tester.element(find.text('主页')), initialSection: SettingsGroupId.llm);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('llm-open-models')), findsOneWidget);
    // 弹窗为 Prism 形态（环 13 清零后 Material 已全删，无 Material Dialog）。

    // 点击「本机语音模型」：弹窗关闭 + 根 Navigator push ModelsPage。
    await tester.tap(find.byKey(const Key('llm-open-models')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('llm-open-models')), findsNothing, reason: '弹窗应先关闭');
    expect(find.byType(ModelsPage), findsOneWidget, reason: '子页应已推入');
  });

  testWidgets('改静音时长：点 + 后真正写回 SettingsRepository', (tester) async {
    final backend = await pumpPanel(tester, size: const Size(1536, 1050));
    final before = (await backend.settings.load()).silenceTimeoutMinutes;

    await tester.tap(find.byKey(const Key('silence-timeout-plus')));
    await tester.pumpAndSettle();

    expect((await backend.settings.load()).silenceTimeoutMinutes, before + 1);
    expect(find.text('${before + 1} 分钟'), findsOneWidget);
  });

  testWidgets('选麦克风：点锚点 → 选设备 → 写回 inputDeviceId/Label', (tester) async {
    final backend = await pumpPanel(
      tester,
      size: const Size(1536, 1050),
      extra: [
        inputDeviceListerProvider.overrideWithValue(
          () async => const [
            InputDevice(id: 'usb-mic', label: 'USB 麦克风'),
            InputDevice(id: 'builtin-mic', label: '内建麦克风'),
          ],
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('input-device-anchor')));
    await tester.pumpAndSettle();
    expect(find.text('USB 麦克风'), findsOneWidget);

    await tester.tap(find.text('USB 麦克风'));
    await tester.pumpAndSettle();

    final saved = await backend.settings.load();
    expect(saved.inputDeviceId, 'usb-mic');
    expect(saved.inputDeviceLabel, 'USB 麦克风');

    // 再选回系统默认：写空串（引擎侧 null）。
    await tester.tap(find.byKey(const Key('input-device-anchor')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('系统默认'));
    await tester.pumpAndSettle();
    final reset = await backend.settings.load();
    expect(reset.inputDeviceId, isEmpty);
    expect(reset.inputDeviceLabel, isEmpty);
  });
}
