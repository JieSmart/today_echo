/// 平台适配壳（环 3b 重写为 Prism 双形态，TECH §2.2.2）：
///
/// - 桌面（ViewScope.isMobile=false，840 断点）：`prism.NavigationSidebar`
///   （可收缩），品牌区 / 底部隐私注记保留（Prism token 化）；
/// - Android / 窄屏：`prism.NavigationDock`（浮动玻璃 dock，拍板 1），
///   正文底部避让 `NavigationDock.insetOf(context)`；
/// - 导航状态由 `currentTabIndexProvider`（0–4，语义对齐 BranchIndex）
///   驱动，页面容器用 IndexedStack 保各 Tab 的 State（等价旧路由
///   indexedStack 语义）；
/// - 导航目标分叉：桌面侧栏只收 4 个 Tab（今天/归置/总结/搜索），设置
///   改为侧栏左下角常驻入口（直开 `showSettingsDialog`，不占 Tab）；
///   Android / 窄屏 dock 仍是 5 项（设置 = 第 5 个 Tab）；
/// - 计数角标（UI.md §4.8）：glyph 行右侧叠自绘小角标（dangerInk 底 +
///   白字，两位及以上显示「9+」），位置按锁 ref 6c47901 的 sidebar.dart /
///   navigation_dock.dart 常量推算，升级 ref 前先核对（M9）；
/// - 未迁移页面的混排期 Material 主题桥在 app.dart 的 PrismApp.builder
///   里包住整个 Navigator（含推入子页与弹窗），本壳不再单独包桥
///   （TECH §2.3.1，环 13 清零步删）。
library;

import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/icons/icons.dart' as icons;
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../l10n/app_localizations.dart';
import '../../services/crash_report/crash_context.dart';
import '../../services/update_controller.dart';
import '../pages/search/search_page.dart';
import '../pages/settings/settings_dialog.dart';
import '../pages/settings/settings_page.dart';
import '../pages/settings/settings_sections.dart';
import '../pages/sort/sort_page.dart';
import '../pages/summary/summary_page.dart';
import '../pages/today/today_page.dart';
import '../providers/providers.dart';
import '../providers/ui_prefs_provider.dart';
import '../theme/theme.dart';

/// 侧栏展开动画时长（对齐锁 ref 6c47901 的 sidebar.dart `_expandDuration`，
/// 品牌区 / 隐私注记与导航条同步伸缩；M9 升级 ref 前先核对）。
const _sidebarExpandDuration = Duration(milliseconds: 250);

/// 锁 ref 6c47901 的 sidebar.dart 常量（角标定位推算用，升级 ref 前核对）。
///
/// 收缩宽须与库内 `compactWidth = max(_compactWidth, windowControls.width)`
/// （sidebar.dart:280）同口径：macOS 喂 `windowControls = Size(70, 28)` 时
/// 库内收缩宽为 70，外层若仍按 48 给宽，库内容（70 宽、图标居中）会被裁
/// 右侧 22px——用户真机报障「收缩态图标只剩左半」。外层动画起点一律取
/// `max(48, windowControls.width)`。
const _sidebarCompactWidth = 48.0;
const _sidebarExpandedWidth = 220.0;

/// 品牌区 / 隐私注记渲染文字所需的最小内容宽（展开动画中间宽度不够时
/// 只留图标，修复真机「启动时 RenderFlex overflow 10px」回归——动画
/// 首帧宽度仍是收缩宽 `max(48, windowControls.width)`（macOS 下 70），
/// `expanded` 标志却已翻转）：
/// - 品牌区：图标 20 + 间距 10 + 品牌名最小可读宽 60（15px 字号约 4
///   个汉字，正好装下「今日回响」）→ 90；
/// - 隐私注记：文字左右 padding 10×2 后仍有约 60px 可读 → 80。
const _brandLabelMinWidth = 90.0;
const _sidebarItemSize = 40.0;
const _sidebarItemGap = 4.0;
const _sidebarToggleGap = 8.0;
const _sidebarVerticalInset = 4.0;
const _sidebarLabelSize = 15.0;

/// 侧栏左下角设置入口渲染「图标 + 文字」所需的最小内容宽（同品牌区 /
/// 隐私注记的 LayoutBuilder 阈值模式）：图标 20 + 间距 8 + 标签最小可读
/// 宽（英文「Settings」15px 一档约 60，textScaler 1.6 时近 100）+ 水平
/// padding 14×2 → 150；不足只留居中图标，展开动画任意中间宽度不溢出。
const _settingsLabelMinWidth = 150.0;

