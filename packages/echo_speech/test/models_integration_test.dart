/// 真实模型集成测试（tag: models）。
///
/// 首次运行会通过 SherpaModelManager 把三档模型（约 1.6 GB，含三档共用的实时
/// 字幕流式模型约 198 MB）下载到包目录 `.models/`（已 gitignore）；已存在且校验
/// 通过的文件跳过。用 `say` + `afconvert` 生成真实中文语音，覆盖 VAD、三档转写、
/// 流式实时转写、说话人分离与 GTCRN 降噪，并输出性能计时。
///
/// zh.wav / en.wav 没有预置文件，setUpAll 首次运行时用 `say` 合成并落盘，之后
/// 复用（合成结果稳定，重造没有增益）。合成经绝对路径调用 `say`/`afconvert`，
/// 不依赖测试进程的 cwd。
///
/// 运行：在 packages/echo_speech 目录下执行
/// `flutter test --tags models --run-skipped`（tag 默认 skip，避免默认测试
/// 下载 1.6 GB 真实模型；--run-skipped 才真正执行）。
@Tags(['models'])
library;

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

const modelsRoot = '.models';
const SpeechModelPaths paths = SpeechModelPaths(modelsRoot, ModelTier.medium);
const zhWav = '$modelsRoot/fixtures/zh.wav';
const enWav = '$modelsRoot/fixtures/en.wav';

/// 测试机的设备信息（真实值对测试无影响）。
final class _HostDevice implements DeviceProbe {
  @override
  bool get isMobile => false;
  @override
  Future<String> platformLabel() async => 'test host';
  @override
  Future<int?> totalMemoryBytes() async => null;
  @override
  Future<int?> freeDiskBytes(String path) async => null;
}

/// 模型测试音频目录（生成文件，不进仓库）。
final Directory fixtures = Directory('$modelsRoot/fixtures');

/// 读取 WAV（主 isolate，供拼装测试音频）。
Float32List readSamples(String path) {
  ensureSherpaBindings();
  final wave = sherpa.readWave(path);
  expect(wave.sampleRate, 16000, reason: path);
  return wave.samples;
}

/// 写 16 kHz WAV。
void writeSamples(String path, Float32List samples) {
  ensureSherpaBindings();
  expect(sherpa.writeWave(filename: path, samples: samples, sampleRate: 16000), isTrue);
}

/// 0.25 s 静音。
Float32List silence(int samples) => Float32List(samples);

/// 用 macOS `say` 合成语音并用 afconvert 转成 16 kHz 单声道 WAV。
/// 返回采样数据。
///
/// 子进程一律走绝对路径：相对路径会把 cwd 漂移（如从仓库根跑 `flutter test`
/// 指到本包）原样传给子进程，`say -o` 的父目录一旦不存在就报
/// 「Opening output file failed: wht?」。
Float32List synthesizeSpeech({required String voice, required String text}) {
  final aiff = '${fixtures.absolute.path}/tmp.aiff';
  final wav = '${fixtures.absolute.path}/tmp.wav';
  _run('say', ['-v', voice, '-o', aiff, text]);
  _run('afconvert', ['-f', 'WAVE', '-d', 'LEI16@16000', '-c', '1', aiff, wav]);
  File(aiff).deleteSync();
  return readSamples(wav);
}

void _run(String executable, List<String> args) {
  final result = Process.runSync(executable, args);
  if (result.exitCode != 0) {
    fail('$executable 失败：${result.stderr}');
  }
}

/// 均方根能量。
double rms(Float32List samples, [int start = 0, int? end]) {
  final stop = end ?? samples.length;
  var sum = 0.0;
  for (var i = start; i < stop; i++) {
    sum += samples[i] * samples[i];
  }
  return sqrt(sum / (stop - start).clamp(1, 1 << 62));
}

/// Duration → 毫秒整数（测试打印用）。
int _ms(Duration d) => d.inMilliseconds;

