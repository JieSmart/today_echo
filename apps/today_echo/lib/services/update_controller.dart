/// 更新流程的状态与动作：检查 → 下载 → 安装。
///
/// 状态只活在内存（不写 AppSettings），避免每次检查触发全局设置流重建。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart' hide Notifier;
import 'package:echo_update/echo_update.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ui/providers/providers.dart';

/// 更新流程状态。
sealed class UpdateState {
  const UpdateState();
}

/// 尚未检查。
final class UpdateIdle extends UpdateState {
  const UpdateIdle();
}

/// 检查中。
final class UpdateChecking extends UpdateState {
  const UpdateChecking();
}

/// 已是最新版本。
final class UpdateUpToDate extends UpdateState {
  const UpdateUpToDate();
}

/// 发现新版本，等待用户下载。
final class UpdateAvailable extends UpdateState {
  const UpdateAvailable(this.result);

  final UpdateCheckResult result;
}

/// 下载中。
final class UpdateDownloading extends UpdateState {
  const UpdateDownloading(this.result, {required this.received, required this.total});

  final UpdateCheckResult result;
  final int received;

  /// 资产总字节数；0 表示发布方未提供。
  final int total;

  /// 0..1；总大小未知时为 null。
  double? get progress => total > 0 ? (received / total).clamp(0.0, 1.0) : null;
}

/// 安装包已下载完成，等待安装。
final class UpdateReady extends UpdateState {
  const UpdateReady(this.result, this.filePath);

  final UpdateCheckResult result;
  final String filePath;
}

/// 检查/下载/安装失败。
final class UpdateFailed extends UpdateState {
  const UpdateFailed(this.message);

  final String message;
}

final class UpdateController extends Notifier<UpdateState> {
  @override
  UpdateState build() => const UpdateIdle();

  /// 检查更新；[silent] 时失败不改变状态（启动静默检查用）。
  Future<void> check({bool silent = false}) async {
    if (state is UpdateChecking || state is UpdateDownloading) return;
    final watch = Stopwatch()..start();
    EchoLog.info(
      EchoTag.update,
      '检查更新${silent ? '（静默）' : ''}：当前 ${ref.read(appVersionProvider).display}',
    );
    state = const UpdateChecking();
    try {
      final info = ref.read(appVersionProvider);
      final result = await ref
          .read(updateCheckerProvider)
          .check(
            currentVersion: info.version,
            platform: info.platform,
            androidAbi: info.androidAbi,
          );
      state = switch (result.availability) {
        UpdateAvailability.upToDate => const UpdateUpToDate(),
        UpdateAvailability.available => UpdateAvailable(result),
      };
      switch (result.availability) {
        case UpdateAvailability.upToDate:
          EchoLog.debug(EchoTag.update, '已是最新版本（${watch.elapsedMilliseconds}ms）');
        case UpdateAvailability.available:
          EchoLog.info(
            EchoTag.update,
            '发现新版本 ${result.latest?.version ?? '未知'}（${watch.elapsedMilliseconds}ms）',
          );
      }
    } on UpdateException catch (e) {
      if (silent) {
        EchoLog.warning(EchoTag.update, '静默检查更新失败：${e.message}');
      } else {
        EchoLog.error(EchoTag.update, '检查更新失败：${e.message}', e);
      }
      state = silent ? const UpdateIdle() : UpdateFailed(e.message);
    } catch (e, stackTrace) {
      EchoLog.error(EchoTag.update, '检查更新异常（${e.runtimeType}）', e, stackTrace);
      state = silent ? const UpdateIdle() : UpdateFailed('检查更新失败：$e');
    }
  }

