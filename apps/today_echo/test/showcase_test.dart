/// 样张页测试（TECH §6.2）：各 section 渲染、textScaler 2.0 无溢出异常、
/// 明暗两遍；glass 三档以结构断言为主（折射效果走真机走查）。
///
/// 样张页含常驻动画（ActivityIndicator / LoadingBar / 不确定进度条），
/// 不能 pumpAndSettle（会因无限 ticker 挂起），统一用固定时长 pump
/// （helpers.pumpPage 的 pumpPageNoSettle 同口径）。
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/adaptive/app_view_scope.dart';
import 'package:today_echo/ui/l10n/app_ui_localizations.dart';
import 'package:today_echo/ui/showcase/showcase_page.dart';
import 'package:today_echo/ui/theme/theme.dart';
import 'package:today_echo/ui/widgets/speaker_timeline.dart';

import 'helpers.dart';

/// PrismApp 全套委托（与 app.dart 一致；环 13 起无 Material 本地化委托）。
const _delegates = [
  AppLocalizations.delegate,
  AppUiLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
];

/// PrismApp 的 builder（与 helpers.pumpPage 一致，环 13 起无 Material 桥）：
/// 只注入 840 断点（ViewScope）。
Widget _viewScopeBuilder(BuildContext context, Widget? child) =>
    LayoutBuilder(builder: (context, constraints) => AppViewScope(child: child!));

/// pump 样张页：themeMode 控制明暗、textScale 走 platformDispatcher
/// （PrismApp 的 textScale 参数未传时跟随系统因子）、window 控制视口。
/// 默认用超高窗口让八个区块一次性全部构建（懒加载长页走查滚动由
/// [scrollTo] 负责，见交互用例）。
///
/// 不设 disableAnimations：样张页含常驻动画（ActivityIndicator /
/// LoadingBar），固定时长 pump 即可推进；且「减少动态效果」下动画
/// 零时长会跳过弹层转场帧，交互用例按真实动效跑。
Future<void> pumpShowcase(
  WidgetTester tester, {
  prism.ThemeMode themeMode = prism.ThemeMode.light,
  double textScale = 1.0,
  Size window = const Size(1200, 7000),
  Locale locale = const Locale('zh'),
  List<LocalizationsDelegate<dynamic>> delegates = _delegates,
}) async {
  setWindowSize(tester, window);
  tester.platformDispatcher
    ..textScaleFactorTestValue = textScale
    ..localeTestValue = locale
    ..localesTestValue = [locale];
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(
    ProviderScope(
      overrides: const [],
      child: prism.PrismApp(
        locale: locale,
        theme: EchoPrismTheme.light(),
        darkTheme: EchoPrismTheme.dark(),
        themeMode: themeMode,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: delegates,
        builder: _viewScopeBuilder,
        home: const ShowcasePage(),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

/// 滚动到目标可见（样张是懒加载长页，先滚到区块再交互）。
///
/// 不用 scrollUntilVisible：其拖动起点是滚动区中心，会落在多行输入 /
/// 空状态等内层 Scrollable 上（手势被内层吃掉，页面不动）。这里从列表
/// 左内边距（x=8，任何内层滚动区都有 ≥16 的水平 padding）拖动，保证
/// 手势归外层列表；找到后再 ensureVisible 滚进视口，并额外回滚 100px
/// 让目标离开浮动 AppBar 的覆盖区（AppBar 浮在正文上方，贴顶内容会被
/// 盖住点不到）。
Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 60 && finder.evaluate().isEmpty; i++) {
    await tester.dragFrom(const Offset(8, 300), const Offset(0, -350));
    await tester.pump(const Duration(milliseconds: 80));
  }
  expect(finder, findsWidgets, reason: '滚动 60 次仍未构建出目标');
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.dragFrom(const Offset(8, 300), const Offset(0, 100));
  await tester.pump(const Duration(milliseconds: 100));
}

/// 九个区块标题（showcase-spec §1–§8）。
const _sectionTitles = [
  '1 · 列表行区',
  '2 · 卡片区',
  '3 · 表单与控件区',
  '4 · 徽章区',
  '5 · 弹窗与轻提示区',
  '6 · 加载与骨架区',
  '7 · 自绘保留件区',
  '8 · 玻璃对照区',
];

/// P1 修复断言：日历三态真实渲染——
/// 今日环 = 日历内唯一带描边的格子；选中实心 = 唯一填充 primary 的格子；
/// 青瓷点 = 三个样本录音日各一个（明暗两套颜色不同，jadeDotColor 传入）。
void expectCalendarThreeStates(WidgetTester tester, {required Color jadeDotColor}) {
  final scheme = prism.ColorScheme.of(tester.element(find.byType(ShowcasePage)));
  final calendar = find.byKey(const Key('showcase-calendar'));

  expect(
    find.descendant(
      of: calendar,
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).border != null,
      ),
    ),
    findsOneWidget,
    reason: '今日 primary 描边环未渲染（P1：零点日期比较修复）',
  );
  expect(
    find.descendant(
      of: calendar,
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).color == scheme.primary,
      ),
    ),
    findsOneWidget,
    reason: '选中 primary 实心未渲染（P1）',
  );
  expect(
    find.descendant(
      of: calendar,
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).color == jadeDotColor,
      ),
    ),
    findsNWidgets(3),
    reason: '有录音青瓷点未渲染（P1）',
  );
}