/// 锁 ref 6c47901 的 navigation_dock.dart 常量（dock 角标定位推算用）。
const _dockEdgeMargin = 21.0;
const _dockBarPadding = 4.0;
const _dockMinLensWidth = 84.0;

/// 应用主框架：按 ViewScope 断点选 Prism 侧栏或浮动 dock。
final class AdaptiveScaffold extends ConsumerStatefulWidget {
  const AdaptiveScaffold({super.key});

  @override
  ConsumerState<AdaptiveScaffold> createState() => _AdaptiveScaffoldState();
}

final class _AdaptiveScaffoldState extends ConsumerState<AdaptiveScaffold> {
  /// 侧栏展开态（桌面）；Prism NavigationSidebar 由宿主控制（onToggle）。
  bool _sidebarExpanded = true;

  @override
  void initState() {
    super.initState();
    EchoLog.debug('页面', '主壳初始化');
    // 启动静默检查更新（首帧后触发，不阻塞启动；失败不打扰）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(updateControllerProvider.notifier).check(silent: true);
    });
  }

  @override
  void dispose() {
    EchoLog.debug('页面', '主壳销毁');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = prism.ViewScope.isMobileOf(context);
    final index = ref.watch(currentTabIndexProvider);
    final l10n = AppLocalizations.of(context)!;
    // 崩溃现场的页面线索（尽力而为，不参与业务）。
    CrashContext.instance.recordPage(switch (index) {
      0 => l10n.tabToday,
      1 => l10n.tabSort,
      2 => l10n.tabSummary,
      3 => l10n.tabSearch,
      _ => l10n.tabSettings,
    });

    // 静默检查发现新版本：弹一条 info Banner，点击直达设置「关于」。
    ref.listen<UpdateState>(updateControllerProvider, (previous, next) {
      if (next is UpdateAvailable && previous is! UpdateAvailable) {
        final version = next.result.latest?.version;
        if (version == null) return;
        final l10n = AppLocalizations.of(context)!;
        prism.BannerHost.maybeOf(context)?.show(
          l10n.aboutBannerUpdate(version),
          onTap: () {
            EchoLog.info('界面', '更新 Banner 点击（$version）');
            if (isMobile) {
              ref.read(currentTabIndexProvider.notifier).set(4);
            } else {
              showSettingsDialog(context, initialSection: SettingsGroupId.about);
            }
          },
        );
      }
    });

    // 徽标计数（原型 .nbadge）：归置 tab=待确认数；总结 tab=已确认段数
    // （仅当天还没有总结时）。桌面侧栏 4 项（今天 / 归置 / 总结 / 搜索），
    // dock 5 项（追加设置的 null 位）。
    final pendingCount = ref.watch(pendingCountProvider).value ?? 0;
    final confirmedCount = ref.watch(confirmedCountProvider).value ?? 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final hasTodaySummary =
        (ref.watch(summaryOfDayProvider(today)).value?.markdown ?? '').isNotEmpty;
    final badgeCounts = <int?>[null, pendingCount, hasTodaySummary ? null : confirmedCount, null];

    // 桌面侧栏的 4 个 destination 与 dock 的 5 个 destination 都是真实
    // Tab（BranchIndex 0–3 / 0–4）；设置弹窗只走侧栏左下角按钮直开
    // （见 _desktopShell），selectTab 一律写导航 provider。
    void selectTab(int selected) {
      if (selected == index) return;
      EchoLog.info('界面', '切换页面：$index → $selected（${isMobile ? '窄屏' : '桌面'}）');
      CrashContext.instance.recordAction('切换页面');
      ref.read(currentTabIndexProvider.notifier).set(selected);
    }

    return isMobile
        ? _mobileShell(
            context,
            index: index,
            badgeCounts: [...badgeCounts, null],
            onSelected: selectTab,
          )
        : _desktopShell(context, index: index, badgeCounts: badgeCounts, onSelected: selectTab);
  }

  /// 5 个 Tab 的 IndexedStack 容器（保各 Tab 的 State/滚动位置）。
  Widget _pages(BuildContext context, int index) {
    return IndexedStack(
      index: index,
      children: const [TodayPage(), SortPage(), SummaryPage(), SearchPage(), SettingsPage()],
    );
  }

  /// 桌面（≥840）：品牌区 + 可收缩 Prism 侧栏 + 底部隐私注记。
  Widget _desktopShell(
    BuildContext context, {
    required int index,
    required List<int?> badgeCounts,
    required void Function(int) onSelected,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    final brandName = isEn ? AppIdentity.nameEn : AppIdentity.nameZh;
    final windowControls = prism.ViewScope.windowControlsOf(context);

    final destinations = [
      prism.SidebarDestination(glyph: icons.Glyphs.pin, label: l10n.tabToday),
      prism.SidebarDestination(glyph: icons.Glyphs.sort, label: l10n.tabSort),
      prism.SidebarDestination(glyph: icons.Glyphs.check, label: l10n.tabSummary),
      prism.SidebarDestination(glyph: icons.Glyphs.search, label: l10n.tabSearch),
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 侧栏列：宽度与 NavigationSidebar 同参数伸缩（250ms / Easing.standard
        // 与锁 ref 的 _expandDuration 一致），品牌区 / 隐私注记跟着收展。
        TweenAnimationBuilder<double>(
          tween: Tween(end: _sidebarExpanded ? 1 : 0),
          duration: _sidebarExpandDuration,
          curve: prism.Easing.standard,
          builder: (context, progress, _) {
            // 与锁 ref sidebar.dart:280 compactWidth=max(48, windowControls.width)
            // 同口径，否则外层裁切库内容（macOS 下库内收缩宽 70，旧 48 外层
            // 裁掉图标右半——用户真机报障）。
            final width = lerpDouble(
              math.max(_sidebarCompactWidth, windowControls.width),
              _sidebarExpandedWidth,
              progress,
            )!;
            final expanded = _sidebarExpanded;
            return SizedBox(
              width: width,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _BrandArea(expanded: expanded, brandName: brandName),
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: prism.NavigationSidebar(
                            destinations: destinations,
                            selectedIndex: index,
                            expanded: expanded,
                            onSelected: onSelected,
                            onToggle: () {
                              EchoLog.debug('界面', '侧栏${_sidebarExpanded ? '收起' : '展开'}');
                              setState(() => _sidebarExpanded = !_sidebarExpanded);
                            },
                            windowControls: windowControls,
                          ),
                        ),
                        // 计数角标叠层（UI.md §4.8）：只展开态显示（收缩
                        // 图标条空间不足）。
                        if (expanded)
                          _SidebarBadges(
                            badgeCounts: badgeCounts,
                            windowControlsHeight: windowControls.height,
                          ),
                      ],
                    ),
                  ),
                  // 设置入口（桌面不占导航 Tab）：左下角常驻按钮，直开设置
                  // 弹窗（不走 currentTabIndexProvider——桌面侧栏已无设置
                  // destination，其契约 0–4 是 Tab 语义）。跟随侧栏宽度
                  // 动画：收缩态只留居中图标。
                  _SidebarSettingsButton(
                    expanded: expanded,
                    onPressed: () {
                      EchoLog.info('界面', '侧栏打开设置');
                      CrashContext.instance
                        ..recordPage(l10n.tabSettings)
                        ..recordAction('打开设置');
                      showSettingsDialog(context);
                    },
                  ),
                  // 底部留白与侧栏项视觉平衡（原隐私注记已删——2026-11-25
                  // 用户拍板：辅助说明类文案全清，布局本身发挥解释作用）。
                  const SizedBox(height: 12),
                ],
              ),
            );
          },
        ),
        Expanded(child: _pages(context, index)),
      ],
    );
  }

  /// 窄屏：浮动玻璃 dock + 正文底部避让。
  Widget _mobileShell(
    BuildContext context, {
    required int index,
    required List<int?> badgeCounts,
    required void Function(int) onSelected,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final destinations = [
      prism.NavigationDockDestination(glyph: icons.Glyphs.pin, label: l10n.tabToday),
      prism.NavigationDockDestination(glyph: icons.Glyphs.sort, label: l10n.tabSort),
      prism.NavigationDockDestination(glyph: icons.Glyphs.check, label: l10n.tabSummary),
      prism.NavigationDockDestination(glyph: icons.Glyphs.search, label: l10n.tabSearch),
      prism.NavigationDockDestination(glyph: icons.Glyphs.picker, label: l10n.tabSettings),
    ];

    return Stack(
      children: [
        Positioned.fill(
          child: Padding(
            // 正文底部避让浮动 dock（TECH §2.2.2）。
            padding: EdgeInsets.only(bottom: prism.NavigationDock.insetOf(context)),
            child: _pages(context, index),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: LayoutBuilder(
            builder: (context, constraints) => Stack(
              children: [
                prism.NavigationDock(
                  destinations: destinations,
                  selectedIndex: index,
                  onSelected: onSelected,
                ),
                _DockBadges(badgeCounts: badgeCounts, width: constraints.maxWidth),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 品牌区（原型 .tl-row）：蓝波形图标 + 衬线产品名；收缩态只留图标。
///
/// 展开动画首帧宽度仍是收缩宽 `max(48, windowControls.width)`（无窗口控件
/// 48、macOS 70；展开态 padding 14×2 后内容宽 20 / 42），而 `expanded`
/// 标志已翻转——按布尔渲染 30px 的图标+间距在窄档会右溢出 10px（真机启动
/// 日志回归）。故按 LayoutBuilder 的实际可用宽度决定是否渲染文字：内容宽
/// ≥[_brandLabelMinWidth] 才渲染间距与文字，否则只居中渲染图标，动画任意
/// 中间宽度都不溢出。
///
/// 阈值复核（收缩宽 48→70 后）：收缩态 padding 0、内容宽 = 外层宽 70 < 90
/// （macOS），仍只显示图标；Android windowControls=zero 时同旧 48 口径。
final class _BrandArea extends StatelessWidget {
  const _BrandArea({required this.expanded, required this.brandName});

  final bool expanded;
  final String brandName;

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    final brandIcon = Icon(
      LucideIcons.audioWaveform,
      size: 20,
      color: scheme.primary,
      semanticLabel: brandName,
    );
    return SizedBox(
      height: 56,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: expanded ? 14 : 0),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showLabel = expanded && constraints.maxWidth >= _brandLabelMinWidth;
            return Row(
              mainAxisAlignment: showLabel ? MainAxisAlignment.start : MainAxisAlignment.center,
              children: [
                brandIcon,
                if (showLabel) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      brandName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      // 衬线产品名（UI.md §2.3：衬线只留页面大标题与总结正文；
                      // 品牌名沿用既有衬线记忆，走查校准）。
                      style: TextStyle(
                        fontFamily: EchoFonts.serif,
                        fontFamilyFallback: EchoFonts.serifFallback,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.02,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 侧栏左下角设置入口（桌面不占导航 Tab）：视觉与侧栏项一致——水平
/// padding 14、前景 onSurfaceVariant、行高 40、图标 20。
///
/// 跟随侧栏 250ms 宽度动画：展开态图标+文字左对齐（按钮按内容宽取自然
/// 宽后整体靠左，内部仍是 TextButton.icon 的居中内容）；收缩态 / 动画
/// 中间宽度不足（< [_settingsLabelMinWidth]）时只渲染图标并居中。同
/// 品牌区 / 隐私注记的 LayoutBuilder 阈值模式，textScaler 放大不溢出
/// （标签在 TextButton 的 Flexible 内，极窄时省略而非溢出）。
/// 全程包 Tooltip（DESIGN §3.5：图标按钮带语义标签）——收缩态只剩图标
/// 时读屏与悬停都能识别（prism TextButton 自身不传 tooltip，ref
/// 6c47901 common_button.dart `tooltip: null`）。
final class _SidebarSettingsButton extends StatelessWidget {
  const _SidebarSettingsButton({required this.expanded, required this.onPressed});

  final bool expanded;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final showLabel = expanded && constraints.maxWidth >= _settingsLabelMinWidth;
        return Align(
          alignment: showLabel ? AlignmentDirectional.centerStart : Alignment.center,
          // 收缩态只剩图标时读屏与悬停都能识别（prism TextButton 自身不传
          // tooltip，ref 6c47901 common_button.dart `tooltip: null`）。
          child: prism.Tooltip(
            message: l10n.tabSettings,
            child: prism.TextButton.icon(
              key: const Key('sidebar-settings'),
              style: prism.ButtonStyle.from(
                foregroundColor: scheme.onSurfaceVariant,
                // 高度 40 对齐侧栏项；宽度让内容自然宽（默认 minWidth 64 会
                // 撑破无 windowControls 时的 48 宽收缩条）。
                minimumSize: const Size(0, 40),
                iconSize: 20,
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              onPressed: onPressed,
              // 收缩态只留居中图标：label 传空占位（TextButton.icon 要求
              // label 非 null）。
              label: showLabel
                  ? Text(l10n.tabSettings, maxLines: 1, overflow: TextOverflow.ellipsis)
                  : const SizedBox.shrink(),
              icon: icons.GlyphIcon(icons.Glyphs.picker),
            ),
          ),
        );
      },
    );
  }
}

/// 侧栏计数角标叠层（UI.md §4.8）：在 NavigationSidebar 的 glyph 行右侧
/// 叠自绘小角标。
///
/// 位置按锁 ref 6c47901 的 sidebar.dart 内部布局推算（顶部 windowControls
/// 留白 + 切换钮一行 + 8 间隔后，每个目的行高 = itemSize + 缩放增量 +
/// itemGap）；M9 升级 ref 前先核对本推算。极短窗口 + 高 textScaler 下
/// 列表滚动的偏移不在本推算内（走查校准项）。
final class _SidebarBadges extends StatelessWidget {
  const _SidebarBadges({required this.badgeCounts, required this.windowControlsHeight});

  final List<int?> badgeCounts;
  final double windowControlsHeight;

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final itemHeight = _sidebarItemSize + textScaler.scale(_sidebarLabelSize) - _sidebarLabelSize;
    final stride = itemHeight + _sidebarItemGap;
    // 第一行目的地的 top：windowControls 留白 + verticalInset + 切换钮行
    // （高度 = stride）+ toggleGap。
    final firstRowTop = windowControlsHeight + _sidebarVerticalInset + stride + _sidebarToggleGap;
    return Stack(
      children: [
        for (var i = 0; i < badgeCounts.length; i++)
          if (badgeCounts[i] != null && badgeCounts[i]! > 0)
            Positioned(
              key: ValueKey('side-nav-badge-$i'),
              right: 7,
              top: firstRowTop + i * stride,
              height: stride,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: _NavCountBadge(count: badgeCounts[i]!),
              ),
            ),
      ],
    );
  }
}

/// 浮动 dock 的计数角标叠层：按目的地在 dock 条内的实际均分位推算 x。
///
/// 位置镜像锁 ref 6c47901 的 navigation_dock.dart 实际布局（审查员公式
/// 校正版，2026-11-23 实录：旧「min(5×86+16=446) 封顶模型」在 600px 窗
/// 口偏 41–49px、839px 时「今天」角标落到「归置」item 上）：
/// - `NavigationDock` 的 Padding 去掉两侧 `_edgeMargin`（21×2）后，
///   Row 里唯一 Flexible 让 `FloatingNavigationBar` 恒占满剩余宽
///   （5 个 destination 时 ConstrainedBox maxWidth=infinity，锁 ref
///   navigation_dock.dart:357-362）；
/// - bar 内 `Padding(all: _barPadding)` 后 LayoutBuilder 量到
///   span = W - 2×21 - 2×4 = W - 50，库内 `_dockLayout` 再减
///   2×barPadding 均分：pitch = (W - 58) / count（开放档，pitch+8 ≥ 84；
///   5 档下 W < 442 才进入 closed 档，按库内同式回退）；
/// - 条目 Row 起点 = 21（edgeMargin）+ 4（barPadding）+ 4（inset），
///   即 item 中心 = 29 + (i + 0.5) × pitch。
/// M9 升级 ref 前先核对本推算。
final class _DockBadges extends StatelessWidget {
  const _DockBadges({required this.badgeCounts, required this.width});

  final List<int?> badgeCounts;
  final double width;

  @override
  Widget build(BuildContext context) {
    final count = badgeCounts.length;
    // 镜像库内 _dockLayout（navigation_dock.dart `_dockLayout`）。
    final span = math.max(0.0, width - _dockEdgeMargin * 2 - _dockBarPadding * 2);
    final pitch = (span - _dockBarPadding * 2) / count;
    final (itemWidth, inset) = pitch + _dockBarPadding * 2 >= _dockMinLensWidth
        ? (pitch, _dockBarPadding)
        : (() {
            final lens = math.min(_dockMinLensWidth, span);
            final closed = (span - lens) / (count - 1);
            return (closed, (lens - closed) / 2);
          })();
    // 条目 Row 起点 = edgeMargin + barPadding + inset（窗口坐标）。
    final rowLeft = _dockEdgeMargin + _dockBarPadding + inset;
    double itemCenter(int i) => rowLeft + (i + 0.5) * itemWidth;

    return Stack(
      children: [
        for (var i = 0; i < count; i++)
          if (badgeCounts[i] != null && badgeCounts[i]! > 0)
            Positioned(
              key: ValueKey('dock-badge-$i'),
              left: itemCenter(i) - 8,
              top: 5,
              child: _NavCountBadge(count: badgeCounts[i]!),
            ),
      ],
    );
  }
}

/// 自绘小角标（UI.md §4.8）：dangerInk 底 + 白字，两位及以上显示「9+」
/// （表意按「≥2 位数字显示 9+」实现，走查校准）。尺寸随 textScaler，
/// 不撑破导航项（'9+' 封顶保窄）。
final class _NavCountBadge extends StatelessWidget {
  const _NavCountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final label = count >= 10 ? '9+' : '$count';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: EchoColors.dangerInk,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          // 深底上的白字（自绘件深/亮档例外，UI.md §3.2；本文件不 import
          // material，Colors 不在 widgets 导出）。
          color: const Color(0xFFFFFFFF),
          fontSize: 10,
          height: 1.2,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
