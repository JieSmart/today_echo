/// Prism 验收样张页（环 4，showcase-spec.md 实现）。
///
/// 把迁移涉及的全部界面形态放进一页（可滚动长页），作为后续每个迁移块的
/// 走查对照基准：
///
/// - 骨架：`PrismScaffold` + `ScaffoldBar`（内含 `AppBar` 与页面级
///   `LoadingBar`，`loading` 由 §6.5 开关控制）+ `PrismListView` 长页；
/// - 九个大区（showcase-spec §1–§8 + §9 规程说明）各自用
///   `generateSection(title:, items:, footer:)` 组织，footer 是走查时照着念
///   的验收要点；
/// - 页面只 import prism_ui + 自绘保留件，**不 import material.dart**
///   （showcase-spec §0 硬约束：样张页是清零后的形态基准）；
/// - 明暗与 textScaler 2.0 不做多实例并排（单引擎单主题），走
///   「同一页面跑多遍」规程（showcase-spec §9），测试覆盖在
///   `test/showcase_test.dart`；
/// - 语义色纪律（UI.md §2.2a）：不出现库默认绿/橙，危险动作显式传
///   dangerInk，Banner 成功/处理中只用 info 级；
/// - 调试入口：adaptive_scaffold 在 kDebugMode 下追加「样张」destination
///   （release 树不可达）。
library;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'sections/badge_section.dart';
import 'sections/card_section.dart';
import 'sections/form_section.dart';
import 'sections/glass_section.dart';
import 'sections/list_section.dart';
import 'sections/loading_section.dart';
import 'sections/overlay_section.dart';
import 'sections/self_drawn_section.dart';
import 'showcase_state.dart';

/// Prism 验收样张页。
final class ShowcasePage extends StatefulWidget {
  const ShowcasePage({super.key});

  @override
  State<ShowcasePage> createState() => _ShowcasePageState();
}

final class _ShowcasePageState extends State<ShowcasePage> {
  final _state = ShowcaseState();

  /// 区块构建器（顺序即 showcase-spec §1–§8 编号）。
  static const _builders = <ShowcaseSectionBuilder>[
    listSection,
    cardSection,
    formSection,
    badgeSection,
    overlaySection,
    loadingSection,
    selfDrawnSection,
    glassSection,
  ];

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sections = [for (final build in _builders) build(context, _state, _refresh)];
    return prism.PrismScaffold(
      bar: prism.ScaffoldBar(
        isCompact: false,
        // 页面无滚动监听；骨架层加载条由 §6.5 开关驱动。
        listenable: const AlwaysStoppedAnimation<bool>(false),
        loading: _state.loadingBar,
        builder: (_) => const prism.AppBar(title: Text('Prism 验收样张')),
      ),
      // BannerHost 包住整个 body：§5.5 的轻提示从页面顶部出现（环 10
      // 全局 BannerHost 落点之外的局部演示宿主）。
      body: prism.BannerHost(
        stacked: true,
        topInset: 0,
        child: prism.PrismListView(
          itemCount: sections.length,
          itemBuilder: (_, index) => sections[index],
          gap: 14,
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }

  void _refresh() => setState(() {});
}
