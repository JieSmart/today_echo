# PrismApp

提供 Prism UI 所需的应用主题、路由、文字比例和全局交互环境。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/app.dart#L28)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`PrismApp`。

## 用途

以 `WidgetsApp` 为基础建立包内组件依赖的主题、默认页面路由、选择颜色、滚动行为、banner 宿主、玻璃效果宿主和可选遥控焦点适配。通常作为应用根节点。`themeMode` 选择亮暗主题，未提供对应主题时回退到 `theme` 或祖先主题。

## 参数与环境

`home`、`onGenerateRoute`、`navigatorKey`、`builder` 与 `WidgetsApp` 路由入口相同。`textScale` 为空时使用系统文字比例，并受 `minTextScale` 和 `maxTextScale` 限制。`liquidGlass` 为空时禁用玻璃。`stackedBanners` 控制横幅堆叠，`bannerTopInset` 让横幅避开应用栏等顶部区域。`remoteFocus` 启用遥控焦点适配，并可用 `floatingKeyboard` 传入键盘状态。`localizationsDelegates` 必须包含 [`UiLocalizations`](../foundation/ui-localizations.md) 的应用委托，否则调用依赖包内文字的控件会断言失败。

```dart
prism.PrismApp(
  theme: appTheme,
  localizationsDelegates: appDelegates,
  supportedLocales: const [Locale('zh', 'CN')],
  builder: (context, child) {
    final size = MediaQuery.sizeOf(context);
    return prism.ViewScope(size: size, isMobile: size.width < 600, child: child!);
  },
  home: const HomePage(),
)
```

## 要点

默认页面路由采用 [`CardPageRoute`](card-page-route.md)。若使用 `builder`，其收到已建立 Overlay 的子树，可在其中添加应用级包装。
