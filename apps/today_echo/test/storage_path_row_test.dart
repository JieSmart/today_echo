/// 「数据存储路径」行测试：仅 macOS 显示（Android 隐藏），行内展示当前
/// 数据根路径。经替换 FileSelectorPlatform 驱动完整状态机：预检失败
/// 提示 → 确认对话框（迁移 / 仅切换 / 取消 / 点外关闭）→ 进度 → 失败
/// 对话框 → 完成对话框 → 重启降级。服务用真实 StorageLocationService +
/// 临时目录（真实 I/O，用 runAsync + pump 交替推进 FakeAsync 里的链路；
/// widget 测试区里复制 isolate 无法 spawn，迁移成功流由服务级测试覆盖）。
library;

import 'dart:io';

import 'package:echo_data/echo_data.dart';
// ignore: depend_on_referenced_packages
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/services/storage_location_service.dart';
import 'package:today_echo/ui/pages/settings/settings_page.dart';
import 'package:today_echo/ui/providers/providers.dart';

import 'helpers.dart';

/// 假目录选择器：替换 FileSelectorPlatform 单例（测试环境无插件注册，
/// 生产是 file_selector_macos 的 Pigeon 实现，mock 方法通道接不到）。
final class _FakeDirectoryPicker extends FileSelectorPlatform {
  _FakeDirectoryPicker(this.path);

  final String? path;

  @override
  Future<String?> getDirectoryPath({String? initialDirectory, String? confirmButtonText}) async =>
      path;
}

