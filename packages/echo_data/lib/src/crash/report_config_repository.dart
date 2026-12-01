/// `config/report.json`：崩溃上报配置（当前只有可选的 GitHub token）。
///
/// 文件缺失 / JSON 损坏 / 字段类型不符都回落为空配置（= 无 token，走
/// 手动提交路径），绝不阻断启动。
library;

import 'dart:convert';
import 'dart:io';

import '../paths/echo_paths.dart';

/// 崩溃上报配置。
class CrashReportConfig {
  const CrashReportConfig({this.githubToken = ''});

  /// 具备仓库 issue 写权限的 GitHub token；空 = 不自动上报。
  final String githubToken;

  bool get hasGithubToken => githubToken.trim().isNotEmpty;

  factory CrashReportConfig.fromJson(Map<String, Object?> json) => CrashReportConfig(
    githubToken: json['githubToken'] is String ? (json['githubToken'] as String).trim() : '',
  );

  Map<String, Object?> toJson() => {'githubToken': githubToken};
}

/// `config/report.json` 的读写（不解密，明文只落本机数据根）。
final class ReportConfigRepository {
  ReportConfigRepository(this._paths);

  final EchoPaths _paths;

  Future<CrashReportConfig> load() async {
    try {
      final decoded = jsonDecode(await _paths.reportConfigFile.readAsString());
      if (decoded is! Map) return const CrashReportConfig();
      return CrashReportConfig.fromJson(Map<String, Object?>.from(decoded));
    } catch (_) {
      return const CrashReportConfig();
    }
  }

  /// 原子写；主要给设置/测试与文档里的手动配置示例用（UI 暂不暴露 token）。
  Future<void> save(CrashReportConfig config) async {
    final file = _paths.reportConfigFile;
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(
      const JsonEncoder.withIndent('  ').convert(config.toJson()),
      flush: true,
    );
    await tmp.rename(file.path);
  }
}
