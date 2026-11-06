/// 「本机语音模型」页与安装控制器测试：档位切换、空间不足拦截、网络不可达、暂停 / 继续、
/// 下载失败重试、切换档位提示、格式化函数。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart' hide Notifier;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/l10n/app_localizations_zh.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/models/model_setup_controller.dart';
import 'package:today_echo/ui/models/model_setup_format.dart';
import 'package:today_echo/ui/models/models_page.dart';
import 'package:today_echo/ui/providers/providers.dart';

import 'helpers.dart';

/// 可配置环境与失败的模型管理器。
final class ScriptedModelManager extends DemoModelManager {
  ScriptedModelManager({
    this.free,
    this.reachable = true,
    this.failFirstInstall = false,
    super.ready,
  }) : super(tickDelay: const Duration(milliseconds: 5));

  final int? free;
  final bool reachable;
  bool failFirstInstall;

  @override
  Future<EnvironmentReport> checkEnvironment() async {
    final base = await super.checkEnvironment();
    return EnvironmentReport(
      platformLabel: base.platformLabel,
      totalMemoryBytes: base.totalMemoryBytes,
      freeDiskBytes: free ?? base.freeDiskBytes,
      probes: reachable
          ? base.probes
          : const [
              SourceProbe(source: DownloadSource.github, error: '连接失败'),
              SourceProbe(source: DownloadSource.hfMirror, error: '连接失败'),
            ],
      recommended: base.recommended,
      installed: base.installed,
    );
  }

  @override
  Stream<ModelDownloadSnapshot> install(ModelTier tier, {DownloadSource? source}) async* {
    if (failFirstInstall) {
      failFirstInstall = false;
      throw Exception('下载 model.int8.onnx 失败：网络连接失败');
    }
    yield* super.install(tier, source: source);
  }
}

/// 已装档位但未选择实时字幕型号的管理器：目录里全部未下载，
/// installLiveAsr 完成后由基类设为选用，模拟下载并启用成功。
final class NoLiveAsrManager extends DemoModelManager {
  NoLiveAsrManager() : super(ready: true);
}

/// 按脚本逐个发快照的模型管理器：每项 = (快照, 发出后等待的时长)。
/// 首个快照监听即发（微任务），之后每项等待给定时长再发下一项，
/// 用于精确控制下载中的逐文件状态与速度。
final class SnapshotScriptManager extends DemoModelManager {
  SnapshotScriptManager(this.script);

  final List<(ModelDownloadSnapshot, Duration)> script;

  @override
  Stream<ModelDownloadSnapshot> install(ModelTier tier, {DownloadSource? source}) async* {
    for (final (snap, delay) in script) {
      yield snap;
      await Future<void>.delayed(delay);
    }
  }
}

/// 测试用单文件进度。
FileProgress file(
  SpeechModelKind kind,
  String name,
  FileState state, {
  int received = 0,
  int total = 1000000,
}) =>
    FileProgress(kind: kind, name: name, totalBytes: total, receivedBytes: received, state: state);

Future<void> pumpModels(
  WidgetTester tester,
  DemoModelManager manager, {
  Size size = const Size(1280, 900),
}) async {
  setWindowSize(tester, size);
  final backend = DemoBackend(models: manager);
  await pumpPage(tester, const ModelsPage(), backend.overrides);
}

