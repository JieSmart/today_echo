/// 应用视图作用域（TECH §2.5）：把主窗尺寸、移动断点与 macOS 红绿灯占位
/// 喂给 `prism.ViewScope`。
///
/// 接线对齐 FlClash `theme_manager.dart`：PrismApp.builder 里 LayoutBuilder
/// 量窗口尺寸 → 写 `viewSizeProvider`（keepAlive）→ `AppViewScope` 读它组
/// ViewScope。断点沿用 840（与 page_layout.dart 的 wideContentBreakpoint
/// 统一，TECH §2.2.2）；壳层与页面读 `prism.ViewScope.isMobileOf/sizeOf`
/// 代替 MediaQuery 宽判断。
library;

import 'dart:io' show Platform;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../widgets/page_layout.dart';

/// 主窗尺寸（keepAlive：PrismApp.builder 的 LayoutBuilder 每次布局写，
/// 壳层与 stackedBanners 等读；初始 Size.zero = 尚未量出，首帧后校正）。
final viewSizeProvider = NotifierProvider<ViewSizeController, Size>(ViewSizeController.new);

final class ViewSizeController extends Notifier<Size> {
  @override
  Size build() => Size.zero;

  /// 写入窗口尺寸；相同值不触发重建（LayoutBuilder 每帧都可能跑）。
  void update(Size size) {
    if (size != state) {
      state = size;
    }
  }
}

/// 移动视图（宽度 < 840）：壳层选 dock、stackedBanners 关闭等。
final isMobileViewProvider = Provider<bool>(
  (ref) => ref.watch(viewSizeProvider).width < wideContentBreakpoint,
);

/// 视图作用域：向子树发布尺寸 / 移动标志 / 标题栏控件占位。
final class AppViewScope extends ConsumerWidget {
  const AppViewScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = ref.watch(viewSizeProvider);
    final isMobile = size.width < wideContentBreakpoint;
    // macOS 主窗红绿灯占位（TECH §2.5 推荐 Size(70, 28) 量级，走查校准——
    // 主窗是标准标题栏，红绿灯不在 Flutter 内容上，占位可能在校准时归零）。
    // HUD 子窗（环 12）固定 Size.zero。
    final windowControls = !isMobile && Platform.isMacOS ? const Size(70, 28) : Size.zero;
    return prism.ViewScope(
      size: size,
      isMobile: isMobile,
      windowControls: windowControls,
      child: child,
    );
  }
}
