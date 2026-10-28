import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

import 'fakes.dart';

void main() {
  const oldRoot = '/Users/demo/Library/AppSupport/TodayEcho';
  const newRoot = '/Users/demo/.today_echo';

  Recording recording({required String id, required String rawPath, String? denoisedPath}) =>
      Recording(
        id: id,
        startedAt: DateTime(2026, 10, 27, 15, 14),
        duration: const Duration(seconds: 7),
        rawPath: rawPath,
        denoisedPath: denoisedPath,
      );

  group('realignedDataPath', () {
    bool exists(String path) => !path.endsWith('missing.wav') && !path.endsWith('missing.md');

    test('旧根 denoised 路径映射到当前根同相对位置', () {
      final result = realignedDataPath(
        storedPath: '$oldRoot/denoised/20261027-151403-633.wav',
        currentRoot: newRoot,
        targetExists: exists,
      );
      expect(result, '$newRoot/denoised/20261027-151403-633.wav');
    });

    test('raw 日期子目录整体保留', () {
      final result = realignedDataPath(
        storedPath: '$oldRoot/raw/2026-10-13/20261013-093000-000.wav',
        currentRoot: newRoot,
        targetExists: exists,
      );
      expect(result, '$newRoot/raw/2026-10-13/20261013-093000-000.wav');
    });

    test('summaries 路径同样映射', () {
      final result = realignedDataPath(
        storedPath: '$oldRoot/summaries/2026-10-27.md',
        currentRoot: newRoot,
        targetExists: exists,
      );
      expect(result, '$newRoot/summaries/2026-10-27.md');
    });

    test('已在当前根下不改写', () {
      final result = realignedDataPath(
        storedPath: '$newRoot/denoised/x.wav',
        currentRoot: newRoot,
        targetExists: exists,
      );
      expect(result, isNull);
    });

    test('恰为当前根本身不改写', () {
      final result = realignedDataPath(
        storedPath: newRoot,
        currentRoot: newRoot,
        targetExists: exists,
      );
      expect(result, isNull);
    });

    test('当前根带尾斜杠照常识别', () {
      final result = realignedDataPath(
        storedPath: '$oldRoot/denoised/x.wav',
        currentRoot: '$newRoot/',
        targetExists: exists,
      );
      expect(result, '$newRoot/denoised/x.wav');
    });

    test('目标文件缺失保持原值（不猜别的目录）', () {
      final result = realignedDataPath(
        storedPath: '$oldRoot/denoised/missing.wav',
        currentRoot: newRoot,
        targetExists: exists,
      );
      expect(result, isNull);
    });

    test('不含数据目录标记的路径不改写', () {
      final result = realignedDataPath(
        storedPath: '/demo/x.wav',
        currentRoot: newRoot,
        targetExists: exists,
      );
      expect(result, isNull);
    });

    test('同现多个标记时取最深的一个', () {
      final result = realignedDataPath(
        storedPath: '$oldRoot/raw/nested/denoised/y.wav',
        currentRoot: newRoot,
        targetExists: exists,
      );
      expect(result, '$newRoot/denoised/y.wav');
    });

    test('空路径与空根返回 null', () {
      expect(realignedDataPath(storedPath: '', currentRoot: newRoot, targetExists: exists), isNull);
      expect(
        realignedDataPath(storedPath: '$oldRoot/raw/x.wav', currentRoot: '', targetExists: exists),
        isNull,
      );
    });
  });

  group('StoragePathRealigner', () {
    test('旧根的 raw 与 denoised 都改写并落库', () async {
      final recordings = MemoryRecordingRepository();
      await recordings.upsert(
        recording(
          id: 'a',
          rawPath: '$oldRoot/raw/2026-10-27/a.wav',
          denoisedPath: '$oldRoot/denoised/a.wav',
        ),
      );
      final summaries = MemorySummaryRepository();
      final realigner = StoragePathRealigner(
        recordings: recordings,
        summaries: summaries,
        currentRoot: newRoot,
        fileExists: (path) => path.endsWith('a.wav'),
      );

      final fixed = await realigner.run();

      expect(fixed, 2);
      final saved = await recordings.byId('a');
      expect(saved!.rawPath, '$newRoot/raw/2026-10-27/a.wav');
      expect(saved.denoisedPath, '$newRoot/denoised/a.wav');
    });

    test('raw 可改而 denoised 目标缺失时只改 raw，denoised 保持原值', () async {
      final recordings = MemoryRecordingRepository();
      await recordings.upsert(
        recording(
          id: 'd',
          rawPath: '$oldRoot/raw/d.wav',
          denoisedPath: '$oldRoot/denoised/missing.wav',
        ),
      );
      final summaries = MemorySummaryRepository();
      final realigner = StoragePathRealigner(
        recordings: recordings,
        summaries: summaries,
        currentRoot: newRoot,
        fileExists: (path) => path.endsWith('/raw/d.wav'),
      );

      final fixed = await realigner.run();

      expect(fixed, 1);
      final saved = await recordings.byId('d');
      expect(saved!.rawPath, '$newRoot/raw/d.wav');
      expect(saved.denoisedPath, '$oldRoot/denoised/missing.wav');
    });

    test('denoised 为空或目标缺失的录音原样保留', () async {
      final recordings = MemoryRecordingRepository();
      await recordings.upsert(recording(id: 'b', rawPath: '$oldRoot/raw/missing.wav'));
      await recordings.upsert(
        recording(id: 'c', rawPath: '$newRoot/raw/c.wav', denoisedPath: null),
      );
      final summaries = MemorySummaryRepository();
      final realigner = StoragePathRealigner(
        recordings: recordings,
        summaries: summaries,
        currentRoot: newRoot,
        fileExists: (path) => !path.endsWith('missing.wav'),
      );

      final fixed = await realigner.run();

      expect(fixed, 0);
      expect((await recordings.byId('b'))!.rawPath, '$oldRoot/raw/missing.wav');
      expect((await recordings.byId('c'))!.rawPath, '$newRoot/raw/c.wav');
    });

    test('总结的 localPath 一并改写', () async {
      final recordings = MemoryRecordingRepository();
      final summaries = MemorySummaryRepository();
      await summaries.save(
        DailySummary(
          day: DateTime(2026, 10, 27),
          markdown: '# 当天',
          createdAt: DateTime(2026, 10, 27, 22),
          model: 'glm-4.7',
          localPath: '$oldRoot/summaries/2026-10-27.md',
        ),
      );
      final realigner = StoragePathRealigner(
        recordings: recordings,
        summaries: summaries,
        currentRoot: newRoot,
        fileExists: (path) => path.endsWith('.md'),
      );

      final fixed = await realigner.run();

      expect(fixed, 1);
      final saved = await summaries.byDay(DateTime(2026, 10, 27));
      expect(saved!.localPath, '$newRoot/summaries/2026-10-27.md');
    });
  });
}
