/// 录音引擎的实时字幕装配分派测试：resolveLiveTranscriber 按选用型号分派
/// 伪流式（offline-pseudo，复用已装档位离线识别模型）与常规流式型号两个分支，
/// 以及「型号未知 / 文件不齐 / 档位未装 / 构造失败 → 纯录制」的降级语义。
/// 构造器注入 fake，不依赖原生库与真实模型文件（常规型号的「文件齐全」用
/// 稀疏文件按清单字节数凑出）。
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:today_echo/services/recording_engine.dart';

final class FakeLive implements LiveTranscriber {
  @override
  Stream<List<LiveUtterance>> get lines => const Stream.empty();

  @override
  void push(Float32List frame) {}

  @override
  void reset() {}

  @override
  void dispose() {}
}

/// 按清单字节数建稀疏文件（macOS APFS 上 truncate 不占实际磁盘内容）。
Future<void> createSparse(String path, int bytes) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  final raf = await file.open(mode: FileMode.write);
  await raf.truncate(bytes);
  await raf.close();
}

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('echo_live_asr');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  group('resolveLiveTranscriber：伪流式 offline-pseudo', () {
    test('档位已装：构造伪流式转写器，透传档位路径与术语表', () {
      SpeechModelPaths? receivedPaths;
      List<String>? receivedGlossary;
      final fake = FakeLive();
      final live = resolveLiveTranscriber(
        modelRoot: root.path,
        optionId: kPseudoLiveAsrOptionId,
        installedTier: ModelTier.high,
        glossary: const ['Flutter', '晋中'],
        buildPseudo: (paths, glossary) {
          receivedPaths = paths;
          receivedGlossary = glossary;
          return fake;
        },
      );
      expect(live, same(fake));
      expect(receivedPaths!.root, root.path);
      expect(receivedPaths!.tier, ModelTier.high);
      expect(receivedPaths!.asrDir, p.join(root.path, 'asr/qwen3-asr'));
      expect(receivedGlossary, ['Flutter', '晋中']);
    });

    test('识别档位未装：纯录制，不构造伪流式转写器', () {
      var called = false;
      final live = resolveLiveTranscriber(
        modelRoot: root.path,
        optionId: kPseudoLiveAsrOptionId,
        installedTier: null,
        buildPseudo: (_, _) {
          called = true;
          return FakeLive();
        },
      );
      expect(live, isNull, reason: '没有已装档位就没有可复用的离线识别模型');
      expect(called, isFalse);
    });

    test('构造失败（模型加载错误）：降级纯录制并上报错误', () {
      final errors = <Object>[];
      final live = resolveLiveTranscriber(
        modelRoot: root.path,
        optionId: kPseudoLiveAsrOptionId,
        installedTier: ModelTier.medium,
        buildPseudo: (_, _) => throw StateError('识别模型加载失败'),
        onError: (error, _) => errors.add(error),
      );
      expect(live, isNull, reason: '伪流式构造失败不阻塞录音');
      expect(errors, hasLength(1));
    });
  });

  group('resolveLiveTranscriber：常规流式型号', () {
    test('文件齐全：构造流式转写器，拿到型号定义与模型目录', () async {
      final option = liveAsrOptionById('paraformer')!;
      for (final f in option.files) {
        await createSparse(p.join(root.path, f.path), f.bytes);
      }
      LiveAsrOptionDef? receivedOption;
      String? receivedDir;
      final fake = FakeLive();
      final live = resolveLiveTranscriber(
        modelRoot: root.path,
        optionId: 'paraformer',
        installedTier: null, // 常规型号不看档位。
        buildSherpa: (option, dir) {
          receivedOption = option;
          receivedDir = dir;
          return fake;
        },
      );
      expect(live, same(fake));
      expect(receivedOption!.id, 'paraformer');
      expect(receivedDir, p.join(root.path, 'asr/streaming-paraformer'));
    });

    test('文件缺失：纯录制', () async {
      var called = false;
      final live = resolveLiveTranscriber(
        modelRoot: root.path,
        optionId: 'paraformer',
        installedTier: ModelTier.medium,
        buildSherpa: (_, _) {
          called = true;
          return FakeLive();
        },
      );
      expect(live, isNull);
      expect(called, isFalse);
    });
  });

  group('resolveLiveTranscriber：降级路径', () {
    test('未选用 / 模型根缺失 / 型号未知 → 纯录制', () {
      expect(
        resolveLiveTranscriber(modelRoot: root.path, optionId: null, installedTier: null),
        isNull,
      );
      expect(
        resolveLiveTranscriber(modelRoot: null, optionId: 'paraformer', installedTier: null),
        isNull,
      );
      var called = false;
      expect(
        resolveLiveTranscriber(
          modelRoot: root.path,
          optionId: 'gone-in-new-version',
          installedTier: null,
          buildSherpa: (_, _) {
            called = true;
            return FakeLive();
          },
        ),
        isNull,
      );
      expect(called, isFalse);
    });

    test('档位名解析：未知名返回 null', () {
      expect(tierFromName('max'), ModelTier.max);
      expect(tierFromName('medium'), ModelTier.medium);
      expect(tierFromName('no-such-tier'), isNull);
      expect(tierFromName(null), isNull);
    });
  });
}
