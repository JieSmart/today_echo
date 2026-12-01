# 更新安装链路：测试与最小修复

分支：`test/coverage-dsh`（worktree `tests-dsh`）
范围：仅 `apps/today_echo`，未改 `packages/*`。

## 改了什么

### 1. `lib/platform/update_installer.dart`

- 新增 `UpdateProcessRunner` 注入点：`MacosUpdateInstaller(runProcess: ...)`。
  默认仍调用 `/usr/bin/open`，生产构造方式不变（`createUpdateInstaller()` 仍返回 const 实例）。
- 安装前统一检查安装包：存在、是普通文件、可读；不存在 / 目录 / 无读权限
  分别抛出可展示的 `StateError`，不会再去启动安装器。
- `open` 非 0 退出时在错误里带上 exit code 与 stderr；`open` 启动本身抛错
  （如 `ProcessException`）也会包装成 `StateError` 上抛。
- Android `install()` 同样先做文件校验，再走 `installApk` 通道；通道异常保持原样上抛。

### 2. `lib/services/update_controller.dart`

- 下载流正常结束后读取实际落盘大小；`asset.size > 0` 且实际大小不符时：
  1. 删除坏包；
  2. 状态置为 `UpdateFailed`（文案含「应为 N 字节，实际 M 字节」「请重试」）；
  3. 不进入 `UpdateReady`。
- `asset.size == 0` 表示发布方未提供大小，不阻断下载（保持原有语义）。
- 删除失败不覆盖主错误，仍回到可重试失败态。

## 新增测试

| 文件 | 覆盖点 |
| --- | --- |
| `test/platform/update_installer_test.dart` | macOS `open` 成功参数、非 0 退出、文件不存在、路径是目录、权限拒绝（chmod 000）、runner 抛 `ProcessException`、`canInstall`；Android 真实 APK 路径入通道、文件不存在不走通道、`PlatformException` 上抛、`canInstall` true/false/null、权限设置通道 |
| `test/services/update_controller_test.dart` | 大小一致 → `UpdateReady` 且文件完整；截断 / 偏大 → `UpdateFailed` 且坏包删除；`asset.size == 0` 放行；失败后 `reset` 回 `UpdateIdle`；安装器非 0 退出 / 文件被移走 → 上层 `UpdateFailed` 且已下载文件不误删 |

测试使用真实临时文件与真实 controller 状态/文件副作用；只替换下载流、安装目录和
`open` 进程边界，没有 mock 被测逻辑。

## 覆盖率

`flutter test --coverage` 后从 `coverage/lcov.info` 统计：

```text
lib/platform/update_installer.dart: 30/42 = 71.4%
lib/services/update_controller.dart: 55/62 = 88.7%
```

（修复前评审口径：`update_installer.dart` 8.3%。）

## 验收输出

运行环境：Flutter 3.50.1 / Dart 3.14.0。当前执行沙箱禁止写 Flutter SDK 缓存
（`bin/cache/engine.stamp*`、SPM `~/Library/Caches`），因此用同一 SDK 的临时可写
overlay 执行；命令语义与下列验收命令一致。

### `dart format .`

```text
Formatted 162 files (0 changed) in 0.92 seconds.
```

### `dart analyze`

```text
Analyzing today_echo...

   info - lib/l10n/app_localizations.dart:88:9 - 'GlobalMaterialLocalizations' is deprecated and shouldn't be used. Use GlobalMaterialLocalizations from package:material_ui/material_ui.dart instead. This feature was deprecated after v3.47.0-0.0.pre. Try replacing the use of the deprecated member with the replacement. - deprecated_member_use
   info - lib/l10n/app_localizations.dart:89:9 - 'GlobalCupertinoLocalizations' is deprecated and shouldn't be used. Use GlobalCupertinoLocalizations from package:cupertino_ui/cupertino_ui.dart instead. This feature was deprecated after v3.47.0-0.0.pre. Try replacing the use of the deprecated member with the replacement. - deprecated_member_use

2 issues found.
```

两条均为现有生成文件 `lib/l10n/app_localizations.dart` 的 SDK 弃用提示，本次未触碰；
新增/修改文件无告警。

### `flutter test`

```text
00:20 +593: All tests passed!
```

### `flutter test test/platform/update_installer_test.dart`

```text
00:00 +0: loading .../test/platform/update_installer_test.dart
00:00 +0: MacosUpdateInstaller open 成功：参数指向安装包，install 正常返回
00:00 +1: MacosUpdateInstaller open 非 0 退出：抛 StateError，带 exit code 与 stderr
00:00 +2: MacosUpdateInstaller 安装包不存在：抛 StateError，且不启动 open
00:00 +3: MacosUpdateInstaller 路径不是普通文件：抛 StateError，且不启动 open
00:00 +4: MacosUpdateInstaller 安装包权限拒绝（不可读）：抛 StateError，且不启动 open
00:00 +5: MacosUpdateInstaller open 启动抛错（ProcessException）：包装为可展示的 StateError
00:00 +6: MacosUpdateInstaller canInstall 恒 true，权限设置无操作
00:00 +7: AndroidUpdateInstaller install 把真实存在的 APK 路径交给原生安装器
00:00 +8: AndroidUpdateInstaller 安装包不存在：抛 StateError，不调用原生通道
00:00 +9: AndroidUpdateInstaller 原生安装器报错：PlatformException 原样上抛给 controller
00:00 +10: AndroidUpdateInstaller canInstall：原生 true/false/null 分别映射为 true/false/true
00:00 +11: AndroidUpdateInstaller openInstallPermissionSettings 走 openUnknownSourcesSettings
00:00 +12: All tests passed!
```

### `flutter build macos --debug`

```text
Building macOS application...
✓ Built build/macos/Build/Products/Debug/today_echo.app
```

### Android 构建

```text
ANDROID_HOME=
ANDROID_SDK_ROOT=
no ~/Library/Android/sdk
```

本机无 Android SDK，未执行 Android 构建；Android 分支由 MethodChannel 假实现测试覆盖。

UPDATE_TESTS_DONE
