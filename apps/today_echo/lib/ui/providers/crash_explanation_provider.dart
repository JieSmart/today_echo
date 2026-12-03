/// 崩溃 AI 归因的服务 provider。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/crash_report/crash_explanation_service.dart';
import 'logging_settings_provider.dart';
import 'providers.dart';

/// 使用用户当前配置的大模型生成崩溃原因；设置里可关。
final crashExplanationServiceProvider = Provider<CrashExplanationService>((ref) {
  return CrashExplanationService(
    llmConfig: ref.watch(llmConfigRepositoryProvider),
    enabled: () => ref.read(loggingSettingsProvider).aiExplain,
  );
});
