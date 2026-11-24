# 项目技术栈（自动探测）

- 生成时间：2026-11-23 16:02
- 项目：/Users/jiesmart/CodeProjects/today_echo
- 依据文件：pubspec.yaml

## 结论（专家团队的身份与边界以此为准）

- 语言：Dart
- 主框架：flutter

| 用途 | 命令（只使用项目里真实存在的） |
|---|---|
| build | flutter build |
| test | flutter test |
| lint | flutter analyze |

## 依赖 → 职责 → 专家

| 依赖 | 声明版本 | 范围 | 在项目里的职责 | 来源 |
|---|---|---|---|---|
| intl | ^0.20.3 | dependencies | 国际化 | apps/today_echo/pubspec.yaml |
| gpt_markdown | ^1.3.4 | dependencies | 富文本与展示 | apps/today_echo/pubspec.yaml |
| markdown | ^7.3.1 | dependencies | 富文本与展示 | packages/echo_summary/pubspec.yaml |
| file_selector | ^1.1.0 | dependencies | 未分类（需人工确认） | apps/today_echo/pubspec.yaml |
| archive | ^4.5.1 | dependencies | 本地存储与数据库 | packages/echo_speech/pubspec.yaml |
| drift | ^2.35.2 | devDependencies | 本地存储与数据库 | apps/today_echo/pubspec.yaml |
| drift | ^2.35.2 | dependencies | 本地存储与数据库 | packages/echo_data/pubspec.yaml |
| drift_dev | ^2.35.1 | devDependencies | 本地存储与数据库 | packages/echo_data/pubspec.yaml |
| drift_flutter | ^0.3.1 | dependencies | 本地存储与数据库 | packages/echo_data/pubspec.yaml |
| flutter_secure_storage | ^11.2.0 | dependencies | 本地存储与数据库 | apps/today_echo/pubspec.yaml |
| plugin_platform_interface | ^2.0.2 | dependencies | 本地存储与数据库 | packages/echo_platform/pubspec.yaml |
| sqlite3 | ^3.7.0 | devDependencies | 本地存储与数据库 | packages/echo_data/pubspec.yaml |
| flutter | 见 lock | dependencies | 框架与平台基础 | apps/today_echo/pubspec.yaml |
| flutter_localizations | 见 lock | dependencies | 框架与平台基础 | apps/today_echo/pubspec.yaml |
| fake_async | ^1.3.1 | devDependencies | 测试与质量 | apps/today_echo/pubspec.yaml |
| fake_async | ^1.3.3 | devDependencies | 测试与质量 | packages/echo_core/pubspec.yaml |
| flutter_lints | ^6.0.0 | devDependencies | 测试与质量 | pubspec.yaml |
| flutter_test | 见 lock | devDependencies | 测试与质量 | apps/today_echo/pubspec.yaml |
| integration_test | 见 lock | devDependencies | 测试与质量 | apps/today_echo/pubspec.yaml |
| mocktail | ^1.0.5 | devDependencies | 测试与质量 | apps/today_echo/pubspec.yaml |
| test | ^1.25.6 | devDependencies | 测试与质量 | packages/echo_core/pubspec.yaml |
| flutter_riverpod | ^3.4.3 | dependencies | 状态管理 | apps/today_echo/pubspec.yaml |
| path_provider | ^2.1.6 | dependencies | 状态管理 | packages/echo_data/pubspec.yaml |
| build_runner | 2.16.1 | devDependencies | 界面与组件 | packages/echo_data/pubspec.yaml |
| lucide_icons_flutter | ^3.1.25 | dependencies | 界面与组件 | apps/today_echo/pubspec.yaml |
| battery_plus | ^7.1.2 | dependencies | 系统与平台 | apps/today_echo/pubspec.yaml |
| desktop_multi_window | ^0.3.1 | dependencies | 系统与平台 | apps/today_echo/pubspec.yaml |
| device_info_plus | ^13.3.0 | dependencies | 系统与平台 | apps/today_echo/pubspec.yaml |
| ffi | ^2.1.0 | dependencies | 系统与平台 | apps/today_echo/pubspec.yaml |
| nativeapi | 见 lock | dependencies | 系统与平台 | apps/today_echo/pubspec.yaml |
| window_manager | ^0.5.2 | dependencies | 系统与平台 | apps/today_echo/pubspec.yaml |
| dio | ^5.11.1 | dependencies | 网络与接口 | packages/echo_speech/pubspec.yaml |
| dio | 见 lock | dependencies | 网络与接口 | packages/echo_summary/pubspec.yaml |
| http | ^1.2.0 | dependencies | 网络与接口 | packages/echo_summary/pubspec.yaml |
| clock | ^1.1.3 | dependencies | 通用工具 | apps/today_echo/pubspec.yaml |
| crypto | ^3.0.7 | dependencies | 通用工具 | packages/echo_speech/pubspec.yaml |
| meta | ^1.17.0 | dependencies | 通用工具 | packages/echo_core/pubspec.yaml |
| meta | 见 lock | dependencies | 通用工具 | packages/echo_summary/pubspec.yaml |
| path | ^1.9.1 | dependencies | 通用工具 | apps/today_echo/pubspec.yaml |
| flutter_foreground_task | ^11.0.3 | dependencies | 通知与后台 | apps/today_echo/pubspec.yaml |
| flutter_local_notifications | ^22.3.1 | dependencies | 通知与后台 | apps/today_echo/pubspec.yaml |
| tray_manager | ^0.8.0 | dependencies | 通知与后台 | apps/today_echo/pubspec.yaml |
| just_audio | ^0.10.6 | dependencies | 音频与语音 | apps/today_echo/pubspec.yaml |
| record | ^7.1.2 | dependencies | 音频与语音 | apps/today_echo/pubspec.yaml |
| sherpa_onnx | ^1.13.8 | dependencies | 音频与语音 | packages/echo_speech/pubspec.yaml |
| wav | ^1.5.0 | devDependencies | 音频与语音 | packages/echo_audio/pubspec.yaml |
| wav | ^1.5.0 | dependencies | 音频与语音 | packages/echo_acceptance/pubspec.yaml |
| wav_io | ^3.0.2 | dependencies | 音频与语音 | packages/echo_audio/pubspec.yaml |
| go_router | ^18.0.2 | dependencies | 页面导航 | apps/today_echo/pubspec.yaml |
| echo_audio | ^0.1.0 | dependencies | 项目内部模块 | apps/today_echo/pubspec.yaml |
| echo_audio | any | dependencies | 项目内部模块 | packages/echo_acceptance/pubspec.yaml |
| echo_core | any | dependencies | 项目内部模块 | apps/today_echo/pubspec.yaml |
| echo_data | ^0.1.0 | dependencies | 项目内部模块 | apps/today_echo/pubspec.yaml |
| echo_data | any | dependencies | 项目内部模块 | packages/echo_acceptance/pubspec.yaml |
| echo_platform | ^0.1.0 | dependencies | 项目内部模块 | apps/today_echo/pubspec.yaml |
| echo_platform | 见 lock | dependencies | 项目内部模块 | packages/echo_platform/example/pubspec.yaml |
| echo_speech | ^0.1.0 | dependencies | 项目内部模块 | apps/today_echo/pubspec.yaml |
| echo_speech | any | dependencies | 项目内部模块 | packages/echo_acceptance/pubspec.yaml |
| echo_summary | ^0.1.0 | dependencies | 项目内部模块 | apps/today_echo/pubspec.yaml |
| echo_summary | any | dependencies | 项目内部模块 | packages/echo_acceptance/pubspec.yaml |

> 实际安装版本以锁文件为准：package-lock/pnpm-lock/yarn.lock、pubspec.lock、Podfile.lock、Cargo.lock、go.sum、poetry.lock。

## 目录结构要点

- apps/、packages/、docs/、apps/today_echo/

## 未识别 / 需要人工确认

- pub workspace，共 10 个 pubspec.yaml（含根），依赖已合并
- 依赖实际版本以 pubspec.lock 为准
- 本文件由脚本生成，专家身份卡由总指挥在 docs/product/TEAM.md 里补充；脚本不判断业务边界。

