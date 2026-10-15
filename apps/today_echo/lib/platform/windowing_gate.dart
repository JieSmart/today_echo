/// windowing 运行时可用性判定：把「实验特性是否开」集中到一个文件，
/// 避免 `flutter/src/widgets/_window.dart`（私有、@internal、会破坏性变更）
/// 的 import 扩散到业务文件。
///
/// 判定依据：`isWindowingEnabled` 是编译期常量（flutter config
/// --enable-windowing + main channel 时由 flutter_tools 注入
/// FLUTTER_ENABLED_FEATURE_FLAGS dart-define）。stable 渠道构建它恒为
/// false——此时整个 app 必须走 runApp 路径（macOS 壳也仍是模板主窗）。
///
/// 注意：本仓库生产 SDK 是 stable 3.47.7（windowing 不可用），只有装了
/// main channel SDK（如 /tmp/flutter_main_2026）构建时此开关才为 true。
/// main 与 stable 的壳互不兼容：windowing 壳删了模板主窗，用 stable
/// 构建会得到一个没有窗口的空 app。构建脚本按 SDK 自动分流（见
/// docs/CONTRIBUTING.md 的 windowing 备注）。
// ignore_for_file: invalid_use_of_internal_member, implementation_imports
library;

import 'package:flutter/src/foundation/_features.dart';

/// 当前构建是否启用了官方实验性 windowing API。
bool get isWindowingRuntimeAvailable => isWindowingEnabled;
