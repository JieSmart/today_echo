/// 今日回响音频层：麦克风采集（record）、WAV 文件输入源、WAV 写盘器。
///
/// 对外提供：
/// - [MicFrameSource]：真实麦克风，16 kHz 单声道 float 采样流；
/// - [WavFileFrameSource]：从 WAV 文件推送采样流（测试 / 自动化验收）；
/// - [WavSegmentWriter]：录音片段边录边写盘 + 尾部截断；
/// - [repairWav]：修复异常退出遗留的 WAV 头；
/// - [readMonoFloat] / [readMonoWav]：读 WAV 为 float 采样。
library;

export 'src/mic_frame_source.dart';
export 'src/mono_mixer.dart';
export 'src/pcm16_decoder.dart';
export 'src/wav_file_frame_source.dart';
export 'src/wav_reader.dart';
export 'src/wav_segment_writer.dart';
