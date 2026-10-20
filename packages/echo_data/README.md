# echo_data

今日回响的数据层：drift + SQLite 持久化录音、文字稿（中文全文检索）、每日总结与
设置；全部配置（含大模型 / 飞书凭据、模型档位、监听与首启标记）统一存本机数据库，
另有磁盘空间查询与数据目录解析。

实现 echo_core 的存储契约：`RecordingRepository`、`TranscriptRepository`、
`SummaryRepository`、`SettingsRepository`、`ConfigStore`、`DiskSpace`、`SecretStore`。

## 主要类

- `EchoDatabase`：drift 数据库，负责连接、schema 版本与迁移、FTS5 trigram 全文索引。
- `DriftRecordingRepository` / `DriftTranscriptRepository` / `DriftSummaryRepository` /
  `DriftSettingsRepository`：各仓储实现。文字稿检索 ≥3 字词走 FTS5 trigram MATCH，
  2 字词回退 LIKE（`db/search.dart` 纯函数，含输入转义）。
- `DriftConfigStore`：`app_config` 键值表（`ConfigStore` 实现），存模型档位、监听 /
  首启标记等配置，值为 null 等价删除。
- `SqliteSecretStore`：密钥的 SQLite 实现，逻辑键加 `secret.` 前缀存同一张表；
  明文存库，安全性依赖应用私有数据目录的文件权限，不再使用系统钥匙串。
- `DfDiskSpace`：桌面端（macOS / Linux）用 `df -k` 查剩余空间；Android 运行时抛
  `UnsupportedError`，由 app 层注入平台通道实现。
- `EchoPaths`：application support + `AppIdentity.dataDirName` 的目录解析与创建。

## 测试

```bash
flutter test   # 本包目录（Flutter 包）
```
