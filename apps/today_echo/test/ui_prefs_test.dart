/// 外观偏好 provider 与持久化测试（TECH §6.2）：
/// glassMode 默认 standard、三档映射到 liquidGlass、textScale null/档位、
/// 持久化读写（临时目录注入 dataRoot）、currentTabIndex 语义。
library;

import 'dart:io';

import 'package:echo_data/echo_data.dart' show EchoPaths;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/services/ui_prefs.dart';
import 'package:today_echo/ui/providers/ui_prefs_provider.dart';

void main() {
  late Directory tempDir;
  late EchoPaths paths;
  late UiPrefsService service;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('ui_prefs_test_');
    paths = EchoPaths(tempDir);
    service = UiPrefsService(paths);
  });

  tearDown(() {
    tempDir.deleteSync(recursive: true);
  });

  ProviderContainer container() =>
      ProviderContainer(overrides: [uiPrefsServiceProvider.overrideWithValue(service)]);

  /// 轮询直到落盘内容满足条件（save 是 fire-and-forget 异步写）。
  Future<void> waitForSaved(bool Function(UiPrefs prefs) ok) async {
    for (var i = 0; i < 100; i++) {
      if (ok(service.loadSync())) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('ui_prefs.json 未在超时内落盘');
  }

  test('无配置文件时回默认：玻璃 standard、文字大小 null（拍板 2/4）', () {
    final prefs = service.loadSync();
    expect(prefs.glassMode, GlassMode.standard);
    expect(prefs.textScale, isNull);
  });

  test('保存后读回一致，落点 config/ui_prefs.json', () async {
    await service.save(const UiPrefs(glassMode: GlassMode.ultra, textScale: 1.15));
    final file = File('${paths.configDir.path}/ui_prefs.json');
    expect(file.existsSync(), isTrue);
    expect(file.readAsStringSync(), contains('"glass": "ultra"'));
    final prefs = service.loadSync();
    expect(prefs.glassMode, GlassMode.ultra);
    expect(prefs.textScale, 1.15);
  });

  test('损坏 JSON / 未知档位名 / 类型不符都回默认，不抛异常', () {
    final dir = paths.configDir..createSync(recursive: true);
    final file = File('${dir.path}/ui_prefs.json');
    file.writeAsStringSync('{oops');
    expect(service.loadSync().glassMode, GlassMode.standard);
    file.writeAsStringSync('{"glass": "xxx", "textScale": "abc"}');
    final prefs = service.loadSync();
    expect(prefs.glassMode, GlassMode.standard);
    expect(prefs.textScale, isNull);
    file.writeAsStringSync('["not", "a", "map"]');
    expect(service.loadSync().glassMode, GlassMode.standard);
  });

  test('provider 默认值：standard / null / tab 0', () {
    final c = container();
    addTearDown(c.dispose);
    expect(c.read(glassModeProvider), GlassMode.standard);
    expect(c.read(uiTextScaleProvider), isNull);
    expect(c.read(currentTabIndexProvider), 0);
  });

  test('provider 从已落盘文件读初值（重启保持）', () async {
    await service.save(const UiPrefs(glassMode: GlassMode.off, textScale: 1.2));
    final c = container();
    addTearDown(c.dispose);
    expect(c.read(glassModeProvider), GlassMode.off);
    expect(c.read(uiTextScaleProvider), 1.2);
  });

  test('玻璃三档映射到 PrismApp liquidGlass（off → null）', () {
    expect(liquidGlassOf(GlassMode.off), isNull);
    expect(liquidGlassOf(GlassMode.standard), prism.LiquidGlassQuality.standard);
    expect(liquidGlassOf(GlassMode.ultra), prism.LiquidGlassQuality.ultra);
  });

  test('设置玻璃档位与文字大小：即时生效并落盘（互不覆盖对方字段）', () async {
    final c = container();
    addTearDown(c.dispose);
    c.read(glassModeProvider.notifier).set(GlassMode.ultra);
    c.read(uiTextScaleProvider.notifier).set(1.2);
    expect(c.read(glassModeProvider), GlassMode.ultra);
    expect(c.read(uiTextScaleProvider), 1.2);
    // 落盘是异步 fire-and-forget：轮询等文件 IO 完成（并行测试下不依赖固定延时）。
    await waitForSaved((prefs) => prefs.glassMode == GlassMode.ultra && prefs.textScale == 1.2);

    // 再只改玻璃档位：textScale 不被覆盖。
    c.read(glassModeProvider.notifier).set(GlassMode.off);
    await waitForSaved((prefs) => prefs.glassMode == GlassMode.off);
    final after = service.loadSync();
    expect(after.glassMode, GlassMode.off);
    expect(after.textScale, 1.2);
  });

  test('currentTabIndex：0–4 语义（today/sort/summary/search/settings），越界断言', () {
    final c = container();
    addTearDown(c.dispose);
    c.read(currentTabIndexProvider.notifier).set(3);
    expect(c.read(currentTabIndexProvider), 3);
    expect(() => c.read(currentTabIndexProvider.notifier).set(5), throwsAssertionError);
  });

  test('连续 set 并发落盘串行化：最后入队的快照胜出，字段互不覆盖（P1 回归）', () async {
    final c = container();
    addTearDown(c.dispose);
    // 不 await、连发 40 次 set（玻璃 + 文字大小交替）：每次 set 同步入队一次
    // 原子写，UiPrefsService 内按入队序串行落盘。textScale 每轮取唯一值，
    // 只允许最后一次写（off + 期望值）命中终态，中间写不得用旧快照覆盖。
    // 期望值用同一算式保存（浮点 JSON 往返精确，直接比字面量 1.95 会因
    // 0.05 的二进制表示差一位而误判）。
    final expectedScale = 1.0 + 19 * 0.05;
    for (var i = 0; i < 20; i++) {
      c.read(glassModeProvider.notifier).set(i.isEven ? GlassMode.ultra : GlassMode.off);
      c.read(uiTextScaleProvider.notifier).set(1.0 + i * 0.05);
    }
    await waitForSaved(
      (prefs) => prefs.glassMode == GlassMode.off && prefs.textScale == expectedScale,
    );
    final after = service.loadSync();
    expect(after.glassMode, GlassMode.off);
    expect(after.textScale, expectedScale);
  });
}
