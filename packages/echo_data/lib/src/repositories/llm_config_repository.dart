/// `LlmConfigRepository` 的文件实现：数据根下 `config/llm.json` 的读写与监听。
///
/// 依赖注入风格与 `DriftSettingsRepository`（收 db）一致：收 [EchoPaths]，
/// 路径取 `configDir` / `llmConfigFile`（见 `EchoPaths` 新 getter）。
///
/// **明文警示**：llm.json 含明文 API key 与飞书密钥，只允许落在本机数据根
/// （应用私有数据目录）；本仓库不打印文件内容、不外发、不进任何日志。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:echo_core/echo_core.dart';

import '../paths/echo_paths.dart';

/// LLM 供应商域配置的持久化仓储（`config/llm.json`）。
///
/// 容错哲学与 `DataRootPointer` 对齐：文件缺失、JSON 损坏、字段类型不符都
/// 返回空配置（[LlmConfigFile.empty]），绝不抛异常、绝不阻断启动。
///
/// `base` 而非 `final`：demo/测试需要内存版实现（同接口 load/save/watch）。
base class LlmConfigRepository {
  /// 绑定数据目录（生产传 `EchoPaths`，测试注入临时目录）。
  LlmConfigRepository(this._paths);

  final EchoPaths _paths;

  /// 内存广播：[save] 成功后向 [watch] 的监听者推送新值。
  final _controller = StreamController<LlmConfigFile>.broadcast();

  /// 当前已知的最新配置（[load] / [save] 后更新），供 watch 首值使用。
  LlmConfigFile? _latest;

  /// 读取配置；任何异常都归为空配置（不抛异常不阻断启动）。
  Future<LlmConfigFile> load() async {
    final file = _paths.llmConfigFile;
    String text;
    try {
      text = await file.readAsString();
    } on Exception catch (error) {
      // 文件不存在（常规）、读不了、或字节不是合法 UTF-8（读文件按 UTF-8
      // 解码，坏字节抛 FileSystemException 之外的异常）：空配置。
      if (file.existsSync()) {
        EchoLog.warning('配置', 'LLM 配置文件读取失败，回退空配置（${error.runtimeType}）');
      } else {
        EchoLog.debug('配置', 'LLM 配置文件不存在，使用空配置');
      }
      return _remember(const LlmConfigFile.empty());
    }
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map<String, Object?>) {
        EchoLog.warning('配置', 'LLM 配置不是 JSON 对象，回退空配置');
        return _remember(const LlmConfigFile.empty());
      }
      final config = LlmConfigFile.fromJson(decoded);
      EchoLog.debug(
        '配置',
        'LLM 配置已加载：${config.providers.length} 个供应商域，'
            '总结指派 ${config.assignments.summaryProviderId.isEmpty ? '无' : config.assignments.summaryProviderId}，'
            '判定指派 ${config.assignments.judgeProviderId.isEmpty ? '无' : config.assignments.judgeProviderId}',
      );
      return _remember(config);
    } on Exception {
      // JSON 损坏（FormatException）等解析异常：空配置，绝不让坏文件挡住启动。
      EchoLog.warning('配置', 'LLM 配置 JSON 损坏，回退空配置');
      return _remember(const LlmConfigFile.empty());
    }
  }

  /// 保存配置（原子写：先写同目录 `llm.json.tmp` 再 rename 替换，断电不留
  /// 截断的正文件），成功后向 [watch] 监听者广播新值。
  Future<void> save(LlmConfigFile config) async {
    final file = _paths.llmConfigFile;
    try {
      await file.parent.create(recursive: true);
      const encoder = JsonEncoder.withIndent('  ');
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(encoder.convert(config.toJson()));
      await tmp.rename(file.path);
      _remember(config);
      _controller.add(config);
      EchoLog.debug(
        '配置',
        'LLM 配置已保存：${config.providers.length} 个供应商域，'
            '总结指派 ${config.assignments.summaryProviderId.isEmpty ? '无' : config.assignments.summaryProviderId}',
      );
    } catch (error, stackTrace) {
      // 只记异常类型：文件 IO 异常的 message 含完整本地路径，不进日志。
      EchoLog.error('配置', 'LLM 配置保存失败（${error.runtimeType}）', null, stackTrace);
      rethrow;
    }
  }

  /// 监听配置变化：先推当前值（内存缓存优先，否则即时 load），此后每次
  /// [save] 推送新值。语义与 `DriftSettingsRepository.watch` 对齐。
  Stream<LlmConfigFile> watch() async* {
    EchoLog.debug('配置', '开始监听 LLM 配置变化');
    yield _latest ?? await load();
    yield* _controller.stream;
  }

  /// 释放广播流（测试收尾或宿主销毁时调用；之后 [save] 不再广播）。
  Future<void> dispose() async {
    EchoLog.debug('配置', '释放 LLM 配置监听');
    await _controller.close();
  }

  LlmConfigFile _remember(LlmConfigFile config) {
    _latest = config;
    return config;
  }
}
