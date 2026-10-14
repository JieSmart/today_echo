# echo_data

今日回响的数据层：drift + SQLite 持久化录音、文字稿（中文全文检索）、每日总结与
设置；密钥存系统钥匙串，另有磁盘空间查询与数据目录解析。

实现 echo_core 的存储契约：`RecordingRepository`、`TranscriptRepository`、
`SummaryRepository`、`SettingsRepository`、`DiskSpace`、`SecretStore`。

## 主要类

- `EchoDatabase`：drift 数据库，负责连接、schema 版本与迁移、FTS5 trigram 全文索引。
- `DriftRecordingRepository` / `DriftTranscriptRepository` / `DriftSummaryRepository` /
  `DriftSettingsRepository`：各仓储实现。文字稿检索 ≥3 字词走 FTS5 trigram MATCH，
  2 字词回退 LIKE（`db/search.dart` 纯函数，含输入转义）。
- `SecureSecretStore`：flutter_secure_storage 实现（macOS 钥匙串 / Android Keystore）。
- `DfDiskSpace`：桌面端（macOS / Linux）用 `df -k` 查剩余空间；Android 运行时抛
  `UnsupportedError`，由 app 层注入平台通道实现。
- `EchoPaths`：application support + `AppIdentity.dataDirName` 的目录解析与创建。

## 测试

```bash
flutter test   # 本包目录（Flutter 包）
```
