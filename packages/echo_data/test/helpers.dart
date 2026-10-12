/// 测试共享工具：内存数据库与领域对象的快速构造。
library;

import 'package:drift/native.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';

/// 打开一块全新的内存数据库（每块相互独立）。
EchoDatabase openTestDb() => EchoDatabase(NativeDatabase.memory());

/// 构造一个录音片段（[status] / [error] 可选）。
Recording makeRecording(
  String id,
  DateTime startedAt, {
  Duration duration = const Duration(minutes: 1),
  ProcessingStatus status = ProcessingStatus.recorded,
  String? error,
  String? denoisedPath,
}) => Recording(
  id: id,
  startedAt: startedAt,
  duration: duration,
  rawPath: '/tmp/$id.raw.wav',
  denoisedPath: denoisedPath,
  status: status,
  error: error,
);
