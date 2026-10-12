/// 总结页顶部的当前日期展示。
library;

import 'package:flutter/material.dart';

import '../../widgets/format.dart';

/// 展示当前总结对应的日子（日期切换复用「今日」页的 selectedDayProvider）。
final class SummaryDayHeader extends StatelessWidget {
  const SummaryDayHeader({required this.day, super.key});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Semantics(
        header: true,
        child: Text(formatDate(day, locale: Localizations.localeOf(context).toString())),
      ),
    );
  }
}
