/// 日志政策静态检查：生产代码不绕开 EchoLog，原生不再引入系统日志 API。
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Dart 生产代码不直接 print / debugPrint（echo_logging 内部例外）', () {
    final roots = <Directory>[
      Directory('lib'),
      Directory('../../packages/echo_core/lib'),
      Directory('../../packages/echo_audio/lib'),
      Directory('../../packages/echo_data/lib'),
      Directory('../../packages/echo_platform/lib'),
      Directory('../../packages/echo_speech/lib'),
      Directory('../../packages/echo_summary/lib'),
      Directory('../../packages/echo_update/lib'),
    ];
    final pattern = RegExp(r'(?<![A-Za-z0-9_])(?:print|debugPrint)\s*\(');
    final offenders = <String>[];
    for (final root in roots) {
      if (!root.existsSync()) continue;
      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        if (entity.path.contains('echo_logging')) continue;
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          final trimmed = line.trimLeft();
          if (trimmed.startsWith('//') || trimmed.startsWith('*') || trimmed.startsWith('/*')) {
            continue;
          }
          if (pattern.hasMatch(line)) {
            offenders.add('${entity.path}:${i + 1}: ${line.trim()}');
          }
        }
      }
    }
    expect(offenders, isEmpty, reason: '日志必须走 EchoLog');
  });

  test('原生不再使用 os.Logger / NSLog / android.util.Log（生成文件除外）', () {
    final roots = <Directory>[Directory('macos/Runner'), Directory('android/app/src/main/kotlin')];
    final pattern = RegExp(r'(os\.Logger|NSLog\s*\(|android\.util\.Log)');
    final offenders = <String>[];
    for (final root in roots) {
      if (!root.existsSync()) continue;
      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File) continue;
        if (!entity.path.endsWith('.swift') && !entity.path.endsWith('.kt')) {
          continue;
        }
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          final trimmed = line.trimLeft();
          if (trimmed.startsWith('//') || trimmed.startsWith('*') || trimmed.startsWith('/*')) {
            continue;
          }
          if (pattern.hasMatch(line)) {
            offenders.add('${entity.path}:${i + 1}: ${line.trim()}');
          }
        }
      }
    }
    expect(offenders, isEmpty, reason: '原生日志只经 NativeLogBridge 转发');
  });
}
