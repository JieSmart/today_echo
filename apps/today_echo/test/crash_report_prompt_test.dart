import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:today_echo/services/crash_report/crash_report_service.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/providers/providers.dart';
import 'package:today_echo/ui/widgets/crash_report_prompt.dart';

import 'helpers.dart';

final class _FakeSubmitter implements CrashReportSubmitter {
  _FakeSubmitter({this.result});

  final CrashSubmissionResult? result;
  int calls = 0;
  CrashReport? last;

  @override
  Future<CrashSubmissionResult> submit(CrashReport report) async {
    calls++;
    last = report;
    return result ??
        CrashSubmissionResult.manual(
          manualUrl: Uri.parse('https://github.com/owner/repo/issues/new'),
          copied: true,
          opened: true,
        );
  }
}

CrashReport _report() => CrashReport(
  id: '20261201-101010-ab12',
  occurredAt: DateTime(2026, 12, 1, 10, 10),
  appVersion: '0.4.0-alpha.2',
  appBuild: '8',
  platform: 'macOS',
  osVersion: 'Version 14.0',
  errorType: 'StateError',
  message: '测试崩溃：数据加载失败',
  stack: '#0 main',
);

List<Override> _overrides(DemoCrashReportStore store, CrashReportSubmitter submitter) => [
  crashReportStoreProvider.overrideWithValue(store),
  crashReportSubmitterProvider.overrideWithValue(submitter),
];

void main() {
  testWidgets('启动检查到 pending 时弹框；点「不用了」后标记已展示且重启不再弹', (tester) async {
    final store = DemoCrashReportStore();
    await store.save(_report());
    final submitter = _FakeSubmitter();

    setWindowSize(tester, const Size(700, 900));
    await pumpPage(
      tester,
      const CrashReportPromptHost(child: SizedBox()),
      _overrides(store, submitter),
    );

    expect(find.text('上次使用中出错了'), findsOneWidget);
    expect(find.textContaining('测试崩溃：数据加载失败'), findsOneWidget);
    expect(find.text('0.4.0-alpha.2 (8)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('crash-dismiss')));
    await tester.pumpAndSettle();
    expect(submitter.calls, 0);
    expect(await store.oldestPending(), isNull);

    // 模拟重启：同一份 store 再挂一次启动检查，不应再弹。
    await tester.pumpWidget(const SizedBox());
    await pumpPage(
      tester,
      const CrashReportPromptHost(key: Key('restart'), child: SizedBox()),
      _overrides(store, submitter),
    );
    expect(find.text('上次使用中出错了'), findsNothing);
  });

  testWidgets('报告已带 aiExplanation 时弹窗直接展示 AI 原因与隐私说明', (tester) async {
    final store = DemoCrashReportStore();
    await store.save(_report().copyWith(aiExplanation: '结论：测试原因\n依据：日志正常\n影响：不影响数据\n你可以：重启试试'));
    final submitter = _FakeSubmitter();

    setWindowSize(tester, const Size(700, 900));
    await pumpPage(
      tester,
      const CrashReportPromptHost(child: SizedBox()),
      _overrides(store, submitter),
    );

    expect(find.text('AI 推测的原因'), findsOneWidget);
    expect(find.textContaining('结论：测试原因'), findsOneWidget);
    expect(find.textContaining('脱敏后的错误与最近日志'), findsOneWidget);
  });

  testWidgets('两个动作按钮高度一致，统一为 48', (tester) async {
    final store = DemoCrashReportStore();
    await store.save(_report());

    setWindowSize(tester, const Size(700, 900));
    await pumpPage(
      tester,
      const CrashReportPromptHost(child: SizedBox()),
      _overrides(store, _FakeSubmitter()),
    );

    final dismissHeight = tester.getSize(find.byKey(const Key('crash-dismiss'))).height;
    final reportHeight = tester.getSize(find.byKey(const Key('crash-report'))).height;

    expect(dismissHeight, closeTo(48, 1));
    expect(reportHeight, closeTo(48, 1));
    expect(dismissHeight, reportHeight);
  });

  testWidgets('点「上报」调用提交器，成功后显示已提交；同样只弹一次', (tester) async {
    final store = DemoCrashReportStore();
    await store.save(_report());
    final submitter = _FakeSubmitter(
      result: CrashSubmissionResult.issueCreated(
        Uri.parse('https://github.com/owner/repo/issues/42'),
      ),
    );

    setWindowSize(tester, const Size(700, 900));
    await pumpPage(
      tester,
      const CrashReportPromptHost(child: SizedBox()),
      _overrides(store, submitter),
    );

    await tester.tap(find.byKey(const Key('crash-report')));
    await tester.pumpAndSettle();

    expect(submitter.calls, 1);
    expect(await store.oldestPending(), isNull);
    expect(find.text('已提交'), findsOneWidget);
    expect(find.text('https://github.com/owner/repo/issues/42'), findsOneWidget);

    await tester.tap(find.byKey(const Key('crash-result-ok')));
    await tester.pumpAndSettle();
    expect(find.text('已提交'), findsNothing);
  });

  testWidgets('详情可展开/收起，堆栈只在展开后出现', (tester) async {
    final store = DemoCrashReportStore();
    await store.save(_report());
    setWindowSize(tester, const Size(700, 900));
    await pumpPage(
      tester,
      const CrashReportPromptHost(child: SizedBox()),
      _overrides(store, _FakeSubmitter()),
    );

    expect(find.textContaining('#0 main'), findsNothing);
    await tester.tap(find.byKey(const Key('crash-details-toggle')));
    await tester.pumpAndSettle();
    expect(find.textContaining('#0 main'), findsOneWidget);
    await tester.tap(find.byKey(const Key('crash-details-toggle')));
    await tester.pumpAndSettle();
    expect(find.textContaining('#0 main'), findsNothing);
  });

  testWidgets('上报链路意外抛错：仍到「没能完成上报」降级提示，不静默', (tester) async {
    final store = DemoCrashReportStore();
    await store.save(_report());
    final submitter = _ThrowingSubmitter();

    setWindowSize(tester, const Size(700, 900));
    await pumpPage(
      tester,
      const CrashReportPromptHost(child: SizedBox()),
      _overrides(store, submitter),
    );

    await tester.tap(find.byKey(const Key('crash-report')));
    await tester.pumpAndSettle();

    expect(submitter.calls, 1);
    expect(find.text('没能完成上报'), findsOneWidget);
    expect(find.byKey(const Key('crash-result-ok')), findsOneWidget);
    await tester.tap(find.byKey(const Key('crash-result-ok')));
    await tester.pumpAndSettle();
    expect(find.text('没能完成上报'), findsNothing);
  });
}

final class _ThrowingSubmitter implements CrashReportSubmitter {
  int calls = 0;

  @override
  Future<CrashSubmissionResult> submit(CrashReport report) async {
    calls++;
    throw StateError('archive builder crashed');
  }
}
