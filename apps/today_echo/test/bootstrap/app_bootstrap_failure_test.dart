/// 启动装配失败矩阵：每个失败点都必须抛出明确异常，由 run_app 兜底成
/// 可见错误页；数据根指针与 bookmark 解析失败则降级启动。
library;

import 'dart:async';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:today_echo/bootstrap/app_bootstrap.dart';
import 'package:today_echo/run_app.dart';
import 'package:today_echo/services/crash_report/crash_capture.dart';
import 'package:today_echo/services/crash_report/crash_context.dart';

final class _MemoryStore implements CrashReportStore {
  final saved = <CrashReport>[];

  @override
  Future<void> save(CrashReport report) async {
    saved
      ..removeWhere((item) => item.id == report.id)
      ..add(report);
  }

  @override
  Future<List<CrashReport>> loadAll() async => List.unmodifiable(saved);

  @override
  Future<CrashReport?> oldestPending() async => saved.isEmpty ? null : saved.first;

  @override
  Future<void> markDisplayed(String id) async {}
}

PackageInfo _packageInfo() => PackageInfo(
  appName: '今日回响',
  packageName: 'com.echo.today',
  version: '0.4.0-alpha.3',
  buildNumber: '9',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late DataRootPointer pointer;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('echo_bootstrap_failure');
    pointer = DataRootPointer(File('${temp.path}/app-support/data-root.json'));
    // drift_flutter 的 native 连接会问 path_provider 要缓存目录；widget
    // 测试没有插件实现，这里统一指向临时目录。
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => temp.path,
    );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
    if (await temp.exists()) {
      // 只读测试会改权限，删前恢复。
      await Process.run('chmod', ['-R', 'u+rwX', temp.path]);
      await temp.delete(recursive: true);
    }
  });

  AppBootstrap bootstrap({
    Directory? root,
    Future<PackageInfo> Function()? packageInfoLoader,
    Future<Notifier?> Function()? notifierLoader,
    Future<void> Function()? legacyMigration,
  }) => AppBootstrap(
    dataRootOverride: root ?? Directory('${temp.path}/data'),
    dataRootPointer: pointer,
    packageInfoLoader: packageInfoLoader ?? () async => _packageInfo(),
    notifierLoader: notifierLoader ?? () async => null,
    legacyMigration: legacyMigration ?? () async {},
    enableDesktopShell: false,
  );

  test('数据根只读：ensure 失败并抛文件系统异常', () async {
    final root = Directory('${temp.path}/readonly-root');
    await root.create(recursive: true);
    await Process.run('chmod', ['0555', root.path]);

    await expectLater(bootstrap(root: root).assemble(), throwsA(isA<FileSystemException>()));
  });

  test('db 文件损坏：装配抛错，不带着坏库继续启动', () async {
    final root = Directory('${temp.path}/corrupt-db');
    await Directory('${root.path}/db').create(recursive: true);
    await File('${root.path}/db/echo.sqlite').writeAsString('this is not a sqlite database');

    await expectLater(bootstrap(root: root).assemble(), throwsA(anything));
  });

  test('监听标记只认用户 stopped：paused 不清 listening=false', () {
    expect(listeningFlagForStatus(const RecorderStatus(phase: RecorderPhase.paused)), isNull);
    expect(
      listeningFlagForStatus(
        const RecorderStatus(
          phase: RecorderPhase.paused,
          pauseReason: '$kAudioInterruptedPausePrefix：音频输入已结束',
        ),
      ),
      isNull,
      reason: '系统打断不是用户意图，重启后仍应恢复监听',
    );
    expect(listeningFlagForStatus(RecorderStatus.stopped), isFalse);
    expect(listeningFlagForStatus(const RecorderStatus(phase: RecorderPhase.listening)), isTrue);
    expect(listeningFlagForStatus(const RecorderStatus(phase: RecorderPhase.recording)), isTrue);
  });

  test('迁移抛错：装配直接失败（由错误页兜底）', () async {
    await expectLater(
      bootstrap(legacyMigration: () async => throw StateError('migration boom')).assemble(),
      throwsA(isA<StateError>().having((e) => e.message, 'message', 'migration boom')),
    );
  });

  test('PackageInfo 抛错：在常驻服务启动前失败', () async {
    await expectLater(
      bootstrap(packageInfoLoader: () async => throw StateError('package info unavailable'))
          .assemble(),
      throwsA(isA<StateError>()),
    );
  });

  test('通知初始化失败：在常驻服务启动前失败', () async {
    await expectLater(
      bootstrap(notifierLoader: () async => throw StateError('notification plugin missing'))
          .assemble(),
      throwsA(isA<StateError>()),
    );
  });

  group('数据根指针 / bookmark', () {
    test('指针指向已删除目录：read 返回 null，启动回落 override/default', () async {
      await pointer.file.parent.create(recursive: true);
      await pointer.file.writeAsString('{"path":"${temp.path}/gone"}');

      expect(await pointer.read(), isNull);
      final fallback = Directory('${temp.path}/fallback');
      final paths = await resolveDataRootForBootstrap(
        dataRootOverride: fallback,
        pointerEntry: await pointer.read(),
      );
      expect(paths.root.path, fallback.path);
    });

    test('bookmark 解析失败：降级为指针路径直读，不阻断启动', () async {
      final custom = Directory('${temp.path}/custom-data');
      await custom.create(recursive: true);
      final paths = await resolveDataRootForBootstrap(
        dataRootOverride: null,
        pointerEntry: DataRootPointerEntry(path: custom.path, bookmark: 'broken-bookmark'),
        bookmarkResolver: (_) async => throw StateError('bad bookmark'),
      );
      expect(paths.root.path, custom.path);
    });

    test('bookmark 解析成功：优先使用 bookmark 恢复出的路径', () async {
      final pointerPath = Directory('${temp.path}/pointer-path')..createSync(recursive: true);
      final restored = Directory('${temp.path}/restored-path')..createSync(recursive: true);
      final paths = await resolveDataRootForBootstrap(
        dataRootOverride: null,
        pointerEntry: DataRootPointerEntry(path: pointerPath.path, bookmark: 'good'),
        bookmarkResolver: (_) async => restored.path,
      );
      expect(paths.root.path, restored.path);
    });
  });

  test('装配失败：runTodayEchoApp 交给错误页，不静默退出', () async {
    // 用普通 test 跑真实异步 IO（testWidgets 的 FakeAsync 下文件 IO 会挂起）。
    Widget? started;
    final assembly = await runTodayEchoApp(
      bootstrapFactory: () =>
          bootstrap(packageInfoLoader: () async => throw StateError('boom at startup')),
      runAppOverride: (app) => started = app,
    );
    expect(assembly, isNull);
    expect(started, isA<StartupFailureApp>(), reason: '装配失败必须交给错误页，而不是静默退出');
  });

  testWidgets('错误页渲染原因与数据未删说明', (tester) async {
    await tester.pumpWidget(StartupFailureApp(error: StateError('boom at startup'), onQuit: () {}));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('startup-error-page')), findsOneWidget);
    expect(find.text('启动失败'), findsOneWidget);
    expect(find.textContaining('没有被删除'), findsOneWidget);
    expect(find.byKey(const Key('startup-error-message')), findsOneWidget);
    expect(find.textContaining('boom at startup'), findsOneWidget);
  });

  testWidgets('错误页退出按钮可点', (tester) async {
    var quit = 0;
    await tester.pumpWidget(StartupFailureApp(error: StateError('x'), onQuit: () => quit++));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('startup-error-quit')));
    expect(quit, 1);
  });

  group('runGuardedApp', () {
    test('async 启动异常经 zone 汇入崩溃存储，不成为未处理错误', () async {
      final store = _MemoryStore();
      final capture = CrashCapture(
        store: store,
        appVersion: 'v',
        appBuild: '1',
        readRecentLogs: () async => const <String>[],
        context: CrashContext.instance,
      )..install();
      addTearDown(capture.uninstall);

      final got = Completer<Object>();
      runGuardedApp(
        () async {
          await Future<void>.delayed(Duration.zero);
          throw StateError('async startup boom');
        },
        onError: (error, stack) {
          if (!got.isCompleted) got.complete(error);
        },
      );

      expect(await got.future.timeout(const Duration(seconds: 2)), isA<StateError>());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(store.saved.single.message, contains('async startup boom'));
    });

    test('同步异常同样走 onError', () async {
      CrashCapture.current = null;
      final got = Completer<Object>();
      runGuardedApp(
        () => throw StateError('sync startup boom'),
        onError: (error, stack) {
          if (!got.isCompleted) got.complete(error);
        },
      );
      expect(await got.future.timeout(const Duration(seconds: 2)), isA<StateError>());
    });
  });
}
