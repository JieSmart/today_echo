/// 模型安装的界面状态：环境检查 → 选择档位 → 下载（暂停 / 继续）→ 完成或失败。
///
/// 引导页与设置里的「本机语音模型」页共用同一个控制器，因此在引导里开始的下载，
/// 进入设置后仍能看到同一份进度。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart' hide Notifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/providers.dart';

enum SetupPhase {
  /// 正在做环境检查。
  checking,

  /// 检查完成，等待用户开始下载（或已安装，可切换档位）。
  ready,

  /// 正在下载。
  downloading,

  /// 用户暂停（已下载部分保留）。
  paused,

  /// 当前选择的档位已安装完成。
  done,

  /// 下载失败（可重试）。
  failed,
}

final class ModelSetupState {
  const ModelSetupState({
    required this.phase,
    required this.tiers,
    this.report,
    this.selected,
    this.snapshot,
    this.manifest,
    this.error,
  });

  static const initial = ModelSetupState(phase: SetupPhase.checking, tiers: []);

  final SetupPhase phase;
  final List<ModelTierInfo> tiers;
  final EnvironmentReport? report;

  /// 用户当前选中的档位（默认 = 已安装档位，否则推荐档位）。
  final ModelTier? selected;

  /// 最近一次下载进度。
  final ModelDownloadSnapshot? snapshot;

  /// 选中档位将下载的文件清单（不联网，按磁盘现状标注）；下载中界面优先
  /// 显示 [snapshot] 的逐文件实时状态，快照不存在时回落到这里。
  final List<FileProgress>? manifest;

  final String? error;

  ModelTier? get installed => report?.installed;

  ModelTierInfo? infoOf(ModelTier tier) {
    for (final t in tiers) {
      if (t.tier == tier) return t;
    }
    return null;
  }

  /// 选中档位的磁盘检查结论。
  CheckLevel? get diskLevel {
    final r = report;
    final s = selected;
    final info = s == null ? null : infoOf(s);
    if (r == null || info == null) return null;
    return r.diskFor(info.downloadBytes);
  }

  /// 是否可以开始下载选中的档位。
  bool get canStart =>
      selected != null &&
      selected != installed &&
      report?.network != CheckLevel.blocked &&
      diskLevel != CheckLevel.blocked &&
      (phase == SetupPhase.ready ||
          phase == SetupPhase.paused ||
          phase == SetupPhase.failed ||
          phase == SetupPhase.done);

  ModelSetupState copyWith({
    SetupPhase? phase,
    List<ModelTierInfo>? tiers,
    EnvironmentReport? report,
    ModelTier? selected,
    ModelDownloadSnapshot? snapshot,
    List<FileProgress>? manifest,
    String? error,
    bool clearError = false,
    bool clearSnapshot = false,
    bool clearManifest = false,
  }) => ModelSetupState(
    phase: phase ?? this.phase,
    tiers: tiers ?? this.tiers,
    report: report ?? this.report,
    selected: selected ?? this.selected,
    snapshot: clearSnapshot ? null : (snapshot ?? this.snapshot),
    manifest: clearManifest ? null : (manifest ?? this.manifest),
    error: clearError ? null : (error ?? this.error),
  );
}

final class ModelSetupController extends Notifier<ModelSetupState> {
  StreamSubscription<ModelDownloadSnapshot>? _sub;
  Future<void>? _checking;

  ModelManager get _manager => ref.read(modelManagerProvider);

  @override
  ModelSetupState build() {
    ref.onDispose(() => unawaited(_sub?.cancel()));
    unawaited(Future.microtask(check));
    return ModelSetupState.initial.copyWith(tiers: ref.read(modelManagerProvider).tiers());
  }

  /// 重新做环境检查（下载进行中时不打断；并发调用共享同一次检查）。
  Future<void> check() {
    if (state.phase == SetupPhase.downloading) return Future.value();
    return _checking ??= _check().whenComplete(() => _checking = null);
  }

  /// 选中档位的下载清单；选中为 null（理论上仅在检查中）时清空。
  List<FileProgress>? _manifestOf(ModelTier? tier) =>
      tier == null ? null : _manager.manifestFor(tier);

