/// 演示用的内存假实现：实现 echo_core 契约与 UI 侧的 PermissionGateway / AudioPlayback，
/// 附带演示数据，供 main.dart 演示与 widget 测试使用。装配层会替换为真实实现。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
// Riverpod 3 把 Override 类型放在 misc.dart 里。
import 'package:flutter_riverpod/misc.dart' show Override;

import '../playback/audio_playback.dart';
import '../providers/providers.dart';

// ---------------------------------------------------------------------------
// 契约的假实现。
// ---------------------------------------------------------------------------

/// 演示录音控制器：开始监听后 300ms 进入「录音中」，计时由界面自行计算。
final class DemoRecorderController implements RecorderController {
  final _controller = StreamController<RecorderStatus>.broadcast();
  RecorderStatus _status = RecorderStatus.stopped;
  int _segmentSeq = 0;

  @override
  RecorderStatus get current => _status;

  @override
  Stream<RecorderStatus> get status => _controller.stream;

  void _emit(RecorderStatus status) {
    _status = status;
    _controller.add(status);
  }

  @override
  Future<void> startListening() async {
    _emit(const RecorderStatus(phase: RecorderPhase.listening));
    Timer(const Duration(milliseconds: 300), () {
      _segmentSeq += 1;
      _emit(
        RecorderStatus(
          phase: RecorderPhase.recording,
          currentRecordingId: 'demo-recording-$_segmentSeq',
          segmentStartedAt: DateTime.now(),
        ),
      );
    });
  }

  @override
  Future<void> stopListening() async {
    _emit(RecorderStatus.stopped);
  }

  /// 测试辅助：直接设置状态。
  void debugSetStatus(RecorderStatus status) => _emit(status);

  /// 测试辅助：关闭流。
  Future<void> dispose() => _controller.close();
}

/// 演示后处理进度：初始 2 段待处理，runNow 后每 400ms 消化一段。
final class DemoPipelineController implements PipelineController {
  DemoPipelineController({this.initialPending = 2}) : _pending = initialPending;

  final int initialPending;
  int _pending;
  final _controller = StreamController<PipelineProgress>.broadcast();

  @override
  Stream<PipelineProgress> get progress => _controller.stream;

  void _emit({String? current}) =>
      _controller.add(PipelineProgress(pending: _pending, currentRecordingId: current));

  /// 初始进度（监听者立即可见）。
  void emitInitial() => _emit();

  @override
  Future<void> runNow() async {
    if (_pending <= 0) {
      return;
    }
    while (_pending > 0) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      _pending -= 1;
      _emit(current: _pending > 0 ? 'demo-processing' : null);
    }
  }

  /// 测试辅助：直接设置待处理数。
  void debugSetPending(int pending) {
    _pending = pending;
    _emit();
  }

  /// 测试辅助：关闭流。
  Future<void> dispose() => _controller.close();
}

/// 内存设置仓库：watch() 先发当前值，save 后广播变化。
final class DemoSettingsRepository implements SettingsRepository {
  DemoSettingsRepository([AppSettings? initial]) : _settings = initial ?? const AppSettings();

  AppSettings _settings;
  final _controller = StreamController<AppSettings>.broadcast();

  /// 测试辅助：预置设置。
  void put(AppSettings settings) {
    _settings = settings;
    _controller.add(settings);
  }

  @override
  Future<AppSettings> load() async => _settings;

  @override
  Future<void> save(AppSettings settings) async {
    _settings = settings;
    _controller.add(settings);
  }

  @override
  Stream<AppSettings> watch() async* {
    yield _settings;
    yield* _controller.stream;
  }

  /// 测试辅助：关闭流。
  Future<void> dispose() => _controller.close();
}

/// 内存录音仓库。
final class DemoRecordingRepository implements RecordingRepository {
  final _recordings = <String, Recording>{};
  final _controller = StreamController<void>.broadcast();

  /// 写入或更新演示片段。
  void put(Recording recording) {
    _recordings[recording.id] = recording;
    _controller.add(null);
  }

