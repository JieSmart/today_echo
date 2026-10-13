/// 设置 → 本机语音模型：独立的整屏页面，可随时查看环境、切换质量档位、暂停或继续下载。
library;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import 'aurora.dart';
import 'model_setup_panel.dart';

final class ModelsPage extends StatelessWidget {
  const ModelsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Theme(
      data: Aurora.theme(Theme.of(context)),
      child: Scaffold(
        backgroundColor: Aurora.night,
        appBar: AppBar(centerTitle: false, title: Text(l10n.modelsTitle)),
        extendBodyBehindAppBar: true,
        body: AuroraBackground(
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(32, 16, 32, 40),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: const ModelSetupPanel(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
