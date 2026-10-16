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
    this.liveAsrMissing = false,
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

  /// 已装档位缺实时字幕模型（老安装未补全）：模型页提示单独补全。
  final bool liveAsrMissing;

  ModelTier? get installed => report?.installed;

  ModelTierInfo? infoOf(ModelTier tier) {
    for (final t in tiers) {
      if (t.tier == tier) return t;
    }
    return null;
  }

  /// 选中档位的磁盘检查结论。
  ///
  /// 补全实时字幕（selected == installed）时只按缺的那部分体积检查。
  CheckLevel? get diskLevel {
    final r = report;
    final s = selected;
    final info = s == null ? null : infoOf(s);
    if (r == null || info == null) return null;
    final need = s == installed && liveAsrMissing ? info.liveAsrBytes : info.downloadBytes;
    return r.diskFor(need);
  }

  /// 是否可以开始下载选中的档位（含：已装档位缺实时字幕时的补全）。
  bool get canStart =>
      selected != null &&
      (selected != installed || liveAsrMissing) &&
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
    bool? liveAsrMissing,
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
    liveAsrMissing: liveAsrMissing ?? this.liveAsrMissing,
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
    state = state.copyWith(phase: SetupPhase.checking, clearError: true);
    try {
      final report = await _manager.checkEnvironment();
      final liveAsrMissing = report.installed != null && !await _manager.liveAsrReady();
      final selected = state.selected ?? report.installed ?? report.recommended;
      // 注意：已装档位缺实时字幕时 phase 仍为 done（档位本体完整），补全入口
      // 由模型页的实时字幕行单独承担，不走主下载按钮。
      state = state.copyWith(
        phase: report.installed == selected ? SetupPhase.done : SetupPhase.ready,
        report: report,
        selected: selected,
        manifest: _manifestOf(selected),
        liveAsrMissing: liveAsrMissing,
      );
    } catch (e) {
      state = state.copyWith(phase: SetupPhase.failed, error: '环境检查失败：$e');
    }
  }

  void select(ModelTier tier) {
    if (state.phase == SetupPhase.downloading) return;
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
    unawaited(_sub?.cancel());
    state = state.copyWith(phase: SetupPhase.downloading, clearError: true);
    _sub = _manager
        .install(tier, source: state.report?.bestSource?.source)
        .listen(
          (snap) => state = state.copyWith(snapshot: snap),
          onError: (Object e) {
            state = e is ModelDownloadPaused
                ? state.copyWith(phase: SetupPhase.paused)
                : state.copyWith(phase: SetupPhase.failed, error: e.toString());
          },
          onDone: () async {
            if (state.phase != SetupPhase.downloading) return;
            final installed = await _manager.installedTier();
            final liveAsrMissing = installed != null && !await _manager.liveAsrReady();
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
              liveAsrMissing: liveAsrMissing,
            );
            ref.invalidate(modelReadyProvider);
            ref.invalidate(liveAsrReadyProvider);
          },
          cancelOnError: true,
        );
  }

  void pause() {
    if (state.phase != SetupPhase.downloading) return;
    _manager.pause();
  }
}

final modelSetupProvider = NotifierProvider<ModelSetupController, ModelSetupState>(
  ModelSetupController.new,
);
