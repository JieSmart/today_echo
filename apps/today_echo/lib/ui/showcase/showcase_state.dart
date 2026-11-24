/// 样张页（showcase）各区块共享的交互状态与区块构建器签名。
///
/// 环 4 调试基准页专用：页面不接 Riverpod provider、不依赖任何业务数据，
/// 全部形态用「真实产品语境」的假数据（showcase-spec §10）。状态容器由
/// [ShowcasePage] 持有并在 dispose 时释放控制器；区块函数是纯构建器，
/// 值变更后经 `refresh`（页面 setState）重建。
library;

import 'package:flutter/widgets.dart';

/// 区块构建器：context（页面内）、state（共享状态）、refresh（页面重建）。
typedef ShowcaseSectionBuilder = Widget Function(
  BuildContext context,
  ShowcaseState state,
  VoidCallback refresh,
);

/// 样张页共享状态。
final class ShowcaseState {
  /// 顶栏加载条（`ScaffoldBar.loading` 直接监听；§6.5 开关切换）。
  final ValueNotifier<bool> loadingBar = ValueNotifier<bool>(true);

  /// 3.1 多行输入（maxLength 计数演示）。
  final TextEditingController note = TextEditingController();

  /// 3.3 密钥输入（显隐切换演示）。
  final TextEditingController secret = TextEditingController();

  /// 3.2 搜索框（过滤两行样本 + 无结果文案演示）。
  final TextEditingController search = TextEditingController();

  /// 3.4 开关 ×2（开 / 关）。
  bool ambient = true;
  bool beep = false;

  /// 3.5 滑条（静音停止时长，秒；0–100，20 档）。
  double silenceSeconds = 40;

  /// 3.6 分段控制（日 / 周 / 月）。
  String summaryRange = 'day';

  /// 3.7 三态复选（null = 混合态）。
  bool? includeTrash;

  /// 3.8 自组下拉当前值（复刻 settings_sections 飞书接收目标 4 选项）。
  String receiveTarget = 'open_id';

  /// 7.4 步进器（录音保留天数）。
  int retentionDays = 3;

  /// 8.3 玻璃作用域内开关。
  bool glassSwitch = true;

  /// 4.4 可选标签选中态。
  bool chipSelected = false;

  /// 释放页面持有的控制器（页面 dispose 时调用）。
  void dispose() {
    loadingBar.dispose();
    note.dispose();
    secret.dispose();
    search.dispose();
  }
}
