/// 按「当前已安装的模型档位」动态选择语音引擎：每次降噪 / 转写 / 分离时都重新读取档位，
/// 因此用户在设置里切换档位、新档下载完成后，后处理立即改用新模型，无需重启。
///
/// 术语表只对高档与 max 档生效（作为热词），每次转写时从设置读取最新值。
/// 远程 ASR 的可选鉴权 key 从 LLM 供应商域配置（`config/llm.json` 根字段
/// `asrApiKey`）现读。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart';

/// 读取当前档位；尚未安装任何档位时为 null。
typedef TierLoader = Future<ModelTier?> Function();

/// 所有语音引擎共用的档位解析。
final class TieredSpeechEngines {
  TieredSpeechEngines({
    required this.modelsRoot,
    required this.loadTier,
    required this.loadSettings,
    this.loadSecret,
    this.loadLlmConfig,
    this.loadAvailableMemory,
  });

  final String modelsRoot;
  final TierLoader loadTier;
  final Future<AppSettings> Function() loadSettings;

  /// 密钥读取（SecretStore.read）；旧版远程转写 key 走这里，仅作过渡兼容。
  final Future<String?> Function(String key)? loadSecret;

  /// LLM 供应商域配置读取；远程转写的可选鉴权 key 优先走这里（asrApiKey 根字段）。
  final Future<LlmConfigFile> Function()? loadLlmConfig;

  /// 读取当前可用内存（字节）；为空时不做内存降级。
  final Future<int?> Function()? loadAvailableMemory;

  /// max 档解码器单文件就约 2GB，运行时还要叠加 encoder 与 KV 缓存。
  /// 可用内存低于这个值时改用高档/中档，避免被 macOS 直接 SIGKILL。
  static const int maxTierMinAvailableBytes = 6 * 1024 * 1024 * 1024;

  /// 远程 ASR 的可选鉴权 key：优先读 llm.json 根字段；为空时回落旧
  /// SecretStore（迁移完成前的历史装配 / 测试注入），再为空则不带鉴权。
  Future<String?> _asrApiKey() async {
    final loadLlmConfig = this.loadLlmConfig;
    if (loadLlmConfig != null) {
      final key = (await loadLlmConfig()).asrApiKey;
      if (key.isNotEmpty) {
        EchoLog.verbose(EchoTag.speech, '远程 ASR 使用 llm.json 中的鉴权 key');
        return key;
      }
    }
    final secret = loadSecret;
    if (secret == null) {
      EchoLog.verbose(EchoTag.speech, '远程 ASR 未配置鉴权 key');
      return null;
    }
    return secret(SecretKeys.asrApiKey);
  }

  Future<SpeechModelPaths> _paths() async {
    final tier = await loadTier();
    if (tier == null) {
      EchoLog.warning(EchoTag.speech, '还没有下载语音模型，无法解析模型路径');
      throw StateError('还没有下载语音模型');
    }
    final selected = SpeechModelPaths(modelsRoot, tier);
    if (tier != ModelTier.max) {
      EchoLog.verbose(EchoTag.speech, '使用 ${tier.name} 档语音模型');
      return selected;
    }

    // max 档解码器 2GB+，运行时叠加 encoder/KV 缓存；可用内存太低时
    // macOS 会直接 SIGKILL（没有 .ips、没有崩溃文件）。这时本次处理改用
    // 已安装的高档/中档，日志里明确记录降级，不静默换模型。
    final available = await loadAvailableMemory?.call();
    if (available == null || available >= maxTierMinAvailableBytes) {
      EchoLog.verbose(EchoTag.speech, 'max 档可用内存充足，使用 max 档');
      return selected;
    }
    for (final fallbackTier in [ModelTier.high, ModelTier.medium]) {
      final fallback = SpeechModelPaths(modelsRoot, fallbackTier);
      if (await _isInstalled(fallback)) {
        EchoLog.warning(
          EchoTag.speech,
          '可用内存 ${(available / (1024 * 1024 * 1024)).toStringAsFixed(1)}GB，'
          'max 档不足，本次改用 ${fallbackTier.name} 档',
        );
        return fallback;
      }
    }
    EchoLog.warning(
      EchoTag.speech,
      '可用内存 ${(available / (1024 * 1024 * 1024)).toStringAsFixed(1)}GB，'
      'max 档不足且没有可用的降级档位，暂不转写本段',
    );
    throw StateError('可用内存不足，暂不加载 max 档转写模型');
  }