  List<Recording> _byDay(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day + 1);
    return _recordings.values
        .where((r) => !r.startedAt.isBefore(start) && r.startedAt.isBefore(end))
        .toList()
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  }

  @override
  Future<void> upsert(Recording recording) async => put(recording);

  @override
  Future<Recording?> byId(String id) async => _recordings[id];

  @override
  Future<List<Recording>> all() async =>
      _recordings.values.toList()..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  @override
  Future<List<Recording>> byDay(DateTime day) async => _byDay(day);

  @override
  Future<List<Recording>> pending() async =>
      _recordings.values.where((r) => r.status != ProcessingStatus.completed).toList()
        ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  @override
  Stream<List<Recording>> watchDay(DateTime day) async* {
    // 变化时重发当天列表（day 固定用于演示）。
    yield _byDay(day);
    await for (final _ in _controller.stream) {
      yield _byDay(day);
    }
  }

  @override
  Future<void> delete(String id) async {
    _recordings.remove(id);
    _controller.add(null);
  }

  /// 测试辅助：关闭流。
  Future<void> dispose() => _controller.close();
}

/// 内存文字稿仓库：search 按包含匹配，时间倒序。
final class DemoTranscriptRepository implements TranscriptRepository {
  final _transcripts = <String, Transcript>{};

  /// 写入演示文字稿。
  void put(Transcript transcript) => _transcripts[transcript.recordingId] = transcript;

  @override
  Future<void> save(Transcript transcript) async => put(transcript);

  @override
  Future<Transcript?> byRecording(String recordingId) async => _transcripts[recordingId];

  @override
  Future<List<TranscriptHit>> search(String query, {int limit = 50}) async {
    final lowered = query.toLowerCase();
    final hits = <(DateTime, TranscriptHit)>[];
    for (final transcript in _transcripts.values) {
      for (final utterance in transcript.utterances) {
        if (utterance.text.toLowerCase().contains(lowered)) {
          hits.add((
            _transcriptTime(transcript.recordingId),
            TranscriptHit(recordingId: transcript.recordingId, utterance: utterance),
          ));
        }
      }
    }
    hits.sort((a, b) => b.$1.compareTo(a.$1));
    return hits.take(limit).map((e) => e.$2).toList();
  }

  DateTime _transcriptTime(String recordingId) => DateTime.now();

  /// 测试辅助：关闭流（无状态流，保留一致性）。
  Future<void> dispose() async {}
}

/// 内存总结仓库。
final class DemoSummaryRepository implements SummaryRepository {
  final _summaries = <DateTime, DailySummary>{};
  final _controller = StreamController<void>.broadcast();

  static DateTime _dayKey(DateTime day) => DateTime(day.year, day.month, day.day);

  /// 写入演示总结。
  void put(DailySummary summary) {
    _summaries[_dayKey(summary.day)] = summary;
    _controller.add(null);
  }

  @override
  Future<void> save(DailySummary summary) async => put(summary);

  @override
  Future<DailySummary?> byDay(DateTime day) async => _summaries[_dayKey(day)];

  @override
  Stream<DailySummary?> watchDay(DateTime day) async* {
    yield _summaries[_dayKey(day)];
    await for (final _ in _controller.stream) {
      yield _summaries[_dayKey(day)];
    }
  }

  /// 测试辅助：关闭流。
  Future<void> dispose() => _controller.close();
}

/// 演示总结控制器：延迟 300ms 生成一份演示 Markdown。
final class DemoSummaryController implements SummaryController {
  DemoSummaryController(this._repository);

  final SummaryRepository _repository;

  @override
  Future<DailySummary> generateNow(DateTime day) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final summary = DailySummary(
      day: DateTime(day.year, day.month, day.day),
      markdown: demoGeneratedMarkdown,
      createdAt: DateTime.now(),
      feishuUrl: 'https://example.feishu.cn/docs/demo',
    );
    await _repository.save(summary);
    return summary;
  }
}

/// 内存 SecretStore。
final class DemoSecretStore implements SecretStore {
  final _secrets = <String, String?>{};

  @override
  Future<String?> read(String key) async => _secrets[key];

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      _secrets.remove(key);
    } else {
      _secrets[key] = value;
    }
  }

  /// 测试辅助：断言用。
  String? debugPeek(String key) => _secrets[key];
}

/// 演示模型管理：默认未就绪，ensureAll 逐个发进度后结束。
final class DemoModelManager implements ModelManager {
  DemoModelManager({this.ready = false});

