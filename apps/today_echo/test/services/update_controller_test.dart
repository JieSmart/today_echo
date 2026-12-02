/// UpdateController 下载/安装链路测试：下载完成后按 asset.size 核对实际
/// 落盘大小，坏包删除且回到可重试失败态；安装器错误由 controller 转成
/// UpdateFailed。下载器/安装器只替换外部边界，状态与文件副作用都走真实逻辑。
library;

import 'dart:async';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_update/echo_update.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/platform/update_installer.dart';
import 'package:today_echo/services/app_version.dart';
import 'package:today_echo/services/update_controller.dart';
import 'package:today_echo/ui/providers/providers.dart';

final class _FakeChecker implements UpdateChecker {
  _FakeChecker(this.result);

  final UpdateCheckResult result;

  @override
  Future<UpdateCheckResult> check({
    required String currentVersion,
    required UpdatePlatform platform,
    String? androidAbi,
  }) async => result;

  @override
  Future<ReleaseInfo?> releaseForVersion(String version) async => null;
}

/// 把指定字节写入 savePath，并按「累计接收字节数」发一次进度。
final class _WritingDownloader implements UpdateDownloader {
  _WritingDownloader({required this.bytes, this.writeOnlyBytes});

  final List<int> bytes;

  /// 只写前 N 字节，模拟流正常结束但文件被截断。
  final int? writeOnlyBytes;

  @override
  Stream<int> download({required String url, required String savePath}) async* {
    final file = File(savePath);
    await file.parent.create(recursive: true);
    final payload = writeOnlyBytes == null ? bytes : bytes.sublist(0, writeOnlyBytes);
    await file.writeAsBytes(payload, flush: true);
    yield payload.length;
  }

  @override
  void cancel() {}
}

final class _TempInstaller implements UpdateInstaller {
  _TempInstaller(this.directory, {this.installDelegate});

  final Directory directory;

  /// 安装动作可委托给真的平台安装器（下载目录仍用临时目录，避免
  /// path_provider 的平台通道依赖）。
  final UpdateInstaller? installDelegate;

  @override
  Future<Directory> downloadDirectory() async => directory;

  @override
  Future<void> install(String filePath) async {
    final delegate = installDelegate;
    if (delegate != null) return delegate.install(filePath);
  }

  @override
  Future<bool> canInstall() async => installDelegate?.canInstall() ?? true;

