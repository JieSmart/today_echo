/// drift 表定义：录音片段、句子（文字稿）、每日总结、设置。
///
/// 时间一律以 Unix 毫秒整数存储，避免 drift 对 DateTime 的隐式映射；
/// 领域模型与行的相互转换在各 repository 中完成。
library;

import 'package:drift/drift.dart';

import 'package:echo_core/echo_core.dart';

/// 录音片段表。
@DataClassName('RecordingRow')
@TableIndex(name: 'idx_recordings_started_at', columns: {#startedAtMs})
@TableIndex(name: 'idx_recordings_status', columns: {#status})
@TableIndex(name: 'idx_recordings_triage', columns: {#triage})
class Recordings extends Table {
  /// 由开始时间生成的唯一 id（如 `20261012-093015-123`）。
  TextColumn get id => text()();

  /// 第一帧（含预录）的墙钟时间，Unix 毫秒。
  IntColumn get startedAtMs => integer()();

  /// 实际写入的音频时长，毫秒。
  IntColumn get durationMs => integer()();

  /// 原始录音 WAV 的绝对路径。
  TextColumn get rawPath => text()();

  /// 降噪版 WAV 的绝对路径；未生成时为 null。
  TextColumn get denoisedPath => text().nullable()();

  /// 后处理状态（recorded / denoised / completed / failed）。
  IntColumn get status => intEnum<ProcessingStatus>()();

  /// 失败原因；仅 [ProcessingStatus.failed] 时非空。
  TextColumn get error => text().nullable()();

  /// 任务意义三分类（processing / pending / confirmed / rejected）。
  /// v2 起新增；旧行迁移时按 status 推导初值。
  IntColumn get triage =>
      intEnum<TriageStatus>().withDefault(Constant(TriageStatus.processing.index))();

  /// 三分类附注（如「判定请求失败，自动重试中」）。
  TextColumn get triageNote => text().nullable()();

  /// 进入「最近删除」的时刻（Unix 毫秒）；仅 rejected 时非空。
  IntColumn get trashedAtMs => integer().nullable()();

  /// 「最近删除」保留天数；仅 rejected 时非空。
  IntColumn get trashRetentionDays => integer().nullable()();

  /// 片段标题（判定时生成的一句话概括）。
  TextColumn get title => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 一句话（文字稿行），主键为 (recordingId, idx)。
///
/// 被全文索引 `utterances_fts`（见 echo_database.dart）以触发器同步。
@DataClassName('UtteranceRow')
@TableIndex(name: 'idx_utterances_recording', columns: {#recordingId})
class Utterances extends Table {
  /// 所属录音片段；删除片段时级联删除全部句子。
  TextColumn get recordingId => text().references(Recordings, #id, onDelete: KeyAction.cascade)();

  /// 句子在片段内的序号（0 起）。
  IntColumn get idx => integer()();

  /// 相对片段开头，毫秒。
  IntColumn get startMs => integer()();
  IntColumn get endMs => integer()();

  /// 识别出的文字。列名不能叫 `text`：与 drift 的 `text()` DSL 函数同名会导致
  /// 生成器无法解析；FTS 虚表列名与之保持一致。
  TextColumn get body => text()();

  /// 说话人编号（0 起）；未做说话人分离时为 null。
  IntColumn get speaker => integer().nullable()();

  @override
  Set<Column> get primaryKey => {recordingId, idx};
}

/// 每日总结，主键为本地日期 `YYYY-MM-DD`。
@DataClassName('SummaryRow')
class Summaries extends Table {
  /// 所属日期（本地时区），格式 `YYYY-MM-DD`。
  TextColumn get day => text()();
  TextColumn get markdown => text()();

  /// 生成时间，Unix 毫秒。
  IntColumn get generatedAtMs => integer()();

  /// 生成所用的模型名，如 `glm-4.7`。
  TextColumn get model => text()();

  /// 本地 markdown 文件路径。
  TextColumn get localPath => text().nullable()();

  /// 推送到飞书后得到的云文档链接。
  TextColumn get feishuDocUrl => text().nullable()();

  @override
  Set<Column> get primaryKey => {day};
}

/// 每周总结（「本周回响」），主键为该周周一的本地日期 `YYYY-MM-DD`。
///
/// 输入是本周各天的每日总结（不是片段行），与 [Summaries] 相互独立：
/// 周总结不参与每日总结的覆盖 / 重生成逻辑，重生成周总结只覆盖同周。
@DataClassName('WeeklySummaryRow')
class WeeklySummaries extends Table {
  /// 该周周一（本地时区），格式 `YYYY-MM-DD`。
  TextColumn get weekStart => text()();
  TextColumn get markdown => text()();

  /// 生成时间，Unix 毫秒。
  IntColumn get generatedAtMs => integer()();

  /// 生成所用的模型名；未调用模型（本周无任何日总结）时为空串。
  TextColumn get model => text()();

  /// 本地 markdown 文件路径（`summaries/weekly-YYYY-MM-DD.md`）。
  TextColumn get localPath => text().nullable()();

  /// 推送到飞书后得到的云文档链接。
  TextColumn get feishuDocUrl => text().nullable()();

  @override
  Set<Column> get primaryKey => {weekStart};
}

/// 应用设置，单行表（id 恒为 1），[AppSettings] 的 JSON 序列化。
@DataClassName('SettingsRow')
class Settings extends Table {
  /// 恒为 1：保证整表只有一行。
  IntColumn get id => integer()();

  /// [AppSettings.toJson] 的结果。
  TextColumn get payload => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 应用配置键值表（密钥、模型档位、监听/首启标记等，非机密文本一并放这里）。
///
/// 值统一以字符串存储（布尔用 `'true'` / `'false'`），键名见 `ConfigKeys`。
@DataClassName('AppConfigRow')
class AppConfigEntries extends Table {
  /// 表名固定为 `app_config`：迁移与诊断 SQL 里直接引用。
  @override
  String get tableName => 'app_config';

  TextColumn get key => text()();

  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// v5 迁移的密钥中转表：SQLite 密钥迁往 `config/llm.json`（LLM 供应商域）的
/// 两段式迁移里，第一段把三个 `secret.*` 键的值原样搬进这张表、随即删除
/// app_config 里的原键；第二段由 app 启动装配层读出写入 llm.json 后清空
/// （见 `SecretCarryover`）。
///
/// 为什么不直接在迁移里写 JSON 文件：drift 的 `onUpgrade` 回调里做文件 IO
/// 依赖 EchoPaths 的路径解析与文件系统，测试性差、失败语义也纠缠（表迁移
/// 必须成功，文件写失败却应可重试），所以拆成「库内中转 + 装配层落盘」两段。
@DataClassName('MigratedSecretRow')
class MigratedSecrets extends Table {
  /// 表名固定为 `migrated_secrets`：迁移 SQL 与 `SecretCarryover` 直接引用。
  @override
  String get tableName => 'migrated_secrets';

  /// 原 app_config 键名（含 `secret.` 前缀，如 `secret.llm.api_key`）。
  TextColumn get id => text()();

  /// 原键的明文值。
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {id};
}
