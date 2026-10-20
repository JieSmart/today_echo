/// SplitRow（行式条目左右两簇）的布局行为测试：放得下同行、放不下折行右对齐、
/// 大字号窄宽不溢出。设置页与「下载内容」清单共用。
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/ui/widgets/split_row.dart';

Widget _host(Widget child, {double width = 400, double textScale = 1.0}) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: width,
        child: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: child,
        ),
      ),
    ),
  ),
);

const _leadKey = Key('lead');
const _trailKey = Key('trail');

void main() {
  testWidgets('放得下：左簇贴左、右簇贴右，同一行垂直居中', (tester) async {
    await tester.pumpWidget(
      _host(
        SplitRow(
          leading: const Text('静音停止时长', key: _leadKey),
          trailing: const SizedBox(key: _trailKey, width: 60, height: 40),
        ),
      ),
    );

    final leading = tester.getRect(find.byKey(_leadKey));
    final trailing = tester.getRect(find.byKey(_trailKey));
    // 容器在 400 宽里居中，左边 = (800-400)/2 = 200。
    expect(leading.left, closeTo(200, 0.5));
    expect(trailing.right, closeTo(600, 0.5));
    // 同一行：两簇纵向区间有重叠。
    expect(leading.top < trailing.bottom && trailing.top < leading.bottom, isTrue);
  });

  testWidgets('放不下：右簇换到下一行并保持右对齐，左簇留在首行', (tester) async {
    await tester.pumpWidget(
      _host(
        SplitRow(
          leading: const SizedBox(key: _leadKey, width: 300, height: 20),
          trailing: const SizedBox(key: _trailKey, width: 200, height: 20),
          spacing: 14,
          runSpacing: 10,
        ),
        width: 340,
      ),
    );

    final leading = tester.getRect(find.byKey(_leadKey));
    final trailing = tester.getRect(find.byKey(_trailKey));
    expect(trailing.top, closeTo(leading.bottom + 10, 0.5));
    expect(leading.left, closeTo(230, 0.5));
    expect(trailing.right, closeTo(570, 0.5));
  });

  testWidgets('行宽跟随父级：左右铺满，不缩成内容宽', (tester) async {
    await tester.pumpWidget(
      _host(
        SplitRow(
          leading: const SizedBox(key: _leadKey, width: 40, height: 20),
          trailing: const SizedBox(key: _trailKey, width: 40, height: 20),
        ),
      ),
    );

    final row = tester.getRect(find.byType(SplitRow));
    expect(row.width, closeTo(400, 0.5));
    expect(tester.getRect(find.byKey(_leadKey)).left, closeTo(200, 0.5));
    expect(tester.getRect(find.byKey(_trailKey)).right, closeTo(600, 0.5));
  });

  testWidgets('大字号窄宽：左右两簇折行且不溢出', (tester) async {
    final errors = <FlutterErrorDetails>[];
    final old = FlutterError.onError;
    FlutterError.onError = errors.add;
    await tester.pumpWidget(
      _host(
        SplitRow(
          leading: const Text('不会定时自动生成，也不会在你看不到的时候把文字发出去。'),
          trailing: const Text('240 分钟'),
        ),
        width: 180,
        textScale: 2.0,
      ),
    );
    FlutterError.onError = old;
    expect(errors.map((e) => e.exceptionAsString()), isEmpty);
  });
}