  Future<void> _check() async {
    EchoLog.debug('配置', '模型环境检查开始');
    state = state.copyWith(phase: SetupPhase.checking, clearError: true);
    try {
      final report = await _manager.checkEnvironment();
      final selected = state.selected ?? report.installed ?? report.recommended;
      EchoLog.debug(
        '配置',
        '模型环境检查完成：推荐=${report.recommended.name}，'
            '已装=${report.installed?.name ?? '无'}，选中=${selected.name}',
      );
      state = state.copyWith(
        phase: report.installed == selected ? SetupPhase.done : SetupPhase.ready,
        report: report,
        selected: selected,
        manifest: _manifestOf(selected),
      );
    } catch (e, stackTrace) {
      EchoLog.error('配置', '模型环境检查失败', e, stackTrace);
      state = state.copyWith(phase: SetupPhase.failed, error: '环境检查失败：$e');
    }
  }

  void select(ModelTier tier) {
    if (state.phase == SetupPhase.downloading) return;
    EchoLog.info('界面', '本机语音模型选择档位：${tier.name}');
    state = state.copyWith(
      selected: tier,
      phase: tier == state.installed ? SetupPhase.done : SetupPhase.ready,
      manifest: _manifestOf(tier),
      clearSnapshot: true,
      clearError: true,
    );
  }

  void start() {
    final tier = state.selected;
    if (tier == null || !state.canStart) return;
    EchoLog.info('界面', '本机语音模型开始下载：${tier.name}');
    unawaited(_sub?.cancel());
    state = state.copyWith(phase: SetupPhase.downloading, clearError: true);
    _sub = _manager
        .install(tier, source: state.report?.bestSource?.source)
        .listen(
          (snap) => state = state.copyWith(snapshot: snap),
          onError: (Object e) {
            EchoLog.error('配置', '本机语音模型下载失败：${tier.name}', e);
            state = e is ModelDownloadPaused
                ? state.copyWith(phase: SetupPhase.paused)
                : state.copyWith(phase: SetupPhase.failed, error: e.toString());
          },
          onDone: () async {
            if (state.phase != SetupPhase.downloading) return;
            EchoLog.info('配置', '本机语音模型下载完成：${tier.name}');
            final installed = await _manager.installedTier();
            final report = state.report;
            final selected = state.selected;
            state = state.copyWith(
              phase: SetupPhase.done,
              report: report == null
                  ? null
                  : EnvironmentReport(
                      platformLabel: report.platformLabel,
                      totalMemoryBytes: report.totalMemoryBytes,
                      freeDiskBytes: report.freeDiskBytes,
                      probes: report.probes,
                      recommended: report.recommended,
                      installed: installed,
                    ),
              // 下载完成后磁盘已变（新档落盘、旧档独有文件被清理），刷新清单；
              // 全部 done 时界面会隐藏整节。
              manifest: _manifestOf(selected),
              clearManifest: selected == null,
            );
            ref.invalidate(modelReadyProvider);
            ref.invalidate(liveAsrReadyProvider);
          },
          cancelOnError: true,
        );
  }

  void pause() {
    if (state.phase != SetupPhase.downloading) return;
    EchoLog.info('界面', '本机语音模型暂停下载');
    _manager.pause();
  }
}

final modelSetupProvider = NotifierProvider<ModelSetupController, ModelSetupState>(
  ModelSetupController.new,
);

/// 实时字幕模型的目录状态与下载/选用操作（与档位安装互相独立）。
final class LiveAsrSetupState {
  const LiveAsrSetupState({
    required this.options,
    this.selectedId,
    this.installedIds = const {},
    this.downloadingId,
    this.progress,
    this.error,
  });

  static const initial = LiveAsrSetupState(options: []);

  /// 目录（型号 id + 体积）。
  final List<LiveAsrOptionInfo> options;

  /// 当前选用的型号；未选择时为 null（录制没有实时字幕）。
  final String? selectedId;

  /// 已完整下载的型号。
  final Set<String> installedIds;

  /// 正在下载的型号（同一时刻只允许一个）。
  final String? downloadingId;

  /// 下载进度快照（[downloadingId] 的）。
  final ModelDownloadSnapshot? progress;

  final String? error;

