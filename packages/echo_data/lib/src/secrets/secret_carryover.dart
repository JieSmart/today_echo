/// v5 密钥迁移的第二段：从 `migrated_secrets` 中转表读出旧密钥、供装配层
/// 写入 `config/llm.json` 后清空。
///
/// **两段式迁移的原因**：v5 的表迁移（echo_database.dart 的 onUpgrade）只做
/// 库内搬运——把 app_config 里的三个 `secret.*` 键原样搬进 migrated_secrets
/// 并删除原键；写 JSON 文件不在迁移里做，因为文件 IO 依赖 EchoPaths 的路径
/// 解析，且文件写失败应当可重试（表迁移却必须一次成功），失败语义纠缠。
/// 因此第二段由 app 启动装配层调用本类：`readCarriedSecrets()` 读出三键 →
/// 写入 llm.json（经 LlmConfigRepository.save）→ `clear()` 清空中转表。
/// 中转表里的值同样是**明文密钥**，读出后即清、不落日志。
///
/// 中转表为空（新装、已迁移完、或旧库本无密钥）时 readCarriedSecrets 返回
/// 全空、clear 幂等无害，装配层无需区分「首次迁移」与「日常启动」。
library;

import 'package:echo_core/echo_core.dart';

import '../db/echo_database.dart';

/// 从 `migrated_secrets` 读出的三个旧密钥值；空串 = 该键没有迁出值。
final class CarriedSecrets {
  const CarriedSecrets({this.llmApiKey = '', this.asrApiKey = '', this.feishuAppSecret = ''});

  /// 大模型 API key（原 `secret.llm.api_key`）。
  final String llmApiKey;

  /// 远程 ASR 可选鉴权 key（原 `secret.asr.api_key`）。
  final String asrApiKey;

  /// 飞书应用密钥（原 `secret.feishu.app_secret`）。
  final String feishuAppSecret;

  /// 三键全空 = 没有需要迁移的密钥。
  bool get isEmpty => llmApiKey.isEmpty && asrApiKey.isEmpty && feishuAppSecret.isEmpty;
}

/// `migrated_secrets` 中转表的读取与清空（供 app 装配层第二段迁移调用）。
final class SecretCarryover {
  /// 绑定数据库实例。
  SecretCarryover(this._db);

  final EchoDatabase _db;

  /// 读出中转表里的三个旧密钥（键名与 `ConfigKeys` 的存储键一致）。
  ///
  /// 只认已知的三键；表里出现未知键（理论上不会）忽略不报错。
  Future<CarriedSecrets> readCarriedSecrets() async {
    final query = _db.select<$MigratedSecretsTable, MigratedSecretRow>(_db.migratedSecrets);
    final rows = await query.get();
    String valueFor(String key) {
      for (final row in rows) {
        if (row.id == key) {
          return row.value;
        }
      }
      return '';
    }

    final carried = CarriedSecrets(
      llmApiKey: valueFor(ConfigKeys.llmApiKey),
      asrApiKey: valueFor(ConfigKeys.asrApiKey),
      feishuAppSecret: valueFor(ConfigKeys.feishuAppSecret),
    );
    if (carried.isEmpty) {
      EchoLog.debug('配置', '密钥中转表为空，无需迁移');
    } else {
      EchoLog.info(
        '配置',
        '密钥中转表读取完成：'
            'LLM key ${carried.llmApiKey.isEmpty ? '无' : '有'}，'
            'ASR key ${carried.asrApiKey.isEmpty ? '无' : '有'}，'
            '飞书密钥 ${carried.feishuAppSecret.isEmpty ? '无' : '有'}',
      );
    }
    return carried;
  }

  /// 清空中转表（第二段落盘完成后调用；幂等）。
  Future<void> clear() async {
    final delete = _db.delete<$MigratedSecretsTable, MigratedSecretRow>(_db.migratedSecrets);
    await delete.go();
    EchoLog.debug('配置', '密钥中转表已清空');
  }
}
