/// 设置 → 本机语音模型：独立的整屏页面，可随时查看环境、切换质量档位、暂停或继续下载。
/// 标准 Scaffold + 限宽居中，跟随系统亮暗（无整页换肤）。
library;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../widgets/page_layout.dart';
import 'model_setup_panel.dart';

final class ModelsPage extends StatelessWidget {
  const ModelsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final wide = MediaQuery.sizeOf(context).width >= wideContentBreakpoint;
    return Scaffold(
      appBar: AppBar(centerTitle: false, title: Text(l10n.modelsTitle)),
      body: SafeArea(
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
