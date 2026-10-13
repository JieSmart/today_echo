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
        return 'macOS ${m.majorVersion}.${m.minorVersion} · ${await _macChip() ?? m.model}';
      }
      if (Platform.isAndroid) {
        final a = await _info.androidInfo;
        return 'Android ${a.version.release} · ${a.manufacturer} ${a.model}';
      }
    } catch (_) {
      // 读不到时退回到 dart:io 的系统名。
    }
    return Platform.operatingSystemVersion;
  }

  /// 芯片名，如「Apple M4 Pro」；沙盒内 sysctl 不可用时返回 null。
  Future<String?> _macChip() async {
    try {
      final r = await Process.run('sysctl', ['-n', 'machdep.cpu.brand_string']);
      final out = (r.stdout as String).trim();
      return r.exitCode == 0 && out.isNotEmpty ? out : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<int?> totalMemoryBytes() async {
    try {
      if (Platform.isMacOS) return (await _info.macOsInfo).memorySize;
      if (Platform.isAndroid) return (await _info.androidInfo).physicalRamSize * 1024 * 1024;
    } catch (_) {
      return null;
    }
    return null;
  }

  @override
  Future<int?> freeDiskBytes(String path) async {
    try {
      return await _diskSpace.freeBytes(path);
    } catch (_) {
      return null;
    }
  }
}
