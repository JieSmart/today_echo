/// 按「当前已安装的模型档位」动态选择语音引擎：每次降噪 / 转写 / 分离时都重新读取档位，
/// 因此用户在设置里切换档位、新档下载完成后，后处理立即改用新模型，无需重启。
///
/// 术语表只对高档生效（作为热词），每次转写时从设置读取最新值。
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
  });

  final String modelsRoot;
  final TierLoader loadTier;
  final Future<AppSettings> Function() loadSettings;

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
      GtcrnDenoiser(paths: await _e._paths()).denoise(inputPath: inputPath, outputPath: outputPath);
}

final class _DynamicTranscriber implements Transcriber {
  _DynamicTranscriber(this._e);

  final TieredSpeechEngines _e;

  @override
  Future<List<Utterance>> transcribe(String wavPath) async {
    final paths = await _e._paths();
    echoLog('语音', '转写使用 ${paths.tier.name} 档模型');
    final glossary = paths.tier == ModelTier.high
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