  /// 该档位的转写模型文件是否都在（tokenizer 是目录）。
  Future<bool> _isInstalled(SpeechModelPaths paths) async {
    for (final path in paths.transcriptionModelFiles) {
      if (await FileSystemEntity.type(path) == FileSystemEntityType.notFound) {
        return false;
      }
    }
    return true;
  }

  /// 录音时人声检测用的模型（三档共用同一个 VAD 文件）。
  String get vadModelPath {
    EchoLog.verbose(EchoTag.speech, '解析 VAD 模型路径（三档共用 medium 档文件）');
    return SpeechModelPaths(modelsRoot, ModelTier.medium).vadModel;
  }

  late final Denoiser denoiser = _DynamicDenoiser(this);
  late final Transcriber transcriber = _DynamicTranscriber(this);
  late final Diarizer diarizer = _DynamicDiarizer(this);
}

final class _DynamicDenoiser implements Denoiser {
  _DynamicDenoiser(this._e);

  final TieredSpeechEngines _e;

  @override
  Future<void> denoise({required String inputPath, required String outputPath}) async {
    EchoLog.verbose(EchoTag.speech, '开始降噪（按当前档位现选引擎）');
    final paths = await _e._paths();
    await EchoLog.trace(
      EchoTag.speech,
      '降噪',
      () => SherpaDenoiser(paths: paths).denoise(inputPath: inputPath, outputPath: outputPath),
      details: () => '档位 ${paths.tier.name}',
    );
  }
}

final class _DynamicTranscriber implements Transcriber {
  _DynamicTranscriber(this._e);

  final TieredSpeechEngines _e;

  @override
  Future<List<Utterance>> transcribe(String wavPath) async {
    final watch = Stopwatch()..start();
    EchoLog.verbose(EchoTag.speech, '开始转写（按当前设置现选远程或本机引擎）');
    // 远程优先：开启且配置了端点就先上传给用户自部署的 ASR 服务，
    // 失败（断网/服务挂了/返回异常）记日志后回退本机模型，不阻塞后处理。
    final settings = await _e.loadSettings();
    final baseUrl = settings.asrBaseUrl.trim();
    if (settings.asrRemoteEnabled && baseUrl.isNotEmpty) {
      try {
        final apiKey = await _e._asrApiKey();
        EchoLog.info(EchoTag.speech, '转写使用远程 ASR（${echoLogOrigin(baseUrl)}）');
        final utterances = await ChunkedRemoteTranscriber(
          remote: RemoteTranscriber(
            baseUrl: baseUrl,
            apiKey: apiKey?.isEmpty ?? true ? null : apiKey,
          ),
          vadModelPath: _e.vadModelPath,
        ).transcribe(wavPath);
        EchoLog.debug(
          EchoTag.speech,
          '远程转写完成（${utterances.length} 句，${watch.elapsedMilliseconds}ms）',
        );
        return utterances;
      } catch (e, stackTrace) {
        EchoLog.error(EchoTag.speech, '远程转写失败，回退本机模型', e, stackTrace);
      }
    }

    final paths = await _e._paths();
    EchoLog.info(EchoTag.speech, '转写使用 ${paths.tier.name} 档模型');
    // 术语表（热词）只有 Qwen3 系识别模型支持：高档 0.6B 与 max 档 1.7B。
    final glossary = paths.tier == ModelTier.high || paths.tier == ModelTier.max
        ? (await _e.loadSettings()).glossary
        : const <String>[];
    final utterances = await TieredTranscriber(
      paths: paths,
      glossary: glossary,
    ).transcribe(wavPath);
    EchoLog.debug(
      EchoTag.speech,
      '本机转写完成（${utterances.length} 句、术语 ${glossary.length} 条，'
      '${watch.elapsedMilliseconds}ms）',
    );
    return utterances;
  }
}

final class _DynamicDiarizer implements Diarizer {
  _DynamicDiarizer(this._e);

  final TieredSpeechEngines _e;

  @override
  Future<List<SpeakerTurn>> diarize(String wavPath, {int? numSpeakers}) async {
    EchoLog.verbose(EchoTag.speech, '开始说话人分离（期望人数 ${numSpeakers ?? '自动'}）');
    final paths = await _e._paths();
    return EchoLog.trace(
      EchoTag.speech,
      '说话人分离',
      () => SherpaDiarizer(paths: paths).diarize(wavPath, numSpeakers: numSpeakers),
      details: () => '档位 ${paths.tier.name}',
    );
  }
}
