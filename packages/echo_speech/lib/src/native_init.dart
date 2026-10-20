/// sherpa-onnx 原生绑定（FFI）的初始化辅助。
///
/// sherpa-onnx 要求「使用它的每个 isolate」各自调用一次 `initBindings()`。
/// 本文件提供按 isolate 记忆的幂等入口，并处理两种环境差异：
///
/// - Flutter App（iOS/macOS/Android）：原生库由平台插件链接进进程，
///   `initBindings()` 无参即可工作；
/// - `flutter test`（flutter_tester）与纯 Dart CLI：进程内没有符号或
///   无法自动解析路径，需要显式传入 pub cache 中的库路径。可用环境变量
///   `SHERPA_ONNX_PATH` 覆盖（值为包含
///   `sherpa_onnx_macos/sherpa-onnx.xcframework/...` 之前的那级目录，
///   即 `sherpa_onnx_macos-<版本>/macos`）。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart' show echoLog;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

bool _initialized = false;

/// 初始化当前 isolate 的 sherpa-onnx 绑定（幂等）。
void ensureSherpaBindings() {
  if (_initialized) {
    return;
  }
  try {
    sherpa.initBindings();
    _initialized = true;
    return;
  } catch (_) {
    // flutter_tester / 部分 CLI 场景：进程内查不到符号，走显式路径回退。
  }
  final path = resolveFallbackLibPath();
  if (path == null) {
    throw StateError(
      '无法定位 sherpa-onnx 原生库。请设置环境变量 SHERPA_ONNX_PATH 指向 '
      'sherpa_onnx 平台包目录（如 ~/.pub-cache/hosted/pub.dev/'
      'sherpa_onnx_macos-<版本>/macos）。',
    );
  }
  sherpa.initBindings(path);
  _initialized = true;
  // 自动解析失败才走到这里：生产环境出现即说明打包布局有异，值得留痕。
  echoLog('语音', 'sherpa 原生绑定经回退路径加载（自动解析失败）');
}

/// 在自动解析失败时定位原生库所在目录；找不到返回 null。
String? resolveFallbackLibPath() {
  final override = Platform.environment['SHERPA_ONNX_PATH'];
  if (override != null && Directory(override).existsSync()) {
    return override;
  }
  final home = Platform.environment['HOME'];
  if (home == null) {
    return null;
  }
  final hosted = Directory('$home/.pub-cache/hosted/pub.dev');
  if (!hosted.existsSync()) {
    return null;
  }
  final candidates =
      hosted
          .listSync()
          .whereType<Directory>()
          .where((d) => d.path.split(Platform.pathSeparator).last.startsWith('sherpa_onnx_macos-'))
          .toList()
        ..sort();
  if (candidates.isEmpty) {
    return null;
  }
  // 取最后一个匹配项（按名字排序即最高版本）。
  return '${candidates.last.path}/macos';
}
