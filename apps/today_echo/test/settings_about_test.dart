/// 设置「关于」分组与启动静默检查更新的测试。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/settings/settings_page.dart';

import 'helpers.dart';

final class _FakeChecker implements UpdateChecker {
  _FakeChecker({this.result, this.error});

  final UpdateCheckResult? result;
  final UpdateException? error;
  int calls = 0;

  @override
  Future<UpdateCheckResult> check({
    required String currentVersion,
    required UpdatePlatform platform,
    String? androidAbi,
  }) async {
    calls++;
    final error = this.error;
    if (error != null) throw error;
    return result!;
  }

  @override
  Future<ReleaseInfo?> releaseForVersion(String version) async => null;
}

void main() {
  testWidgets('关于分组展示版本与检查按钮，检查后显示已是最新', (tester) async {
    final checker = _FakeChecker(
      result: UpdateCheckResult.upToDate(currentVersion: '0.4.0-alpha.2'),
    );
    final backend = DemoBackend(updateChecker: checker);
    setWindowSize(tester, const Size(600, 6000));
    await pumpPage(tester, const SettingsPage(), backend.overrides);

    // DemoBackend 注入的版本号为 0.4.0-alpha.2 (8)。
    expect(find.text('0.4.0-alpha.2 (8)'), findsOneWidget);
    // 5 类目结构：类目标题「关于」+ 其下分组标题「关于」各一处。
    expect(find.byKey(const Key('settings-group-about')), findsOneWidget);
    expect(find.text('关于'), findsNWidgets(2));

    await tester.tap(find.byKey(const Key('about-check-update')));
    await tester.pumpAndSettle();

    expect(checker.calls, 1);
    expect(find.text('已是最新版本'), findsOneWidget);
  });

  testWidgets('检查失败显示错误与重试按钮', (tester) async {
    final checker = _FakeChecker(error: const UpdateException('无法连接 GitHub，请检查网络或代理'));
    final backend = DemoBackend(updateChecker: checker);
    setWindowSize(tester, const Size(600, 6000));
    await pumpPage(tester, const SettingsPage(), backend.overrides);

    await tester.tap(find.byKey(const Key('about-check-update')));
    await tester.pumpAndSettle();

    expect(find.text('无法连接 GitHub，请检查网络或代理'), findsOneWidget);
    expect(find.byKey(const Key('about-retry')), findsOneWidget);
  });

  testWidgets('发现新版本时显示下载按钮（含平台资产）', (tester) async {
    final checker = _FakeChecker(result: _availableResult());
    final backend = DemoBackend(updateChecker: checker);
    setWindowSize(tester, const Size(600, 6000));
    await pumpPage(tester, const SettingsPage(), backend.overrides);

    await tester.tap(find.byKey(const Key('about-check-update')));
    await tester.pumpAndSettle();

    expect(find.text('发现新版本 v0.4.0-alpha.3'), findsOneWidget);
    expect(find.byKey(const Key('about-download')), findsOneWidget);
  });

  testWidgets('启动后静默检查一次（完整 App 壳）', (tester) async {
    final checker = _FakeChecker(
      result: UpdateCheckResult.upToDate(currentVersion: '0.4.0-alpha.2'),
    );
    final backend = await onboardedBackend(updateChecker: checker);
    await pumpApp(tester, backend);

    expect(checker.calls, 1);
  });

  testWidgets('关于分组展示 GitHub 地址，点击交给系统浏览器打开', (tester) async {
    final backend = DemoBackend();
    setWindowSize(tester, const Size(600, 6000));
    await pumpPage(tester, const SettingsPage(), backend.overrides);

    expect(find.text('github.com/${AppIdentity.githubRepository}'), findsOneWidget);
    await tester.tap(find.byKey(const Key('about-github')));
    await tester.pumpAndSettle();

    expect(backend.urlOpener.opened, [AppIdentity.githubUrl]);
  });
}

UpdateCheckResult _availableResult() {
  final asset = ReleaseAsset(
    name: 'today_echo-0.4.0-alpha.3-macos.dmg',
    url: Uri.parse('https://example.com/today_echo-0.4.0-alpha.3-macos.dmg'),
    size: 1024,
  );
  return UpdateCheckResult.available(
    currentVersion: '0.4.0-alpha.2',
    latest: ReleaseInfo(
      tagName: 'v0.4.0-alpha.3',
      version: '0.4.0-alpha.3',
      notes: '',
      publishedAt: DateTime(2026, 12, 1),
      prerelease: true,
      assets: [asset],
    ),
    asset: asset,
  );
}