  @override
  Future<void> openInstallPermissionSettings() async {
    await installDelegate?.openInstallPermissionSettings();
  }
}

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('update_controller_test');
  });

  tearDown(() async {
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  UpdateCheckResult available({required int size, String name = 'today_echo-macos.dmg'}) {
    return UpdateCheckResult.available(
      currentVersion: '0.4.0',
      latest: ReleaseInfo(
        tagName: 'v0.4.1',
        version: '0.4.1',
        notes: '',
        publishedAt: DateTime(2026, 1, 1),
        prerelease: false,
        assets: [ReleaseAsset(name: name, url: Uri.parse('https://example.com/$name'), size: size)],
      ),
      asset: ReleaseAsset(name: name, url: Uri.parse('https://example.com/$name'), size: size),
    );
  }

  ProviderContainer makeContainer({
    required UpdateCheckResult result,
    required UpdateDownloader downloader,
    required UpdateInstaller installer,
  }) {
    final container = ProviderContainer(
      overrides: <Override>[
        appVersionProvider.overrideWithValue(
          const AppVersionInfo(version: '0.4.0', buildNumber: '9', platform: UpdatePlatform.macOS),
        ),
        updateCheckerProvider.overrideWithValue(_FakeChecker(result)),
        updateDownloaderProvider.overrideWithValue(downloader),
        updateInstallerProvider.overrideWithValue(installer),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<UpdateController> prepareDownload(
    ProviderContainer container, {
    List<UpdateState>? states,
  }) async {
    if (states != null) {
      container.listen<UpdateState>(
        updateControllerProvider,
        (_, next) => states.add(next),
        fireImmediately: true,
      );
    }
    final controller = container.read(updateControllerProvider.notifier);
    await controller.check();
    expect(container.read(updateControllerProvider), isA<UpdateAvailable>());
    await controller.download();
    return controller;
  }

  final payload = List<int>.generate(64, (i) => i);

  test('下载大小与 asset.size 一致 → UpdateReady，文件完整保留', () async {
    final downloader = _WritingDownloader(bytes: payload);
    final installer = _TempInstaller(temp);
    final container = makeContainer(
      result: available(size: payload.length),
      downloader: downloader,
      installer: installer,
    );
    final states = <UpdateState>[];

    await prepareDownload(container, states: states);

    final state = container.read(updateControllerProvider);
    expect(state, isA<UpdateReady>());
    final ready = state as UpdateReady;
    expect(ready.filePath, '${temp.path}/today_echo-macos.dmg');
    expect(File(ready.filePath).readAsBytesSync(), payload);
    expect(states.whereType<UpdateDownloading>(), isNotEmpty);
  });

  test('实际文件小于 asset.size（截断）→ UpdateFailed，坏包被删除', () async {
    final downloader = _WritingDownloader(bytes: payload, writeOnlyBytes: 32);
    final installer = _TempInstaller(temp);
    final container = makeContainer(
      result: available(size: payload.length),
      downloader: downloader,
      installer: installer,
    );

    await prepareDownload(container);

    final state = container.read(updateControllerProvider);
    expect(state, isA<UpdateFailed>());
    final message = (state as UpdateFailed).message;
    expect(message, contains('大小不符'));
    expect(message, contains('应为 ${payload.length} 字节，实际 32 字节'));
    expect(message, contains('请重试'));
    expect(File('${temp.path}/today_echo-macos.dmg').existsSync(), isFalse);
  });

  test('实际文件大于 asset.size（大小不符）→ UpdateFailed，坏包被删除', () async {
    final downloader = _WritingDownloader(bytes: [...payload, 99, 100]);
    final installer = _TempInstaller(temp);
    final container = makeContainer(
      result: available(size: payload.length),
      downloader: downloader,
      installer: installer,
    );

    await prepareDownload(container);

    final state = container.read(updateControllerProvider);
    expect(state, isA<UpdateFailed>());
    expect((state as UpdateFailed).message, contains('实际 66 字节'));
    expect(File('${temp.path}/today_echo-macos.dmg').existsSync(), isFalse);
  });

  test('asset.size 为 0（发布方未提供）→ 不阻断，进入 UpdateReady', () async {
    final downloader = _WritingDownloader(bytes: payload);
    final installer = _TempInstaller(temp);
    final container = makeContainer(
      result: available(size: 0),
      downloader: downloader,
      installer: installer,
    );

    await prepareDownload(container);

    expect(container.read(updateControllerProvider), isA<UpdateReady>());
    expect(File('${temp.path}/today_echo-macos.dmg').lengthSync(), payload.length);
  });

  test('大小不符后 reset → 回到 UpdateIdle，可重新检查下载', () async {
    final downloader = _WritingDownloader(bytes: payload, writeOnlyBytes: 1);
    final installer = _TempInstaller(temp);
    final container = makeContainer(
      result: available(size: payload.length),
      downloader: downloader,
      installer: installer,
    );

    await prepareDownload(container);
    final controller = container.read(updateControllerProvider.notifier);
    expect(container.read(updateControllerProvider), isA<UpdateFailed>());

    controller.reset();

    expect(container.read(updateControllerProvider), isA<UpdateIdle>());
    expect(File('${temp.path}/today_echo-macos.dmg').existsSync(), isFalse);
  });

  test('安装器非 0 退出由 controller 转成 UpdateFailed，已下载文件不误删', () async {
    final downloader = _WritingDownloader(bytes: payload);
    // 用真的 macOS 安装器，仅把 open 进程换掉：文件校验、错误包装都走被测逻辑。
    final installer = _TempInstaller(
      temp,
      installDelegate: MacosUpdateInstaller(
        runProcess: (_, _) async => ProcessResult(1, 4, '', 'mount failed'),
      ),
    );
    final container = makeContainer(
      result: available(size: payload.length),
      downloader: downloader,
      installer: installer,
    );

    final controller = await prepareDownload(container);
    final ready = container.read(updateControllerProvider) as UpdateReady;
    expect(File(ready.filePath).existsSync(), isTrue);

    await controller.install();

    final state = container.read(updateControllerProvider);
    expect(state, isA<UpdateFailed>());
    expect((state as UpdateFailed).message, contains('打开安装包失败'));
    expect(state.message, contains('open exit 4'));
    expect(state.message, contains('mount failed'));
    expect(File(ready.filePath).existsSync(), isTrue);
  });

  test('安装器文件已被移走由 controller 转成 UpdateFailed', () async {
    final downloader = _WritingDownloader(bytes: payload);
    final installer = _TempInstaller(
      temp,
      installDelegate: MacosUpdateInstaller(
        runProcess: (_, _) async => ProcessResult(1, 0, '', ''),
      ),
    );
    final container = makeContainer(
      result: available(size: payload.length),
      downloader: downloader,
      installer: installer,
    );

    final controller = await prepareDownload(container);
    final ready = container.read(updateControllerProvider) as UpdateReady;
    await File(ready.filePath).delete();

    await controller.install();

    final state = container.read(updateControllerProvider);
    expect(state, isA<UpdateFailed>());
    expect((state as UpdateFailed).message, contains('安装包不存在'));
  });
}
