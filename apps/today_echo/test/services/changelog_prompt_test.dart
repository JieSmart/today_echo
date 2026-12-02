/// 版本更新说明弹窗测试：版本去重、拉取失败重试、空 notes 落标记、
/// 引导未完成不弹、引导完成后补一次检查。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/widgets/changelog_prompt.dart';
import 'package:today_echo/ui/widgets/crash_report_prompt.dart';

import '../helpers.dart';

final class _FakeUpdateChecker implements UpdateChecker {
  _FakeUpdateChecker({this.release, this.error});

  ReleaseInfo? release;
  Object? error;
  int calls = 0;
  String? lastVersion;

  @override
  Future<UpdateCheckResult> check({
    required String currentVersion,
    required UpdatePlatform platform,
    String? androidAbi,
  }) async => UpdateCheckResult.upToDate(currentVersion: currentVersion);

  @override
  Future<ReleaseInfo?> releaseForVersion(String version) async {
    calls++;
    lastVersion = version;
    final error = this.error;
    if (error != null) throw error;
    return release;
  }
}

ReleaseInfo _release(String notes) => ReleaseInfo(
  tagName: 'v0.4.0-alpha.2',
  version: '0.4.0-alpha.2',
  notes: notes,
  publishedAt: DateTime(2026, 12, 1),
  prerelease: true,
  assets: const [],
);

const _notes = '''
### 本次更新

#### 新增
- 首次启动展示版本更新说明
- **支持** [GitHub Release](https://github.com/JieSmart/today_echo/releases) 正文

#### 修复
- 修复若干问题
''';

Future<void> _pumpHost(WidgetTester tester, DemoBackend backend) async {
  setWindowSize(tester, const Size(700, 900));
  await pumpPage(tester, const ChangelogPromptHost(child: SizedBox()), backend.overrides);
}

