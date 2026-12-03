/// 今日回响的核心层（纯 Dart，不依赖 Flutter）。
///
/// 包含：领域模型、各模块之间的接口契约、配置，以及不依赖平台的业务逻辑
/// （自动录音状态机、后处理流水线、每日总结调度）。
library;

export 'package:echo_logging/echo_logging.dart';

export 'src/config/app_identity.dart';
export 'src/config/recorder_config.dart';
export 'src/contracts/audio.dart';
export 'src/contracts/control.dart';
export 'src/contracts/crash_report.dart';
export 'src/contracts/llm.dart';
export 'src/contracts/platform.dart';
export 'src/contracts/speech.dart';
export 'src/contracts/storage.dart';
export 'src/contracts/summary.dart';
export 'src/contracts/update.dart';
export 'src/crash/crash_issue.dart';
export 'src/crash/crash_report.dart';
export 'src/crash/crash_report_sanitizer.dart';
export 'src/models/app_settings.dart';
export 'src/models/daily_summary.dart';
export 'src/models/llm_provider.dart';
export 'src/models/model_setup.dart';
export 'src/models/recording.dart';
export 'src/models/transcript.dart';
export 'src/models/triage.dart';
export 'src/models/weekly_summary.dart';
export 'src/pipeline/assign_speakers.dart';
export 'src/pipeline/post_processor.dart';
export 'src/pipeline/transcript_merge.dart';
export 'src/pipeline/wav_health.dart';
export 'src/recorder/auto_recorder.dart';
export 'src/recorder/level_normalizer.dart';
export 'src/recorder/streak.dart';
export 'src/retention/retention_cleaner.dart';
export 'src/storage/storage_path_realign.dart';
export 'src/summary/daily_summary_service.dart';
export 'src/summary/text_file_writer.dart';
export 'src/summary/weekly_summary_service.dart';