void main() {
  // 7.1 M11 专项，必须排在本文件第一个跑：intl 的日期符号表是进程级
  // 全局，后面任何带 GML 委托的 pump 都会顺带初始化日期数据；只有冷
  // 启动下的无 GML pump 能真正证明「样张页不依赖 GML 兜底，日期符号
  // 来自 _SampleCalendar 入口的显式 initializeDateFormatting」（环 13
  // 删 GML 后不崩，环 5 日历迁移沿用同一口径）。
  testWidgets('7.1 日历：无 GML 下 zh/en 两套星期与月年输出（M11 显式初始化）', (tester) async {
    final now = DateTime.now();

    // zh 一遍：星期缩写（DateFormat.E）与月年标题（yMMMM）。
    await pumpShowcase(tester, delegates: _delegates);
    expect(find.text('周一'), findsOneWidget, reason: 'zh 星期缩写未渲染');
    expect(find.text('${now.year}年${now.month}月'), findsOneWidget, reason: 'zh 月年标题未渲染');

    // en 一遍（spec §7.1「中英各验一次」）。
    await pumpShowcase(tester, locale: const Locale('en'), delegates: _delegates);
    expect(find.text('Mon'), findsOneWidget, reason: 'en 星期缩写未渲染');
    const enMonths = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    expect(
      find.text('${enMonths[now.month - 1]} ${now.year}'),
      findsOneWidget,
      reason: 'en 月年标题未渲染',
    );

    expect(tester.takeException(), isNull);
  });

  group('渲染', () {
    testWidgets('亮色：八个区块与关键形态可见', (tester) async {
      await pumpShowcase(tester);

      for (final title in _sectionTitles) {
        expect(find.text(title), findsOneWidget, reason: '缺少区块标题 $title');
      }

      // §1 列表：装饰行 ×6（4 标准 + 2 可选）、ListRow、空状态。
      expect(find.byType(prism.DecorationListItem), findsNWidgets(6));
      expect(find.byType(prism.ListRow), findsWidgets);
      expect(find.byType(prism.NullStatus), findsOneWidget);

      // §2 卡片：可按压 / 选中 / 错误 / 录音状态卡。
      expect(find.byKey(const Key('showcase-card-pressable')), findsOneWidget);
      expect(find.byKey(const Key('showcase-card-selected')), findsOneWidget);
      expect(find.byKey(const Key('showcase-card-error')), findsOneWidget);
      expect(find.byKey(const Key('showcase-recording-card')), findsOneWidget);

      // §3 表单：输入/搜索/密钥/开关/滑条/分段/复选/自组下拉。
      // （SearchField 与 SecretTextFormField 内部各含一个 prism.TextField，
      // 故按 key 断言显式输入框，总数不锁死。）
      expect(find.byKey(const Key('showcase-text-single')), findsOneWidget);
      expect(find.byKey(const Key('showcase-text-multi')), findsOneWidget);
      expect(find.byKey(const Key('showcase-text-disabled')), findsOneWidget);
      expect(find.byType(prism.TextField), findsWidgets);
      expect(find.byType(prism.SecretTextFormField), findsOneWidget);
      expect(find.byType(prism.SearchField), findsOneWidget);
      expect(find.byType(prism.Switch), findsWidgets);
      expect(find.byType(prism.Slider), findsOneWidget);
      expect(find.byType(prism.SegmentedControl<String>), findsOneWidget);
      expect(find.byType(prism.Checkbox), findsOneWidget);
      expect(find.byType(prism.PopupAnchor), findsOneWidget);

      // §4 徽章：MetaChip / TonalChip / Chip / 计数角标「9+」。
      expect(find.byType(prism.MetaChip), findsWidgets);
      expect(find.byType(prism.TonalChip), findsWidgets);
      expect(find.byType(prism.Chip), findsNWidgets(2));
      expect(find.text('9+'), findsOneWidget);

      // §5 弹层：四个触发按钮 + 四个 Banner 按钮 + 上下文菜单。
      expect(find.byKey(const Key('showcase-trigger-dialog')), findsOneWidget);
      expect(find.byKey(const Key('showcase-trigger-danger')), findsOneWidget);
      expect(find.byKey(const Key('showcase-trigger-form')), findsOneWidget);
      expect(find.byKey(const Key('showcase-trigger-sheet')), findsOneWidget);
      expect(find.byKey(const Key('showcase-banner-success')), findsOneWidget);
      expect(find.byKey(const Key('showcase-banner-error')), findsOneWidget);
      expect(find.byType(prism.ContextMenuRegion), findsOneWidget);

      // §6 加载：行内/页面级加载、确定/不确定进度、骨架、加载条。
      expect(find.byType(prism.ActivityIndicator), findsNWidgets(2));
      expect(find.byType(prism.LinearProgressIndicator), findsNWidgets(2));
      expect(find.byType(prism.SkeletonText), findsNWidgets(2));
      // SkeletonText 内部也各含一枚 SkeletonPill（占位胶囊复用）。
      expect(find.byType(prism.SkeletonPill), findsNWidgets(3));
      expect(find.byType(prism.LoadingBar), findsOneWidget);

      // §7 自绘保留件：日历网格、波形、说话人时间轴、步进器。
      expect(find.byKey(const Key('showcase-waveform')), findsOneWidget);
      expect(find.byType(SpeakerTimeline), findsOneWidget);
      expect(find.byKey(const Key('showcase-stepper')), findsOneWidget);

      // P1：日历三态真实渲染（今日环 / 选中实心 / 青瓷点；亮色档青瓷点
      // 用 jadeDeep，UI.md §3.1）。
      expectCalendarThreeStates(tester, jadeDotColor: EchoColors.jadeDeep);

      // §8 玻璃对照：scope/host/pane 结构（折射效果走真机走查）。
      // PrismApp 根上还有全局 LiquidGlassScope + LiquidGlassHost（液体
      // 玻璃档位），故用「至少 4」断言对照区自己的 4 组；pane 只在对园区。
      expect(find.byType(prism.LiquidGlassScope), findsAtLeastNWidgets(4));
      expect(find.byType(prism.LiquidGlassHost), findsAtLeastNWidgets(4));
      expect(find.byType(prism.LiquidGlass), findsNWidgets(4));

      expect(tester.takeException(), isNull);
    });

    testWidgets('暗色：八个区块渲染无异常', (tester) async {
      await pumpShowcase(tester, themeMode: prism.ThemeMode.dark);

      for (final title in _sectionTitles) {
        expect(find.text(title), findsOneWidget, reason: '暗色缺少区块标题 $title');
      }
      expect(find.byType(prism.DecorationListItem), findsNWidgets(6));
      expect(find.byType(prism.PopupAnchor), findsOneWidget);
      expect(find.byType(prism.LiquidGlassScope), findsAtLeastNWidgets(4));
      expect(find.byType(SpeakerTimeline), findsOneWidget);

      // P1：暗色下日历三态同样真实渲染（青瓷点用暗色档 jade）。
      expectCalendarThreeStates(tester, jadeDotColor: EchoColors.jade);

      expect(tester.takeException(), isNull);
    });
  });

  group('textScaler 2.0', () {
    testWidgets('亮色：逐区块滚动构建，无溢出异常', (tester) async {
      await pumpShowcase(tester, textScale: 2.0, window: const Size(1200, 1200));
      for (final title in _sectionTitles) {
        await scrollTo(tester, find.text(title));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('暗色：逐区块滚动构建，无溢出异常', (tester) async {
      await pumpShowcase(
        tester,
        themeMode: prism.ThemeMode.dark,
        textScale: 2.0,
        window: const Size(1200, 1200),
      );
      for (final title in _sectionTitles) {
        await scrollTo(tester, find.text(title));
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('交互', () {
    testWidgets('3.8 自组下拉：展开四选项、勾选当前值、选择后锚点更新', (tester) async {
      await pumpShowcase(tester, window: const Size(1000, 900));
      await scrollTo(tester, find.byKey(const Key('showcase-receive-target')));
      await tester.tap(find.byKey(const Key('showcase-receive-target')));
      await tester.pump(const Duration(milliseconds: 500));

      // 菜单展开：四个选项都在（锚点行当前值 open_id 与菜单项同文案）。
      for (final option in ['open_id', 'user_id', 'chat_id', 'email']) {
        expect(find.text(option), findsWidgets, reason: '菜单缺选项 $option');
      }

      await tester.tap(find.text('email').last);
      // runPicked 在弹层收起动画完成后执行选择回调（源快照回弹路径），
      // 值文本还要一帧，故分两段 pump。
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 400));

      // 锚点当前值 = 普通 Text（环 10 起样张与设置页同构，弃用
      // PopupValueText——BACKLOG P3 零时长 RenderAnimatedSize 断言）。
      // 行内还有标题 Text，值文本是 trailing 里的最后一个。
      final valueFinder = find.descendant(
        of: find.byKey(const Key('showcase-receive-target')),
        matching: find.byType(Text),
      );
      final valueText = tester.widget<Text>(valueFinder.last);
      expect(valueText.data, 'email');
      expect(tester.takeException(), isNull);
    });

    testWidgets('5.1 普通确认弹窗：打开、确认、关闭', (tester) async {
      await pumpShowcase(tester, window: const Size(1000, 900));
      await scrollTo(tester, find.byKey(const Key('showcase-trigger-dialog')));
      await tester.tap(find.byKey(const Key('showcase-trigger-dialog')));
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(prism.AlertDialog), findsOneWidget);
      await tester.tap(find.byKey(const Key('showcase-dialog-confirm')));
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(prism.AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('5.2 危险确认弹窗：最后操作为 dangerInk 显式色', (tester) async {
      await pumpShowcase(tester, window: const Size(1000, 900));
      await scrollTo(tester, find.byKey(const Key('showcase-trigger-danger')));
      await tester.tap(find.byKey(const Key('showcase-trigger-danger')));
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(prism.AlertDialog), findsOneWidget);
      final dangerButton = tester.widget<prism.TextButton>(
        find.byKey(const Key('showcase-danger-confirm')),
      );
      final fg = dangerButton.style!.foregroundColor!.resolve({WidgetState.hovered});
      // 亮色下危险动作前景 = dangerInk（UI.md §2.2a；不用 destructive: true）。
      expect(fg, EchoColors.dangerInk);

      await tester.tap(find.byKey(const Key('showcase-danger-confirm')));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(prism.AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('5.3/5.4 宽屏表单弹窗与侧边 sheet 可打开', (tester) async {
      await pumpShowcase(tester, window: const Size(1000, 900));
      await scrollTo(tester, find.byKey(const Key('showcase-trigger-form')));
      await tester.tap(find.byKey(const Key('showcase-trigger-form')));
      // FormSheetRoute / 侧边 sheet 到达动画较长（deferred push 弹簧），
      // 分三段 pump 让弹层完全就位再交互。
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('新增供应商'), findsOneWidget);
      await tester.tap(find.byKey(const Key('showcase-form-save')));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('新增供应商'), findsNothing);

      await scrollTo(tester, find.byKey(const Key('showcase-trigger-sheet')));
      await tester.tap(find.byKey(const Key('showcase-trigger-sheet')));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('详情扩展'), findsOneWidget);
      await tester.tap(find.text('关闭'));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('详情扩展'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('5.5 Banner：成功提示（info 级）出现并自动消失', (tester) async {
      await pumpShowcase(tester, window: const Size(1000, 900));
      await scrollTo(tester, find.byKey(const Key('showcase-banner-success')));
      await tester.tap(find.byKey(const Key('showcase-banner-success')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('已保存到本机'), findsOneWidget);

      // info 级 3 秒自动消失（BannerLevel.duration），等计时器走完。
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('已保存到本机'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('5.5 Banner 堆叠：宽屏（stackedBanners）连点多条不同文案同时可见', (tester) async {
      // 1200 宽 > 840 桌面断点：PrismApp stackedBanners=true，最多三条堆叠。
      await pumpShowcase(tester, window: const Size(1200, 900));
      for (final key in [
        'showcase-banner-success',
        'showcase-banner-processing',
        'showcase-banner-error',
      ]) {
        await scrollTo(tester, find.byKey(Key(key)));
        await tester.tap(find.byKey(Key(key)));
        await tester.pump(const Duration(milliseconds: 300));
      }

      expect(find.text('已保存到本机'), findsOneWidget, reason: 'info 成功提示应在顶部队列');
      expect(find.text('正在转写，稍后回来'), findsOneWidget, reason: 'info 处理中提示应堆叠');
      expect(find.text('转写失败，已回退本机模型'), findsOneWidget, reason: 'error 提示应堆叠');
      expect(tester.takeException(), isNull);
    });

    testWidgets('6.5 顶栏加载条：开关控制 LoadingBar active', (tester) async {
      await pumpShowcase(tester, window: const Size(1000, 900));
      await scrollTo(tester, find.byKey(const Key('showcase-loading-switch')));

      var bar = tester.widget<prism.LoadingBar>(find.byType(prism.LoadingBar));
      expect(bar.active, isTrue, reason: '样张页默认常显加载条');

      await tester.tap(find.byKey(const Key('showcase-loading-switch')));
      await tester.pump(const Duration(milliseconds: 400));
      bar = tester.widget<prism.LoadingBar>(find.byType(prism.LoadingBar));
      expect(bar.active, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('7.4 步进器：加减可用、边界禁用态正确（自绘 token 版）', (tester) async {
      await pumpShowcase(tester, window: const Size(1000, 900));
      await scrollTo(tester, find.byKey(const Key('showcase-stepper')));

      final minus = find.byKey(const Key('showcase-stepper-minus'));
      final plus = find.byKey(const Key('showcase-stepper-plus'));
      expect(find.text('3 天'), findsOneWidget, reason: '步进器初始值应为 3');

      // 加到上限 10：plus 禁用（边界外不再响应）。
      for (var i = 0; i < 10; i++) {
        await tester.tap(plus);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('10 天'), findsOneWidget);
      expect(tester.widget<prism.IconButton>(plus).onPressed, isNull, reason: '上限时 plus 应禁用');

      // 减回下限 1：minus 禁用；边界再点不越界。
      for (var i = 0; i < 10; i++) {
        await tester.tap(minus);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('1 天'), findsOneWidget);
      expect(tester.widget<prism.IconButton>(minus).onPressed, isNull, reason: '下限时 minus 应禁用');
      await tester.tap(minus);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('1 天'), findsOneWidget, reason: '边界再点不越界');

      // 两态前景必须可区分（P2 复检：原实现启用/禁用同为 onSurfaceVariant，
      // 用户到边界看不出「已禁用」）。禁用 = onSurfaceVariant、启用 =
      // onSurface（§7.4 token 口径 + 审查建议），resolve 两态色值不同。
      final plusButton = tester.widget<prism.IconButton>(plus);
      final scheme = prism.ColorScheme.of(tester.element(find.byType(ShowcasePage)));
      final disabledForeground = plusButton.style!.foregroundColor!.resolve({WidgetState.disabled});
      final enabledForeground = plusButton.style!.foregroundColor!.resolve({});
      expect(disabledForeground, scheme.onSurfaceVariant, reason: '禁用态前景应为 onSurfaceVariant');
      expect(enabledForeground, scheme.onSurface, reason: '启用态前景应为 onSurface');
      expect(enabledForeground, isNot(disabledForeground), reason: '启用/禁用两态前景色值必须不同（P2：禁用态要可感知）');
      expect(tester.takeException(), isNull);
    });

    testWidgets('3.4/3.7 开关与三态复选可点击流转', (tester) async {
      await pumpShowcase(tester, window: const Size(1000, 900));
      await scrollTo(tester, find.byKey(const Key('showcase-switch-ambient')));

      final switchFinder = find.byKey(const Key('showcase-switch-ambient'));
      expect(tester.widget<prism.Switch>(switchFinder).value, isTrue);
      await tester.tap(switchFinder);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<prism.Switch>(switchFinder).value, isFalse);

      await scrollTo(tester, find.byKey(const Key('showcase-checkbox')));
      final checkboxFinder = find.byKey(const Key('showcase-checkbox'));
      expect(tester.widget<prism.Checkbox>(checkboxFinder).value, isNull);
      await tester.tap(checkboxFinder);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<prism.Checkbox>(checkboxFinder).value, isTrue);
      await tester.tap(checkboxFinder);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<prism.Checkbox>(checkboxFinder).value, isFalse);
      await tester.tap(checkboxFinder);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<prism.Checkbox>(checkboxFinder).value, isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  group('调试入口（壳层）', () {
    testWidgets('kDebugMode 侧栏末尾有「样张」，点击进入样张页', (tester) async {
      final backend = await onboardedBackend();
      // 桌面宽（≥840）走 NavigationSidebar 路径。
      setWindowSize(tester, const Size(1200, 800));
      await pumpApp(tester, backend);
      // 桌面侧栏展开态：样张 destination 在末尾（环 4 调试入口）。
      expect(find.text('样张'), findsOneWidget);

      await tester.tap(find.text('样张'));
      // 样张页含常驻动画，不能用 pumpAndSettle，固定 pump。
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(ShowcasePage), findsOneWidget);
      expect(find.text('Prism 验收样张'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
