/// 片段详情页测试：文字稿渲染、点击句子 seek、倍速切换、音源切换、搜索定位。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/segment/segment_detail_page.dart';
import 'package:today_echo/ui/widgets/speaker_timeline.dart';

import 'helpers.dart';

/// 记录创建出来的演示播放器。
final createdPlayers = <DemoAudioPlayback>[];

DemoAudioPlayback _factory() {
  final player = DemoAudioPlayback();
  createdPlayers.add(player);
  return player;
}

Future<void> _pump(
  WidgetTester tester,
  DemoBackend backend, {
  String recordingId = 'demo-20260101-090000-000',
  Duration initialSeek = Duration.zero,
}) async {
  await pumpPage(
    tester,
    SegmentDetailPage(recordingId: recordingId, initialSeek: initialSeek),
    backend.overrides,
  );
}

void main() {
  setUp(createdPlayers.clear);

  testWidgets('显示文字稿：时间、说话人标签、句子文本', (tester) async {
    final backend = DemoBackend(audioFactory: _factory);
    await _pump(tester, backend);

    expect(find.text('今天的站会先过一遍进展。'), findsOneWidget);
    expect(find.text('转写链路已经跑通了，明天开始联调。'), findsOneWidget);
    expect(find.text('说话人 1'), findsWidgets);
    expect(find.text('说话人 2'), findsWidgets);
  });

  testWidgets('点击句子触发 seek 到该句开始时间', (tester) async {
    final backend = DemoBackend(audioFactory: _factory);
    await _pump(tester, backend);

    await tester.tap(find.text('转写链路已经跑通了，明天开始联调。'));
    await tester.pumpAndSettle();

    expect(createdPlayers, isNotEmpty);
    expect(createdPlayers.last.lastSeekedTo, const Duration(seconds: 6));
  });

  testWidgets('头部显示时间段与总时长', (tester) async {
    final backend = DemoBackend(audioFactory: _factory);
    await _pump(tester, backend);

    // demo 片段 1：09:00 开始、3 分 12 秒。
    expect(find.text('09:00 – 09:03'), findsOneWidget);
    expect(find.text('3:12'), findsOneWidget);
  });

  testWidgets('进度带不带说话人图例（57 个说话人的累计时长墙不可用，2026-10-23 走查）', (tester) async {
    final backend = DemoBackend(audioFactory: _factory);
    await _pump(tester, backend);

    // 文字稿行的相对时间戳仍在；图例独有的累计时长文本不再出现。
    expect(find.text('0:14'), findsWidgets);
    expect(find.text('0:08'), findsNothing);
  });

  testWidgets('进度带点按任意位置就地 seek（总长 3:12，中点 → 1:36）', (tester) async {
    final backend = DemoBackend(audioFactory: _factory);
    await _pump(tester, backend);

    final strip = find.byType(SpeakerTimeline);
    await tester.tapAt(tester.getTopLeft(strip) + Offset(tester.getSize(strip).width * 0.5, 7));
    await tester.pumpAndSettle();

    // span = max(3:12, 最后一句 22s) = 3:12，中点 → 96s。
    expect(createdPlayers.last.lastSeekedTo, const Duration(seconds: 96));
  });

  testWidgets('带定位跳入（initialSeek > 0）自动开始播放', (tester) async {
    final backend = DemoBackend(audioFactory: _factory);
    await _pump(tester, backend, initialSeek: const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 300));

    // 播放中 → 工具翻转为「暂停」。
    expect(find.byTooltip('暂停'), findsOneWidget);
  });

  testWidgets('播放/暂停按钮切换，播放后当前句高亮', (tester) async {
    final backend = DemoBackend(audioFactory: _factory);
    await _pump(tester, backend);

    // 初始为播放按钮。
    final playButton = find.byTooltip('播放');
    expect(playButton, findsOneWidget);
    await tester.tap(playButton);
    await tester.pump(const Duration(milliseconds: 400));
    expect(createdPlayers.last.speed, 1.0);
    expect(find.byTooltip('暂停'), findsOneWidget);
  });

  testWidgets('倍速按钮循环 1x → 1.5x → 2x → 1x', (tester) async {
    final backend = DemoBackend(audioFactory: _factory);
    await _pump(tester, backend);

    expect(find.text('1x'), findsOneWidget);
    await tester.tap(find.text('1x'));
    await tester.pumpAndSettle();
    expect(createdPlayers.last.speed, 1.5);
    await tester.tap(find.text('1.5x'));
    await tester.pumpAndSettle();
    expect(createdPlayers.last.speed, 2.0);
    await tester.tap(find.text('2x'));
    await tester.pumpAndSettle();
    expect(createdPlayers.last.speed, 1.0);
  });

  testWidgets('优先降噪版，可切换原始版并重新加载对应文件', (tester) async {
    final backend = DemoBackend(audioFactory: _factory);
    await _pump(tester, backend);

    expect(createdPlayers.last.lastLoadedPath, contains('denoised'));
    await tester.tap(find.text('原始'));
    await tester.pumpAndSettle();
    expect(createdPlayers.last.lastLoadedPath, '/demo/demo-20260101-090000-000.wav');
  });

  testWidgets('没有降噪文件时默认原始版', (tester) async {
    final backend = DemoBackend(audioFactory: _factory);
    await _pump(tester, backend, recordingId: 'demo-20260101-140000-000');
    expect(createdPlayers.last.lastLoadedPath, '/demo/demo-20260101-140000-000.wav');
  });

  testWidgets('从搜索跳转时按 ?t= 定位', (tester) async {
    final backend = DemoBackend(audioFactory: _factory);
    await _pump(tester, backend, initialSeek: const Duration(seconds: 6));
    expect(createdPlayers.last.lastSeekedTo, const Duration(seconds: 6));
  });

  testWidgets('播放中当前句高亮（isCurrent 背景块），第二句不高亮', (tester) async {
    final backend = DemoBackend(audioFactory: _factory);
    await _pump(tester, backend);

    // 播放：demo 播放器每 100ms 前进 100ms*speed，600ms 后位置在第一句内。
    await tester.tap(find.byTooltip('播放'));
    await tester.pump(const Duration(milliseconds: 600));

    // 第一句（0–6s）高亮：取其 ListTile 外层 Material 的颜色。
    Material materialOf(String text) {
      final tile = find.ancestor(of: find.text(text), matching: find.byType(ListTile));
      return tester.widget<Material>(
        find.ancestor(of: tile, matching: find.byType(Material)).first,
      );
    }

    final first = materialOf('今天的站会先过一遍进展。');
    final second = materialOf('转写链路已经跑通了，明天开始联调。');

    final scheme = Theme.of(tester.element(find.text('今天的站会先过一遍进展。'))).colorScheme;
    expect(first.color, scheme.primaryContainer.withValues(alpha: 0.5));
    expect(second.color, Colors.transparent);
  });

  testWidgets('进度条拖动触发 seek', (tester) async {
    final backend = DemoBackend(audioFactory: _factory);
    await _pump(tester, backend);

    // demo 时长 2 分钟（120000ms）。拖到滑条中点 ≈ 60s。
    final slider = find.byType(Slider);
    expect(slider, findsOneWidget);
    final Rect rect = tester.getRect(slider);
    // 在滑条轨道 75% 处松手 ≈ 90s。
    final offset = Offset(rect.left + rect.width * 0.75, rect.center.dy);
    final gesture = await tester.startGesture(offset);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final seeked = createdPlayers.last.lastSeekedTo;
    expect(seeked, isNotNull);
    expect(seeked!.inSeconds, greaterThan(30));
    expect(seeked.inSeconds, lessThan(120));
  });

  testWidgets('切换音源后倍速保持（切到原始版还是 1.5x）', (tester) async {
    final backend = DemoBackend(audioFactory: _factory);
    await _pump(tester, backend);

    await tester.tap(find.text('1x'));
    await tester.pumpAndSettle();
    expect(createdPlayers.last.speed, 1.5);

    await tester.tap(find.text('原始'));
    await tester.pumpAndSettle();
    // 重建的播放器仍按 1.5x 播放。
    expect(createdPlayers.last.speed, 1.5);
  });

  testWidgets('无文字稿显示空态', (tester) async {
    final backend = DemoBackend(audioFactory: _factory);
    await _pump(tester, backend, recordingId: 'demo-20260101-140000-000');
    expect(find.text('暂无文字稿'), findsOneWidget);
  });

  testWidgets('textScaler 2.0 不溢出', (tester) async {
    final backend = DemoBackend(audioFactory: _factory);
    setWindowSize(tester, const Size(800, 1200));
    await tester.pumpWidget(
      ProviderScope(
        overrides: backend.overrides,
        child: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SegmentDetailPage(recordingId: 'demo-20260101-090000-000'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
