/// 环境检查用的设备信息：系统版本与芯片、物理内存、模型目录所在卷的剩余空间。
///
/// 内存与系统信息来自 device_info_plus；剩余空间复用装配层已有的 [DiskSpace]
/// （macOS 用 `df`，Android 用 StatFs）。读取失败时返回 null，环境检查显示「未知」而不是报错。
library;

import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart';

final class PlatformDeviceProbe implements DeviceProbe {
  PlatformDeviceProbe({required this._diskSpace, DeviceInfoPlugin? info})
    : _info = info ?? DeviceInfoPlugin();

  final DiskSpace _diskSpace;
  final DeviceInfoPlugin _info;

  @override
  bool get isMobile => Platform.isAndroid || Platform.isIOS;

  @override
  Future<String> platformLabel() async {
    try {
      if (Platform.isMacOS) {
        final m = await _info.macOsInfo;
        final label = 'macOS ${m.majorVersion}.${m.minorVersion} · ${await _macChip() ?? m.model}';
        EchoLog.verbose(EchoTag.platform, '设备信息：$label');
        return label;
      }
      if (Platform.isAndroid) {
        final a = await _info.androidInfo;
        final label = 'Android ${a.version.release} · ${a.manufacturer} ${a.model}';
        EchoLog.verbose(EchoTag.platform, '设备信息：$label');
        return label;
      }
    } catch (error) {
      // 读不到时退回到 dart:io 的系统名。
      EchoLog.debug(EchoTag.platform, '读取设备信息失败，回落系统版本（${error.runtimeType}）');
    }
    EchoLog.verbose(EchoTag.platform, '设备信息：${Platform.operatingSystemVersion}');
    return Platform.operatingSystemVersion;
  }

  /// 芯片名，如「Apple M4 Pro」；沙盒内 sysctl 不可用时返回 null。
  Future<String?> _macChip() async {
    try {
      final r = await Process.run('sysctl', ['-n', 'machdep.cpu.brand_string']);
      final out = (r.stdout as String).trim();
      return r.exitCode == 0 && out.isNotEmpty ? out : null;
    } catch (error) {
      EchoLog.verbose(EchoTag.platform, '读取 macOS 芯片信息失败（${error.runtimeType}）');
      return null;
    }
  }

  @override
  Future<int?> totalMemoryBytes() async {
    try {
      if (Platform.isMacOS) {
        final bytes = (await _info.macOsInfo).memorySize;
        EchoLog.verbose(EchoTag.platform, '物理内存：$bytes 字节');
        return bytes;
      }
      if (Platform.isAndroid) {
        final bytes = (await _info.androidInfo).physicalRamSize * 1024 * 1024;
        EchoLog.verbose(EchoTag.platform, '物理内存：$bytes 字节');
        return bytes;
      }
    } catch (error) {
      EchoLog.debug(EchoTag.platform, '读取物理内存失败（${error.runtimeType}）');
      return null;
    }
    return null;
  }

  /// macOS 当前可用内存（free + inactive + speculative 页）。
  ///
  /// max 档转写前用它做内存闸门：可用内存低于阈值时降档，避免被系统
  /// SIGKILL。Android 暂无同等口径，返回 null（不触发降级）。
  Future<int?> availableMemoryBytes() async {
    if (!Platform.isMacOS) return null;
    try {
      final result = await Process.run('vm_stat', const []);
      if (result.exitCode != 0) return null;
      final text = result.stdout.toString();
      final pageSize = RegExp(r'page size of (\d+) bytes').firstMatch(text);
      final page = int.tryParse(pageSize?.group(1) ?? '');
      if (page == null) return null;
      var pages = 0;
      for (final key in ['Pages free', 'Pages inactive', 'Pages speculative']) {
        final match = RegExp('$key:\\s+(\\d+)\\.').firstMatch(text);
        pages += int.tryParse(match?.group(1) ?? '') ?? 0;
      }
      return pages * page;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<int?> freeDiskBytes(String path) async {
    try {
      final bytes = await _diskSpace.freeBytes(path);
      EchoLog.verbose(EchoTag.platform, '模型卷剩余空间：$bytes 字节');
      return bytes;
    } catch (error) {
      EchoLog.debug(EchoTag.platform, '读取模型卷剩余空间失败（${error.runtimeType}）');
      return null;
    }
  }
}
