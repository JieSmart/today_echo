/// 演示用的内存假实现：实现 echo_core 契约与 UI 侧的 PermissionGateway / AudioPlayback，
/// 附带演示数据，供 main.dart 演示与 widget 测试使用。装配层会替换为真实实现。
library;

import 'dart:async';
import 'dart:io' show Directory, File, Platform;

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:echo_speech/echo_speech.dart'
    show kLiveAsrOptions, kPseudoLiveAsrOptionId, liveAsrOptionById;
import 'package:echo_update/echo_update.dart';
// Riverpod 3 把 Override 类型放在 misc.dart 里。
import 'package:flutter_riverpod/misc.dart' show Override;

import '../../platform/update_installer.dart';
import '../../services/app_local_state.dart';
import '../../services/app_version.dart';
import '../../services/crash_report/crash_archive.dart';
import '../../services/crash_report/external_url_opener.dart';
import '../../services/crash_report/github_crash_issue_client.dart';
import '../../services/logging_settings.dart';
import '../../services/triage_service.dart';
import '../../services/ui_prefs.dart';
import '../playback/audio_playback.dart';
import '../providers/logging_settings_provider.dart';
import '../providers/providers.dart';
import '../providers/ui_prefs_provider.dart';

// ---------------------------------------------------------------------------
// 契约的假实现。
// ---------------------------------------------------------------------------

/// 演示录音控制器：初始即「监听中」（产品常驻形态），模拟检测到人声后
/// 300ms 进入「录音中」；停止监听回到「监听中」（模拟持续监听，不落回停止）。
final class DemoRecorderController implements RecorderController {
  DemoRecorderController({this.waveform = false});

  /// 是否演示带起伏的电平；false 时保持固定中等电平。
  final bool waveform;

  final _controller = StreamController<RecorderStatus>.broadcast();
  final _levelController = StreamController<double>.broadcast();
  final _liveTranscriptController = StreamController<List<LiveUtterance>>.broadcast();
  RecorderStatus _status = const RecorderStatus(phase: RecorderPhase.listening);
  int _segmentSeq = 0;
  Timer? _levelTimer;
  Timer? _liveTimer;
  double _currentLevel = 0.0;
  double _tick = 0;

  /// 实时转写脚本（原型 data.jsx LIVE.lines）：录音中逐字播放。
  static const _liveScript = [
    (1, '咱们把下周验收的物料过一遍。'),
    (2, 'PPT 我今晚改到第三版，明早发群里。'),
    (1, '场地那边确认下午两点可以进场调试。'),
    (2, '好，那验收当天九点在东门集合。'),
    (1, '对了，音频的备播文件记得带两份。'),
  ];

  /// 当前段的转写行（最后一条 partial）。
  List<LiveUtterance> _liveLines = const [];
  int _liveLineIdx = 0;
  int _liveChars = 0;
  int _liveHold = 0;

  @override
  RecorderStatus get current => _status;

  /// 状态流：先补发当前值再接广播流（broadcast 流不回放，
  /// 初始「监听中」靠这里让晚订阅的界面立即看到）。
  @override
  Stream<RecorderStatus> get status async* {
    yield _status;
    yield* _controller.stream;
  }

  @override
  Stream<double> get levels => _levelController.stream;

  @override
  Stream<List<LiveUtterance>> get liveTranscript => _liveTranscriptController.stream;