void main() {
  group('ModelsPage', () {
    testWidgets('未安装：默认选中推荐的中档，卡片显示全名、体积与卖点', (tester) async {
      await pumpModels(tester, ScriptedModelManager());
      expect(find.text('中档 · SenseVoice'), findsOneWidget);
      expect(find.text('准确、快，自带标点'), findsOneWidget);
      // 卡片上的等宽体积（demo 中档下载总量）。
      expect(find.text('277 MB'), findsOneWidget);
      expect(find.text('开始下载 277 MB'), findsOneWidget);
      expect(find.text('已自动选择下载源 GitHub'), findsOneWidget);
    });

    testWidgets('点低档卡切换选中，开始按钮体积随之变化', (tester) async {
      await pumpModels(tester, ScriptedModelManager());
      await tester.tap(find.byKey(const Key('tier-low')));
      await tester.pumpAndSettle();
      expect(find.text('开始下载 199 MB'), findsOneWidget);
    });

    testWidgets('切换到高档显示术语表卖点与 1.07 GB', (tester) async {
      await pumpModels(tester, ScriptedModelManager());
      await tester.tap(find.byKey(const Key('tier-high')));
      await tester.pumpAndSettle();
      // 高档与 max 档文案已各自独立（tierMax 系 l10n 键），全页找只命中高档卡。
      expect(find.textContaining('支持术语表'), findsOneWidget);
      expect(find.text('开始下载 1.07 GB'), findsOneWidget);
    });

    testWidgets('max 档卡片：独立文案、实算体积、桌面推荐说明，无推荐 tag', (tester) async {
      await pumpModels(tester, ScriptedModelManager());
      await tester.tap(find.byKey(const Key('tier-max')));
      await tester.pumpAndSettle();
      expect(find.text('max 档 · Qwen3-ASR 1.7B'), findsOneWidget);
      // 体积按 manifest 全套实算（demo 与真实清单同口径）。
      expect(find.text('2.59 GB'), findsOneWidget);
      expect(find.text('开始下载 2.59 GB'), findsOneWidget);
      expect(find.text('最准的 1.7B 识别模型'), findsOneWidget);
      expect(find.text('保留术语表热词'), findsOneWidget);
      expect(find.text('降噪与说话人分离同档升级'), findsOneWidget);
      expect(find.text('桌面推荐 · 转写较慢，需要更大内存'), findsOneWidget);
      // 环境推荐逻辑不把 max 列入自动推荐：max 卡上不应出现「推荐」tag
      // （「桌面推荐」在说明行里，不是 tag）。
      expect(
        find.descendant(of: find.byKey(const Key('tier-max')), matching: find.text('推荐')),
        findsNothing,
      );
    });

    testWidgets('空间不足：chip 给出需求量与剩余，开始按钮禁用', (tester) async {
      await pumpModels(tester, ScriptedModelManager(free: 800 * 1000 * 1000));
      expect(find.textContaining('空间不够'), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('model-start')));
      await tester.pumpAndSettle();
      expect(find.text('开始下载 277 MB'), findsOneWidget, reason: '禁用的按钮不应开始下载');
    });

    testWidgets('两个下载源都不可达：提示检查网络，开始按钮禁用', (tester) async {
      await pumpModels(tester, ScriptedModelManager(reachable: false));
      expect(find.text('两个下载源都连不上，请检查网络'), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('model-start')));
      await tester.pumpAndSettle();
      expect(find.text('开始下载 277 MB'), findsOneWidget, reason: '禁用的按钮不应开始下载');
    });

    testWidgets('下载中显示进度行与暂停；暂停后可继续直到完成', (tester) async {
      await pumpModels(tester, ScriptedModelManager());
      await tapVisible(tester, find.byKey(const Key('model-start')));
      await tester.pump(const Duration(milliseconds: 12));
      // 进度行两行文字：行 1 标题（含断点续传说明）+ 右侧「已收 / 总量」。
      // 「正在下载」同时出现在进度块标题与清单的当前文件行。
      expect(find.textContaining('正在下载'), findsAtLeastNWidgets(1));
      expect(find.textContaining('支持断点续传'), findsOneWidget);
      expect(find.textContaining('/ 277 MB'), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('model-pause')));
      await tester.pumpAndSettle();
      expect(find.text('已暂停'), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('model-resume')));
      await tester.pumpAndSettle();
      expect(find.text('下载完成 · sha256 校验通过'), findsOneWidget);
    });

    testWidgets('下载中间进度：进度行显示已下载/总体积，百分比介于 0–100', (tester) async {
      await pumpModels(tester, ScriptedModelManager());
      await tapVisible(tester, find.byKey(const Key('model-start')));
      // 推进若干 tick（每 5ms 一个、每文件 4 tick），处于中间进度；总量含
      // 实时字幕模型后需推进 12 tick（约 8.8 MB / 277 MB）百分比才过 1%。
      await tester.pump(const Duration(milliseconds: 60));

      // 进度信息行：「x MB / 277 MB」形态。
      expect(find.textContaining('/ 277 MB'), findsOneWidget);
      // 百分比文本存在且合理（0 < p <= 100）。
      final percentTexts = find
          .textContaining(RegExp(r'^\d+(\.\d+)?%$'))
          .evaluate()
          .map((e) => (e.widget as Text).data!)
          .toList();
      expect(percentTexts, isNotEmpty);
      for (final p in percentTexts) {
        final value = double.parse(p.replaceAll('%', ''));
        expect(value, greaterThan(0));
        expect(value, lessThanOrEqualTo(100));
      }

      // 收尾完成下载，避免悬挂定时器。
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect(find.text('下载完成 · sha256 校验通过'), findsOneWidget);
    });

    testWidgets('环境重新检查按钮：就绪态点击后回到就绪结果', (tester) async {
      await pumpModels(tester, ScriptedModelManager());
      // 检查完成后出现重查按钮。
      expect(find.byKey(const Key('env-recheck')), findsOneWidget);

      await tester.tap(find.byKey(const Key('env-recheck')));
      await tester.pumpAndSettle();
      // 重新检查后回到就绪（环境结果重新渲染）。
      expect(find.text('开始下载 277 MB'), findsOneWidget);
      expect(find.byKey(const Key('env-recheck')), findsOneWidget);
    });

    testWidgets('下载失败显示原因与重试，重试后完成', (tester) async {
      await pumpModels(tester, ScriptedModelManager(failFirstInstall: true));
      await tapVisible(tester, find.byKey(const Key('model-start')));
      await tester.pumpAndSettle();
      // 首个快照未产生即失败：无进度行，但错误与重试可见。
      expect(find.byKey(const Key('model-error')), findsOneWidget);
      expect(find.byKey(const Key('model-retry')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('model-retry')));
      await tester.pumpAndSettle();
      expect(find.text('下载完成 · sha256 校验通过'), findsOneWidget);
    });

    testWidgets('已安装中档：显示「已安装」；选高档出现切换按钮与旧档删除说明', (tester) async {
      await pumpModels(tester, ScriptedModelManager(ready: true));
      expect(find.text('已安装'), findsOneWidget);
      expect(find.byKey(const Key('model-start')), findsNothing);
      await tester.tap(find.byKey(const Key('tier-high')));
      await tester.pumpAndSettle();
      expect(find.text('切换到「高」· 下载 1.07 GB'), findsOneWidget);
      expect(find.textContaining('旧档文件会自动删除'), findsOneWidget);
    });

    testWidgets('手机宽度与 2 倍字号下不溢出', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final errors = <FlutterErrorDetails>[];
      final old = FlutterError.onError;
      FlutterError.onError = errors.add;
      await pumpModels(tester, ScriptedModelManager(), size: const Size(390, 844));
      FlutterError.onError = old;
      expect(errors.map((e) => e.exceptionAsString()), isEmpty);
    });

    testWidgets('档位卡片有语义标签，触控区不小于 48', (tester) async {
      await pumpModels(tester, ScriptedModelManager());
      final size = tester.getSize(find.byKey(const Key('tier-low')));
      expect(size.height, greaterThanOrEqualTo(48));
      expect(find.bySemanticsLabel('中档 · SenseVoice，推荐'), findsOneWidget);
    });

    testWidgets('下载内容清单：选档后出现且全部待下载，切换档位随之更新', (tester) async {
      await pumpModels(tester, ScriptedModelManager());
      // 默认选中中档：6 个文件全部待下载，标题与模型种类名可见。
      expect(find.text('下载内容'), findsOneWidget);
      expect(find.text('待下载'), findsNWidgets(6));
      expect(find.text('语音识别'), findsNWidgets(2));
      expect(find.text('已完成'), findsNothing);

      // 切到低档：8 个文件，且低档才有独立标点模型。
      await tester.tap(find.byKey(const Key('tier-low')));
      await tester.pumpAndSettle();
      expect(find.text('待下载'), findsNWidgets(8));
      expect(find.text('标点'), findsNWidgets(2));

      // 切回中档：回到 6 个。
      await tester.tap(find.byKey(const Key('tier-medium')));
      await tester.pumpAndSettle();
      expect(find.text('待下载'), findsNWidgets(6));
    });

    testWidgets('下载内容清单：每行左右分置，状态与体积贴行右缘（不随内容居中）', (tester) async {
      await pumpModels(tester, ScriptedModelManager(), size: const Size(700, 1200));

      final row = tester.getRect(find.byKey(const Key('model-file-0')));
      Finder inRow(String text) =>
          find.descendant(of: find.byKey(const Key('model-file-0')), matching: find.text(text));

      // 行内边距 h16：左簇贴左内边，右簇（状态 + 等宽计数）贴右内边。
      expect(tester.getRect(inRow('人声检测')).left, closeTo(row.left + 16, 0.5));
      expect(tester.getRect(inRow('2.31 MB')).right, closeTo(row.right - 16, 0.5));
      expect(tester.getRect(inRow('待下载')).right, closeTo(row.right - 16, 0.5));
      // 左簇与右簇在同一行（两簇首行纵向区间重叠），不是上下两行。
      final kind = tester.getRect(inRow('人声检测'));
      final status = tester.getRect(inRow('待下载'));
      expect(kind.top < status.bottom && status.top < kind.bottom, isTrue);
    });

    testWidgets('已安装档位：清单全部已完成，整节隐藏；切到未装档位再出现', (tester) async {
      await pumpModels(tester, ScriptedModelManager(ready: true));
      // 已装中档无需下载：不制造噪音。
      expect(find.text('下载内容'), findsNothing);
      expect(find.byKey(const Key('model-file-0')), findsNothing);

      await tester.tap(find.byKey(const Key('tier-high')));
      await tester.pumpAndSettle();
      expect(find.text('下载内容'), findsOneWidget);
      expect(find.text('待下载'), findsNWidgets(10));
    });

    testWidgets('下载中清单逐文件实时变化：已完成 / 正在下载 / 待下载 → 校验中 → 隐藏', (tester) async {
      final manager = SnapshotScriptManager([
        (
          ModelDownloadSnapshot(
            tier: ModelTier.medium,
            source: DownloadSource.github,
            bytesPerSecond: 0,
            files: [
              file(SpeechModelKind.vad, 'a.onnx', FileState.done, received: 1000000),
              file(SpeechModelKind.asr, 'b.onnx', FileState.downloading, received: 500000),
              file(SpeechModelKind.punctuation, 'c.onnx', FileState.waiting),
            ],
          ),
          const Duration(milliseconds: 100),
        ),
        (
          ModelDownloadSnapshot(
            tier: ModelTier.medium,
            source: DownloadSource.github,
            bytesPerSecond: 0,
            files: [
              file(SpeechModelKind.vad, 'a.onnx', FileState.done, received: 1000000),
              file(SpeechModelKind.asr, 'b.onnx', FileState.done, received: 1000000),
              file(SpeechModelKind.punctuation, 'c.onnx', FileState.verifying, received: 1000000),
            ],
          ),
          const Duration(milliseconds: 100),
        ),
        (
          ModelDownloadSnapshot(
            tier: ModelTier.medium,
            source: DownloadSource.github,
            bytesPerSecond: 0,
            files: [
              file(SpeechModelKind.vad, 'a.onnx', FileState.done, received: 1000000),
              file(SpeechModelKind.asr, 'b.onnx', FileState.done, received: 1000000),
              file(SpeechModelKind.punctuation, 'c.onnx', FileState.done, received: 1000000),
            ],
          ),
          Duration.zero,
        ),
      ]);
      await pumpModels(tester, manager);
      await tapVisible(tester, find.byKey(const Key('model-start')));

      // 第一个快照：三个文件三种状态，下载行右侧给实时的「已收 / 总量」。
      await tester.pump();
      Finder row(int i) => find.byKey(Key('model-file-$i'));
      expect(find.descendant(of: row(0), matching: find.text('已完成')), findsOneWidget);
      expect(find.descendant(of: row(1), matching: find.text('正在下载')), findsOneWidget);
      expect(
        find.descendant(of: row(1), matching: find.textContaining('500 KB / 1 MB')),
        findsOneWidget,
      );
      expect(find.descendant(of: row(2), matching: find.text('待下载')), findsOneWidget);
      expect(find.descendant(of: row(2), matching: find.textContaining('1 MB')), findsOneWidget);

      // 第二个快照：标点文件进入校验中（琥珀），语音识别文件已完成。
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.descendant(of: row(1), matching: find.text('已完成')), findsOneWidget);
      expect(find.descendant(of: row(2), matching: find.text('校验中')), findsOneWidget);

      // 第三个快照：全部已完成 → 整节隐藏（即使下载流尚未结束）。
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('model-file-0')), findsNothing);
      expect(find.text('下载内容'), findsNothing);

      await tester.pumpAndSettle();
      expect(find.text('下载完成 · sha256 校验通过'), findsOneWidget);
    });

    testWidgets('速度与剩余时间按 0.5 秒节流，进度与字节计数保持实时', (tester) async {
      final manager = SnapshotScriptManager([
        // t=0：1 KB/s，剩余 16 分 40 秒。
        (
          ModelDownloadSnapshot(
            tier: ModelTier.medium,
            source: DownloadSource.github,
            bytesPerSecond: 1000,
            files: [file(SpeechModelKind.asr, 'b.onnx', FileState.downloading)],
          ),
          const Duration(milliseconds: 100),
        ),
        // t=100ms：2 KB/s，剩余 4 分 10 秒。
        (
          ModelDownloadSnapshot(
            tier: ModelTier.medium,
            source: DownloadSource.github,
            bytesPerSecond: 2000,
            files: [file(SpeechModelKind.asr, 'b.onnx', FileState.downloading, received: 500000)],
          ),
          const Duration(milliseconds: 800),
        ),
        // t=900ms：收尾（已完成），流结束进入完成态。
        (
          ModelDownloadSnapshot(
            tier: ModelTier.medium,
            source: DownloadSource.github,
            bytesPerSecond: 10000,
            files: [file(SpeechModelKind.asr, 'b.onnx', FileState.done, received: 1000000)],
          ),
          Duration.zero,
        ),
      ]);
      await pumpModels(tester, manager);
      await tapVisible(tester, find.byKey(const Key('model-start')));

      // 首个快照直接显示。
      await tester.pump();
      expect(find.textContaining('16 分 40 秒'), findsOneWidget);

      // 新快照到达（t=100ms 后）：进度行与清单的已收字节实时更新，
      // 但速度文字仍显示旧值。
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.descendant(
          of: find.byKey(const Key('model-file-0')),
          matching: find.textContaining('500 KB'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('16 分 40 秒'), findsOneWidget);
      expect(find.textContaining('4 分 10 秒'), findsNothing);

      // 500ms 节流窗口过后才上屏。
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('4 分 10 秒'), findsOneWidget);
      expect(find.textContaining('16 分 40 秒'), findsNothing);

      // 收尾：显式推进到脚本结束（pumpAndSettle 只在有排帧时推进时钟），
      // 流完成后进入完成态，节流定时器随行销毁，不悬挂。
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('下载完成 · sha256 校验通过'), findsOneWidget);
    });
  });

  group('ModelSetupController', () {
    test('下载中不能切换档位，也不能重新检查', () async {
      final manager = ScriptedModelManager();
      final container = ProviderContainer(
        overrides: [modelManagerProvider.overrideWithValue(manager)],
      );
      addTearDown(container.dispose);
      final sub = container.listen(modelSetupProvider, (_, _) {});
      addTearDown(sub.close);
      final ctl = container.read(modelSetupProvider.notifier);
      await ctl.check();
      expect(container.read(modelSetupProvider).phase, SetupPhase.ready);
      ctl.start();
      expect(container.read(modelSetupProvider).phase, SetupPhase.downloading);
      ctl.select(ModelTier.high);
      expect(container.read(modelSetupProvider).selected, ModelTier.medium);
      await ctl.check();
      expect(container.read(modelSetupProvider).phase, SetupPhase.downloading);
      final done = Completer<void>();
      container.listen(modelSetupProvider, (_, s) {
        if (s.phase == SetupPhase.done && !done.isCompleted) done.complete();
      });
      await done.future;
      expect(container.read(modelSetupProvider).installed, ModelTier.medium);
    });

    test('清单随选中档位刷新：check 定档、select 切档', () async {
      final manager = ScriptedModelManager();
      final container = ProviderContainer(
        overrides: [modelManagerProvider.overrideWithValue(manager)],
      );
      addTearDown(container.dispose);
      final sub = container.listen(modelSetupProvider, (_, _) {});
      addTearDown(sub.close);
      final ctl = container.read(modelSetupProvider.notifier);
      await ctl.check();
      // 未安装时定档推荐的中档：清单 = 中档 10 个文件，全部待下载。
      var state = container.read(modelSetupProvider);
      expect(state.selected, ModelTier.medium);
      expect(state.manifest, hasLength(6));
      expect(state.manifest!.every((f) => f.state == FileState.waiting), isTrue);

      ctl.select(ModelTier.high);
      state = container.read(modelSetupProvider);
      expect(state.manifest, hasLength(10));
      // 切档后快照清空，清单接管显示。
      expect(state.snapshot, isNull);
    });
  });

  group('格式化', () {
    final l10n = AppLocalizationsZh();

    test('体积：十进制 MB/GB，去掉多余的 0', () {
      expect(formatBytes(512), '512 B');
      expect(formatBytes(276700000), '277 MB');
      expect(formatBytes(1060000000), '1.06 GB');
      expect(formatBytes(1500000000), '1.5 GB');
      expect(formatBytes(24 << 30, binary: true), '24 GB');
    });

    test('速度与剩余时间', () {
      expect(formatSpeed(2400000), '2.4 MB/s');
      expect(formatEta(const Duration(seconds: 37), l10n), '37 秒');
      expect(formatEta(const Duration(seconds: 125), l10n), '2 分 5 秒');
      expect(formatEta(const Duration(minutes: 75), l10n), '1 小时 15 分');
    });

    test('档位全名与卖点：四档各一条全名、三条卖点，互不重样', () {
      final names = <String>{};
      final pointSets = <Set<String>>{};
      for (final tier in ModelTier.values) {
        final name = tierFullName(tier, l10n);
        expect(name, isNotEmpty);
        expect(names.add(name), isTrue, reason: '$tier 全名重复');
        final points = tierPoints(tier, l10n);
        expect(points.length, 3);
        for (final point in points) {
          expect(point, isNotEmpty);
        }
        expect(pointSets.add(points.toSet()), isTrue, reason: '$tier 卖点与其他档重复');
      }
      // 桥接期占位已移除：max 档与高档文案完全独立。
      expect(tierLabel(ModelTier.max, l10n), isNot(tierLabel(ModelTier.high, l10n)));
      expect(tierDetailLine(ModelTier.max, l10n), isNotEmpty);
      for (final tier in ModelTier.values.where((t) => t != ModelTier.max)) {
        expect(tierDetailLine(tier, l10n), isNull, reason: '$tier 无附加说明行');
      }
    });

    test('下载源名：ModelScope（魔搭）', () {
      expect(sourceLabel(DownloadSource.modelScope, l10n), 'ModelScope（魔搭）');
      expect(sourceLabel(DownloadSource.github, l10n), 'GitHub');
      expect(sourceLabel(DownloadSource.hfMirror, l10n), '国内镜像');
    });
  });

  testWidgets('实时字幕目录：未下载显示下载按钮，下载完成变「使用中」', (tester) async {
    await pumpModels(tester, NoLiveAsrManager());
    // 已装档位（卡片带「已安装」tag）；实时字幕小节列出目录四款：三款可下载
    // 均未下载，伪流式免下载直接「设为使用」。
    expect(find.text('已安装'), findsOneWidget);
    expect(find.byKey(const Key('live-asr-section')), findsOneWidget);
    expect(find.text('中文旗舰'), findsOneWidget);
    expect(find.text('中文轻快'), findsOneWidget);
    expect(find.text('中英双语'), findsOneWidget);
    expect(find.textContaining('771 MB'), findsOneWidget);
    expect(find.byKey(const Key('live-asr-install-zipformer-xlarge')), findsOneWidget);
    expect(find.byKey(const Key('live-asr-install-paraformer')), findsOneWidget);

    // 点旗舰下载（demo 逐 tick 模拟），完成后自动设为选用（「使用中」+删除）。
    await tapVisible(tester, find.byKey(const Key('live-asr-install-zipformer-xlarge')));
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect(find.text('使用中'), findsOneWidget);
    expect(find.byKey(const Key('live-asr-delete-zipformer-xlarge')), findsOneWidget);
  });

  testWidgets('伪流式选项：免下载即就绪，选用后删除只清选用标记', (tester) async {
    await pumpModels(tester, NoLiveAsrManager());
    // 伪流式行：正式文案 +「设为使用」，没有「下载」按钮（复用已装识别模型）。
    expect(find.text('伪流式 · 复用识别模型'), findsOneWidget);
    expect(find.text('说完一句出一句，字幕精度与识别档一致；无需额外下载。'), findsOneWidget);
    expect(find.byKey(const Key('live-asr-install-offline-pseudo')), findsNothing);
    expect(find.byKey(const Key('live-asr-select-offline-pseudo')), findsOneWidget);

    await tapVisible(tester, find.byKey(const Key('live-asr-select-offline-pseudo')));
    await tester.pumpAndSettle();
    expect(find.text('使用中'), findsOneWidget);

    // 删除伪流式只清选用标记：行回到「设为使用」（无文件可删，免下载依旧就绪）。
    await tapVisible(tester, find.byKey(const Key('live-asr-delete-offline-pseudo')));
    await tester.pumpAndSettle();
    expect(find.text('使用中'), findsNothing);
    expect(find.byKey(const Key('live-asr-select-offline-pseudo')), findsOneWidget);
  });

  testWidgets('实时字幕目录：切换选用与删除', (tester) async {
    await pumpModels(
      tester,
      DemoModelManager(
        ready: true,
        selectedLiveAsr: 'paraformer',
        installedLiveAsr: ['paraformer'],
      ),
    );
    // paraformer 使用中；旗舰未下载。
    expect(find.text('使用中'), findsOneWidget);
    expect(find.byKey(const Key('live-asr-install-zipformer-xlarge')), findsOneWidget);

    // 下载旗舰 → 自动改为选用旗舰；paraformer 仍已装，出现「设为使用」。
    await tapVisible(tester, find.byKey(const Key('live-asr-install-zipformer-xlarge')));
    await tester.pumpAndSettle(const Duration(seconds: 5));
    await tapVisible(tester, find.byKey(const Key('live-asr-select-paraformer')));
    await tester.pumpAndSettle();
    expect(find.text('使用中'), findsOneWidget);
    expect(find.byKey(const Key('live-asr-delete-paraformer')), findsOneWidget);

    // 删除 paraformer（删除的是选用型号）：选用清空，无「使用中」，
    // 旗舰与 paraformer 都回到「设为使用」。
    await tapVisible(tester, find.byKey(const Key('live-asr-delete-paraformer')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('live-asr-install-paraformer')), findsOneWidget);
    expect(find.text('使用中'), findsNothing);
    expect(find.byKey(const Key('live-asr-select-zipformer-xlarge')), findsOneWidget);
  });
}