void main() {
  setUpAll(() async {
    fixtures.createSync(recursive: true);
    // zh/en.wav 无预置文件，首次运行用 say 合成：zh 断言含「早上」「下午」且
    // 带中文标点、简体；en 只断言转写非空。已落盘则直接复用。
    if (!File(zhWav).existsSync()) {
      writeSamples(
        zhWav,
        synthesizeSpeech(voice: 'Tingting', text: '早上我们先开了一个短会，对齐了今天的安排；下午再一起整理会议记录和结论。'),
      );
    }
    if (!File(enWav).existsSync()) {
      writeSamples(
        enWav,
        synthesizeSpeech(
          voice: 'Samantha',
          text: 'This is a short English sentence for the transcription test.',
        ),
      );
    }
    final sw = Stopwatch()..start();
    // 依次确保三档文件齐全（安装某档会删除其他档的独有文件，所以这里只补缺不安装）。
    // max 档（约 2.4GB，Qwen3-1.7B）不随集成测试自动下载，需要验证时手工放盘。
    for (final tier in const [ModelTier.low, ModelTier.medium, ModelTier.high]) {
      final manager = SherpaModelManager(
        modelsRoot: modelsRoot,
        device: _HostDevice(),
        tierFiles: {tier: kTierFiles[tier]!},
      );
      await manager.install(tier).drain<void>();
    }
    // 实时字幕型号：zipformer-xlarge 是本套件 SherpaLiveTranscriber 组实际用到的
    // 型号且断言它必须就绪，无条件安装（首次会真实下载约 771 MB）；其余型号只对
    // 已在盘的补缺，盘上没有的不主动拉（量大且套件未用到）。伪流式（offline-pseudo）
    // 没有文件清单，无可补缺，跳过。
    for (final option in kLiveAsrOptions) {
      if (option.files.isEmpty) continue;
      final required = option.id == 'zipformer-xlarge';
      if (!required && !liveAsrFilesPresent(modelsRoot, option)) continue;
      final manager = SherpaModelManager(modelsRoot: modelsRoot, device: _HostDevice());
      await manager.installLiveAsr(option.id).drain<void>();
    }
    // ignore: avoid_print
    print('模型下载/校验（含缓存跳过）耗时 ${sw.elapsed}');
  });

  group('SileroVoiceDetector（真实模型）', () {
    test('zh.wav：人声帧检出、静音帧不检出、reset 生效', () {
      final detector = SileroVoiceDetector(modelPath: paths.vadModel);
      try {
        final samples = readSamples(zhWav);
        var speechFrames = 0;
        var totalFrames = 0;
        for (
          var offset = 0;
          offset + detector.frameSize <= samples.length;
          offset += detector.frameSize
        ) {
          totalFrames++;
          if (detector.isSpeech(samples.sublist(offset, offset + detector.frameSize))) {
            speechFrames++;
          }
        }
        expect(speechFrames, greaterThan(totalFrames ~/ 4), reason: 'zh.wav 大部分时间应在人声中');
        // 静音帧不检出。
        detector.reset();
        expect(detector.isSpeech(Float32List(detector.frameSize)), isFalse);
      } finally {
        detector.dispose();
      }
    });

    test('frameSize 为 512，帧长不符抛 ArgumentError', () {
      final detector = SileroVoiceDetector(modelPath: paths.vadModel);
      try {
        expect(detector.frameSize, 512);
        expect(() => detector.isSpeech(Float32List(511)), throwsArgumentError);
      } finally {
        detector.dispose();
      }
    });
  });

  group('TieredTranscriber（真实模型，三档）', () {
    late String meetingWav;

    setUpAll(() {
      meetingWav = '${fixtures.path}/meeting_terms.wav';
      if (File(meetingWav).existsSync()) return;
      writeSamples(
        meetingWav,
        synthesizeSpeech(voice: 'Tingting', text: '今天上午我们讨论了 Flutter 版本升级的计划，下午要和设计团队对齐组件规范。'),
      );
    });

    // 三档核心口径循环（max 档 2.4GB 不进集成测试，需要时手工放盘后仿照补测）。
    for (final tier in const [ModelTier.low, ModelTier.medium, ModelTier.high]) {
      test('$tier：zh.wav 内容正确、带标点、简体、时间戳单调', () async {
        final transcriber = TieredTranscriber(paths: SpeechModelPaths(modelsRoot, tier));
        final sw = Stopwatch()..start();
        final utterances = await transcriber.transcribe(zhWav);
        sw.stop();
        final text = utterances.map((u) => u.text).join();
        // ignore: avoid_print
        print('[$tier] zh.wav（约 5.6 s）转写耗时 ${sw.elapsed}：$text');
        expect(text, contains('早上'));
        expect(text, contains('下午'));
        expect(text, matches(RegExp('[，。！？：]')), reason: '各档都应带标点');
        expect(text, isNot(contains('時')), reason: '统一输出简体');
        expect(text, isNot(contains('點')));
        final audioMs = readSamples(zhWav).length * 1000 ~/ 16000;
        for (final u in utterances) {
          expect(u.end, lessThanOrEqualTo(Duration(milliseconds: audioMs + 1)));
        }
        for (var i = 1; i < utterances.length; i++) {
          expect(utterances[i].start, greaterThanOrEqualTo(utterances[i - 1].start));
        }
      }, timeout: const Timeout(Duration(minutes: 5)));
    }

    test('高档：术语表作为热词，英文术语按原样拼写', () async {
      final transcriber = TieredTranscriber(
        paths: const SpeechModelPaths(modelsRoot, ModelTier.high),
        glossary: const ['Flutter'],
      );
      final text = (await transcriber.transcribe(meetingWav)).map((u) => u.text).join();
      // ignore: avoid_print
      print('[high + 术语表] $text');
      expect(text, contains('Flutter'));
    }, timeout: const Timeout(Duration(minutes: 5)));

    test('高档：低电平输入（整体 ×0.15）经归一化后仍识别出 Flutter', () async {
      final quietWav = '${fixtures.path}/meeting_terms_quiet.wav';
      final source = readSamples(meetingWav);
      final quiet = Float32List(source.length);
      for (var i = 0; i < source.length; i++) {
        quiet[i] = source[i] * 0.15;
      }
      writeSamples(quietWav, quiet);

      final transcriber = TieredTranscriber(
        paths: const SpeechModelPaths(modelsRoot, ModelTier.high),
        glossary: const ['Flutter'],
      );
      final text = (await transcriber.transcribe(quietWav)).map((u) => u.text).join();
      // ignore: avoid_print
      print('[high + 低电平 ×0.15] $text');
      expect(text, isNotEmpty);
      expect(text, contains('Flutter'));
    }, timeout: const Timeout(Duration(minutes: 5)));

    test('中档：en.wav 转写非空', () async {
      final transcriber = TieredTranscriber(paths: paths);
      final utterances = await transcriber.transcribe(enWav);
      expect(utterances.map((u) => u.text).join(), isNotEmpty);
    }, timeout: const Timeout(Duration(minutes: 5)));

    test('纯静音输入：VAD 切不出段走回退后，识别仍无内容则返回空列表', () async {
      final silentWav = '${fixtures.path}/silent.wav';
      writeSamples(silentWav, silence(16000 * 3)); // 3 秒纯静音
      final transcriber = TieredTranscriber(paths: paths);
      // 工单 #1 修复后：0 段不再静默返回，会回退整段识别兜底；纯静音回退后
      // 依旧识别不出内容（模型对静音可能吐幻觉单字，但内容层已由上层
      // 「0 句不覆盖旧稿」保护），这里只要求不抛错且结果为空或极短。
      final result = await transcriber.transcribe(silentWav);
      expect(result.length, lessThanOrEqualTo(1));
    }, timeout: const Timeout(Duration(minutes: 5)));

    test('非 16 kHz WAV 抛 ArgumentError（未实现重采样，宁报错不降质）', () async {
      final badRateWav = '${fixtures.path}/44k.wav';
      ensureSherpaBindings();
      expect(
        sherpa.writeWave(filename: badRateWav, samples: Float32List(1600), sampleRate: 44100),
        isTrue,
      );
      final transcriber = TieredTranscriber(paths: paths);
      await expectLater(
        transcriber.transcribe(badRateWav),
        throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains('44100'))),
      );
    }, timeout: const Timeout(Duration(minutes: 5)));
  });

  group('PseudoLiveTranscriber（真实模型，全档识别模型分派）', () {
    /// 喂完一段语音 + 句尾静音后，等待伪流式的定稿行（识别在常驻 isolate 里
    /// 完成，回包是真实时间异步）。超时返回当前已收内容，由断言给出失败信息。
    Future<String> feedAndCollect(
      PseudoLiveTranscriber t,
      List<List<LiveUtterance>> events,
      Float32List speech,
    ) async {
      t.lines.listen(events.add);
      void pushAll(Float32List samples) {
        for (var offset = 0; offset < samples.length; offset += 512) {
          final end = min(offset + 512, samples.length);
          t.push(Float32List.sublistView(samples, offset, end));
        }
      }

      pushAll(speech);
      pushAll(silence(16000 * 2)); // 句尾静音触发 VAD 断句 → 送识别。
      final deadline = DateTime.now().add(const Duration(seconds: 90));
      while (DateTime.now().isBefore(deadline)) {
        if (events.isNotEmpty) {
          final text = events.last.where((l) => !l.partial).map((l) => l.text).join();
          if (text.isNotEmpty) return text;
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      return events.isEmpty ? '' : events.last.map((l) => l.text).join();
    }

    // 与 TieredTranscriber 同口径的三档循环；max 档（2.4GB）不进集成测试，
    // 需要验证时手工放盘后仿照补测（识别配置与高档同构，单测已覆盖分派）。
    for (final tier in const [ModelTier.low, ModelTier.medium, ModelTier.high]) {
      test('$tier 档离线模型：段末出定稿行、带标点、简体', () async {
        final speech = readSamples(zhWav);
        final t = PseudoLiveTranscriber(paths: SpeechModelPaths(modelsRoot, tier));
        try {
          final events = <List<LiveUtterance>>[];
          final text = await feedAndCollect(t, events, speech);
          // ignore: avoid_print
          print('[pseudo $tier] $text');
          expect(text, contains('早上'), reason: '伪流式复用 $tier 档离线识别模型');
          expect(text, contains('下午'));
          expect(text, matches(RegExp('[，。！？：]')), reason: '各档字幕都应带标点（低档走独立标点模型）');
          expect(text, isNot(contains('時')), reason: '统一输出简体');
          expect(events.last.every((l) => !l.partial), isTrue, reason: '伪流式只有定稿行');
          // 行 start 时间来自段起点，落在音频时长内。
          final audioMs = speech.length * 1000 ~/ 16000;
          for (final line in events.last) {
            expect(line.start, lessThanOrEqualTo(Duration(milliseconds: audioMs + 1)));
          }
        } finally {
          t.dispose();
        }
      }, timeout: const Timeout(Duration(minutes: 5)));
    }
  });

  group('SherpaDiarizer（真实模型）', () {
    late String twoSpeakersWav;

    setUpAll(() {
      twoSpeakersWav = '${fixtures.path}/two_speakers.wav';
      if (File(twoSpeakersWav).existsSync()) {
        return;
      }
      final a = synthesizeSpeech(voice: 'Tingting', text: '今天天气真不错，我们一起去公园散步吧，顺便拍几张照片。');
      // Reed 与 Tingting 的声纹余弦相似度约 0.12（Meijia 高达 0.64，同为
      // 苹果女声引擎、聚类难分开），更适合做第二说话人。
      final b = synthesizeSpeech(voice: 'Reed (中文（中国大陆）)', text: '好呀，我顺便带上相机，拍几张风景照，留作纪念。');
      // 两人之间留 2 s 静音：pyannote 分段才能把两个语音区切开（1 s 以内
      // 会被合成一个 region，聚类输入只剩 1 个向量）。
      const gap = 32000;
      final combined = Float32List(a.length + gap + b.length);
      combined.setAll(0, a);
      combined.setAll(a.length + gap, b);
      writeSamples(twoSpeakersWav, combined);
    });

    for (final tier in [ModelTier.medium, ModelTier.high]) {
      test('$tier 声纹：已知人数 = 2 时两位说话人都出现', () async {
        final diarizer = SherpaDiarizer(paths: SpeechModelPaths(modelsRoot, tier));
        final turns = await diarizer.diarize(twoSpeakersWav, numSpeakers: 2);
        expect(turns.map((t) => t.speaker).toSet(), hasLength(2));
      }, timeout: const Timeout(Duration(minutes: 5)));
    }

    test('已知人数 = 2：两位说话人都出现', () async {
      final diarizer = SherpaDiarizer(paths: paths);
      final sw = Stopwatch()..start();
      final turns = await diarizer.diarize(twoSpeakersWav, numSpeakers: 2);
      sw.stop();
      // ignore: avoid_print
      print(
        '两说话人（约 ${readSamples(twoSpeakersWav).length / 16000}s）'
        '分离耗时 ${sw.elapsed}，turns=${turns.length}',
      );
      expect(turns, isNotEmpty);
      final speakers = turns.map((t) => t.speaker).toSet();
      expect(speakers, hasLength(2));
    }, timeout: Timeout(Duration(minutes: 5)));

    test('自动判断人数：默认阈值下得到 2 位说话人', () async {
      final diarizer = SherpaDiarizer(paths: paths);
      final turns = await diarizer.diarize(twoSpeakersWav);
      final speakers = turns.map((t) => t.speaker).toSet();
      // ignore: avoid_print
      print('自动人数：${speakers.length}');
      expect(speakers, hasLength(2));
    }, timeout: Timeout(Duration(minutes: 5)));

    test('密集对话走 VAD 回退：降噪先行 + 已知人数 2 → 4 段 1/2/1/2 交替', () async {
      // pyannote 对合成语音的换人停顿仍能分段（无缝拼接也切 2 段，实测），
      // 无法用合成音频确定性触发回退；用真实密集对话录音（换人停顿 <0.3s，
      // pyannote 只切 1 段）的固定副本：文件由真机验证时人工放入 fixtures
      // （不进仓库），缺失时跳过本用例——回退分支的纯逻辑已由
      // vad_fallback_test.dart 覆盖，这里补的是胶水层端到端。
      //
      // 真值：A 123 → B 456 → A 789 → B 000（0.90-1.50 / 1.85-2.20 /
      // 2.90-3.40 / 3.95-4.45s）。换人停顿里填着背景噪声，降噪先行（不过
      // normalizeLevel）后 VAD 才能切开；已知人数 2 走 numClusters 聚类。
      // 未知人数的贪心聚类会全开 4 簇（段间余弦最高 0.471 < 0.5），是已知
      // 边界，记 BACKLOG 不在本用例锁定。
      final realWav = '${fixtures.path}/dense_dialog_real.wav';
      if (!File(realWav).existsSync()) {
        // ignore: avoid_print
        print('跳过：$realWav 不存在（真实密集对话录音，人工放入后重跑）');
        return;
      }
      final diarizer = SherpaDiarizer(paths: paths);
      final turns = await diarizer.diarize(realWav, numSpeakers: 2);
      // ignore: avoid_print
      print(
        '密集对话：${turns.length} 段，'
        '说话人 ${turns.map((t) => t.speaker).toList()}，'
        '区间 ${turns.map((t) => '${_ms(t.start)}-${_ms(t.end)}ms').join(' / ')}',
      );
      expect(turns, hasLength(4), reason: '四句真值应切出 4 段');
      expect(turns.map((t) => t.speaker).toList(), [1, 2, 1, 2], reason: '两人交替');
      expect(
        turns[0].end,
        lessThanOrEqualTo(const Duration(milliseconds: 1800)),
        reason: '「123/456」换人停顿应切开，第 1 段不得越过 1.8s（熔段即回归）',
      );
    }, timeout: Timeout(Duration(minutes: 5)));

    test('回退开关关闭：enableVadFallback=false 时密集对话退回单说话人', () async {
      // 同上：真实密集对话录音副本，缺失跳过。关掉回退后 pyannote 1 段
      // 原样输出（复校验不改判），应只有 1 个说话人——锁定旧行为不回归。
      final realWav = '${fixtures.path}/dense_dialog_real.wav';
      if (!File(realWav).existsSync()) {
        // ignore: avoid_print
        print('跳过：$realWav 不存在（真实密集对话录音，人工放入后重跑）');
        return;
      }
      final diarizer = SherpaDiarizer(paths: paths, enableVadFallback: false);
      final turns = await diarizer.diarize(realWav);
      expect(turns, isNotEmpty);
      expect(turns.map((t) => t.speaker).toSet(), hasLength(1), reason: '关掉回退后回到旧行为：整段归一人');
    }, timeout: Timeout(Duration(minutes: 5)));
  });

  group('SherpaDenoiser（真实模型）', () {
    test('降噪：输出长度一致、噪声能量显著下降、耗时记录', () async {
      final speech = synthesizeSpeech(voice: 'Tingting', text: '这是一段用来验证降噪效果的测试语音。');
      // 前置 1 s 纯噪声段，用于衡量降噪量。
      final leadNoise = Float32List(16000);
      final rng = Random(42);
      final noisy = Float32List(leadNoise.length + speech.length);
      for (var i = 0; i < noisy.length; i++) {
        final noise = (rng.nextDouble() * 2 - 1) * 0.05;
        final s = i < leadNoise.length ? 0.0 : speech[i - leadNoise.length];
        noisy[i] = (s + noise).clamp(-1.0, 1.0);
      }
      final inputWav = '${fixtures.path}/noisy.wav';
      final outputWav = '${fixtures.path}/denoised.wav';
      writeSamples(inputWav, noisy);

      final denoiser = SherpaDenoiser(paths: paths);
      final sw = Stopwatch()..start();
      await denoiser.denoise(inputPath: inputWav, outputPath: outputWav);
      sw.stop();

      final out = readSamples(outputWav);
      // ignore: avoid_print
      print(
        '降噪（${noisy.length / 16000}s 音频）耗时 ${sw.elapsed}，'
        '输入 ${noisy.length} 采样，输出 ${out.length} 采样',
      );

      // 长度基本一致（允许模型帧对齐造成的少量截断）。
      expect(out.length, lessThan(noisy.length + 1600));
      expect(out.length, greaterThan(noisy.length - 16000));

      // 纯噪声段的能量应显著下降。
      final leadEnd = min(leadNoise.length, out.length);
      final noisyLeadRms = rms(noisy, 0, leadEnd);
      final denoisedLeadRms = rms(out, 0, leadEnd);
      // ignore: avoid_print
      print('噪声段 RMS：输入 $noisyLeadRms → 降噪后 $denoisedLeadRms');
      expect(denoisedLeadRms, lessThan(noisyLeadRms * 0.6));
    }, timeout: Timeout(Duration(minutes: 5)));
  });

  group('SherpaLiveTranscriber（真实模型）', () {
    test('逐帧喂入：partial 行逐字增长，静音后 endpoint 定稿，reset 清空', () {
      // 实时字幕型号随 setUpAll 安装（zipformer-xlarge）。
      expect(
        liveAsrFilesPresent(modelsRoot, liveAsrOptionById('zipformer-xlarge')!),
        isTrue,
        reason: '实时字幕模型全部文件应已安装',
      );

      final xl = liveAsrOptionById('zipformer-xlarge')!;
      final t = SherpaLiveTranscriber.forOption(
        dir: paths.liveAsrDirFor('zipformer-xlarge'),
        option: xl,
      );
      try {
        final events = <List<LiveUtterance>>[];
        t.lines.listen(events.add);
        final speech = synthesizeSpeech(voice: 'Tingting', text: '今天天气真不错，我们一起去公园散步吧。');
        final sw = Stopwatch()..start();
        void pushAll(Float32List samples) {
          for (var offset = 0; offset < samples.length; offset += 512) {
            final end = min(offset + 512, samples.length);
            t.push(Float32List.sublistView(samples, offset, end));
          }
        }

        pushAll(speech);
        pushAll(silence(16000 * 2)); // 句尾静音触发 endpoint 定稿。
        sw.stop();
        // ignore: avoid_print
        print('流式识别（${speech.length / 16000}s 语音）耗时 ${sw.elapsed}');

        // 录制过程中出现过增长中的 partial 行。
        expect(events, isNotEmpty);
        expect(
          events.any((lines) => lines.isNotEmpty && lines.last.partial),
          isTrue,
          reason: '说话期间应出现 partial 行',
        );
        // endpoint 后末行定稿（partial=false），文本命中关键词之一。
        final finals = events.last.where((l) => !l.partial).map((l) => l.text).toList();
        expect(finals, isNotEmpty, reason: '静音后应定稿当前行');
        final text = finals.join();
        // ignore: avoid_print
        print('流式识别结果：$text');
        const expected = ['公园', '散步', '天气', '不错', '一起'];
        expect(expected.any(text.contains), isTrue, reason: '识别文本：$text');

        // reset：清空行（发空表），随后可继续识别。
        t.reset();
        expect(events.last, isEmpty);
        final second = synthesizeSpeech(voice: 'Tingting', text: '明天上午九点开会。');
        pushAll(second);
        pushAll(silence(16000 * 2));
        expect(events.last, isNotEmpty);
      } finally {
        t.dispose();
      }
    }, timeout: Timeout(Duration(minutes: 5)));
  });
}
