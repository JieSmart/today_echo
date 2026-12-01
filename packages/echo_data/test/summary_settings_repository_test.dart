/// 总结与设置仓储测试：保存、覆盖、监听与默认值。
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  group('DriftSummaryRepository', () {
    late EchoDatabase db;
    late DriftSummaryRepository repo;

    setUp(() {
      db = openTestDb();
      repo = DriftSummaryRepository(db);
    });
    tearDown(() => db.close());

    DailySummary makeSummary(DateTime day) => DailySummary(
      day: day,
      markdown: '# 总结',
      createdAt: DateTime(2026, 10, 12, 22),
      model: 'glm-4.7',
      localPath: '/s/2026-10-12.md',
    );

    test('未保存时返回 null', () async {
      expect(await repo.byDay(DateTime(2026, 10, 12)), isNull);
    });

    test('保存后按天查询（日期键归一化）', () async {
      await repo.save(makeSummary(DateTime(2026, 10, 12, 9, 30)));

      // 用同一天不同时刻查询也应命中。
      final back = await repo.byDay(DateTime(2026, 10, 12, 23, 59));
      expect(back!.markdown, '# 总结');
      expect(back.model, 'glm-4.7');
      expect(back.localPath, '/s/2026-10-12.md');
      expect(back.day, DateTime(2026, 10, 12));
      expect(back.createdAt, DateTime(2026, 10, 12, 22));
    });

    test('同一天再次保存覆盖', () async {
      await repo.save(makeSummary(DateTime(2026, 10, 12)));
      await repo.save(
        DailySummary(
          day: DateTime(2026, 10, 12),
          markdown: '# 修订版',
          createdAt: DateTime(2026, 10, 12, 23),
          model: 'glm-4.7',
          feishuUrl: 'https://feishu.cn/doc/x',
        ),
      );

      final back = await repo.byDay(DateTime(2026, 10, 12));
      expect(back!.markdown, '# 修订版');
      expect(back.feishuUrl, 'https://feishu.cn/doc/x');
      expect(back.localPath, isNull);
    });

    test('watchDay 发出 null -> 值', () async {
      final day = DateTime(2026, 10, 12);
      final emitted = <DailySummary?>[];
      final sub = repo.watchDay(day).listen(emitted.add);
      await pumpEventQueue();
      expect(emitted.single, isNull);

      await repo.save(makeSummary(day));
      await pumpEventQueue();
      await sub.cancel();

      expect(emitted.last!.markdown, '# 总结');
    });

    test('all 返回全部天（day 从日期键反解）', () async {
      expect(await repo.all(), isEmpty);
      await repo.save(makeSummary(DateTime(2026, 10, 11)));
      await repo.save(makeSummary(DateTime(2026, 10, 12)));

      final all = await repo.all();
      expect(all.length, 2);
      expect(all.map((s) => s.day).toSet(), {DateTime(2026, 10, 11), DateTime(2026, 10, 12)});
      expect(all.every((s) => s.markdown == '# 总结'), isTrue);
      expect(all.every((s) => s.localPath == '/s/2026-10-12.md'), isTrue);
    });
  });

  group('DriftSettingsRepository', () {
    late EchoDatabase db;
    late DriftSettingsRepository repo;

    setUp(() {
      db = openTestDb();
      repo = DriftSettingsRepository(db);
    });
    tearDown(() => db.close());

    test('未保存时返回默认设置', () async {
      final s = await repo.load();
      expect(s.silenceTimeoutMinutes, 3);
      expect(s.glossary, isEmpty);
    });

    test('save 后 load 往返一致', () async {
      const s = AppSettings(
        silenceTimeoutMinutes: 3,
        glossary: ['GLM', 'sherpa-onnx'],
        feishuEnabled: true,
        minFreeSpaceMb: 1024,
      );
      await repo.save(s);

      final back = await repo.load();
      expect(back.toJson(), s.toJson());
    });

    test('watch 发出默认值并在保存后更新', () async {
      final emitted = <AppSettings>[];
      final sub = repo.watch().listen(emitted.add);
      await pumpEventQueue();
      expect(emitted.single.silenceTimeoutMinutes, 3);

      await repo.save(const AppSettings(silenceTimeoutMinutes: 2));
      await pumpEventQueue();
      await sub.cancel();

      expect(emitted.last.silenceTimeoutMinutes, 2);
    });
  });

  group('DriftSettingsRepository 损坏兜底（真实 SQLite）', _settingsCorruptionTests);
}

/// 设置损坏兜底：真实文件 SQLite（非内存库）写入非法 payload，验证启动不崩。
void _settingsCorruptionTests() {
  late Directory dir;
  late EchoDatabase db;
  late DriftSettingsRepository repo;
  late List<String> logs;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('echo_settings_corrupt');
    db = EchoDatabase(NativeDatabase(File('${dir.path}/echo.sqlite')));
    repo = DriftSettingsRepository(db);
    logs = [];
    setEchoLogSink(logs.add);
  });

  tearDown(() async {
    setEchoLogSink(null);
    await db.close();
    await dir.delete(recursive: true);
  });

  Future<void> writeRaw(String payload) =>
      db.customStatement('INSERT INTO settings (id, payload) VALUES (1, ?)', [payload]);

  test('非法 JSON 回落默认设置并记日志，不抛异常', () async {
    await writeRaw('{not-json');

    final settings = await repo.load();
    expect(settings.silenceTimeoutMinutes, 3);
    expect(settings.glossary, isEmpty);
    expect(logs.any((line) => line.contains('设置 JSON 解析失败')), isTrue);
  });

  test('JSON 不是 Map 回落默认设置并记日志', () async {
    await writeRaw('[1, 2, 3]');

    final settings = await repo.load();
    expect(settings.silenceTimeoutMinutes, 3);
    expect(logs.any((line) => line.contains('不是对象')), isTrue);
  });

  test('已知字段类型错整体回落默认，不保留同 payload 里的合法字段', () async {
    // silenceTimeoutMinutes 合法、feishuEnabled 类型错：整份设置视为损坏，
    // 不能出现「部分旧值 + 部分默认值」的混合状态。
    await writeRaw('{"silenceTimeoutMinutes": 9, "feishuEnabled": "yes"}');

    final settings = await repo.load();
    expect(settings.silenceTimeoutMinutes, 3);
    expect(settings.feishuEnabled, isFalse);
    expect(logs.any((line) => line.contains('feishuEnabled') && line.contains('类型不符')), isTrue);
  });

  test('glossary 混入非字符串视为类型错，回落默认', () async {
    await writeRaw('{"glossary": ["正常", 42]}');

    expect((await repo.load()).glossary, isEmpty);
    expect(logs.any((line) => line.contains('glossary')), isTrue);
  });

  test('未知字段与合法字段正常保留（不因未来字段误判损坏）', () async {
    await writeRaw('{"silenceTimeoutMinutes": 5, "futureField": {"x": 1}}');

    final settings = await repo.load();
    expect(settings.silenceTimeoutMinutes, 5);
    expect(logs.where((line) => line.contains('设置')), isEmpty);
  });

  test('watch 读到损坏 payload 也发默认值而不是错误', () async {
    await writeRaw('null');

    final first = await repo.watch().first;
    expect(first.silenceTimeoutMinutes, 3);
    expect(logs.any((line) => line.contains('不是对象')), isTrue);
  });
}
