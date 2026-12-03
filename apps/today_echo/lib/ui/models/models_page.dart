/// 设置 → 本机语音模型：独立的整屏页面，可随时查看环境、切换质量档位、暂停或继续下载。
///
/// 环 11（TECH §3.8）全 Prism：`PrismScaffold` + `ScaffoldBar` + `AppBar`
/// （返回键 = Prism Glyph），限宽居中，跟随系统亮暗（无整页换肤）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as icons;
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../l10n/app_localizations.dart';
import '../widgets/page_layout.dart';
import 'model_setup_panel.dart';

final class ModelsPage extends StatefulWidget {
  const ModelsPage({super.key});

  @override
  State<ModelsPage> createState() => _ModelsPageState();
}

final class _ModelsPageState extends State<ModelsPage> {
  @override
  void initState() {
    super.initState();
    EchoLog.debug('页面', '进入「本机语音模型」页');
  }

  @override
  void dispose() {
    EchoLog.debug('页面', '离开「本机语音模型」页');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final wide = MediaQuery.sizeOf(context).width >= wideContentBreakpoint;
    return prism.PrismScaffold(
      bar: prism.ScaffoldBar(
        isCompact: prism.ScaffoldSurface.of(context).isCompact,
        listenable: const AlwaysStoppedAnimation(false),
        loading: const AlwaysStoppedAnimation(false),
        builder: (_) => prism.AppBar(
          leading: prism.IconButton(
            tooltip: l10n.back,
            onPressed: () {
              EchoLog.debug('界面', '本机语音模型页点击返回');
              Navigator.of(context).maybePop();
            },
            icon: const icons.GlyphIcon(icons.Glyphs.chevronBack),
          ),
          title: Text(l10n.modelsTitle),
        ),
      ),
      // PrismScaffold 已把 bar 高度写进 body 的 MediaQuery 顶部 inset，
      // 这里只保底部系统避让，不再叠 SafeArea(top)。
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 8, wide ? 24 : 16, 40),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: const ModelSetupPanel(),
            ),
          ),
        ),
      ),
    );
  }
}