  void _emit(RecorderStatus status) {
    _status = status;
    _controller.add(status);
    final active =
        status.phase == RecorderPhase.listening || status.phase == RecorderPhase.recording;
    _currentLevel = active ? (waveform ? (0.25 + 0.55 * (0.5 + 0.5 * _sin(_tick))) : 0.45) : 0.0;
    _emitLevel(_currentLevel);
    if (active && _levelTimer == null) {
      // 监听/录音期间用周期电平驱动波形滚动；dispose 时取消（避免测试悬挂定时器）。
      _levelTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (waveform) {
          _tick += 0.35;
          _currentLevel = 0.25 + 0.55 * (0.5 + 0.5 * _sin(_tick));
        }
        _emitLevel(_currentLevel);
      });
    } else if (!active) {
      _levelTimer?.cancel();
      _levelTimer = null;
    }
    if (status.phase == RecorderPhase.recording) {
      _startLiveTranscript();
    } else {
      _stopLiveTranscript();
    }
  }

  /// 录音中：150ms 一 tick 逐字播放转写脚本（原型 app.jsx 的 JS 驱动节奏）。
  void _startLiveTranscript() {
    if (_liveTimer != null) {
      return;
    }
    if (_liveLines.isEmpty) {
      _liveLines = [
        LiveUtterance(speaker: _liveScript.first.$1, text: '', start: Duration.zero, partial: true),
      ];
      _liveLineIdx = 0;
      _liveChars = 0;
      _liveHold = 0;
    }
    _liveTimer = Timer.periodic(const Duration(milliseconds: 150), (_) {
      if (_liveLineIdx >= _liveScript.length) {
        // 脚本播完：整段保持已定稿状态，等真实引擎的下一轮（演示不清空，
        // 避免字打完就闪没）。
        _liveTimer?.cancel();
        _liveTimer = null;
        return;
      }
      final (speaker, line) = _liveScript[_liveLineIdx];
      if (_liveHold > 0) {
        // 句间停顿（原型 hold 10 tick）。
        _liveHold -= 1;
        return;
      }
      _liveChars += 1;
      final done = _liveChars >= line.length;
      _liveLines = [
        ..._liveLines.take(_liveLines.length - 1),
        LiveUtterance(
          speaker: speaker,
          text: line.substring(0, _liveChars),
          start: _liveLines.last.start,
          partial: !done,
        ),
      ];
      if (done) {
        _liveHold = 10;
        _liveLineIdx += 1;
        _liveChars = 0;
        if (_liveLineIdx < _liveScript.length) {
          _liveLines = [
            ..._liveLines,
            LiveUtterance(
              speaker: _liveScript[_liveLineIdx].$1,
              text: '',
              start: _liveLines.last.start + const Duration(seconds: 4),
              partial: true,
            ),
          ];
        }
      }
      if (!_liveTranscriptController.isClosed) {
        _liveTranscriptController.add(List.of(_liveLines));
      }
    });
  }

  void _stopLiveTranscript() {
    _liveTimer?.cancel();
    _liveTimer = null;
    // 回到监听（下一段开录重播）或停止时清空。
    _liveLines = const [];
    _liveLineIdx = 0;
    _liveChars = 0;
    _liveHold = 0;
    if (!_liveTranscriptController.isClosed) {
      _liveTranscriptController.add(const []);
    }
  }

  void _emitLevel(double level) {
    if (!_levelController.isClosed) {
      _levelController.add(level.clamp(0.0, 1.0));
    }
  }

  double _sin(double x) => x - (x * x * x) / 6 + (x * x * x * x * x) / 120;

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
    // 模拟持续监听：停止录音后回到「监听中」，而不是「已停止」。
    _emit(const RecorderStatus(phase: RecorderPhase.listening));
  }

  @override
  Future<void> finishSegment() async {
    // 模拟手动收尾当前片段：回到监听（转写脚本由 _emit 自动停播清屏）。
    _emit(const RecorderStatus(phase: RecorderPhase.listening));
  }

  /// 测试辅助：直接设置状态。
  void debugSetStatus(RecorderStatus status) => _emit(status);

  /// 测试辅助：直接设置电平。
  void debugSetLevel(double level) => _emitLevel(level);

  /// 测试辅助：关闭流。
  Future<void> dispose() async {
    _levelTimer?.cancel();
    _levelTimer = null;
    _liveTimer?.cancel();
    _liveTimer = null;
    await _controller.close();
    await _levelController.close();
    await _liveTranscriptController.close();
  }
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

