/// echo_data 包入口：drift 数据库、各仓储实现、配置与密钥存储、磁盘空间与数据目录。
///
/// app 层从这里导入全部公开类型；契约（接口与模型）来自 echo_core。
library;

export 'src/crash/crash_report_store.dart';
export 'src/crash/report_config_repository.dart';
export 'src/db/echo_database.dart';
export 'src/db/search.dart';
export 'src/disk/df_disk_space.dart';
export 'src/log/rotating_file_log_sink.dart';
export 'src/paths/data_root_pointer.dart';
export 'src/paths/echo_paths.dart';
export 'src/repositories/config_store.dart';
export 'src/repositories/llm_config_repository.dart';
export 'src/repositories/recording_repository.dart';
export 'src/repositories/settings_repository.dart';
export 'src/repositories/summary_repository.dart';
export 'src/repositories/transcript_repository.dart';
export 'src/repositories/weekly_summary_repository.dart';
export 'src/secrets/secret_carryover.dart';
export 'src/secrets/sqlite_secret_store.dart';
