/// 桌面适配的版式工具：按可用宽度决定内容栏数与留白，
/// 宽屏吃满横向空间，窄屏维持单栏手机版式。
library;

import 'package:flutter/material.dart';

/// 进入宽屏版式的最小宽度（与侧边栏 NavigationRail 的断点一致）。
const wideContentBreakpoint = 840.0;

/// 页面内容的最大宽度：再宽的屏幕两侧留白，阅读行宽不再膨胀。
const maxContentWidth = 1120.0;

/// 常规页面的统一水平留白。
const pageGutter = 24.0;

/// 桌面窗口的默认内容尺寸（macOS 首次启动；与 MainFlutterWindow.swift 的
/// defaultContentSize 保持一致，旧 1024×700 记忆由原生侧一次性迁移）。
const desktopWindowContentWidth = 1536.0;
const desktopWindowContentHeight = 1050.0;

/// 当前是否用宽屏版式（≥ 840 侧边栏 + 多栏内容）。
bool isWideContent(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= wideContentBreakpoint;

/// 页面外框：统一 gutters，宽屏时限制内容最大宽度并居中。
/// 窄屏（手机）保持 16 的留白。
class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.child, this.maxWidth = maxContentWidth});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// 页面统一内边距：宽屏 24，窄屏 16。
class PagePadding extends StatelessWidget {
  const PagePadding({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= wideContentBreakpoint;
    return Padding(padding: EdgeInsets.all(wide ? pageGutter : 16), child: child);
  }
}
