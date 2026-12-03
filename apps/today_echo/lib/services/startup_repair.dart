/// 启动修复：处理异常退出在 raw/ 下遗留的 WAV 文件。
///
/// - 对 raw/ 下（按日期子目录组织）的全部 WAV 调 [repairWav] 回填 RIFF/data
///   头（对正常收尾的文件是幂等修复）；
/// - 数据库没有对应记录的文件（服务 isolate 只写文件不落库、或崩溃于落库前），
///   从文件名（片段 id，格式 YYYYMMDD-HHMMSS-mmm）解析开始时间、从 WAV 头的
///   data 块大小计算时长，补录一条 status=recorded 的片段；
/// - 数据库有记录但状态为 recorded 的（崩溃于流水线处理前），保留原记录不动
///   （时长以写盘器记下的为准）。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:echo_audio/echo_audio.dart';
import 'package:echo_core/echo_core.dart';

/// 一条从遗留文件补录的片段信息（纯数据，便于测试）。
final class OrphanRecording {
  const OrphanRecording({
    required this.path,
    required this.recordingId,
    required this.startedAt,
    required this.duration,
  });

  /// WAV 文件绝对路径。
  final String path;

  /// 由文件名得到的片段 id。
  final String recordingId;

  /// 由 id 解析的片段开始时间（本地时区）。
  final DateTime startedAt;

  /// 由 data 块字节数换算的时长。
  final Duration duration;
}

/// 由片段 id（YYYYMMDD-HHMMSS-mmm）解析开始时间；格式不符时返回 null。
DateTime? startedAtFromId(String id) {
  final m = RegExp(r'^(\d{4})(\d{2})(\d{2})-(\d{2})(\d{2})(\d{2})-(\d{3})$').firstMatch(id);
  if (m == null) {
    return null;
  }
  return DateTime(
    int.parse(m.group(1)!),
    int.parse(m.group(2)!),
    int.parse(m.group(3)!),
    int.parse(m.group(4)!),
    int.parse(m.group(5)!),
    int.parse(m.group(6)!),
    int.parse(m.group(7)!),
  );
}

/// 由 PCM16 单声道 WAV 头中的 data 块大小计算时长（16 kHz：2 字节一采样）。
Duration durationFromDataBytes(int dataBytes) {
  final samples = dataBytes ~/ 2;
  return Duration(microseconds: samples * Duration.microsecondsPerSecond ~/ kEchoSampleRate);
}

/// 在 WAV 文件头中扫描 data 块并返回其大小；找不到（未修复的残缺文件）返回 null。
///
/// [header] 至少为文件的前若干 KB；RIFF 块按 2 字节对齐逐个跳过。
int? wavDataChunkSize(Uint8List header) {
  final view = ByteData.sublistView(header);
  if (header.length < 12) {
    return null;
  }
  if (view.getUint32(0, Endian.big) != 0x52494646 /* RIFF */ ||
      view.getUint32(8, Endian.big) != 0x57415645 /* WAVE */ ) {
    return null;
  }
  var pos = 12;
  while (pos + 8 <= header.length) {
    final id = view.getUint32(pos, Endian.big);
    final size = view.getUint32(pos + 4, Endian.little);
    if (id == 0x64617461 /* data */ ) {
      return size;
    }
    pos += 8 + size + (size & 1);
  }
  return null;
}

/// 启动修复执行器。
final class StartupRepairer {
  /// [rawDir] 为数据根目录下的 raw 目录；[headerProbeBytes] 为读文件头的大小
  /// （data 块通常都在最前面；头里找不到时退化为按剩余文件大小估算）。
  ///
  /// [minAge] 为「文件已停止写入」的判定年龄：Android 前台服务 isolate 边录边
  /// 写盘，主 isolate 对账时必须跳过仍在写的片段（装配层传 2 秒）；
  /// 启动修复默认 0（桌面端进程刚起，不存在并发写入）。
  StartupRepairer({
    required this.recordings,
    required this._rawDir,
    this.onInfo,
    this.minAge = Duration.zero,
  });

  final RecordingRepository recordings;
  final Directory _rawDir;

  /// 观测修复过程的日志（不参与逻辑）。
  final void Function(String message)? onInfo;

  /// 只补录「最近没有写入」的文件（mtime 早于 now - minAge）。
  final Duration minAge;

  /// 每个数据块读头时的探测字节数。
  static const headerProbeBytes = 64 * 1024;

  /// 执行修复，返回补录的片段数。
  Future<int> repair() async {
    final watch = Stopwatch()..start();
    final knownIds = <String>{};
    for (final recording in await recordings.all()) {
      knownIds.add(recording.id);
    }
    EchoLog.verbose(
      EchoTag.startup,
      '启动修复扫描（已有片段 ${knownIds.length} 条、跳过最近 ${minAge.inSeconds}s 内写入的文件）',
    );

    final wavs = <File>[];
    if (await _rawDir.exists()) {
      await for (final entity in _rawDir.list(recursive: true, followLinks: false)) {
        if (entity is File && entity.path.toLowerCase().endsWith('.wav')) {
          wavs.add(entity);
        }
      }
    }
    EchoLog.debug(EchoTag.startup, '启动修复发现 ${wavs.length} 个 WAV 文件');

    final cutoff = DateTime.now().subtract(minAge);
    var repaired = 0;
    var skipped = 0;
    for (final file in wavs) {
      final name = file.uri.pathSegments.last;
      try {
        // 正在写入的片段（服务 isolate 仍在录）：本轮跳过，下次对账再补。
        if ((await file.lastModified()).isAfter(cutoff)) {
          skipped++;
          continue;
        }
        await repairWav(file.path);
      } catch (error) {
        EchoLog.warning(EchoTag.startup, '修复 WAV 头失败，跳过补录（$name，${error.runtimeType}）');
        skipped++;
        continue;
      }
      final id = name.replaceFirst(RegExp(r'\.wav$', caseSensitive: false), '');
      if (knownIds.contains(id)) {
        skipped++;
        continue;
      }
      final startedAt = startedAtFromId(id);
      if (startedAt == null) {
        EchoLog.warning(EchoTag.startup, '无法从文件名解析片段 id，跳过补录（$name）');
        skipped++;
        continue;
      }
      final dataBytes = await _readDataBytes(file);
      if (dataBytes == null) {
        EchoLog.warning(EchoTag.startup, '无法确定 data 块大小，跳过补录（$name）');
        skipped++;
        continue;
      }
      await recordings.upsert(
        Recording(
          id: id,
          startedAt: startedAt,
          duration: durationFromDataBytes(dataBytes),
          rawPath: file.path,
        ),
      );
      repaired++;
    }
    EchoLog.info(
      EchoTag.startup,
      '启动修复完成：扫描 ${wavs.length} 个、补录 $repaired 条、跳过 $skipped 条'
      '（${watch.elapsedMilliseconds}ms）',
    );
    return repaired;
  }

  /// 读取文件头并解析 data 块大小；头内找不到时按文件长度减去头偏移估算。
  Future<int?> _readDataBytes(File file) async {
    final raf = await file.open();
    try {
      final probe = await raf.read(headerProbeBytes);
      final headerSize = wavDataChunkSize(probe);
      if (headerSize != null) {
        return headerSize;
      }
      // 残缺文件兜底：整个文件按「头开销最小 44 字节」粗略估算。
      final length = await file.length();
      return length > 44 ? length - 44 : null;
    } finally {
      await raf.close();
    }
  }
}