void main() {
  testWidgets('没有记录 → 拉取当前版本 notes 并弹窗，关闭后写入已见版本', (tester) async {
    final checker = _FakeUpdateChecker(release: _release(_notes));
    final backend = await onboardedBackend(updateChecker: checker);

    await _pumpHost(tester, backend);

    expect(checker.calls, 1);
    expect(checker.lastVersion, '0.4.0-alpha.2');
    expect(find.text('版本更新'), findsOneWidget);
    expect(find.textContaining('已更新到 v0.4.0-alpha.2'), findsOneWidget);
    // 解析后的标题/列表项：不把 Markdown 记号原样糊在界面上。
    expect(find.text('本次更新'), findsOneWidget);
    expect(find.text('新增'), findsOneWidget);
    expect(find.text('首次启动展示版本更新说明'), findsOneWidget);
    expect(
      find.text('支持 GitHub Release (https://github.com/JieSmart/today_echo/releases) 正文'),
      findsOneWidget,
    );
    expect(find.textContaining('**'), findsNothing);

    await tester.tap(find.byKey(const Key('changelog-dismiss')));
    await tester.pumpAndSettle();

    expect(find.text('版本更新'), findsNothing);
    expect(await backend.localState.readChangelogSeenVersion(), '0.4.0-alpha.2');
  });

  testWidgets('弹窗只显示「本次更新」段，不带安装说明和数据目录', (tester) async {
    const notes = '''
### 本次更新

#### 修复
- 修复更新说明弹窗混入安装步骤的问题

### Android（二选一）
- 从 GitHub Releases 下载 APK，允许未知来源安装

### macOS
- 下载 DMG 后拖入「应用程序」文件夹

### 数据目录
- ~/Library/Application Support/today_echo
''';
    final checker = _FakeUpdateChecker(release: _release(notes));
    final backend = await onboardedBackend(updateChecker: checker);

    await _pumpHost(tester, backend);

    expect(find.text('本次更新'), findsOneWidget);
    expect(find.text('修复'), findsOneWidget);
    expect(find.text('修复更新说明弹窗混入安装步骤的问题'), findsOneWidget);
    expect(find.textContaining('Android（二选一）'), findsNothing);
    expect(find.textContaining('macOS'), findsNothing);
    expect(find.textContaining('数据目录'), findsNothing);
    expect(find.textContaining('未知来源'), findsNothing);
  });

  testWidgets('已见版本等于当前版本 → 不请求、不弹窗', (tester) async {
    final checker = _FakeUpdateChecker(release: _release(_notes));
    final backend = await onboardedBackend(updateChecker: checker);
    await backend.localState.writeChangelogSeenVersion('0.4.0-alpha.2');

    await _pumpHost(tester, backend);

    expect(checker.calls, 0);
    expect(find.text('版本更新'), findsNothing);
  });

  testWidgets('release 不存在或 notes 为空 → 不弹窗但写入已见版本', (tester) async {
    final checker = _FakeUpdateChecker(release: _release('   '));
    final backend = await onboardedBackend(updateChecker: checker);

    await _pumpHost(tester, backend);

    expect(checker.calls, 1);
    expect(find.text('版本更新'), findsNothing);
    expect(await backend.localState.readChangelogSeenVersion(), '0.4.0-alpha.2');
  });

  testWidgets('release 不存在（404 → null）→ 不弹窗但写入已见版本', (tester) async {
    final checker = _FakeUpdateChecker();
    final backend = await onboardedBackend(updateChecker: checker);

    await _pumpHost(tester, backend);

    expect(checker.calls, 1);
    expect(find.text('版本更新'), findsNothing);
    expect(await backend.localState.readChangelogSeenVersion(), '0.4.0-alpha.2');
  });

  testWidgets('拉取抛错 → 不弹窗、不写已见版本（下次启动重试）', (tester) async {
    final checker = _FakeUpdateChecker(error: const UpdateException('无法连接 GitHub'));
    final backend = await onboardedBackend(updateChecker: checker);

    await _pumpHost(tester, backend);

    expect(checker.calls, 1);
    expect(find.text('版本更新'), findsNothing);
    expect(await backend.localState.readChangelogSeenVersion(), isNull);
  });

  testWidgets('崩溃提示优先：先弹崩溃，关掉后才弹更新说明，不叠两个', (tester) async {
    final checker = _FakeUpdateChecker(release: _release(_notes));
    final backend = await onboardedBackend(updateChecker: checker);
    await backend.crashStore.save(
      CrashReport(
        id: '20261201-101010-ab12',
        occurredAt: DateTime(2026, 12, 1, 10, 10),
        appVersion: '0.4.0-alpha.2',
        appBuild: '8',
        platform: 'macOS',
        osVersion: 'Version 14.0',
        errorType: 'StateError',
        message: '测试崩溃',
        stack: '#0 main',
      ),
    );

    setWindowSize(tester, const Size(700, 900));
    await pumpPage(
      tester,
      const CrashReportPromptHost(child: ChangelogPromptHost(child: SizedBox())),
      backend.overrides,
    );

    expect(find.text('上次使用中出错了'), findsOneWidget);
    expect(find.text('版本更新'), findsNothing);
    expect(checker.calls, 0);

    await tester.tap(find.byKey(const Key('crash-dismiss')));
    await tester.pumpAndSettle();

    expect(find.text('上次使用中出错了'), findsNothing);
    expect(checker.calls, 1);
    expect(find.text('版本更新'), findsOneWidget);
  });

  testWidgets('引导未完成 → 不检查；完成后补一次检查并弹窗', (tester) async {
    final checker = _FakeUpdateChecker(release: _release(_notes));
    final settings = DemoSettingsRepository(const AppSettings());
    final backend = DemoBackend(settingsRepository: settings, updateChecker: checker);

    await _pumpHost(tester, backend);

    expect(checker.calls, 0);
    expect(find.text('版本更新'), findsNothing);

    settings.put(const AppSettings(onboardingDone: true));
    await tester.pumpAndSettle();

    expect(checker.calls, 1);
    expect(find.text('版本更新'), findsOneWidget);
  });

  testWidgets('同一数据根第二次启动不再请求/弹窗', (tester) async {
    final checker = _FakeUpdateChecker(release: _release(_notes));
    final backend = await onboardedBackend(updateChecker: checker);

    await _pumpHost(tester, backend);
    expect(checker.calls, 1);
    expect(find.text('版本更新'), findsOneWidget);

    await tester.tap(find.byKey(const Key('changelog-dismiss')));
    await tester.pumpAndSettle();
    expect(checker.calls, 1);

    // 模拟第二次启动：卸掉 host，再用同一个 backend / 同一个本地配置表
    // 重新挂载。不要在这里关闭 SQLite/配置存储——仍存活的旧 host 可能
    // 持有句柄，close 会等不到；跨进程持久化由 AppLocalState 单测覆盖。
    await tester.pumpWidget(const SizedBox());
    await _pumpHost(tester, backend);

    expect(checker.calls, 1);
    expect(find.text('版本更新'), findsNothing);
  });
}
