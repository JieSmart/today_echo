/// 崩溃报告存储契约：文件实现放 echo_data，App 只依赖本接口。
library;

import '../crash/crash_report.dart';

abstract interface class CrashReportStore {
  /// 落盘一条报告（实现必须自行再做一次脱敏）。
  Future<void> save(CrashReport report);

  /// 按发生时间升序读取全部可解析报告（坏文件跳过）。
  Future<List<CrashReport>> loadAll();

  /// 最早一条未展示的报告；没有则 null。
  Future<CrashReport?> oldestPending();

  /// 标记为已展示（之后不再弹）。
  Future<void> markDisplayed(String id);
}
