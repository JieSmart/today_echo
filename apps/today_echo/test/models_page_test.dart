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

/// 已装档位但实时字幕模型缺失的管理器：liveAsrReady 受 [liveInstalled] 控制，
/// install 完成后视为补全成功。
final class MissingLiveAsrManager extends DemoModelManager {
  MissingLiveAsrManager() : super(ready: true);

  var liveInstalled = false;

  @override
  Future<bool> liveAsrReady() async => liveInstalled;

  @override
  Stream<ModelDownloadSnapshot> install(ModelTier tier, {DownloadSource? source}) async* {
    yield* super.install(tier, source: source);
    liveInstalled = true;
  }
}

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
      expect(find.text('475 MB'), findsOneWidget);
      expect(find.text('开始下载 475 MB'), findsOneWidget);
      expect(find.text('已自动选择下载源 GitHub'), findsOneWidget);
    });

    testWidgets('点低档卡切换选中，开始按钮体积随之变化', (tester) async {
      await pumpModels(tester, ScriptedModelManager());
      await tester.tap(find.byKey(const Key('tier-low')));
      await tester.pumpAndSettle();
      expect(find.text('开始下载 397 MB'), findsOneWidget);
    });

    testWidgets('切换到高档显示术语表卖点与 1.27 GB', (tester) async {
      await pumpModels(tester, ScriptedModelManager());
      await tester.tap(find.byKey(const Key('tier-high')));
      await tester.pumpAndSettle();
      expect(find.textContaining('支持术语表'), findsOneWidget);
      expect(find.text('开始下载 1.27 GB'), findsOneWidget);
    });

    testWidgets('空间不足：chip 给出需求量与剩余，开始按钮禁用', (tester) async {
      await pumpModels(tester, ScriptedModelManager(free: 800 * 1000 * 1000));
      expect(find.textContaining('空间不够'), findsOneWidget);
      await tester.tap(find.byKey(const Key('model-start')));
      await tester.pumpAndSettle();
      expect(find.text('开始下载 475 MB'), findsOneWidget, reason: '禁用的按钮不应开始下载');
    });

    testWidgets('两个下载源都不可达：提示检查网络，开始按钮禁用', (tester) async {
      await pumpModels(tester, ScriptedModelManager(reachable: false));
      expect(find.text('两个下载源都连不上，请检查网络'), findsOneWidget);
      await tester.tap(find.byKey(const Key('model-start')));
      await tester.pumpAndSettle();
      expect(find.text('开始下载 475 MB'), findsOneWidget);
    });

    testWidgets('下载中显示进度行与暂停；暂停后可继续直到完成', (tester) async {
      await pumpModels(tester, ScriptedModelManager());
      await tester.tap(find.byKey(const Key('model-start')));
      await tester.pump(const Duration(milliseconds: 12));
      // 进度行两行文字：行 1 标题（含断点续传说明）+ 右侧「已收 / 总量」。
      expect(find.textContaining('正在下载'), findsOneWidget);
      expect(find.textContaining('支持断点续传'), findsOneWidget);
      expect(find.textContaining('/ 475 MB'), findsOneWidget);
      await tester.tap(find.byKey(const Key('model-pause')));
      await tester.pumpAndSettle();
      expect(find.text('已暂停'), findsOneWidget);
      await tester.tap(find.byKey(const Key('model-resume')));
      await tester.pumpAndSettle();
      expect(find.text('下载完成 · sha256 校验通过'), findsOneWidget);
    });

    testWidgets('下载中间进度：进度行显示已下载/总体积，百分比介于 0–100', (tester) async {
      await pumpModels(tester, ScriptedModelManager());
      await tester.tap(find.byKey(const Key('model-start')));
      // 推进若干 tick（每 5ms 一个、每文件 4 tick），处于中间进度；总量含
      // 实时字幕模型后需推进 12 tick（约 8.8 MB / 475 MB）百分比才过 1%。
      await tester.pump(const Duration(milliseconds: 60));

      // 进度信息行：「x MB / 475 MB」形态。
      expect(find.textContaining('/ 475 MB'), findsOneWidget);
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
      expect(find.text('开始下载 475 MB'), findsOneWidget);
      expect(find.byKey(const Key('env-recheck')), findsOneWidget);
    });

    testWidgets('下载失败显示原因与重试，重试后完成', (tester) async {
      await pumpModels(tester, ScriptedModelManager(failFirstInstall: true));
      await tester.tap(find.byKey(const Key('model-start')));
      await tester.pumpAndSettle();
      // 首个快照未产生即失败：无进度行，但错误与重试可见。
      expect(find.byKey(const Key('model-error')), findsOneWidget);
      expect(find.byKey(const Key('model-retry')), findsOneWidget);
      await tester.tap(find.byKey(const Key('model-retry')));
      await tester.pumpAndSettle();
      expect(find.text('下载完成 · sha256 校验通过'), findsOneWidget);
    });

    testWidgets('已安装中档：显示「已安装」；选高档出现切换按钮与旧档删除说明', (tester) async {
      await pumpModels(tester, ScriptedModelManager(ready: true));
      expect(find.text('已安装'), findsOneWidget);
      expect(find.byKey(const Key('model-start')), findsNothing);
      await tester.tap(find.byKey(const Key('tier-high')));
      await tester.pumpAndSettle();
      expect(find.text('切换到「高」· 下载 1.27 GB'), findsOneWidget);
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

    test('档位全名与卖点：三档各一条全名、三条卖点', () {
      for (final tier in ModelTier.values) {
        expect(tierFullName(tier, l10n), isNotEmpty);
        expect(tierPoints(tier, l10n).length, 3);
        for (final point in tierPoints(tier, l10n)) {
          expect(point, isNotEmpty);
        }
      }
    });
  });

  testWidgets('已安装档位但缺实时字幕模型：显示补全行，补全后消失', (tester) async {
    await pumpModels(tester, MissingLiveAsrManager());
    // 档位本体已就绪（卡片带「已安装」tag），但实时字幕行提示缺模型。
    expect(find.text('已安装'), findsOneWidget);
    expect(find.byKey(const Key('live-asr-row')), findsOneWidget);
    expect(find.text('实时字幕模型未安装'), findsOneWidget);
    expect(find.textContaining('198 MB'), findsOneWidget);

    // 点补全：走 install（demo 逐 tick 模拟），完成后 liveAsrReady 变 true，行消失。
    await tester.tap(find.byKey(const Key('live-asr-install')));
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect(find.text('下载完成 · sha256 校验通过'), findsOneWidget);
    expect(find.byKey(const Key('live-asr-row')), findsNothing);
  });
}