  /// 下载当前可用更新的安装包。
  Future<void> download() async {
    final current = state;
    if (current is! UpdateAvailable) return;
    final result = current.result;
    final asset = result.asset;
    if (asset == null) return;
    final watch = Stopwatch()..start();
    final fileName = asset.name.split('/').last;
    EchoLog.info(EchoTag.update, '开始下载安装包（${asset.name}，${asset.size} 字节）');
    try {
      final dir = await ref.read(updateInstallerProvider).downloadDirectory();
      final savePath = '${dir.path}/$fileName';
      state = UpdateDownloading(result, received: 0, total: asset.size);
      await for (final received
          in ref
              .read(updateDownloaderProvider)
              .download(url: asset.url.toString(), savePath: savePath)) {
        state = UpdateDownloading(result, received: received, total: asset.size);
      }
      // GitHub 的 size 是发布方给出的资产字节数；截断/不完整下载若直接
      // 交给安装器，Android 会报「解析包失败」、macOS 会挂载失败。下载
      // 流正常结束不代表文件完整，必须按实际落盘大小再核一次。
      final actualSize = await File(savePath).length();
      if (asset.size > 0 && actualSize != asset.size) {
        EchoLog.warning(EchoTag.update, '安装包大小不符：应为 ${asset.size} 字节，实际 $actualSize 字节，丢弃并允许重试');
        await _discardBadPackage(savePath);
        state = UpdateFailed('下载的安装包大小不符（应为 ${asset.size} 字节，实际 $actualSize 字节），请重试');
        return;
      }
      EchoLog.info(EchoTag.update, '安装包下载完成（$actualSize 字节，${watch.elapsedMilliseconds}ms）');
      state = UpdateReady(result, savePath);
    } on UpdateDownloadCancelled {
      EchoLog.warning(EchoTag.update, '安装包下载已取消（${watch.elapsedMilliseconds}ms）');
      state = UpdateAvailable(result);
    } catch (error, stackTrace) {
      final detail = error is FileSystemException
          ? (error.osError?.message ?? '文件系统错误')
          : error.runtimeType.toString();
      EchoLog.error(
        EchoTag.update,
        '下载安装包失败（$detail，${watch.elapsedMilliseconds}ms）',
        null,
        stackTrace,
      );
      state = UpdateFailed('下载安装包失败：$error');
    }
  }

  /// 取消下载（已下载部分保留，可续传）。
  void cancelDownload() {
    EchoLog.info(EchoTag.update, '用户取消下载更新包');
    ref.read(updateDownloaderProvider).cancel();
  }

  /// 打开已下载的安装包（Android 系统安装器 / macOS 打开 dmg）。
  Future<void> install() async {
    final current = state;
    if (current is! UpdateReady) return;
    EchoLog.info(EchoTag.update, '打开下载好的安装包');
    try {
      await ref.read(updateInstallerProvider).install(current.filePath);
      EchoLog.info(EchoTag.update, '已请求系统打开安装包');
    } catch (error, stackTrace) {
      final detail = error is FileSystemException
          ? (error.osError?.message ?? '文件系统错误')
          : error.runtimeType.toString();
      EchoLog.error(EchoTag.update, '打开安装包失败（$detail）', null, stackTrace);
      state = UpdateFailed('打开安装包失败：$error');
    }
  }

  /// 下载/安装失败后回到可重试状态。
  void reset() {
    if (state is UpdateFailed || state is UpdateReady) {
      EchoLog.debug(EchoTag.update, '更新流程状态重置为未检查');
      state = const UpdateIdle();
    }
  }
}

/// 删掉大小不符的坏包；清理失败不覆盖「请重试」的主错误。
Future<void> _discardBadPackage(String filePath) async {
  try {
    final file = File(filePath);
    if (await file.exists()) await file.delete();
    EchoLog.debug(EchoTag.update, '已删除大小不符的安装包');
  } on FileSystemException catch (error) {
    // 保留坏包不影响重试：下次下载会覆盖（或按 Range 续传后再次校验）。
    EchoLog.warning(EchoTag.update, '删除坏安装包失败（${error.osError?.message ?? '未知原因'}）');
  }
}

final updateControllerProvider = NotifierProvider<UpdateController, UpdateState>(
  UpdateController.new,
);
