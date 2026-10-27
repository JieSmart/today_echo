/// echo_platform 的平台通道定义：channel 名与方法名常量。
///
/// Dart 侧、Swift 原生侧与测试共用这些常量，避免字符串散落各处。
library;

import 'package:flutter/services.dart';

/// echo_platform 原生插件的 MethodChannel。
const MethodChannel echoPlatformMethodChannel = MethodChannel('cn.jiedev.echo_platform');

/// 平台方法名常量。
abstract final class EchoPlatformMethods {
  /// 创建“阻止系统空闲休眠”断言，参数 `{reason: String}`。
  static const String acquireSleepAssertion = 'acquireSleepAssertion';

  /// 释放当前持有的休眠断言（未持有时为无操作）。
  static const String releaseSleepAssertion = 'releaseSleepAssertion';

  /// 查询原生侧是否持有休眠断言，返回 bool。
  static const String isSleepAssertionActive = 'isSleepAssertionActive';

  /// 设置开机自启动，参数 `{enable: bool}`。
  static const String setLaunchAtLogin = 'setLaunchAtLogin';

  /// 查询开机自启动是否已启用，返回 bool。
  static const String isLaunchAtLogin = 'isLaunchAtLogin';

  /// 设置 Dock 图标可见性，参数 `{visible: bool}`。
  ///
  /// false = `.accessory`（无 Dock 图标与应用菜单栏，仅状态栏托盘），
  /// true = `.regular`（常规应用形态）。
  static const String setDockVisible = 'setDockVisible';

  /// 为路径创建安全作用域 bookmark，参数 `{path: String}`，返回 base64
  /// String（失败返回 nil，不抛 FlutterError）。
  static const String saveSecurityBookmark = 'saveSecurityBookmark';

  /// 解析安全作用域 bookmark 并开始访问（进程存活期内不 stop），参数
  /// `{bookmark: String(base64)}`，返回解析出的路径 String（失败返回 nil）。
  static const String resolveSecurityBookmark = 'resolveSecurityBookmark';
}
