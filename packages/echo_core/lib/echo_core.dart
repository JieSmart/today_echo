/// 今日回响的核心层（纯 Dart，不依赖 Flutter）。
///
/// 包含：领域模型、各模块之间的接口契约、配置，以及不依赖平台的业务逻辑
/// （自动录音状态机、后处理流水线、每日总结调度）。
library;

export 'src/config/app_identity.dart';
export 'src/config/recorder_config.dart';
export 'src/contracts/audio.dart';
export 'src/contracts/control.dart';
export 'src/contracts/platform.dart';
export 'src/contracts/speech.dart';
export 'src/contracts/storage.dart';
export 'src/contracts/summary.dart';
export 'src/models/app_settings.dart';
export 'src/models/daily_summary.dart';
export 'src/models/recording.dart';
export 'src/models/transcript.dart';
