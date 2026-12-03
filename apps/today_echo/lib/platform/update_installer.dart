/// 更新包安装器：Android 触发系统安装器（FileProvider），macOS 打开 dmg 交给
/// 用户手动拖入「应用程序」。
///
/// 平台的现实约束（见 docs/CONTRIBUTING.md「版本检查」备注）：
/// - Android split APK 的 versionCode 带 ABI 偏移，下载时已按设备 ABI 选包；
/// - macOS 应用是沙盒 + ad-hoc 签名，不能自动替换 /Applications 里的 app，
///   只能打开 dmg 由用户完成最后一步。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// 打开安装包的系统进程 runner（macOS 用 `open`）；测试注入假实现。
typedef UpdateProcessRunner = Future<ProcessResult> Function(
  String executable,
  List<String> arguments,
);

Future<ProcessResult> _runUpdateProcess(String executable, List<String> arguments) =>
    Process.run(executable, arguments);

/// 安装前确认安装包存在、是普通文件且可读；返回的异常信息可直接展示。
Future<void> _ensureInstallerFile(String filePath) async {
  final type = await FileSystemEntity.type(filePath);
  if (type == FileSystemEntityType.notFound) {
    EchoLog.warning(EchoTag.update, '安装包不存在（${filePath.split('/').last}）');
    throw StateError('安装包不存在：$filePath');
  }
  if (type != FileSystemEntityType.file) {
    EchoLog.warning(EchoTag.update, '安装包不是普通文件（${filePath.split('/').last}）');
    throw StateError('安装包不是普通文件：$filePath');
  }
  try {
    final handle = await File(filePath).open();
    await handle.close();
  } on FileSystemException catch (e) {
    final detail = e.osError?.message ?? e.message;
    EchoLog.warning(EchoTag.update, '安装包不可读（$detail）');
    throw StateError('安装包不可读（$detail）：$filePath');
  }
}

/// 平台安装器契约。
abstract interface class UpdateInstaller {
  /// 安装包落盘目录（下载前调用；目录不存在时创建）。
  Future<Directory> downloadDirectory();

  /// 安装/打开 [filePath]。
  Future<void> install(String filePath);

  /// 是否已允许安装未知来源应用（仅 Android 有实际意义；其他平台恒 true）。
  Future<bool> canInstall();

  /// 跳到「安装未知来源应用」系统设置（仅 Android 有实际意义）。
  Future<void> openInstallPermissionSettings();
}

/// 按当前平台创建安装器。
UpdateInstaller createUpdateInstaller() {
  EchoLog.debug(EchoTag.update, '创建更新安装器（${Platform.operatingSystem}）');
  if (Platform.isAndroid) return const AndroidUpdateInstaller();
  return const MacosUpdateInstaller();
}

/// Android：安装包落应用缓存目录，经 MainActivity 的 app 通道触发系统安装器。
final class AndroidUpdateInstaller implements UpdateInstaller {
  const AndroidUpdateInstaller([
    this._channel = const MethodChannel('cn.jiedev.today_echo/platform'),
  ]);

  final MethodChannel _channel;

  @override
  Future<Directory> downloadDirectory() async {
    // cacheDir/updates：与 AndroidManifest 的 FileProvider cache-path 对齐；
    // 缓存目录可被系统回收，恰合已安装后的残留包。
    final base = await getTemporaryDirectory();
    final dir = Directory('${base.path}/updates');
    await dir.create(recursive: true);
    EchoLog.debug(EchoTag.update, 'Android 更新包下载目录已就绪（cache/updates）');
    return dir;
  }

  @override
  Future<void> install(String filePath) async {
    EchoLog.info(EchoTag.update, 'Android 触发系统安装器（${filePath.split('/').last}）');
    try {
      await _ensureInstallerFile(filePath);
      await _channel.invokeMethod<void>('installApk', <String, Object?>{'path': filePath});
      EchoLog.debug(EchoTag.update, '已把安装包交给系统安装器');
    } catch (error) {
      EchoLog.error(EchoTag.update, 'Android 打开安装包失败（${error.runtimeType}）');
      rethrow;
    }
  }

  @override
  Future<bool> canInstall() async {
    final allowed = await _channel.invokeMethod<bool>('canInstallPackages') ?? true;
    EchoLog.verbose(EchoTag.update, '是否允许安装未知来源应用：$allowed');
    return allowed;
  }

  @override
  Future<void> openInstallPermissionSettings() {
    EchoLog.info(EchoTag.update, '跳转 Android「安装未知来源应用」设置');
    return _channel.invokeMethod<void>('openUnknownSourcesSettings');
  }
}

/// macOS：安装包落应用支持目录（沙盒容器内），用系统默认方式打开 dmg。
final class MacosUpdateInstaller implements UpdateInstaller {
  const MacosUpdateInstaller({UpdateProcessRunner? runProcess})
    : _runProcess = runProcess ?? _runUpdateProcess;

  final UpdateProcessRunner _runProcess;

  @override
  Future<Directory> downloadDirectory() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/updates');
    await dir.create(recursive: true);
    EchoLog.debug(EchoTag.update, 'macOS 更新包下载目录已就绪（Application Support/updates）');
    return dir;
  }

  @override
  Future<void> install(String filePath) async {
    EchoLog.info(EchoTag.update, 'macOS 打开 dmg（${filePath.split('/').last}）');
    await _ensureInstallerFile(filePath);
    // `open` 返回 0 只代表 LaunchServices 接受（挂载 dmg），不是安装完成；
    // 用户仍需把 app 拖入「应用程序」。
    final ProcessResult result;
    try {
      result = await _runProcess('/usr/bin/open', <String>[filePath]);
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.update, '启动 open 打开安装包失败', error, stackTrace);
      throw StateError('无法启动 open 打开安装包：$error');
    }
    if (result.exitCode != 0) {
      final detail = '${result.stderr}'.trim();
      EchoLog.warning(EchoTag.update, 'open 打开安装包失败（exit ${result.exitCode}）');
      throw StateError(
        '无法打开安装包（open exit ${result.exitCode}'
        '${detail.isEmpty ? '' : '：$detail'}）',
      );
    }
    EchoLog.debug(EchoTag.update, '已请求系统打开 dmg（open exit 0）');
  }

  @override
  Future<bool> canInstall() async {
    EchoLog.verbose(EchoTag.update, 'macOS 无未知来源限制，视为可安装');
    return true;
  }

  @override
  Future<void> openInstallPermissionSettings() async {
    EchoLog.verbose(EchoTag.update, 'macOS 无需安装权限设置页');
  }
}
