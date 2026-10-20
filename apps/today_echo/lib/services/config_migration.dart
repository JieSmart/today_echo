/// 一次性迁移：旧版散落在系统钥匙串与数据目录小文件里的配置搬进 SQLite。
///
/// 旧载体：
/// - `<modelsRoot>/tier.txt`：已安装模型档位（`model.tier`）；
/// - `<dataRoot>/state.json`：`{"listening": true|false}`（`state.listening`）；
/// - `<dataRoot>/.first_launch_done`：首启标记（`flags.firstLaunchDone`）；
/// - 系统钥匙串里的 `llm.api_key` / `feishu.app_secret`（`secret.*`）。
///
/// 迁移完成后写 `flags.configMigrated=true`，之后启动不再触碰旧载体。
/// 所有步骤单步隔离：一步失败只记日志，不阻断其余步骤与启动。
library;

import 'dart:convert';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/foundation.dart';

/// 旧版配置的导入器（幂等：已迁移过直接返回）。
final class LegacyConfigImporter {
  LegacyConfigImporter({
    required this._config,
    required this._legacySecrets,
    required this._dataRoot,
    required this._modelsRoot,
    this._onError,
  });

  final ConfigStore _config;

  /// 旧钥匙串读取器；只在迁移期使用，读到值后会删除对应条目。
  final SecretStore _legacySecrets;

  final Directory _dataRoot;
  final Directory _modelsRoot;
  final void Function(Object error, StackTrace stack)? _onError;

  /// 执行迁移。任何单步失败都不抛出，仅回调 [_onError]。
  Future<void> run() async {
    if (await _alreadyMigrated()) {
      return;
    }
    await _step('模型档位', _importTierMarker);
    await _step('监听状态', _importListeningState);
    await _step('首启标记', _importFirstLaunchFlag);
    await _step('密钥', _importSecrets);
    await _step('迁移完成标记', () => _config.write(ConfigKeys.configMigrated, 'true'));
  }

  /// 读迁移标记；读失败按「未迁移」处理，后续步骤各自隔离失败。
  Future<bool> _alreadyMigrated() async {
    try {
      return await _config.read(ConfigKeys.configMigrated) == 'true';
    } catch (error, stack) {
      _onError?.call(error, stack);
      _log('读取迁移标记失败：$error');
      return false;
    }
  }

  Future<void> _step(String label, Future<void> Function() action) async {
    try {
      await action();
    } catch (error, stack) {
      _onError?.call(error, stack);
      // 单步失败只记日志：不阻断后续步骤，也不阻断启动。迁移标记照常写入，
      // 避免每次启动重复尝试同一个坏载体（旧文件已尽力清理）。
      _log('迁移$label失败：$error');
    }
  }

  /// 旧档位文件 → `model.tier`，成功写入后删文件。
  Future<void> _importTierMarker() async {
    final marker = File('${_modelsRoot.path}${Platform.pathSeparator}tier.txt');
    if (!marker.existsSync()) return;
    if (await _config.read(ConfigKeys.modelTier) != null) {
      marker.deleteSync();
      return;
    }
    final tier = marker.readAsStringSync().trim();
    for (final t in ModelTier.values) {
      if (t.name == tier) {
        await _config.write(ConfigKeys.modelTier, t.name);
        break;
      }
    }
    // 无效值也删掉：内容已无从使用，留着只会在每次启动重复读取。
    marker.deleteSync();
  }

  /// 旧 `state.json` → `state.listening`，无论解析成败都删文件。
  Future<void> _importListeningState() async {
    final stateFile = File('${_dataRoot.path}${Platform.pathSeparator}state.json');
    if (!stateFile.existsSync()) return;
    try {
      if (await _config.read(ConfigKeys.listening) == null) {
        final decoded = jsonDecode(stateFile.readAsStringSync());
        if (decoded is Map && decoded['listening'] is bool) {
          await _config.write(ConfigKeys.listening, (decoded['listening'] as bool).toString());
        }
      }
    } catch (error, stack) {
      _onError?.call(error, stack);
      _log('解析旧 state.json 失败：$error');
    } finally {
      if (stateFile.existsSync()) stateFile.deleteSync();
    }
  }

  /// 旧首启标记文件 → `flags.firstLaunchDone`。
  Future<void> _importFirstLaunchFlag() async {
    final marker = File('${_dataRoot.path}${Platform.pathSeparator}.first_launch_done');
    if (!marker.existsSync()) return;
    await _config.write(ConfigKeys.firstLaunchDone, 'true');
    marker.deleteSync();
  }

  /// 旧钥匙串条目 → `secret.*` 配置键，随后删除钥匙串条目（失败只记日志）。
  Future<void> _importSecrets() async {
    const pairs = {
      SecretKeys.llmApiKey: ConfigKeys.llmApiKey,
      SecretKeys.feishuAppSecret: ConfigKeys.feishuAppSecret,
    };
    for (final entry in pairs.entries) {
      final legacyKey = entry.key;
      final configKey = entry.value;
      if (await _config.read(configKey) != null) {
        // 库里已有值（如用户已在新版重填）：旧条目也清掉，避免两处并存。
        await _deleteLegacySecret(legacyKey);
        continue;
      }
      final String? value;
      try {
        value = await _legacySecrets.read(legacyKey);
      } catch (error, stack) {
        // 单个键读取失败不影响另一个键；钥匙串整体不可用时两个键都跳过。
        _onError?.call(error, stack);
        _log('读取旧钥匙串条目 $legacyKey 失败：$error');
        continue;
      }
      if (value == null || value.isEmpty) continue;
      await _config.write(configKey, value);
      await _deleteLegacySecret(legacyKey);
    }
  }

  Future<void> _deleteLegacySecret(String key) async {
    try {
      await _legacySecrets.write(key, null);
    } catch (error, stack) {
      // 删不掉钥匙串条目不影响新库已可读；下次迁移已完成不会再尝试。
      _onError?.call(error, stack);
      _log('删除旧钥匙串条目 $key 失败：$error');
    }
  }

  void _log(String message) {
    debugPrint('今日回响配置迁移：$message');
  }
}
