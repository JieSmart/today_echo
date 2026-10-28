/// 「数据存储路径」行测试：仅 macOS 显示（Android 隐藏），行内展示当前
/// 数据根路径。不点「更改…」（file_selector 在测试环境无插件实现）。
library;

import 'dart:io';

import 'package:echo_data/echo_data.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show Size;
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/storage_location_service.dart';
import 'package:today_echo/ui/pages/settings/settings_page.dart';
import 'package:today_echo/ui/providers/providers.dart';

import 'helpers.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('storage_path_row_test');
  });

  tearDown(() => temp.delete(recursive: true));

  StorageLocationService service() => StorageLocationService(
    currentRoot: Directory('${temp.path}/TodayEcho'),
    pointer: DataRootPointer(File('${temp.path}/data-root.json')),
    stopListening: () async {},
    snapshotDatabase: (_) async {},
  );

  Future<void> pumpSettings(WidgetTester tester, TargetPlatform platform) async {
    debugDefaultTargetPlatformOverride = platform;
    setWindowSize(tester, const Size(600, 4000));
    final backend = await onboardedBackend();
    await pumpPage(tester, const SettingsPage(), [
      ...backend.overrides,
      storageLocationServiceProvider.overrideWithValue(service()),
    ]);
  }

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
}
