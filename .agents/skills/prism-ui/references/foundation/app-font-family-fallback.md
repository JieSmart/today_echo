# appFontFamilyFallback

按平台和首选语言生成中日韩字符字体回退链

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/font.dart#L68)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`appFontFamilyFallback`。

## 参数与行为

必须传 `platform` 与 `locales`，可传自定义 `fontFamily`。自定义主字体存在时，系统字体会排在其后，然后附加平台和中日韩字形变体字体。繁体中文优先依 `Hant` script 判断，再按 TW、HK、MO 地区推断。Android 保留系统自身 locale-aware 回退，不添加硬编码汉字字体。

```dart
final fallback = prism.appFontFamilyFallback(
  platform: defaultTargetPlatform,
  locales: const [Locale('zh', 'CN')],
  fontFamily: 'App Sans',
);
```