  bool ready;

  @override
  Future<bool> isReady() async => ready;

  @override
  Stream<ModelDownloadProgress> ensureAll() async* {
    if (ready) {
      return;
    }
    const kinds = SpeechModelKind.values;
    for (final kind in kinds) {
      for (var i = 1; i <= 5; i++) {
        yield ModelDownloadProgress(kind, i * 1000, 5000);
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }
    ready = true;
  }
}

/// 演示权限网关：直接授权成功，并记录是否申请过（测试断言用）。
final class DemoPermissionGateway implements PermissionGateway {
  DemoPermissionGateway({this.result = true});

  bool result;

  /// 测试断言用：是否申请过权限。
  bool requestedMicrophone = false;
  bool requestedNotifications = false;

  @override
  Future<bool> requestMicrophone() async {
    requestedMicrophone = true;
    return result;
  }

  @override
  Future<bool> requestNotifications() async {
    requestedNotifications = true;
    return result;
  }
}

/// 演示播放器：播放时用定时器推进 position，seek/倍速只记录值。
final class DemoAudioPlayback implements AudioPlayback {
  final _positionController = StreamController<Duration>.broadcast();
  final _durationController = StreamController<Duration?>.broadcast();
  final _playingController = StreamController<bool>.broadcast();

  Timer? _ticker;
  Duration _position = Duration.zero;
  Duration _duration = const Duration(minutes: 2);
  bool _playing = false;

  /// 记录最近一次 seek，测试断言用。
  Duration? lastSeekedTo;

  /// 记录最近一次加载的文件路径，测试断言用。
  String? lastLoadedPath;

  /// 记录倍速。
  double speed = 1.0;

  @override
  Stream<Duration> get position => _positionController.stream;

  @override
  Stream<Duration?> get duration => _durationController.stream;

  @override
  Stream<bool> get playing => _playingController.stream;

  @override
  Future<void> load(String path) async {
    lastLoadedPath = path;
    _duration = const Duration(minutes: 2);
    _position = Duration.zero;
    _durationController.add(_duration);
    _positionController.add(_position);
  }

  @override
  Future<void> play() async {
    _playing = true;
    _playingController.add(_playing);
    _ticker ??= Timer.periodic(const Duration(milliseconds: 100), (_) {
      _position += Duration(milliseconds: (100 * speed).round());
      _positionController.add(_position);
      if (_position >= _duration) {
        _playing = false;
        _playingController.add(_playing);
        _ticker?.cancel();
        _ticker = null;
      }
    });
  }

  @override
  Future<void> pause() async {
    _playing = false;
    _playingController.add(_playing);
    _ticker?.cancel();
    _ticker = null;
  }

  @override
  Future<void> seek(Duration position) async {
    lastSeekedTo = position;
    _position = position;
    _positionController.add(_position);
  }

  @override
  Future<void> setSpeed(double speed) async {
    this.speed = speed;
  }

  @override
  Future<void> dispose() async {
    _ticker?.cancel();
    await _positionController.close();
    await _durationController.close();
    await _playingController.close();
  }
}

// ---------------------------------------------------------------------------
// 演示数据与 provider overrides。
// ---------------------------------------------------------------------------

/// 演示生成总结的 Markdown 样例。
const demoGeneratedMarkdown = '''
## 会议要点

- 团队确认了「今日回响」的整体架构
- 决定下周开始联调语音链路
''';

/// 组装全部演示假实现，并生成演示数据。
///
/// 测试可以通过构造参数注入自定义实现，避免对同一 provider 重复 override。
final class DemoBackend {
  DemoBackend({
    AppSettings? initialSettings,
    SettingsRepository? settingsRepository,
    AudioPlaybackFactory? audioFactory,
    SummaryController? summaryController,
  }) : settings = settingsRepository ?? DemoSettingsRepository(initialSettings),
       _customAudioFactory = audioFactory,
       _customSummaryController = summaryController {
    seedRecordings();
  }

  final SettingsRepository settings;
  final AudioPlaybackFactory? _customAudioFactory;
  final SummaryController? _customSummaryController;

