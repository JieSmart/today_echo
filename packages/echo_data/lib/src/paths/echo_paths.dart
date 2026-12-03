/// 应用数据目录的解析：macOS 为家目录 `~/.today_echo`，Android 为
/// application support + `AppIdentity.dataDirName`。
library;

import 'dart:async';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../db/echo_database.dart';

/// 数据目录布局。根目录下固定六个子目录：
///
/// - `raw/` 原始录音 WAV
/// - `denoised/` 降噪版 WAV
/// - `summaries/` 每日总结 markdown
/// - `models/` 本地语音模型
/// - `db/` SQLite 数据库文件（`echo.sqlite`）
/// - `config/` 配置文件（`llm.json`，LLM 供应商域）
class EchoPaths {
  /// 用指定根目录构造（测试注入临时目录用）；不自动创建目录。
  EchoPaths(this.root);

  /// 解析默认数据根。
  ///
  /// macOS：家目录下的 `~/.today_echo`（用户点名要的位置；沙盒 Release 下
  /// `$HOME` 是容器家目录，指向随沙盒走，与旧默认的分轨行为一致）。
  /// Android：application support + `AppIdentity.dataDirName`（点开头目录
  /// 在 Android 上不可见也无必要）。
  static Future<EchoPaths> resolve() async {
    if (Platform.isMacOS) {
      final home = Platform.environment['HOME'];
      if (home != null && home.isNotEmpty) {
        return EchoPaths(Directory(p.join(home, '.today_echo')));
      }
    }
    final support = await getApplicationSupportDirectory();
    return EchoPaths(Directory(p.join(support.path, AppIdentity.dataDirName)));
  }

  /// 数据根目录。
  final Directory root;

  /// 原始录音目录。
  Directory get raw => Directory(p.join(root.path, 'raw'));

  /// 降噪版目录。
  Directory get denoised => Directory(p.join(root.path, 'denoised'));

  /// 每日总结目录。
  Directory get summaries => Directory(p.join(root.path, 'summaries'));

  /// 本地模型目录。
  Directory get models => Directory(p.join(root.path, 'models'));

  /// 数据库目录。
  Directory get db => Directory(p.join(root.path, 'db'));

  /// 配置目录（LLM 供应商域的 `llm.json` 与崩溃上报的 `report.json` 所在）。
  Directory get configDir => Directory(p.join(root.path, 'config'));

  /// 崩溃报告目录（`crashes/<时间戳>-<短id>.json`）。
  Directory get crashes => Directory(p.join(root.path, 'crashes'));

  /// 原生崩溃原始文件目录（`crashes/native/native-*.json`）。
  ///
  /// macOS/Android 原生层崩溃时直接落这里；Dart 启动时由
  /// `NativeCrashScanner` 导入成 [CrashReport] 后删除原文件。
  Directory get nativeCrashes => Directory(p.join(crashes.path, 'native'));

  /// 应用日志目录（原生 `native.log`，4MB 轮转保留 1 份旧文件）。
  Directory get logs => Directory(p.join(root.path, 'logs'));

  /// 原生层统一日志（Flutter 行 + Swift 生命周期；崩溃报告从这里读）。
  File get nativeLogFile => File(p.join(logs.path, 'native.log'));

  /// 旧版 Dart 文件日志（`app.log`）；仅保留兼容读取，不再生成新文件。
  File get appLogFile => File(p.join(logs.path, 'app.log'));

  /// 运行标记文件（`{pid, startedAt, version, build}`）。
  ///
  /// 启动时写入、正常退出时删除；崩溃或 SIGKILL 会留下它，下次启动据此
  /// 生成一条 `AbnormalExit` 崩溃报告。
  File get runMarkerFile => File(p.join(logs.path, 'run.json'));

  /// 崩溃上报配置（`config/report.json`，含可选的 GitHub token）。
  File get reportConfigFile => File(p.join(configDir.path, 'report.json'));

  /// LLM 供应商域配置文件（`config/llm.json`）。
  ///
  /// 注意：内容含**明文密钥**，只落本机数据根（应用私有数据目录），
  /// 绝不外发、绝不进日志。
  File get llmConfigFile => File(p.join(configDir.path, 'llm.json'));

  /// SQLite 数据库文件。
  File get dbFile => File(p.join(db.path, databaseFileName));

  /// 创建根目录与全部子目录（幂等），返回自身便于链式调用。
  Future<EchoPaths> ensure() async {
    for (final dir in [
      raw,
      denoised,
      summaries,
      models,
      db,
      configDir,
      crashes,
      nativeCrashes,
      logs,
    ]) {
      await dir.create(recursive: true);
    }
    return this;
  }
}
