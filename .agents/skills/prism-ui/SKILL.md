---
name: prism-ui
description: 在 Flutter 应用中使用 Prism UI 0.1.x。涉及 chen08209/prism_ui 的界面设计、实现、调试或审查时，使用此技能。查询组件、导入路径、主题、导航、弹层、输入控件、液态玻璃或 API 行为时也适用。编写代码前先查阅随技能附带的组件文档。
---

# Prism UI 使用指南

本技能适用于依赖 `chen08209/prism_ui` 的 Flutter 应用。[组件索引](references/components.md) 收录了公开组件及相关 API。遇到不熟悉的组件时，先读对应条目，再查看条目链接的源码。

## 确认源码版本

回答 API 问题或修改代码前，先检查目标项目的 `pubspec.lock` 和依赖配置。文档以编写时 FlClash 锁定的 Prism UI 子模块提交 [`6c47901`](https://github.com/chen08209/prism_ui/commit/6c47901cc80b5325bdb9650579ca2e000a60b39e) 为基线，条目链接指向该版本的源码文件和行号。目标项目使用其他版本时，先核对已安装的包源码或锁文件中的提交，以实际版本的签名为准。

Prism UI 直接基于 Flutter Widgets，自带一套设计系统。部分类型与 Material 或 Cupertino 同名。混用时检查导入，给 Prism UI 类型加 `prism.` 前缀，或用 `show`、`hide` 明确选择符号。文档示例保留 Flutter 基础组件的原名。

## 接入步骤

1. 根据锁文件和包清单确认 Prism UI 版本及 Flutter、Dart SDK 的版本要求。
2. 从[组件索引](references/components.md)打开所需条目，沿源码链接核对构造参数、默认值、状态行为和平台限制。
3. 配置 `PrismApp`、Prism 的 `ThemeData`、应用本地化，以及符合宿主布局的 `ViewScope`。搭建应用根节点前，先查看 `PrismApp`、`ThemeData`、`UiLocalizations` 和 `ViewScope` 的条目。
4. 组合组件时沿用 Prism UI 的表面样式、排版、形状、焦点、滚动和导航约定。不要仅凭类名相同就替换为 Material 组件。
5. 使用项目的 Flutter SDK 格式化改动的 Dart 文件，运行 `flutter analyze` 和相关 Widget 测试。条件允许时覆盖手机窄屏、桌面宽屏、明暗主题、键盘与焦点行为，以及本地化。

## 兼容性与使用限制

- 基线版本的清单声明 Dart `>=3.10.0 <4.0.0`、Flutter `>=3.47.0`。复现示例建议用已通过 Widget 测试的 Flutter `3.50.0`。实测 Flutter `3.47.9` 未从组件库期望的入口导出 `ScrollCacheExtent`，导致编译失败。遇到此错误先查阅[快速上手](references/quick-start.md)。
- Prism UI 不依赖 Material 或 Cupertino。Flutter 基础组件从 `package:flutter/widgets.dart` 导入。Prism UI 主入口是 `package:prism_ui/prism_ui.dart`，示例别名为 `prism`。图标从 `package:prism_ui/icons/icons.dart` 导入，示例别名为 `icons`。以各条目标注的实际导入路径为准。
- 使用带内置文案的组件时，宿主应用需要实现并注册 `UiLocalizations`。
- 液态玻璃的折射依赖 Impeller 着色器滤镜。启用前先查阅相关条目中的玻璃宿主配置和平台限制。
- 上游源码采用 GPL-3.0 许可。复制实现或将其纳入项目之前，先查看上游许可证。

## 随附资料

- [组件索引](references/components.md)：按组件或 API 名称查找，只打开需要的条目。
- [快速上手](references/quick-start.md)：接入步骤、SDK 兼容性和三个示例场景。
- [中文设置页示例](assets/settings_example.dart.txt)：可在独立 Flutter 项目中运行的完整示例。