/// 内存版 LLM 供应商域配置仓储：语义对齐 `LlmConfigRepository`
///（load / save / watch 先当前值后变更），测试注入预置配置与断言落盘值。
base class DemoLlmConfigRepository extends LlmConfigRepository {
  DemoLlmConfigRepository([LlmConfigFile? initial]) : super(EchoPaths(Directory.systemTemp)) {
    _config = initial ?? const LlmConfigFile.empty();
  }

  late LlmConfigFile _config;
  final _controller = StreamController<LlmConfigFile>.broadcast();

  /// 测试辅助：预置配置。
  void put(LlmConfigFile config) {
    _config = config;
    _controller.add(config);
  }

  @override
  Future<LlmConfigFile> load() async => _config;

  @override
  Future<void> save(LlmConfigFile config) async {
    _config = config;
    _controller.add(config);
  }

  @override
  Stream<LlmConfigFile> watch() async* {
    yield _config;
    yield* _controller.stream;
  }

  @override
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

  /// 该片段是否在「最近删除」中（trashedAt 已落库且未恢复），
  /// 供演示文字稿检索过滤（对齐 Drift 实现的 trashed_at_ms 过滤）。
  bool isTrashed(String id) => _recordings[id]?.trashedAt != null;

  @override
  Future<List<Recording>> all() async =>
      _recordings.values.toList()..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  @override
  Future<Set<DateTime>> recordedDaysOfMonth(int year, int month) async => {
    for (final r in _recordings.values)
      if (r.startedAt.year == year && r.startedAt.month == month)
        DateTime(r.startedAt.year, r.startedAt.month, r.startedAt.day),
  };

  @override
  Future<List<Recording>> byDay(DateTime day) async => _byDay(day);

  @override
  Future<List<Recording>> pending() async =>
      _recordings.values.where((r) => r.status != ProcessingStatus.completed).toList()
        ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  List<Recording> _byTriage(Set<TriageStatus> statuses) =>
      _recordings.values.where((r) => statuses.contains(r.triage)).toList()
        ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  @override
  Future<List<Recording>> byTriage(Set<TriageStatus> statuses) async => _byTriage(statuses);

  @override
  Future<List<Recording>> expiredTrash() async =>
      _recordings.values
          .where(
            (r) =>
                r.triage == TriageStatus.rejected &&
                r.trashSchedule != null &&
                r.trashSchedule!.daysLeft == 0,
          )
          .toList()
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
  Stream<List<Recording>> watchTriage(Set<TriageStatus> statuses) async* {
    yield _byTriage(statuses);
    await for (final _ in _controller.stream) {
      yield _byTriage(statuses);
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
///
/// [isTrashed] 由 [DemoBackend] 接到内存录音仓库，用于检索时区分
/// 「最近删除」的片段（与 DriftTranscriptRepository 的 trashed 过滤对齐）。
final class DemoTranscriptRepository implements TranscriptRepository {
  DemoTranscriptRepository({this.isTrashed});

  /// 片段是否在「最近删除」中；由 [DemoBackend] 接到内存录音仓库。
  final bool Function(String recordingId)? isTrashed;
  final _transcripts = <String, Transcript>{};

  /// 写入演示文字稿。
  void put(Transcript transcript) => _transcripts[transcript.recordingId] = transcript;

  @override
  Future<void> save(Transcript transcript) async => put(transcript);

  @override
  Future<Transcript?> byRecording(String recordingId) async => _transcripts[recordingId];

  @override
  Future<List<TranscriptHit>> search(
    String query, {
    int limit = 50,
    int offset = 0,
    bool includeTrashed = false,
  }) async {
    final lowered = query.toLowerCase();
    final hits = <(DateTime, TranscriptHit)>[];
    for (final transcript in _transcripts.values) {
      if (!includeTrashed && (isTrashed?.call(transcript.recordingId) ?? false)) {
        continue;
      }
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
    return hits.skip(offset).take(limit).map((e) => e.$2).toList();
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
  Future<List<DailySummary>> all() async => _summaries.values.toList();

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

  /// 测试辅助：清空全部演示总结（如验证「当天无总结」的徽标/待生成态）。
  void debugClear() {
    _summaries.clear();
    _controller.add(null);
  }
}

/// 内存周总结仓库（演示与测试用）。
final class DemoWeeklySummaryRepository implements WeeklySummaryRepository {
  final _byWeek = <DateTime, WeeklySummary>{};
  final _controller = StreamController<void>.broadcast();

  static DateTime _monday(DateTime d) {
    final local = DateTime(d.year, d.month, d.day);
    return local.subtract(Duration(days: local.weekday - 1));
  }

  @override
  Future<void> save(WeeklySummary summary) async {
    _byWeek[_monday(summary.weekStart)] = summary;
    _controller.add(null);
  }

  @override
  Future<WeeklySummary?> byWeekStart(DateTime weekStart) async => _byWeek[_monday(weekStart)];

  @override
  Stream<WeeklySummary?> watchWeekStart(DateTime weekStart) async* {
    yield _byWeek[_monday(weekStart)];
    await for (final _ in _controller.stream) {
      yield _byWeek[_monday(weekStart)];
    }
  }

  Future<void> dispose() => _controller.close();
}

/// 演示周总结服务：延迟 300ms 生成本周演示 Markdown。
final class DemoWeeklySummaryService {
  DemoWeeklySummaryService(this._repository);

  final WeeklySummaryRepository _repository;

  Future<WeeklySummary> generateWeek(DateTime weekStart) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final monday = weekStartOf(weekStart);
    final summary = WeeklySummary(
      weekStart: monday,
      markdown: '# 本周回响 · ${formatWeekRange(monday)}\n\n本周的演示总结。\n',
      createdAt: DateTime.now(),
      model: 'demo',
      localPath: 'summaries/weekly-demo.md',
    );
    await _repository.save(summary);
    return summary;
  }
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
      localPath: 'summaries/demo-generated.md',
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

/// 演示模型管理：环境检查给出固定的测速与空间；install 逐文件模拟下载。
base class DemoModelManager implements ModelManager {
  DemoModelManager({
    this.ready = false,
    this.selectedLiveAsr,
    this.liveAsrChoiceTouched = false,
    List<String> installedLiveAsr = const [],
    this.tickDelay = const Duration(milliseconds: 10),
  }) : _installedLive = {...installedLiveAsr};

  bool ready;

  /// 选用的实时字幕型号 id；null 为未选择（录制没有实时字幕）。
  String? selectedLiveAsr;

  /// 用户是否手动选择/下载/删除过实时字幕型号（自动补默认不置位）。
  bool liveAsrChoiceTouched;

  /// 已完整下载的实时字幕型号。
  final Set<String> _installedLive;

  ModelTier? _tier;
  bool _paused = false;
  final Duration tickDelay;

  static const _sizes = {
    ModelTier.low: [2313101, 535638, 5992913, 28281139, 81828675, 75352, 75519198, 4207480],
    ModelTier.medium: [2313101, 535638, 5992913, 28281139, 239233841, 315894],
    ModelTier.high: [
      2313101,
      535638,
      5992913,
      71441527,
      44148281,
      182491662,
      755914231,
      1671853,
      12487,
      2776833,
    ],
    // max 档演示口径（与真实清单一致：VAD/DPDFNet8/reverb/ERes2NetV2 + Qwen3-1.7B）。
    ModelTier.max: [
      2313101,
      14623619,
      99133046,
      71441527,
      48080441,
      314222162,
      2037458645,
      1671853,
      12487,
      2776833,
    ],
  };

  static const _kinds = {
    ModelTier.low: [
      SpeechModelKind.vad,
      SpeechModelKind.denoise,
      SpeechModelKind.diarizationSegmentation,
      SpeechModelKind.speakerEmbedding,
      SpeechModelKind.asr,
      SpeechModelKind.asr,
      SpeechModelKind.punctuation,
      SpeechModelKind.punctuation,
    ],
    ModelTier.medium: [
      SpeechModelKind.vad,
      SpeechModelKind.denoise,
      SpeechModelKind.diarizationSegmentation,
      SpeechModelKind.speakerEmbedding,
      SpeechModelKind.asr,
      SpeechModelKind.asr,
    ],
    ModelTier.high: [
      SpeechModelKind.vad,
      SpeechModelKind.denoise,
      SpeechModelKind.diarizationSegmentation,
      SpeechModelKind.speakerEmbedding,
      SpeechModelKind.asr,
      SpeechModelKind.asr,
      SpeechModelKind.asr,
      SpeechModelKind.asr,
      SpeechModelKind.asr,
      SpeechModelKind.asr,
    ],
    ModelTier.max: [
      SpeechModelKind.vad,
      SpeechModelKind.denoise,
      SpeechModelKind.diarizationSegmentation,
      SpeechModelKind.speakerEmbedding,
      SpeechModelKind.asr,
      SpeechModelKind.asr,
      SpeechModelKind.asr,
      SpeechModelKind.asr,
      SpeechModelKind.asr,
      SpeechModelKind.asr,
    ],
  };

  static const _names = {
    ModelTier.low: [
      'silero_vad_v5.onnx',
      'gtcrn_simple.onnx',
      'pyannote-3.0.onnx',
      'campplus_zh-cn.onnx',
      'model.int8.onnx',
      'tokens.txt',
      'model.int8.onnx',
      'tokens.json',
    ],
    ModelTier.medium: [
      'silero_vad_v5.onnx',
      'gtcrn_simple.onnx',
      'pyannote-3.0.onnx',
      'campplus_zh-cn.onnx',
      'model.int8.onnx',
      'tokens.txt',
    ],
    ModelTier.high: [
      'silero_vad_v5.onnx',
      'gtcrn_simple.onnx',
      'pyannote-3.0.onnx',
      'eres2netv2_zh-cn.onnx',
      'conv_frontend.onnx',
      'encoder.int8.onnx',
      'decoder.int8.onnx',
      'merges.txt',
      'tokenizer_config.json',
      'vocab.json',
    ],
    ModelTier.max: [
      'silero_vad_v5.onnx',
      'dpdfnet8.onnx',
      'model.int8.onnx',
      'eres2netv2_zh-cn.onnx',
      'conv_frontend.onnx',
      'encoder.int8.onnx',
      'decoder.int8.onnx',
      'merges.txt',
      'tokenizer_config.json',
      'vocab.json',
    ],
  };

  @override
  Future<ModelTier?> installedTier() async => ready ? (_tier ?? ModelTier.medium) : null;

  @override
  Future<bool> isReady() async => ready;

  /// 演示口径：选用型号已下载即就绪（伪流式免下载、恒就绪）；
  /// 脚本字幕（DemoRecorderController）照常。
  @override
  Future<bool> liveAsrReady() async {
    final id = await liveAsrSelected();
    return id != null && await liveAsrInstalled(id);
  }

  @override
  List<LiveAsrOptionInfo> liveAsrCatalog() => [
    for (final o in kLiveAsrOptions) LiveAsrOptionInfo(id: o.id, downloadBytes: o.downloadBytes),
  ];

  @override
  Future<String?> liveAsrSelected() async => selectedLiveAsr;

  /// 伪流式与真实管理器同口径：无文件清单，恒视为已安装。
  @override
  Future<bool> liveAsrInstalled(String optionId) async =>
      optionId == kPseudoLiveAsrOptionId || _installedLive.contains(optionId);

  @override
  List<FileProgress> manifestForLiveAsr(String optionId) {
    final option = liveAsrOptionById(optionId);
    if (option == null) return const [];
    final done = _installedLive.contains(optionId);
    return List.unmodifiable([
      for (final f in option.files)
        FileProgress(
          kind: f.kind,
          name: f.name,
          totalBytes: f.bytes,
          receivedBytes: done ? f.bytes : 0,
          state: done ? FileState.done : FileState.waiting,
        ),
    ]);
  }

  @override
  Stream<ModelDownloadSnapshot> installLiveAsr(String optionId, {DownloadSource? source}) async* {
    final option = liveAsrOptionById(optionId)!;
    _paused = false;
    final files = option.files;
    final received = List<int>.filled(files.length, 0);
    ModelDownloadSnapshot snap(int current, FileState currentState) => ModelDownloadSnapshot(
      // 实时字幕安装与档位无关，快照的 tier 仅供进度展示复用。
      tier: ready ? (_tier ?? ModelTier.medium) : ModelTier.medium,
      source: source ?? DownloadSource.github,
      bytesPerSecond: 2400000,
      files: [
        for (var i = 0; i < files.length; i++)
          FileProgress(
            kind: files[i].kind,
            name: files[i].name,
            totalBytes: files[i].bytes,
            receivedBytes: received[i],
            state: i < current ? FileState.done : (i == current ? currentState : FileState.waiting),
          ),
      ],
    );
    for (var i = 0; i < files.length; i++) {
      if (_installedLive.contains(optionId)) break;
      for (var step = 1; step <= 4; step++) {
        if (_paused) throw const ModelDownloadPaused();
        received[i] = files[i].bytes * step ~/ 4;
        yield snap(i, FileState.downloading);
        await Future<void>.delayed(tickDelay);
      }
    }
    _installedLive.add(optionId);
    selectedLiveAsr = optionId;
    yield snap(files.length, FileState.done);
  }

  @override
  Future<void> removeLiveAsr(String optionId) async {
    _installedLive.remove(optionId);
    if (selectedLiveAsr == optionId) selectedLiveAsr = null;
  }

  @override
  Future<void> markLiveAsrChoiceTouched() async {
    liveAsrChoiceTouched = true;
  }

  @override
  Future<void> ensureLiveAsrDefault() async {
    if (selectedLiveAsr != null || liveAsrChoiceTouched) return;
    if (await installedTier() == null) return;
    // 伪流式 0 文件、免下载：只写选用，不置 touched。
    selectedLiveAsr = kPseudoLiveAsrOptionId;
  }

  /// 选中档位的下载清单：已装档位的文件标 done，其余 waiting，
  /// 与真实实现的磁盘口径一致。
  @override
  List<FileProgress> manifestFor(ModelTier tier) {
    final installed = ready ? (_tier ?? ModelTier.medium) : null;
    final sizes = _sizes[tier]!;
    final kinds = _kinds[tier]!;
    final names = _names[tier]!;
    return List.unmodifiable([
      for (var i = 0; i < sizes.length; i++)
        FileProgress(
          kind: kinds[i],
          name: names[i],
          totalBytes: sizes[i],
          receivedBytes: installed == tier ? sizes[i] : 0,
          state: installed == tier ? FileState.done : FileState.waiting,
        ),
    ]);
  }

  @override
  List<ModelTierInfo> tiers() => [
    for (final t in ModelTier.values)
      ModelTierInfo(
        tier: t,
        downloadBytes: _sizes[t]!.fold(0, (a, b) => a + b),
        diskBytes: _sizes[t]!.fold(0, (a, b) => a + b),
        supportsGlossary: t == ModelTier.high || t == ModelTier.max,
      ),
  ];

  @override
  Future<EnvironmentReport> checkEnvironment() async {
    await Future<void>.delayed(tickDelay * 5);
    return EnvironmentReport(
      platformLabel: 'macOS 26.6 · Apple M4 Pro',
      totalMemoryBytes: 24 << 30,
      freeDiskBytes: 60200000000,
      probes: const [
        SourceProbe(source: DownloadSource.github, latency: Duration(milliseconds: 600)),
        SourceProbe(source: DownloadSource.hfMirror, latency: Duration(milliseconds: 1400)),
      ],
      recommended: ModelTier.medium,
      installed: await installedTier(),
    );
  }

  @override
  Stream<ModelDownloadSnapshot> install(ModelTier tier, {DownloadSource? source}) async* {
    _paused = false;
    final sizes = _sizes[tier]!;
    final received = List<int>.filled(sizes.length, 0);
    ModelDownloadSnapshot snap(int current, FileState currentState) => ModelDownloadSnapshot(
      tier: tier,
      source: source ?? DownloadSource.github,
      bytesPerSecond: 2400000,
      files: [
        for (var i = 0; i < sizes.length; i++)
          FileProgress(
            kind: _kinds[tier]![i],
            name: _names[tier]![i],
            totalBytes: sizes[i],
            receivedBytes: received[i],
            state: i < current ? FileState.done : (i == current ? currentState : FileState.waiting),
          ),
      ],
    );
    for (var i = 0; i < sizes.length; i++) {
      for (var step = 1; step <= 4; step++) {
        if (_paused) throw const ModelDownloadPaused();
        received[i] = sizes[i] * step ~/ 4;
        yield snap(i, FileState.downloading);
        await Future<void>.delayed(tickDelay);
      }
    }
    ready = true;
    _tier = tier;
    yield snap(sizes.length, FileState.done);
  }

  @override
  void pause() => _paused = true;

  @override
  Future<void> remove(ModelTier tier) async {
    if (_tier == tier) ready = false;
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

/// 演示态的 LLM 供应商域种子：一个启用的端点 + 总结/判定指派齐备——
/// 总结页不弹「还没有配置大模型」引导卡（原 llmConfiguredProvider 强制
/// true 的演示语义改由这份配置自然满足）。
final _demoLlmConfig = LlmConfigFile(
  providers: [
    LlmProviderConfig(
      id: 'demo',
      name: '演示端点',
      baseUrl: 'https://demo.example.com/v1',
      apiKey: 'demo-key',
      models: const [LlmModelEntry(id: 'demo-model', displayName: '演示模型')],
    ),
  ],
  assignments: const LlmAssignments(
    summaryProviderId: 'demo',
    summaryModelId: 'demo-model',
    judgeProviderId: 'demo',
    judgeModelId: 'demo-model',
  ),
);

/// 组装全部演示假实现，并生成演示数据。
///
/// 测试可以通过构造参数注入自定义实现，避免对同一 provider 重复 override。
final class DemoBackend {
  DemoBackend({
    AppSettings? initialSettings,
    SettingsRepository? settingsRepository,
    LlmConfigRepository? llmConfigRepository,
    AudioPlaybackFactory? audioFactory,
    SummaryController? summaryController,
    DemoModelManager? models,
    Future<void> Function(String recordingId)? retranscribe,
    UpdateChecker? updateChecker,
  }) : settings = settingsRepository ?? DemoSettingsRepository(initialSettings),
       llmConfig = llmConfigRepository ?? DemoLlmConfigRepository(_demoLlmConfig),
       models = models ?? DemoModelManager(),
       _customAudioFactory = audioFactory,
       _customSummaryController = summaryController,
       _customRetranscribe = retranscribe,
       _customUpdateChecker = updateChecker {
    seedRecordings();
  }

  final SettingsRepository settings;

  /// 本地状态（内存配置表）：测试可直接读写更新说明已见版本等标记。
  final configStore = DemoConfigStore();
  late final localState = AppLocalState(configStore);

  /// LLM 供应商域配置（内存版，测试可注入）。
  final LlmConfigRepository llmConfig;
  final AudioPlaybackFactory? _customAudioFactory;
  final SummaryController? _customSummaryController;
  final Future<void> Function(String recordingId)? _customRetranscribe;
  final UpdateChecker? _customUpdateChecker;

  final recorder = DemoRecorderController();
  final pipeline = DemoPipelineController();
  final recordings = DemoRecordingRepository();
  late final transcripts = DemoTranscriptRepository(isTrashed: recordings.isTrashed);
  final summaries = DemoSummaryRepository();
  final weeklySummaries = DemoWeeklySummaryRepository();
  late final weeklySummaryGenerate = DemoWeeklySummaryService(weeklySummaries).generateWeek;

  /// 三分类用户动作：内存版，直接操作上面的 DemoRecordingRepository
  /// （deleteNow 对 /demo/ 虚路径是尽力删除，文件不存在自然跳过）。
  late final triageActions = RecordingTriageActions(recordings: recordings);
  late final summaryController = _customSummaryController ?? DemoSummaryController(summaries);
  final secrets = DemoSecretStore();
  final DemoModelManager models;
  final permissions = DemoPermissionGateway();

  /// 崩溃报告（内存版；启动提示检查到空列表，不会打扰测试）。
  final crashStore = DemoCrashReportStore();

  /// 关于页 / 手动提交的链接打开器（只记录，不真拉浏览器）。
  final urlOpener = DemoExternalUrlOpener();

  /// 崩溃上报配置：临时目录、无 token（演示永远走手动提交）。
  late final reportConfig = ReportConfigRepository(
    EchoPaths(Directory.systemTemp.createTempSync('today_echo_demo_report')),
  );

  /// 外观偏好（玻璃档位 / 文字大小）服务：演示态用临时目录落盘，与生产
  /// 同实现（装配层注入 EchoPaths 数据根；演示/测试没有装配层，环 3b 起
  /// TodayEchoApp 会 watch glassModeProvider / uiTextScaleProvider）。
  late final UiPrefsService uiPrefsService = UiPrefsService(
    EchoPaths(Directory.systemTemp.createTempSync('today_echo_demo_prefs')),
  );

  /// 日志设置：演示态同样落临时目录，保证设置页「日志」分组可用。
  late final LoggingSettingsService loggingSettingsService = LoggingSettingsService(
    EchoPaths(Directory.systemTemp.createTempSync('today_echo_demo_logging')),
  );

  AudioPlayback playbackFactory() =>
      _customAudioFactory != null ? _customAudioFactory() : DemoAudioPlayback();

  /// 演示数据：今天 4 个片段（不同处理状态）+ 文字稿 + 总结，
  /// 另有不同三分类状态的片段（标题取自产品设计原型 data.jsx）：
  /// 已确认正事（今天 09:00）、待确认（40 天前）、最近删除剩 28 天（42 天前，
  /// 2 天前进的最近删除）。后两段放远 past，不打扰「今日」页与「前一天」空态。
  void seedRecordings({DateTime? now}) {
    final base = now ?? DateTime.now();
    final today = DateTime(base.year, base.month, base.day);
    final pendingDay = today.subtract(const Duration(days: 40));
    final trashedDay = today.subtract(const Duration(days: 42));
    // 2 天前进的最近删除 → 剩 28 天。
    final twoDaysAgoTrash = base.subtract(const Duration(days: 2));
    final rec1Id = 'demo-20260101-090000-000';
    final rec2Id = 'demo-20260101-103000-000';
    final rec3Id = 'demo-20260101-140000-000';
    final rec4Id = 'demo-20260101-160000-000';
    final rec5Id = 'demo-20251122-150000-000';
    final rec6Id = 'demo-20251120-114700-000';

    recordings
      ..put(
        Recording(
          id: rec1Id,
          startedAt: today.add(const Duration(hours: 9)),
          duration: const Duration(minutes: 3, seconds: 12),
          status: ProcessingStatus.completed,
          rawPath: '/demo/$rec1Id.wav',
          denoisedPath: '/demo/$rec1Id.denoised.wav',
          triage: TriageStatus.confirmed,
          title: '晨会对齐 · 华北大区交付排期',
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
          title: '术语表勘误 · sherpa-onnx 修正提醒',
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
      )
      ..put(
        Recording(
          id: rec5Id,
          startedAt: pendingDay.add(const Duration(hours: 15)),
          duration: const Duration(minutes: 5),
          status: ProcessingStatus.completed,
          rawPath: '/demo/$rec5Id.wav',
          denoisedPath: '/demo/$rec5Id.denoised.wav',
          triage: TriageStatus.pending,
          title: '客户访谈 · 数字人展厅需求',
        ),
      )
      ..put(
        Recording(
          id: rec6Id,
          startedAt: trashedDay.add(const Duration(hours: 11, minutes: 47)),
          duration: const Duration(minutes: 4),
          status: ProcessingStatus.completed,
          rawPath: '/demo/$rec6Id.wav',
          denoisedPath: '/demo/$rec6Id.denoised.wav',
          triage: TriageStatus.rejected,
          trashedAt: twoDaysAgoTrash,
          trashRetentionDays: 30,
          title: '茶水间闲聊（判定：不是正事）',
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
      )
      ..put(
        Transcript(
          recordingId: rec5Id,
          utterances: const [
            Utterance(
              start: Duration.zero,
              end: Duration(seconds: 7),
              speaker: 1,
              text: '今天主要想跟二位对一下展厅三个展项的交互流程。',
            ),
            Utterance(
              start: Duration(seconds: 7),
              end: Duration(seconds: 15),
              speaker: 2,
              text: '观众走近展项的时候，数字人要能主动打招呼。',
            ),
          ],
        ),
      )
      ..put(
        Transcript(
          recordingId: rec6Id,
          utterances: const [
            Utterance(start: Duration.zero, end: Duration(seconds: 4), speaker: 1, text: '中午吃什么？'),
            Utterance(
              start: Duration(seconds: 4),
              end: Duration(seconds: 9),
              speaker: 2,
              text: '楼下新开了家面馆，要不要去试试。',
            ),
          ],
        ),
      );

    summaries.put(
      DailySummary(
        day: today,
        markdown: demoGeneratedMarkdown,
        createdAt: today.add(const Duration(hours: 22)),
        localPath: 'summaries/demo-today.md',
        feishuUrl: 'https://example.feishu.cn/docs/demo',
      ),
    );
  }

  /// Riverpod overrides：装配层之外的一切（main.dart / 测试）都从这里拿。
  List<Override> get overrides => [
    recorderControllerProvider.overrideWithValue(recorder),
    pipelineControllerProvider.overrideWithValue(pipeline),
    summaryControllerProvider.overrideWithValue(summaryController),
    weeklySummaryGenerateProvider.overrideWithValue(weeklySummaryGenerate),
    weeklySummaryRepositoryProvider.overrideWithValue(weeklySummaries),
    recordingRepositoryProvider.overrideWithValue(recordings),
    transcriptRepositoryProvider.overrideWithValue(transcripts),
    summaryRepositoryProvider.overrideWithValue(summaries),
    settingsRepositoryProvider.overrideWithValue(settings),
    appLocalStateProvider.overrideWithValue(localState),
    secretStoreProvider.overrideWithValue(secrets),
    llmConfigRepositoryProvider.overrideWithValue(llmConfig),
    modelManagerProvider.overrideWithValue(models),
    permissionGatewayProvider.overrideWithValue(permissions),
    audioPlaybackFactoryProvider.overrideWithValue(playbackFactory),
    triageActionsProvider.overrideWithValue(triageActions),
    // 演示用重转写：默认模拟 600ms 的重新转写耗时后成功（文字稿不变，成功后
    // retranscribeClipProvider 会照常刷新文字稿缓存）；测试可注入可控 fake。
    retranscribeProvider.overrideWithValue(
      _customRetranscribe ??
          (recordingId) async {
            await Future<void>.delayed(const Duration(milliseconds: 600));
          },
    ),
    // 外观偏好：演示态临时目录服务（环 3b 起 PrismApp 装配依赖）。
    uiPrefsServiceProvider.overrideWithValue(uiPrefsService),
    loggingSettingsServiceProvider.overrideWithValue(loggingSettingsService),
    // 更新检查：演示态固定「已是最新」，不触网；测试可注入可控 fake。
    updateCheckerProvider.overrideWithValue(_customUpdateChecker ?? const _DemoUpdateChecker()),
    updateDownloaderProvider.overrideWithValue(const _DemoUpdateDownloader()),
    updateInstallerProvider.overrideWithValue(const _DemoUpdateInstaller()),
    appVersionProvider.overrideWithValue(
      AppVersionInfo(
        version: '0.4.0-alpha.2',
        buildNumber: '8',
        platform: Platform.isAndroid ? UpdatePlatform.android : UpdatePlatform.macOS,
      ),
    ),
    crashReportStoreProvider.overrideWithValue(crashStore),
    crashReportConfigRepositoryProvider.overrideWithValue(reportConfig),
    crashArchiveBuilderProvider.overrideWithValue(const _DemoCrashArchiveBuilder()),
    crashIssueClientProvider.overrideWithValue(const _DemoCrashIssueClient()),
    externalUrlOpenerProvider.overrideWithValue(urlOpener),
  ];
}

/// 演示/测试用版本检查器：固定「已是最新」，不触网。
final class _DemoUpdateChecker implements UpdateChecker {
  const _DemoUpdateChecker();

  @override
  Future<UpdateCheckResult> check({
    required String currentVersion,
    required UpdatePlatform platform,
    String? androidAbi,
  }) async => UpdateCheckResult.upToDate(currentVersion: currentVersion);

  @override
  Future<ReleaseInfo?> releaseForVersion(String version) async => null;
}

/// 内存版配置表（键值字符串），演示/测试不落盘。
final class DemoConfigStore implements ConfigStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }
}

final class _DemoUpdateDownloader implements UpdateDownloader {
  const _DemoUpdateDownloader();

  @override
  Stream<int> download({required String url, required String savePath}) =>
      Stream<int>.error(const UpdateDownloadCancelled());

  @override
  void cancel() {}
}

final class _DemoUpdateInstaller implements UpdateInstaller {
  const _DemoUpdateInstaller();

  @override
  Future<Directory> downloadDirectory() async => Directory.systemTemp;

  @override
  Future<void> install(String filePath) async {}

  @override
  Future<bool> canInstall() async => true;

  @override
  Future<void> openInstallPermissionSettings() async {}
}

/// 演示/测试用崩溃存储：纯内存，便于构造 pending 报告。
final class DemoCrashReportStore implements CrashReportStore {
  final List<CrashReport> _reports = [];

  @override
  Future<void> save(CrashReport report) async {
    _reports
      ..removeWhere((item) => item.id == report.id)
      ..add(report.sanitized());
  }

  @override
  Future<List<CrashReport>> loadAll() async {
    final all = [..._reports]..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
    return all;
  }

  @override
  Future<CrashReport?> oldestPending() async {
    for (final report in await loadAll()) {
      if (!report.displayed) return report;
    }
    return null;
  }

  @override
  Future<void> markDisplayed(String id) async {
    for (var i = 0; i < _reports.length; i++) {
      if (_reports[i].id == id) {
        _reports[i] = _reports[i].copyWith(displayed: true);
        return;
      }
    }
  }
}

/// 演示/测试用链接打开器：只记录，不触发系统浏览器。
final class DemoExternalUrlOpener implements ExternalUrlOpener {
  final List<String> opened = [];

  @override
  Future<void> open(String url) async => opened.add(url);
}

final class _DemoCrashIssueClient implements CrashIssueClient {
  const _DemoCrashIssueClient();

  @override
  Future<Uri> createIssue({
    required String token,
    required String title,
    required String body,
  }) async => throw const CrashIssueException('演示环境不自动上报');

  @override
  Future<Uri> uploadArchive({
    required String token,
    required File archive,
    required String name,
  }) async => throw const CrashIssueException('演示环境不自动上报');
}

final class _DemoCrashArchiveBuilder implements CrashArchiveBuilder {
  const _DemoCrashArchiveBuilder();

  @override
  Future<File> build(CrashReport report) async {
    final file = File('${Directory.systemTemp.path}/today-echo-demo-crash.zip');
    await file.writeAsBytes(const [
      80,
      75,
      5,
      6,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
    ]);
    return file;
  }
}
