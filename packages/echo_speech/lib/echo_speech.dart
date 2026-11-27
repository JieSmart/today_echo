/// echo_speech 包入口：导出模型管理、VAD、转写、说话人分离与降噪实现。
///
/// 基于 sherpa-onnx（离线、本地推理），依赖 echo_core 的语音契约。
/// 使用任何需要原生库的类之前无需手动初始化；各实现内部会调用
/// `ensureSherpaBindings()`（每个 isolate 一次）。
library;

export 'src/asr/chunked_remote_transcriber.dart';
export 'src/asr/level_normalizer.dart';
export 'src/asr/live_level_normalizer.dart';
export 'src/asr/live_segmenter.dart';
export 'src/asr/live_transcriber.dart';
export 'src/asr/pseudo_live_transcriber.dart';
export 'src/asr/remote_transcriber.dart';
export 'src/asr/result_text.dart';
export 'src/asr/streaming_remote_live_transcriber.dart';
export 'src/asr/tiered_transcriber.dart';
export 'src/asr/traditional_to_simplified.dart';
export 'src/asr/utterance_builder.dart';
export 'src/asr/vad_coverage.dart';
export 'src/asr/whole_audio_fallback.dart';
export 'src/denoise/chunking.dart';
export 'src/denoise/sherpa_denoiser.dart';
export 'src/diarization/sherpa_diarizer.dart';
export 'src/diarization/speaker_reverify.dart';
export 'src/diarization/vad_fallback.dart';
export 'src/model_downloader.dart';
export 'src/model_manifest.dart';
export 'src/native_init.dart';
export 'src/sherpa_model_manager.dart';
export 'src/vad/silero_voice_detector.dart';
export 'src/vad/speech_segmenter.dart';
