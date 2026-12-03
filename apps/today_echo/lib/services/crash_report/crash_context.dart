/// 崩溃现场线索：最近一次页面与操作（能拿到就给，拿不到留空）。
///
/// 这是尽力而为的旁路信息，不参与任何业务判断；只在切换页面/打开设置等
/// 少量事件点写入，避免为了埋点污染主流程。
library;

import 'package:echo_core/echo_core.dart';

final class CrashContext {
  CrashContext._();

  static final CrashContext instance = CrashContext._();

  String? lastAction;
  String? recentPage;

  void recordAction(String action) {
    final trimmed = action.trim();
    if (trimmed.isNotEmpty) {
      lastAction = trimmed;
      EchoLog.verbose(EchoTag.diagnostics, '崩溃现场线索：操作「$trimmed」');
    }
  }

  void recordPage(String page) {
    final trimmed = page.trim();
    if (trimmed.isNotEmpty) {
      recentPage = trimmed;
      EchoLog.verbose(EchoTag.diagnostics, '崩溃现场线索：页面「$trimmed」');
    }
  }

  /// 测试收尾复位（生产只在进程启动时存在一份）。
  void reset() {
    lastAction = null;
    recentPage = null;
    EchoLog.verbose(EchoTag.diagnostics, '崩溃现场线索已复位');
  }
}