  LiveAsrSetupState copyWith({
    List<LiveAsrOptionInfo>? options,
    String? selectedId,
    bool clearSelectedId = false,
    Set<String>? installedIds,
    String? downloadingId,
    bool clearDownloadingId = false,
    ModelDownloadSnapshot? progress,
    bool clearProgress = false,
    String? error,
    bool clearError = false,
  }) => LiveAsrSetupState(
    options: options ?? this.options,
    selectedId: clearSelectedId ? null : (selectedId ?? this.selectedId),
    installedIds: installedIds ?? this.installedIds,
    downloadingId: clearDownloadingId ? null : (downloadingId ?? this.downloadingId),
    progress: clearProgress ? null : (progress ?? this.progress),
    error: clearError ? null : (error ?? this.error),
  );
}

final class LiveAsrSetupController extends Notifier<LiveAsrSetupState> {
  StreamSubscription<ModelDownloadSnapshot>? _sub;
  var _disposed = false;

  ModelManager get _manager => ref.read(modelManagerProvider);

  @override
  LiveAsrSetupState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      unawaited(_sub?.cancel());
    });
    unawaited(Future.microtask(refresh));
    return LiveAsrSetupState.initial.copyWith(
      options: ref.read(modelManagerProvider).liveAsrCatalog(),
    );
  }

  /// 重读选用与安装状态（下载完成 / 删除后调用）。
  Future<void> refresh() async {
    final selected = await _manager.liveAsrSelected();
    final installed = <String>{
      for (final o in state.options)
        if (await _manager.liveAsrInstalled(o.id)) o.id,
    };
    if (_disposed) {
      return;
    }
    state = state.copyWith(
      selectedId: selected,
      clearSelectedId: selected == null,
      installedIds: installed,
    );
  }

  /// 下载 [optionId]，完成后自动设为选用；进行中重复点击是空操作。
  Future<void> install(String optionId) async {
    if (state.downloadingId != null || (state.installedIds.contains(optionId))) {
      return;
    }
    EchoLog.info('界面', '实时字幕模型开始下载：$optionId');
    // 手动路径先记一笔：此后重启不再自动补默认（用户主动选的才算数）。
    await _manager.markLiveAsrChoiceTouched();
    if (_disposed) return;
    unawaited(_sub?.cancel());
    state = state.copyWith(downloadingId: optionId, error: null, progress: null, clearError: true);
    _sub = _manager
        .installLiveAsr(optionId)
        .listen(
          (snap) => state = state.copyWith(progress: snap),
          onError: (Object e) {
            EchoLog.error('配置', '实时字幕模型下载失败：$optionId', e);
            state = e is ModelDownloadPaused
                ? state.copyWith(clearDownloadingId: true, clearProgress: true)
                : state.copyWith(
                    clearDownloadingId: true,
                    clearProgress: true,
                    error: e.toString(),
                  );
          },
          onDone: () async {
            EchoLog.info('配置', '实时字幕模型下载完成并选用：$optionId');
            await refresh();
            state = state.copyWith(
              clearDownloadingId: true,
              clearProgress: true,
              selectedId: optionId,
            );
            ref.invalidate(liveAsrReadyProvider);
          },
          cancelOnError: true,
        );
  }

  /// 把已安装的 [optionId] 设为选用；重开监听后生效。
  Future<void> select(String optionId) async {
    if (!state.installedIds.contains(optionId)) return;
    EchoLog.info('界面', '选用实时字幕模型：$optionId');
    await _manager.markLiveAsrChoiceTouched();
    // 复用 manager 的写入路径：install 幂等跳过已完成文件后只写选用标记。
    await for (final _ in _manager.installLiveAsr(optionId)) {}
    await refresh();
    state = state.copyWith(selectedId: optionId);
    ref.invalidate(liveAsrReadyProvider);
  }

  /// 删除已下载的 [optionId]；若它是选用型号，选用一并清除。
  Future<void> remove(String optionId) async {
    if (state.downloadingId != null) return;
    EchoLog.info('界面', '删除实时字幕模型：$optionId');
    // 用户主动清空选择：记 touched，避免下次启动又被自动补回默认。
    await _manager.markLiveAsrChoiceTouched();
    await _manager.removeLiveAsr(optionId);
    await refresh();
    ref.invalidate(liveAsrReadyProvider);
  }

  /// 暂停当前下载（已下载部分保留，续传接着下）。
  void pause() {
    if (state.downloadingId == null) return;
    EchoLog.info('界面', '实时字幕模型暂停下载');
    _manager.pause();
  }
}

final liveAsrSetupProvider = NotifierProvider<LiveAsrSetupController, LiveAsrSetupState>(
  LiveAsrSetupController.new,
);
