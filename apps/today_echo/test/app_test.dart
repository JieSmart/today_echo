/// App 级集成测试：onboarding 门控、今日 → 片段详情跳转。
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/ui/demo/demo.dart';

import 'helpers.dart';

void main() {
  testWidgets('未完成引导 → 显示引导；完成后 → 主界面', (tester) async {
    setWindowSize(tester, const Size(1280, 900));
    final backend = DemoBackend();
    await pumpApp(tester, backend);
    expect(find.text('隐私说明'), findsWidgets);

    // 快速走完引导。
    await tester.tap(find.byKey(const Key('onboarding-next')).hitTestable().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('request-mic')).hitTestable().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-next')).hitTestable().first);
    await tester.pumpAndSettle();
    // 下载内容清单较长，开始/完成按钮可能要滚动后才能点到。
    await tapVisible(tester, find.byKey(const Key('model-start')));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(const Key('onboarding-finish')));
    await tester.pumpAndSettle();

    // 引导完成即开始监听（A0-2）：demo 300ms 后自动进入录音，胶囊与状态卡
    // 随之切到录制态。
    expect(find.text('录制中 · 实时转写'), findsWidgets);
    expect(find.text('录音中'), findsWidgets);
    // demo 录音机的周期定时器（电平/实时字幕）需显式 dispose，否则收尾
    // 触发「Timer 仍挂起」不变量失败。
    await backend.recorder.dispose();
    await tester.pump();
  });

  testWidgets('今日时间轴点击片段 → 展开文字稿', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(900, 1000));
    await pumpApp(tester, backend);

    // 点击时间轴第一个片段（09:00 开始、时长 3:12 的已转写片段）展开文字稿。
    await tester.tap(find.textContaining('09:00 – 09:03'));
    await tester.pumpAndSettle();
    expect(find.text('今天的站会先过一遍进展。'), findsOneWidget);
  });
}
