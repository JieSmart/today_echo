# Prism UI 快速上手

[返回组件索引](components.md)

## 选择版本

文档对应 FlClash 引用的 Prism UI `0.1.2` 源码提交 `6c47901cc80b5325bdb9650579ca2e000a60b39e`。已有项目时先查看 `pubspec.lock`，按实际安装版本查签名。独立试用可用以下依赖复现文档基线：

```yaml
dependencies:
  flutter:
    sdk: flutter
  flutter_localizations:
    sdk: flutter
  prism_ui:
    git:
      url: https://github.com/chen08209/prism_ui.git
      ref: 6c47901cc80b5325bdb9650579ca2e000a60b39e
```

上游清单声明 Flutter `>=3.47.0`、Dart `>=3.10.0 <4.0.0`。本机 Flutter `3.47.9` 的编译验证失败：该版本的 Flutter Widgets 入口没有导出库源码使用的 `ScrollCacheExtent`。本方案在 Flutter `3.50.0` 编译通过。用独立 SDK 试用，不必替换现有工作区的 Flutter，也不要为了试用改 Prism 源码。

## 运行示例

[settings_example.dart.txt](../assets/settings_example.dart.txt) 是完整的示例源码，可作为新 Flutter 项目的 `lib/main.dart`。配置上面的依赖后，在该独立项目运行 `flutter pub get` 和 `flutter run`。示例演示三组接线：

| 场景 | 操作与检查 | 查阅入口 |
| --- | --- | --- |
| 中文搜索设置 | 输入「详情」，仅保留匹配项，清空恢复；`UiLocalizations` 提供默认搜索提示。 | [UiLocalizations](foundation/ui-localizations.md)、[SearchField](controls/search-field.md)、[Switch](controls/switch.md) |
| 窄宽布局与弹层 | 宽布局看侧栏与侧边弹层；将逻辑宽度调到 600 以下，查看底部导航与底部弹层。点「完成」返回调用方。 | [ViewScope](foundation/view-scope.md)、[NavigationSidebar](navigation/navigation-sidebar.md)、[NavigationDock](navigation/navigation-dock.md)、[showSheet](navigation/show-sheet.md) |
| 玻璃效果 | 初始关闭。在设置开启玻璃后切到「关于」检查面板。开关控制 `PrismApp.liquidGlass`。 | [LiquidGlass](foundation/liquid-glass.md)、[LiquidGlassScope](foundation/liquid-glass-scope.md)、[LiquidGlassHost](foundation/liquid-glass-host.md) |

## 接线要点

- 主入口用 `import 'package:prism_ui/prism_ui.dart' as prism;`。图标另用 `import 'package:prism_ui/icons/icons.dart' as icons;`。不要把同名 Material 控件传到预期 Prism 类型的参数。
- [`PrismApp`](navigation/prism-app.md) 提供主题、路由、滚动和玻璃宿主。需要依赖视图宽度的组件时，在 `PrismApp.builder` 里提供 `ViewScope`。示例使用 600 逻辑像素作为应用自己的断点。
- [`PrismScaffold`](navigation/prism-scaffold.md) 的 `bar` 要求 `PreferredSizeWidget`。用 [`ScaffoldBar`](navigation/scaffold-bar.md) 包装 [`AppBar`](navigation/app-bar.md)。
- 确认组件所在的上下文能读到本地化、主题与 Navigator。弹层结果可能是 `null`。异步等待后更新界面前检查 `mounted`。
- Widget 测试可验证布局分支、交互和玻璃开关。要判断折射效果、降级和性能，还需在实际使用的设备与渲染后端上查看。
