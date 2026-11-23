/// 按「当前已安装的模型档位」动态选择语音引擎：每次降噪 / 转写 / 分离时都重新读取档位，
/// 因此用户在设置里切换档位、新档下载完成后，后处理立即改用新模型，无需重启。
///
/// 术语表只对高档与 max 档生效（作为热词），每次转写时从设置读取最新值。
/// 远程 ASR 的可选鉴权 key 从 LLM 供应商域配置（`config/llm.json` 根字段
/// `asrApiKey`）现读。
library;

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
  });

  final String modelsRoot;
  final TierLoader loadTier;
  final Future<AppSettings> Function() loadSettings;

  /// 密钥读取（SecretStore.read）；旧版远程转写 key 走这里，仅作过渡兼容。
  final Future<String?> Function(String key)? loadSecret;

  /// LLM 供应商域配置读取；远程转写的可选鉴权 key 优先走这里（asrApiKey 根字段）。
  final Future<LlmConfigFile> Function()? loadLlmConfig;

  /// 远程 ASR 的可选鉴权 key：优先读 llm.json 根字段；为空时回落旧
  /// SecretStore（迁移完成前的历史装配 / 测试注入），再为空则不带鉴权。
  Future<String?> _asrApiKey() async {
    final loadLlmConfig = this.loadLlmConfig;
    if (loadLlmConfig != null) {
      final key = (await loadLlmConfig()).asrApiKey;
      if (key.isNotEmpty) {
        return key;
      }
    }
    final secret = loadSecret;
    if (secret == null) {
      return null;
    }
    return secret(SecretKeys.asrApiKey);
  }

  Future<SpeechModelPaths> _paths() async {
    final tier = await loadTier();
    if (tier == null) throw StateError('还没有下载语音模型');
    return SpeechModelPaths(modelsRoot, tier);
  }

  /// 录音时人声检测用的模型（三档共用同一个 VAD 文件）。
  String get vadModelPath => SpeechModelPaths(modelsRoot, ModelTier.medium).vadModel;

  late final Denoiser denoiser = _DynamicDenoiser(this);
  late final Transcriber transcriber = _DynamicTranscriber(this);
  late final Diarizer diarizer = _DynamicDiarizer(this);
}

final class _DynamicDenoiser implements Denoiser {
  _DynamicDenoiser(this._e);

  final TieredSpeechEngines _e;

  @override
  Future<void> denoise({required String inputPath, required String outputPath}) async =>
      SherpaDenoiser(paths: await _e._paths())
          .denoise(inputPath: inputPath, outputPath: outputPath);
}

final class _DynamicTranscriber implements Transcriber {
  _DynamicTranscriber(this._e);

  final TieredSpeechEngines _e;

  @override
  Future<List<Utterance>> transcribe(String wavPath) async {
    // 远程优先：开启且配置了端点就先上传给用户自部署的 ASR 服务，
    // 失败（断网/服务挂了/返回异常）记日志后回退本机模型，不阻塞后处理。
    final settings = await _e.loadSettings();
    final baseUrl = settings.asrBaseUrl.trim();
    if (settings.asrRemoteEnabled && baseUrl.isNotEmpty) {
      try {
        final apiKey = await _e._asrApiKey();
        echoLog('语音', '转写使用远程 ASR（$baseUrl）');
        return await ChunkedRemoteTranscriber(
          remote: RemoteTranscriber(
            baseUrl: baseUrl,
            apiKey: apiKey?.isEmpty ?? true ? null : apiKey,
          ),
          vadModelPath: _e.vadModelPath,
        ).transcribe(wavPath);
      } catch (e) {
        echoLog('语音', '远程转写失败，回退本机模型：$e');
      }
    }

    final paths = await _e._paths();
    echoLog('语音', '转写使用 ${paths.tier.name} 档模型');
    // 术语表（热词）只有 Qwen3 系识别模型支持：高档 0.6B 与 max 档 1.7B。
    final glossary = paths.tier == ModelTier.high || paths.tier == ModelTier.max
        ? (await _e.loadSettings()).glossary
        : const <String>[];
    return TieredTranscriber(paths: paths, glossary: glossary).transcribe(wavPath);
  }
}

final class _DynamicDiarizer implements Diarizer {
  _DynamicDiarizer(this._e);

  final TieredSpeechEngines _e;

  @override
  Future<List<SpeakerTurn>> diarize(String wavPath, {int? numSpeakers}) async =>
      SherpaDiarizer(paths: await _e._paths()).diarize(wavPath, numSpeakers: numSpeakers);
}
