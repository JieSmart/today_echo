/// 启动修复测试：遗留 WAV 的头修复、缺记录片段的补录、已知 id 跳过、坏文件名跳过。
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:echo_audio/echo_audio.dart';
import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/startup_repair.dart';

/// 内存版片段仓储。
final class MemoryRecordings implements RecordingRepository {
  final Map<String, Recording> store = {};

  @override
  Future<void> upsert(Recording recording) async => store[recording.id] = recording;

  @override
  Future<Recording?> byId(String id) async => store[id];

  @override
  Future<List<Recording>> byDay(DateTime day) async => store.values.toList();

  @override
  Future<List<Recording>> pending() async => store.values.toList();

  @override
  Future<List<Recording>> all() async => store.values.toList();

  @override
  Future<Set<DateTime>> recordedDaysOfMonth(int year, int month) async => {
    for (final r in store.values)
      if (r.startedAt.year == year && r.startedAt.month == month)
        DateTime(r.startedAt.year, r.startedAt.month, r.startedAt.day),
  };

  @override
  Future<List<Recording>> byTriage(Set<TriageStatus> statuses) async =>
      store.values.where((r) => statuses.contains(r.triage)).toList();

  @override
  Future<List<Recording>> expiredTrash() async => const [];

  @override
  Stream<List<Recording>> watchDay(DateTime day) => const Stream.empty();

  @override
  Stream<List<Recording>> watchTriage(Set<TriageStatus> statuses) => const Stream.empty();

  @override
  Future<void> delete(String id) async => store.remove(id);
}

const _fixedNow = '2026-10-12 09:00:00.000';

void main() {
  late Directory tempDir;
  late Directory rawDir;
  late MemoryRecordings recordings;
  late StartupRepairer repairer;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('echo_repair_test');
    rawDir = Directory('${tempDir.path}/raw');
    await rawDir.create(recursive: true);
    recordings = MemoryRecordings();
    repairer = StartupRepairer(recordings: recordings, rawDir: rawDir);
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  /// 用 WavSegmentWriter 写一个正常片段，再模拟崩溃：删掉收尾（截断文件尾）。
  Future<String> writeCrashedWav(String id, int totalSamples, int keepBytesFromEnd) async {
    final writer = WavSegmentWriter(tempDir.path, now: () => DateTime.parse(_fixedNow));
    await writer.open(id);
    await writer.write(_sine(totalSamples));
    // 模拟未收尾：直接拿底层文件截掉尾巴（RIFF/data 头里的 size 变成错的）。
    final dateDir = rawDir.listSync().first.path;
    final path = '$dateDir/$id.wav';
    final file = File(path);
    final bytes = await file.readAsBytes();
    await file.writeAsBytes(bytes.sublist(0, bytes.length - keepBytesFromEnd));
    return path;
  }

  test('纯函数：从 id 解析开始时间', () {
    expect(startedAtFromId('20261012-090001-123'), DateTime(2026, 10, 12, 9, 0, 1, 123));
    expect(startedAtFromId('not-an-id'), isNull);
  });

  test('纯函数：data 字节数换算时长（16 kHz PCM16）', () {
    expect(durationFromDataBytes(16000 * 2), const Duration(seconds: 1));
    expect(durationFromDataBytes(0), Duration.zero);
  });

  test('纯函数：data 块大小解析', () {
    final header = <int>[
      ...'RIFF'.codeUnits,
      36,
      0,
      0,
      0,
      ...'WAVE'.codeUnits,
      ...'fmt '.codeUnits,
      16,
      0,
      0,
      0,
      ...List.filled(16, 0),
      ...'data'.codeUnits,
      8,
      0,
      0,
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
    ];
    expect(wavDataChunkSize(Uint8List.fromList(header)), 8);
    expect(wavDataChunkSize(Uint8List.fromList([1, 2, 3])), isNull);
  });

  test('崩溃遗留且无 DB 记录的 WAV：修复并补录', () async {
    final path = await writeCrashedWav('20261012-090001-123', 16000, 100);
    final repaired = await repairer.repair();

    expect(repaired, 1);
    final recording = recordings.store['20261012-090001-123'];
    expect(recording, isNotNull);
    expect(recording!.startedAt, DateTime(2026, 10, 12, 9, 0, 1, 123));
    expect(recording.rawPath, path);
    // 16000 采样 - 截掉的 100 字节（50 采样）= 15950 采样 ≈ 0.9969 秒。
    expect(recording.duration.inMilliseconds, greaterThan(990));
    expect(recording.duration.inMilliseconds, lessThan(1000));
    expect(recording.status, ProcessingStatus.recorded);

    // 修复后文件头有效：repairWav 二次调用幂等。
    final before = await File(path).length();
    await repairWav(path);
    expect(await File(path).length(), before);
  });

  test('DB 已有记录的片段不重复补录', () async {
    final path = await writeCrashedWav('20261012-090001-123', 16000, 100);
    await recordings.upsert(
      Recording(
        id: '20261012-090001-123',
        startedAt: DateTime(2026, 10, 12, 9, 0, 1),
        duration: const Duration(seconds: 1),
        rawPath: path,
        status: ProcessingStatus.completed,
      ),
    );
    expect(await repairer.repair(), 0);
    expect(recordings.store['20261012-090001-123']!.status, ProcessingStatus.completed);
  });

  test('文件名解析不出 id 的文件跳过补录（头仍尝试修复）', () async {
    final path = '${rawDir.path}/garbage-name.wav';
    final writer = WavSegmentWriter(tempDir.path, now: () => DateTime.parse(_fixedNow));
    await writer.open('whatever');
    await writer.write(_sine(1600));
    await writer.closeAndTruncate(1600);
    // 复制为坏名字文件。
    final dateDir = rawDir.listSync().first.path;
    await File('$dateDir/whatever.wav').copy(path);

    expect(await repairer.repair(), 0);
    expect(recordings.store, isEmpty);
  });

  test('raw 目录不存在时不崩溃', () async {
    final repairer = StartupRepairer(
      recordings: recordings,
      rawDir: Directory('${tempDir.path}/no-such-dir'),
    );
    expect(await repairer.repair(), 0);
  });
}

Float32List _sine(int samples) {
  final data = Float32List(samples);
  for (var i = 0; i < samples; i++) {
    data[i] = 0.5 * math.sin(2 * math.pi * 440 * i / 16000);
  }
  return data;
}