  final recorder = DemoRecorderController();
  final pipeline = DemoPipelineController();
  final recordings = DemoRecordingRepository();
  final transcripts = DemoTranscriptRepository();
  final summaries = DemoSummaryRepository();
  late final summaryController = _customSummaryController ?? DemoSummaryController(summaries);
  final secrets = DemoSecretStore();
  final models = DemoModelManager();
  final permissions = DemoPermissionGateway();

  AudioPlayback playbackFactory() =>
      _customAudioFactory != null ? _customAudioFactory() : DemoAudioPlayback();

  /// 演示数据：今天 4 个片段（不同状态）+ 文字稿 + 总结。
  void seedRecordings({DateTime? now}) {
    final base = now ?? DateTime.now();
    final today = DateTime(base.year, base.month, base.day);
    final rec1Id = 'demo-20260101-090000-000';
    final rec2Id = 'demo-20260101-103000-000';
    final rec3Id = 'demo-20260101-140000-000';
    final rec4Id = 'demo-20260101-160000-000';

    recordings
      ..put(
        Recording(
          id: rec1Id,
          startedAt: today.add(const Duration(hours: 9)),
          duration: const Duration(minutes: 3, seconds: 12),
          status: ProcessingStatus.completed,
          rawPath: '/demo/$rec1Id.wav',
          denoisedPath: '/demo/$rec1Id.denoised.wav',
        ),
      )
      ..put(
        Recording(
          id: rec2Id,
          startedAt: today.add(const Duration(hours: 10, minutes: 30)),
          duration: const Duration(minutes: 1, seconds: 40),
          status: ProcessingStatus.denoised,
          rawPath: '/demo/$rec2Id.wav',
          denoisedPath: '/demo/$rec2Id.denoised.wav',
        ),
      )
      ..put(
        Recording(
          id: rec3Id,
          startedAt: today.add(const Duration(hours: 14)),
          duration: const Duration(seconds: 50),
          status: ProcessingStatus.recorded,
          rawPath: '/demo/$rec3Id.wav',
        ),
      )
      ..put(
        Recording(
          id: rec4Id,
          startedAt: today.add(const Duration(hours: 16)),
          duration: const Duration(minutes: 2),
          status: ProcessingStatus.failed,
          rawPath: '/demo/$rec4Id.wav',
          error: '模型加载失败',
        ),
      );

    transcripts
      ..put(
        Transcript(
          recordingId: rec1Id,
          utterances: const [
            Utterance(
              start: Duration.zero,
              end: Duration(seconds: 6),
              speaker: 1,
              text: '今天的站会先过一遍进展。',
            ),
            Utterance(
              start: Duration(seconds: 6),
              end: Duration(seconds: 14),
              speaker: 2,
              text: '转写链路已经跑通了，明天开始联调。',
            ),
            Utterance(
              start: Duration(seconds: 14),
              end: Duration(seconds: 22),
              speaker: 1,
              text: '好，那总结功能本周内交付。',
            ),
          ],
        ),
      )
      ..put(
        Transcript(
          recordingId: rec2Id,
          utterances: const [
            Utterance(
              start: Duration.zero,
              end: Duration(seconds: 8),
              speaker: 1,
              text: '记得把术语表里的 sherpa-onnx 修正一下。',
            ),
          ],
        ),
      );

    summaries.put(
      DailySummary(
        day: today,
        markdown: demoGeneratedMarkdown,
        createdAt: today.add(const Duration(hours: 22)),
        feishuUrl: 'https://example.feishu.cn/docs/demo',
      ),
    );
  }

  /// Riverpod overrides：装配层之外的一切（main.dart / 测试）都从这里拿。
  List<Override> get overrides => [
    recorderControllerProvider.overrideWithValue(recorder),
    pipelineControllerProvider.overrideWithValue(pipeline),
    summaryControllerProvider.overrideWithValue(summaryController),
    recordingRepositoryProvider.overrideWithValue(recordings),
    transcriptRepositoryProvider.overrideWithValue(transcripts),
    summaryRepositoryProvider.overrideWithValue(summaries),
    settingsRepositoryProvider.overrideWithValue(settings),
    secretStoreProvider.overrideWithValue(secrets),
    modelManagerProvider.overrideWithValue(models),
    permissionGatewayProvider.overrideWithValue(permissions),
    audioPlaybackFactoryProvider.overrideWithValue(playbackFactory),
  ];
}
