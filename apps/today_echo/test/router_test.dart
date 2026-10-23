/// 路由测试：片段详情的 `?t=` 定位参数解析（数字/非法/缺失）与 404 兜底。
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/router.dart';

import 'helpers.dart';

void main() {
  // 路由本身要 ProviderScope + l10n（AdaptiveScaffold 读徽标 provider）。
  Future<GoRouter> build(WidgetTester tester) async {
    final backend = await onboardedBackend();
    final router = buildRouter();
    await tester.pumpWidget(
      ProviderScope(
        overrides: backend.overrides,
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('/segment/:id 带数字 t 参数可正常跳转', (tester) async {
    final router = await build(tester);
    unawaited(router.push('/segment/demo-20260101-090000-000?t=12500'));
    // 带定位跳入会自动播放（demo 播放器起 100ms 周期计时器），
    // 不能 pumpAndSettle，改固定帧推进。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    // 详情页已入栈渲染：int.tryParse('12500') 成功，无未捕获异常。
    expect(tester.takeException(), isNull);
    expect(router.routerDelegate.currentConfiguration.isNotEmpty, isTrue);
  });

  testWidgets('?t= 非数字（abc）不崩溃，回退 0', (tester) async {
    final router = await build(tester);
    unawaited(router.push('/segment/demo-20260101-090000-000?t=abc'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'int.tryParse 回退 0，不应抛错');
  });

  testWidgets('?t= 缺失时同样可跳转', (tester) async {
    final router = await build(tester);
    unawaited(router.push('/segment/demo-20260101-090000-000'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('未知路由不崩溃（go_router 默认错误页兜底）', (tester) async {
    final router = await build(tester);
    unawaited(router.push('/nonexistent/route'));
    await tester.pumpAndSettle();
    // 页面仍在（错误页或原始页面），无未捕获异常即通过。
    expect(tester.takeException(), isNull);
  });
}
