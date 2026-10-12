/// 播放器抽象 [AudioPlayback]：界面只依赖此接口，便于测试替换；
/// just_audio 实现在本目录的 just_audio_playback.dart。
library;

/// 单个音频文件的回放控制。
abstract interface class AudioPlayback {
  /// 当前播放位置（毫秒）。
  Stream<Duration> get position;

  /// 总时长；未知时为 null。
  Stream<Duration?> get duration;

  /// 是否正在播放。
  Stream<bool> get playing;

  /// 加载一个 WAV 文件（优先降噪版）。
  Future<void> load(String path);

  Future<void> play();

  Future<void> pause();

  /// 跳到指定位置（点击句子定位）。
  Future<void> seek(Duration position);

  /// 播放倍速（1x / 1.5x / 2x）。
  Future<void> setSpeed(double speed);

  /// 释放底层播放器资源（页面关闭时调用）。
  Future<void> dispose();
}

/// 每次进入片段详情页创建一个独立的播放器实例。
typedef AudioPlaybackFactory = AudioPlayback Function();
