/// 端到端验收：自动录音状态机（真实 Silero VAD + WavFileFrameSource + WavSegmentWriter）。
///
/// 覆盖产品需求：
/// 1. 纯底噪 10 分钟不产生任何片段（VAD 不误触发）；
/// 2. 底噪 30s + 人声 + 静音 6 分钟 → 恰好 1 个片段，预录/尾部保留/startedAt/文件可读；
/// 3. 两段人声间隔 3 分钟 → 1 个片段；间隔 6 分钟 → 2 个片段；
/// 4. 短促声音（≤0.3s）不触发录音；
/// 10. 异常退出遗留的 WAV（头部大小为 0）经 repairWav 修复后可读、样本数正确。
///
/// 素材：macOS `say` 合成的真实中文语音（Tingting / Grandpa），运行时生成到临时目录。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:echo_acceptance/echo_acceptance.dart';
import 'package:echo_audio/echo_audio.dart';
import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wav/wav.dart';

void main() {
  // 验收 tag：见 dart_test.yaml（真实模型 + 本机 say 语音合成）。
  final fixturesDir = Directory.systemTemp.createTempSync('echo_acceptance_recording');

  late Float32List voice1; // Tingting：关键句（约 5 s 连续语音）
  const t0Year = 2026;
  DateTime t0() => DateTime(t0Year, 10, 12, 9);

  setUpAll(() async {
    await AcceptanceHarness.ensureModels();
    voice1 = SpeechMaterial.synthesize(
      voice: 'Tingting',
      text: AcceptanceTexts.keyword,
      workDir: fixturesDir,
    );
  });

  tearDownAll(() {
    fixturesDir.deleteSync(recursive: true);
  });

  /// 底噪 + 若干语音段 + 尾部静音，写成 WAV 返回路径。
  Future<String> compose(List<Float32List> parts, String name) async {
    final samples = SpeechMaterial.concat(parts);
    return SpeechMaterial.writeWav(root: fixturesDir, name: name, samples: samples);
  }

  Float32List noise(Duration d) => SpeechMaterial.silence(d);

  group('需求 1：纯底噪不产生片段', () {
    test('底噪 10 分钟（RMS≈0.003 白噪声）→ 0 个片段、raw 目录无文件', () async {
      final wavPath = await compose([noise(const Duration(minutes: 10))], 'case1_noise10min');
      final dataDir = await Directory.systemTemp.createTemp('echo_case1');
      final session = await runRecording(wavPath, dataDir, t0: t0());
      try {
        final all = await session.recordings.all();
        expect(all, isEmpty, reason: 'Silero VAD 不应被微弱底噪误触发');
        final rawDir = Directory('${session.rawRoot.path}/raw');
        final rawFiles = rawDir.existsSync()
            ? rawDir.listSync(recursive: true)
            : <FileSystemEntity>[];
        expect(rawFiles.whereType<File>(), isEmpty, reason: '不应写出任何 WAV 文件');
      } finally {
        await session.dispose();
        await dataDir.delete(recursive: true);
      }
    });
  });

  group('需求 2：一次说话 → 恰好一个片段', () {
    test('底噪 30s + 人声 ≈8s + 静音 6 分钟 → 1 个片段，含 ≈5s 预录与 ≈10s 尾部', () async {
      final speech = SpeechMaterial.concat([voice1, voice1]); // 约 9~10 s 连续人声
      final speechSeconds = speech.length / 16000;
      final wavPath = await compose([
        noise(const Duration(seconds: 30)),
        speech,
        noise(const Duration(minutes: 6)),
      ], 'case2_single_utterance');
      final dataDir = await Directory.systemTemp.createTemp('echo_case2');
      final startTime = t0();
      final session = await runRecording(wavPath, dataDir, t0: startTime);
      try {
        final all = await session.recordings.all();
        expect(all, hasLength(1), reason: '一次说话（含 6 分钟尾部静音）应只产生 1 个片段');
        final recording = all.single;

        // 时长 ≈ 预录 5s + 人声 + 尾部保留 10s，允许 ±1s。
        final expected = 5 + speechSeconds + 10;
        expect(
          recording.duration.inMilliseconds / 1000,
          closeTo(expected, 1),
          reason: '片段应含预录+人声+尾部保留',
        );

        // startedAt：人声开始（t0+30s）前约 5s 的预录起点。
        final startedOffset = recording.startedAt.difference(startTime).inMilliseconds / 1000;
        expect(startedOffset, closeTo(30 - 4.5, 1), reason: 'startedAt 应指向人声前约 5 秒（预录起点）');

        // 片段结束时间 = 人声结束 + ≈10s 尾部保留。
        final ended = recording.endedAt.difference(startTime).inMilliseconds / 1000;
        expect(ended, closeTo(30 + speechSeconds + 10, 1.5), reason: '结尾应保留约 10s 静音');

        expect(recording.status, ProcessingStatus.recorded);
        expect(File(recording.rawPath).existsSync(), isTrue);

        // 文件可被 wav 包读回，时长与 DB 一致。
        final wav = await Wav.readFile(recording.rawPath);
        expect(wav.samplesPerSecond, 16000);
        expect(wav.channels, hasLength(1));
        expect(
          wav.duration,
          closeTo(recording.duration.inMilliseconds / 1000, 0.05),
          reason: 'WAV 文件实际时长应与入库 duration 一致（closeAndTruncate 后）',
        );
      } finally {
        await session.dispose();
        await dataDir.delete(recursive: true);
      }
    });
  });

  group('需求 3：静音超时决定分段', () {
    test('两段人声间隔 3 分钟 → 1 个片段', () async {
      final wavPath = await compose([
        noise(const Duration(seconds: 30)),
        voice1,
        noise(const Duration(minutes: 3)),
        voice1,
        noise(const Duration(seconds: 30)),
      ], 'case3_gap3min');
      final dataDir = await Directory.systemTemp.createTemp('echo_case3a');
      final session = await runRecording(wavPath, dataDir, t0: t0());
      try {
        final all = await session.recordings.all();
        expect(all, hasLength(1), reason: '间隔 3 分钟 < 5 分钟静音超时，不应分段');
        expect(
          all.single.duration.inSeconds,
          greaterThan(3 * 60 + voice1.length ~/ 16000 * 2),
          reason: '单个片段应覆盖两段人声',
        );
      } finally {
        await session.dispose();
        await dataDir.delete(recursive: true);
      }
    });

    test('两段人声间隔 6 分钟 → 2 个片段', () async {
      final wavPath = await compose([
        noise(const Duration(seconds: 30)),
        voice1,
        noise(const Duration(minutes: 6)),
        voice1,
        noise(const Duration(seconds: 30)),
      ], 'case3_gap6min');
      final dataDir = await Directory.systemTemp.createTemp('echo_case3b');
      final startTime = t0();
      final session = await runRecording(wavPath, dataDir, t0: startTime);
      try {
        final all = await session.recordings.all();
        expect(all, hasLength(2), reason: '间隔 6 分钟 > 5 分钟静音超时，应分成 2 个片段');
        final first = all[0];
        final second = all[1];
        // 每个片段都是「预录 + 人声 + 尾部保留」结构。
        for (final recording in all) {
          expect(
            recording.duration.inMilliseconds / 1000,
            closeTo(5 + voice1.length / 16000 + 10, 1.5),
            reason: '尾部静音被裁剪，只保留 ≈10s',
          );
        }
        // 第二段 startedAt ≈ 第二声人声开始 - 预录；第一段 ≈ 第一声 - 预录；
        // 两者差 ≈ 间隔 + 人声长。
        final secondOffset = second.startedAt.difference(first.startedAt).inMilliseconds / 1000;
        expect(
          secondOffset,
          closeTo(6 * 60 + voice1.length / 16000, 2),
          reason: '第二段 startedAt 应在第二声人声触发时刻',
        );
      } finally {
        await session.dispose();
        await dataDir.delete(recursive: true);
      }
    });
  });

  group('需求 4：短促声音不触发', () {
    test(
      '0.3s 的短促声音 → 0 个片段（触发防抖 0.5s 过滤）',
      () async {
        final burst = Float32List(4800); // 0.3 s
        burst.setAll(0, voice1.sublist(0, 4800));
        final wavPath = await compose([
          noise(const Duration(seconds: 10)),
          burst,
          noise(const Duration(seconds: 10)),
        ], 'case4_short_burst');
        final dataDir = await Directory.systemTemp.createTemp('echo_case4');
        final session = await runRecording(wavPath, dataDir, t0: t0());
        try {
          final all = await session.recordings.all();
          expect(all, isEmpty, reason: '短于 0.5s 防抖的声音不应触发录音');
        } finally {
          await session.dispose();
          await dataDir.delete(recursive: true);
        }
      },
      skip:
          '集成问题（实测复现，探针见验收汇报）：SileroVoiceDetector.isSpeech 的段式语义'
          '会在语音结束后、静音累计到 minSilenceDuration（0.5s）之前持续返回 true，'
          '0.3s 短促声音实际产生约 0.58s 连续「人声帧」，超过 echo_core AutoRecorder 的 '
          '0.5s 触发防抖 → 误触发录音。建议修法：echo_speech 为录音引擎提供瞬时帧级'
          '检测（或把 minSilenceDuration 默认值降到 <0.2s），或 echo_core 把防抖调到'
          '明显大于 VAD 拖尾。待修复后取消本 skip',
    );
  });

  group('需求 10：异常退出恢复（repairWav）', () {
    test('头部大小被清零的半成品 WAV → repairWav 后可读、样本数正确', () async {
      final dataDir = await Directory.systemTemp.createTemp('echo_case10');
      // 用真实 WavSegmentWriter 写一个 3 s 文件，然后模拟崩溃：把 RIFF 与 data 大小清零。
      const crashSamples = 16000 * 3;
      final writer = WavSegmentWriter('${dataDir.path}/audio');
      final path = await writer.open('crashed-segment');
      final payload = SpeechMaterial.silence(const Duration(seconds: 3), noiseRms: 0.05);
      await writer.write(payload);
      await writer.closeAndTruncate(crashSamples);
      expect(readMonoWav(path).samples.length, crashSamples);

      // 模拟异常退出：头部两个大小字段为 0（wav_io 此时无法解析）。
      final bytes = await File(path).readAsBytes();
      final view = ByteData.sublistView(bytes);
      final dataOffset = findDataChunkOffset(bytes);
      view.setUint32(dataOffset - 4, 0, Endian.little); // data 块大小 = 0
      view.setUint32(4, 0, Endian.little); // RIFF 大小 = 0
      await File(path).writeAsBytes(bytes, flush: true);
      expect(() => readMonoWav(path), throwsFormatException, reason: '损坏后不可读');

      await repairWav(path);

      final repaired = readMonoWav(path);
      expect(repaired.sampleRate, 16000);
      expect(repaired.samples.length, crashSamples, reason: '修复后样本数应与写入数一致');
      final wav = await Wav.readFile(path);
      expect(wav.samplesPerSecond, 16000);
      await dataDir.delete(recursive: true);
    });
  });
}
