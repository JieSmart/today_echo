/// echo_platform 的 Dart 单元测试。
///
/// 用 `TestDefaultBinaryMessengerBinding.setMockMethodCallHandler` 模拟原生侧，
/// 验证：方法名与参数、重复 acquire/release 的幂等逻辑、错误传播，
/// 以及 [createSleepGuard] 的平台分发（非 macOS 返回 Noop）。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart' show setEchoLogSink;
import 'package:echo_platform/echo_platform.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<MethodCall> calls = <MethodCall>[];
  Object? Function(MethodCall call)? handler;

  setUp(() {
    calls.clear();
    handler = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      echoPlatformMethodChannel,
      (call) async {
        calls.add(call);
        return handler?.call(call);
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      echoPlatformMethodChannel,
      null,
    );
    debugDefaultTargetPlatformOverride = null;
  });

  group('MacSleepGuard', () {
    test('acquire 发送方法名与 reason 参数', () async {
      final guard = MacSleepGuard();
      await guard.acquire('recording');

      expect(calls, hasLength(1));
      expect(calls.single.method, EchoPlatformMethods.acquireSleepAssertion);
      expect(calls.single.arguments, <String, Object?>{'reason': 'recording'});
    });

    test('重复 acquire 不重复创建', () async {
      final guard = MacSleepGuard();
      await guard.acquire('recording');
      await guard.acquire('recording');

      expect(calls, hasLength(1));
    });

    test('release 发送 releaseSleepAssertion；未持有时为无操作', () async {
      final guard = MacSleepGuard();

      await guard.release(); // 未持有：不应有调用
      expect(calls, isEmpty);

      await guard.acquire('recording');
      await guard.release();
      await guard.release(); // 已释放：不应有额外调用

      expect(calls.map((c) => c.method), <String>[
        EchoPlatformMethods.acquireSleepAssertion,
        EchoPlatformMethods.releaseSleepAssertion,
      ]);
    });

    test('release 后可再次 acquire', () async {
      final guard = MacSleepGuard();
      await guard.acquire('a');
      await guard.release();
      await guard.acquire('b');

      expect(calls, hasLength(3));
      expect(calls.last.method, EchoPlatformMethods.acquireSleepAssertion);
      expect(calls.last.arguments, <String, Object?>{'reason': 'b'});
    });

    test('isSleepAssertionActive 查询原生并返回结果', () async {
      handler = (_) async => true;
      final guard = MacSleepGuard();

      expect(await guard.isSleepAssertionActive(), isTrue);
      expect(calls.single.method, EchoPlatformMethods.isSleepAssertionActive);
    });

    test('原生返回 null 时 isSleepAssertionActive 兜底为 false', () async {
      handler = (_) async => null;
      final guard = MacSleepGuard();

      expect(await guard.isSleepAssertionActive(), isFalse);
    });

    test('原生错误（如创建失败）向外抛出 PlatformException', () async {
      handler = (_) async {
        throw PlatformException(code: 'power_assertion_failed', message: 'x');
      };
      final guard = MacSleepGuard();

      await expectLater(guard.acquire('recording'), throwsA(isA<PlatformException>()));
      // 失败后不应被标记为已持有，重试仍会走通道。
      await expectLater(guard.acquire('recording'), throwsA(isA<PlatformException>()));
      expect(calls, hasLength(2));
    });
  });

  group('NoopSleepGuard', () {
    test('acquire/release/isSleepAssertionActive 均不触碰通道', () async {
      const guard = NoopSleepGuard();

      await guard.acquire('recording');
      await guard.release();

      expect(await guard.isSleepAssertionActive(), isFalse);
      expect(calls, isEmpty);
    });
  });

  group('createSleepGuard', () {
    test('macOS 返回 MacSleepGuard', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      expect(createSleepGuard(), isA<MacSleepGuard>());
    });

    test('非 macOS 平台返回 NoopSleepGuard', () {
      const nonAppleDesktop = <TargetPlatform>[
        TargetPlatform.android,
        TargetPlatform.fuchsia,
        TargetPlatform.iOS,
        TargetPlatform.linux,
        TargetPlatform.windows,
      ];
      for (final platform in nonAppleDesktop) {
        debugDefaultTargetPlatformOverride = platform;
        expect(createSleepGuard(), isA<NoopSleepGuard>());
      }
    });
  });

  group('EchoPlatform（开机自启动）', () {
    test('setLaunchAtLogin 发送 enable 参数', () async {
      await EchoPlatform.setLaunchAtLogin(true);
      await EchoPlatform.setLaunchAtLogin(false);

      expect(calls, hasLength(2));
      expect(calls[0].method, EchoPlatformMethods.setLaunchAtLogin);
      expect(calls[0].arguments, <String, Object?>{'enable': true});
      expect(calls[1].method, EchoPlatformMethods.setLaunchAtLogin);
      expect(calls[1].arguments, <String, Object?>{'enable': false});
    });

    test('isLaunchAtLogin 查询并返回布尔值', () async {
      handler = (_) async => true;

      expect(await EchoPlatform.isLaunchAtLogin(), isTrue);
      expect(calls.single.method, EchoPlatformMethods.isLaunchAtLogin);
    });

    test('unsupported 错误向外抛出', () async {
      handler = (_) async {
        throw PlatformException(code: 'unsupported');
      };

      await expectLater(
        EchoPlatform.isLaunchAtLogin(),
        throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'unsupported')),
      );
    });
  });

  group('SecurityBookmarks', () {
    late List<String> logs;
    late Directory tempDir;

    setUp(() async {
      logs = [];
      setEchoLogSink(logs.add);
      tempDir = await Directory.systemTemp.createTemp('echo_bookmark_test');
    });

    tearDown(() async {
      setEchoLogSink(null);
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('save 成功返回原生 bookmark，并传 path 参数', () async {
      handler = (_) async => 'Ym9va21hcms=';

      expect(await SecurityBookmarks.save('/data/root'), 'Ym9va21hcms=');
      expect(calls.single.method, EchoPlatformMethods.saveSecurityBookmark);
      expect(calls.single.arguments, <String, Object?>{'path': '/data/root'});
    });

    test('save 路径为空时直接返回 null，不打通道', () async {
      expect(await SecurityBookmarks.save(''), isNull);
      expect(calls, isEmpty);
      expect(logs.any((line) => line.contains('路径为空')), isTrue);
    });

    test('save 原生返回 null / 空串时按失败处理并记日志', () async {
      handler = (_) async => null;
      expect(await SecurityBookmarks.save('/data/root'), isNull);
      expect(logs.any((line) => line.contains('bookmark 创建失败')), isTrue);

      handler = (_) async => '';
      expect(await SecurityBookmarks.save('/data/root'), isNull);
    });

    test('save 原生抛 PlatformException 时降级返回 null，不向上抛', () async {
      handler = (_) async => throw PlatformException(code: 'denied');

      expect(await SecurityBookmarks.save('/data/root'), isNull);
      expect(logs.any((line) => line.contains('bookmark 创建异常')), isTrue);
    });

    test('非 macOS（MissingPluginException）save/resolve 都静默返回 null', () async {
      handler = (_) async => throw MissingPluginException();

      expect(await SecurityBookmarks.save('/data/root'), isNull);
      expect(await SecurityBookmarks.resolve('Ym9va21hcms='), isNull);
    });

    test('resolve 空 bookmark 直接返回 null，不打通道', () async {
      expect(await SecurityBookmarks.resolve(''), isNull);
      expect(calls, isEmpty);
      expect(logs.any((line) => line.contains('bookmark 为空')), isTrue);
    });

    test('resolve 成功返回已存在目录的路径', () async {
      handler = (_) async => tempDir.path;

      expect(await SecurityBookmarks.resolve('Ym9va21hcms='), tempDir.path);
      expect(calls.single.method, EchoPlatformMethods.resolveSecurityBookmark);
      expect(calls.single.arguments, <String, Object?>{'bookmark': 'Ym9va21hcms='});
    });

    test('resolve 原生返回 null / 空串时回退直读并记日志', () async {
      handler = (_) async => null;
      expect(await SecurityBookmarks.resolve('Ym9va21hcms='), isNull);
      expect(logs.any((line) => line.contains('bookmark 解析失败')), isTrue);

      handler = (_) async => '';
      expect(await SecurityBookmarks.resolve('Ym9va21hcms='), isNull);
    });

    test('resolve 指向的目录已删除时回落 null（不让上层拿死路径）', () async {
      final deleted = Directory('${tempDir.path}/gone');
      handler = (_) async => deleted.path;

      expect(await SecurityBookmarks.resolve('Ym9va21hcms='), isNull);
      expect(logs.any((line) => line.contains('目录已不存在')), isTrue);
    });

    test('resolve 原生抛 PlatformException 时降级返回 null，不向上抛', () async {
      handler = (_) async => throw PlatformException(code: 'bad_bookmark');

      expect(await SecurityBookmarks.resolve('Ym9va21hcms='), isNull);
      expect(logs.any((line) => line.contains('bookmark 解析异常')), isTrue);
    });
  });

  group('EchoPlatform（Dock 可见性）', () {
    test('setDockVisible 发送 visible 参数', () async {
      await EchoPlatform.setDockVisible(false);
      await EchoPlatform.setDockVisible(true);

      expect(calls, hasLength(2));
      expect(calls[0].method, EchoPlatformMethods.setDockVisible);
      expect(calls[0].arguments, <String, Object?>{'visible': false});
      expect(calls[1].method, EchoPlatformMethods.setDockVisible);
      expect(calls[1].arguments, <String, Object?>{'visible': true});
    });
  });
}
