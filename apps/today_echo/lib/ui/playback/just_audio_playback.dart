/// [AudioPlayback] 的 just_audio 实现。
///
/// just_audio 0.10 自带 Darwin（iOS + macOS，sharedDarwinSource）与 Web 实现，
/// macOS 无需额外插件。
library;

import 'package:just_audio/just_audio.dart' as ja;

import 'audio_playback.dart';

final class JustAudioPlayback implements AudioPlayback {
  JustAudioPlayback() : _player = ja.AudioPlayer();

  final ja.AudioPlayer _player;

  @override
  Stream<Duration> get position => _player.positionStream;

  @override
  Stream<Duration?> get duration => _player.durationStream;

  @override
  Stream<bool> get playing => _player.playingStream;

  @override
  Future<void> load(String path) => _player.setFilePath(path);

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> dispose() => _player.dispose();
}