/// 指针 JSON 断言用的路径转义（路径可能含需要转义的字符）。
String escapeForJson(String raw) => raw.replaceAll(r'\', r'\\').replaceAll('"', r'\"');

/// 合法 SQLite 文件头（假快照写这个，校验环节认它）。
const _sqliteHeader = 'SQLite format 3';

void main() {
  late Directory temp;
  late Directory sourceRoot;
  late Directory targetRoot;
  late File pointerFile;
  Object? snapshotError;
  // 原平台实现（tearDown 恢复用）。
  late FileSelectorPlatform originalPicker;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('storage_path_row_test');
    sourceRoot = Directory('${temp.path}/source/TodayEcho');
    targetRoot = Directory('${temp.path}/target/TodayEcho');
    pointerFile = File('${temp.path}/pointer/data-root.json');
    snapshotError = null;
    originalPicker = FileSelectorPlatform.instance;
    File('${sourceRoot.path}/db/echo.sqlite')
      ..createSync(recursive: true)
      ..writeAsBytesSync('$_sqliteHeader\x00'.codeUnits);
    File('${sourceRoot.path}/raw/a.wav')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(1024, 1));
  });

  tearDown(() async {
    FileSelectorPlatform.instance = originalPicker;
    if (await temp.exists()) {
      await temp.delete(recursive: true);
    }
  });

  StorageLocationService service() => StorageLocationService(
    currentRoot: sourceRoot,
    pointer: DataRootPointer(pointerFile),
    stopListening: () async {},
    snapshotDatabase: (targetDbPath) async {
      if (snapshotError != null) {
        throw snapshotError!;
      }
      File(targetDbPath).writeAsBytesSync('$_sqliteHeader\x00'.codeUnits);
    },
    freeBytes: (_) async => 1 << 40,
  );

  void mockDirectoryPicker(String? path) {
    FileSelectorPlatform.instance = _FakeDirectoryPicker(path);
  }

  Future<void> pumpSettings(WidgetTester tester, TargetPlatform platform) async {
    debugDefaultTargetPlatformOverride = platform;
    setWindowSize(tester, const Size(600, 4000));
    final backend = await onboardedBackend();
    await pumpPage(tester, const SettingsPage(), [
      ...backend.overrides,
      storageLocationServiceProvider.overrideWithValue(service()),
    ]);
  }

  /// 等 [finder] 出现（预检 / 迁移 / 对话框链路走完）。
  ///
  /// 流程条件不能只盯中间落盘标志：条件达成时后续 await（如 currentBytes
  /// 的 Isolate.run）还要靠 runAsync 送达、靠 pump 冲刷微任务，直接盯最终
  /// UI 状态最稳。
  Future<void> waitForFinder(
    WidgetTester tester,
    Finder finder,
    String describe, {
    bool settle = true,
  }) async {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (finder.evaluate().isEmpty) {
      if (DateTime.now().isAfter(deadline)) {
        fail('等待超时：$describe');
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    // 进度对话框含不定态 LinearProgressIndicator（统计总量中），永远动画
    // 不收敛，pumpAndSettle 必超时——这类目标只等出现。
    if (settle) {
      await tester.pumpAndSettle();
    }
  }

  /// 点「更改…」后等确认对话框渲染出来（预检七项全过）。
  Future<void> waitConfirmDialog(WidgetTester tester) =>
      waitForFinder(tester, find.text('更改数据存储位置'), '确认对话框出现');

  /// 等迁移 / 仅切换完成（结果对话框出现）。
  Future<void> waitDoneDialog(WidgetTester tester) =>
      waitForFinder(tester, find.byKey(const Key('storage-restart-now')), '完成对话框出现');

  testWidgets('macOS：显示数据存储位置行（当前路径 + 更改按钮）', (tester) async {
    // debugDefaultTargetPlatformOverride 必须在测试体结束前复位（foundation
    // 不变量检查在 tearDown 之前跑）。
    try {
      await pumpSettings(tester, TargetPlatform.macOS);

      expect(find.byKey(const Key('storage-path-change')), findsOneWidget);
      // 路径中段省略后仍保留尾部（TodayEcho）。
      expect(find.textContaining('TodayEcho'), findsWidgets);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('Android：不显示该行', (tester) async {
    try {
      await pumpSettings(tester, TargetPlatform.android);

      expect(find.byKey(const Key('storage-path-change')), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  group('状态机（macOS，mock 目录选择器）', () {
    testWidgets('选中当前数据根的子目录 → snackbar 提示非法路径，无对话框、指针未写', (tester) async {
      mockDirectoryPicker('${sourceRoot.path}/raw');
      await pumpSettings(tester, TargetPlatform.macOS);

      await tester.tap(find.byKey(const Key('storage-path-change')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();

      expect(find.textContaining('目标路径不能是当前数据目录'), findsOneWidget);
      expect(find.text('更改数据存储位置'), findsNothing);
      expect(pointerFile.existsSync(), isFalse);
      // foundation 不变量检查在 tearDown 之前跑，平台覆盖必须在测试体内复位。
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('选中非空目录 → snackbar 提示选空目录，指针未写', (tester) async {
      // 第八项预检：目标已存在且非空（含 .DS_Store 这类隐藏物）直接拦截。
      Directory('${targetRoot.path}/other').createSync(recursive: true);
      mockDirectoryPicker(targetRoot.path);
      await pumpSettings(tester, TargetPlatform.macOS);

      await tester.tap(find.byKey(const Key('storage-path-change')));
      await waitForFinder(tester, find.textContaining('目标目录不是空的'), '非空目标提示出现', settle: false);
      await tester.pumpAndSettle();

      expect(find.textContaining('目标目录不是空的'), findsOneWidget);
      expect(find.text('更改数据存储位置'), findsNothing);
      expect(pointerFile.existsSync(), isFalse);
      // foundation 不变量检查在 tearDown 之前跑，平台覆盖必须在测试体内复位。
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('选中合法目标 → 确认对话框出现；取消则指针不写、无残留对话框', (tester) async {
      mockDirectoryPicker(targetRoot.path);
      await pumpSettings(tester, TargetPlatform.macOS);

      await tester.tap(find.byKey(const Key('storage-path-change')));
      await waitConfirmDialog(tester);

      expect(find.text('更改数据存储位置'), findsOneWidget);
      expect(find.textContaining('是否立即迁移现有数据'), findsOneWidget);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      expect(find.text('更改数据存储位置'), findsNothing);
      expect(pointerFile.existsSync(), isFalse);
      // foundation 不变量检查在 tearDown 之前跑，平台覆盖必须在测试体内复位。
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('流程进行中按钮禁用；点对话框外（barrier）等于取消，指针不写', (tester) async {
      mockDirectoryPicker(targetRoot.path);
      await pumpSettings(tester, TargetPlatform.macOS);

      await tester.tap(find.byKey(const Key('storage-path-change')));
      await waitConfirmDialog(tester);

      // _busy 未复位：按钮禁用（双击不会二次进入流程）。
      final button = tester.widget<prism.OutlinedButton>(
        find.byKey(const Key('storage-path-change')),
      );
      expect(button.onPressed, isNull);

      // 确认对话框可点外关闭：点行按钮坐标（此刻被 barrier 覆盖）= 点外取消。
      await tester.tap(find.byKey(const Key('storage-path-change')), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('更改数据存储位置'), findsNothing);
      expect(pointerFile.existsSync(), isFalse);
      // foundation 不变量检查在 tearDown 之前跑，平台覆盖必须在测试体内复位。
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('用户取消选择（返回 null）→ 无任何对话框、指针未写', (tester) async {
      mockDirectoryPicker(null);
      await pumpSettings(tester, TargetPlatform.macOS);

      await tester.tap(find.byKey(const Key('storage-path-change')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();

      expect(find.text('更改数据存储位置'), findsNothing);
      expect(pointerFile.existsSync(), isFalse);
      // foundation 不变量检查在 tearDown 之前跑，平台覆盖必须在测试体内复位。
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('仅切换不迁移 → 指针写入 → 完成对话框（不点重启）', (tester) async {
      mockDirectoryPicker(targetRoot.path);
      await pumpSettings(tester, TargetPlatform.macOS);

      await tester.tap(find.byKey(const Key('storage-path-change')));
      await waitConfirmDialog(tester);
      await tester.tap(find.byKey(const Key('storage-confirm-switch')));
      await waitDoneDialog(tester);

      expect(find.text('迁移完成'), findsOneWidget);
      expect(find.byKey(const Key('storage-restart-now')), findsOneWidget);
      // 不能在测试体（FakeAsync 区）里 await 真实 I/O：会永不完成。
      // 同步读指针文件断言。
      final json = pointerFile.readAsStringSync();
      expect(json, contains('"path": "${escapeForJson(targetRoot.path)}"'));
      // foundation 不变量检查在 tearDown 之前跑，平台覆盖必须在测试体内复位。
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('迁移失败（快照抛错）→ 失败对话框，指针未写', (tester) async {
      snapshotError = StateError('VACUUM INTO 失败');
      mockDirectoryPicker(targetRoot.path);
      await pumpSettings(tester, TargetPlatform.macOS);

      await tester.tap(find.byKey(const Key('storage-path-change')));
      await waitConfirmDialog(tester);
      await tester.tap(find.byKey(const Key('storage-confirm-migrate')));
      // 进度对话框先出现（迁移开始），失败后换成失败对话框。
      await waitForFinder(tester, find.text('正在迁移数据…'), '进度对话框出现', settle: false);
      await waitForFinder(tester, find.text('迁移失败'), '失败对话框出现');

      expect(find.text('迁移失败'), findsOneWidget);
      expect(find.text('正在迁移数据…'), findsNothing);
      expect(pointerFile.existsSync(), isFalse);
      // foundation 不变量检查在 tearDown 之前跑，平台覆盖必须在测试体内复位。
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('完成后点「立即重启」→ 测试环境拉起失败 → 降级提示手动重启', (tester) async {
      // 走仅切换流：widget 测试区里复制 isolate 无法 spawn（flutter_test
      // 的 binding zone 闭包不可发送，真机不受影响），完成对话框两路共用。
      mockDirectoryPicker(targetRoot.path);
      await pumpSettings(tester, TargetPlatform.macOS);

      await tester.tap(find.byKey(const Key('storage-path-change')));
      await waitConfirmDialog(tester);
      await tester.tap(find.byKey(const Key('storage-confirm-switch')));
      await waitDoneDialog(tester);

      // flutter_tester 不在 .app 内：restartApp 返回 false（不会真拉起进程）。
      await tester.tap(find.byKey(const Key('storage-restart-now')));
      await tester.pumpAndSettle();

      expect(find.textContaining('手动退出并重新打开'), findsOneWidget);
      // foundation 不变量检查在 tearDown 之前跑，平台覆盖必须在测试体内复位。
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
