# 崩溃日志收集 + 下次启动提示 + GitHub 上报

本期只覆盖 **Dart / Flutter 层**错误：`FlutterError.onError`、未捕获的 Dart
异步错误（`PlatformDispatcher.instance.onError` / `runZonedGuarded`）。原生崩溃
（Metal / AVAudio / Android 进程被杀）不在范围，也没有假装覆盖。

## 行为

### 1. 崩溃时收集

- 捕获入口在 `apps/today_echo/lib/services/crash_report/crash_capture.dart`：
  - `FlutterError.onError`：框架错误；
  - `PlatformDispatcher.instance.onError`：平台调度器兜底，返回 `true` 防止进程直接终止；
  - `runZonedGuarded`：`main.dart` 用 zone 兜底，错误汇入同一个捕获器。
- 报告落盘到数据根 `crashes/<时间戳>-<短id>.json`（`EchoPaths.crashes`，文件名主干即
  报告 id，如 `20261201-101010-ab12.json`）。
- 字段：`id`、`occurredAt`、`appVersion`、`appBuild`、`platform`、`osVersion`、
  `errorType`、`message`、`stack`、`recentLogs`、`lastAction`、`recentPage`、`displayed`。
- 日志来源：
  - `echo_core` 的 `echoLog` / `echoLogError` 增加可选 sink（默认 null，只打控制台）；
  - App 装配后把 sink 指向数据根 `logs/app.log`；
  - `RotatingFileLogSink` 超过 2MB 轮转到 `app.log.1`，只保留 1 份旧文件；同步追加，
    保证崩溃瞬间最后几行已经落盘；
  - 崩溃时 `LogTailReader.readTail` 从文件尾部取最近 200 行。
- 隐私：
  - 报告落盘前统一 `sanitized()`，上报前再脱敏一次；
  - `mnk_` / `sk-` 密钥、`Bearer` 凭据、`api_key` / `token` / `secret` / `password`
    等键值都替换为 `***`；
  - 不写转写/总结正文；`echoLog` 既有的「只打长度/标题」约定不变；
  - `config/report.json` 的 token 只用于请求头，不落日志、不进报告。

### 2. 下次启动展示

- `TodayEchoApp` 的 home 外包一层 `CrashReportPromptHost`，首帧后检查
  `CrashReportStore.oldestPending()`。
- 有未展示报告时弹 Prism `AlertDialog`：
  - 大白话：「上次使用中出错了，可以把这次错误报告发给开发者，帮助我们修好它。」
  - 显示时间、版本、错误摘要；「查看详情」展开错误全文与堆栈；
  - 按钮「上报」/「不用了」。
- 弹过一次就 `markDisplayed`，无论点哪个按钮；同一时刻只取最早一条未展示报告。
  只有产生新报告时，下次启动才会再弹新的。

### 3. 上报（zip 优先）

- 点「上报」先打诊断包：`crashes/outbox/crash-<id>.zip`，包含
  - `report.json`（报告全文，已脱敏）
  - `environment.txt`（版本/平台/系统/生成时间）
  - `logs/app.log`、`logs/app.log.1`（各取尾部，最多 2MB，已脱敏）
  - `config/report.json`（只记录是否配置 token，不含 token）
  - `config/llm.json`（已脱敏）
  - `notes.txt`（说明包内内容）
  不包含录音、数据库、转写/总结正文。
- 有 token：
  - 先把 zip 传到固定 release `crash-reports` 的附件区（没有 release 就创建）；
  - 再创建 issue，正文末尾附 `[崩溃诊断压缩包](下载地址)`；
  - 成功提示「已上传并创建工单」，可复制工单链接。
- 无 token / 上传失败 / 权限不足：
  - 复制 zip 的**本机路径**到剪贴板；
  - macOS 用 Finder 选中该 zip（`open -R`），其他平台只复制路径；
  - 提示里直接显示 zip 路径，可手动拖进 GitHub 工单附件。
- 连 zip 都生成失败（极端情况）：退回「复制正文 + 打开新建工单页」。
- 标题格式：`[崩溃] v<版本> <平台> <错误摘要>`；正文仍是大白话 + 技术附录。
- 上报失败只弹独立的结果提示，不会再次弹崩溃框。

### 4. 关于页

- `apps/today_echo/lib/ui/pages/settings/about_section.dart` 增加「GitHub」行：
  - 显示 `github.com/JieSmart/today_echo`；
  - 点击用系统浏览器打开 `https://github.com/JieSmart/today_echo`；
  - 中英文 `.arb` 都新增 `aboutGithub`，已跑 `flutter gen-l10n` 重建生成物。

## 配置方式（`config/report.json`）

文件位于数据根下：

- macOS：`~/.today_echo/config/report.json`
- Android：应用支持目录 + `TodayEcho/config/report.json`（由 `EchoPaths.resolve()` 决定）

内容：

```json
{
  "githubToken": "在此填入有 repo 权限的 GitHub token"
}
```

- token 需要目标仓库的 Issues 写权限 + Contents 写权限（上传 release 附件）：
  fine-grained token 勾 Issues: Read and write、Contents: Read and write；
  或 classic token 的 `repo` 范围。
- 文件缺失 / JSON 损坏 / token 为空：自动上报关闭，走手动提交。
- token 明文只落本机数据根，和外发凭据的既有做法一致；不要在截图/日志里贴出。
- 想临时恢复手动路径：把 `githubToken` 置空或删除 `report.json`，重启 App。

## 手动验证方式

### 自动化（已真实跑过）

```bash
cd apps/today_echo && flutter test
cd packages/echo_core && flutter test
cd packages/echo_data && flutter test
cd apps/today_echo && dart analyze
```

「无 token 手动提交」整链路已由
`apps/today_echo/test/services/crash_report_storage_flow_test.dart` 覆盖：在临时
数据根创建 `crashes/20261201-101010-ab12.json`，用真实 `FileCrashReportStore`
读取 `oldestPending()`，再用空 `ReportConfigRepository`（无 `report.json`）驱动
`CrashReportService`，断言不调用 GitHub、正文已复制、已打开 `/issues/new`、标记
已展示后不再 pending。

### 真机 / 真实启动手测

1. 关闭 App。
2. 在数据根的 `crashes/` 下放一个 `displayed: false` 的报告，例如：

   ```json
   {
     "id": "20261201-101010-ab12",
     "occurredAt": "2026-12-01T10:10:00.000",
     "appVersion": "0.4.0-alpha.2",
     "appBuild": "8",
     "platform": "macOS",
     "osVersion": "Version 14.0",
     "errorType": "StateError",
     "message": "测试崩溃：数据加载失败",
     "stack": "#0 main",
     "recentLogs": ["[启动] 数据目录就绪"],
     "lastAction": "切换页面",
     "recentPage": "设置",
     "displayed": false
   }
   ```

3. 同时确保 `config/report.json` 不存在（或 `githubToken` 为空）。
4. 启动 App：首帧后应弹「上次使用中出错了」。
5. 点「上报」：应看到「已复制」提示，系统浏览器打开 GitHub 新建 issue 页面，
   正文可直接粘贴；之后该报告 `displayed` 变为 `true`。
6. 再重启 App：不应再弹同一条；放入新的报告才会再弹。

## 真实测试输出

### `cd apps/today_echo && flutter test`

```text
00:18 +514: All tests passed!
```

### `cd packages/echo_core && flutter test`

```text
00:02 +227: All tests passed!
```

### `cd packages/echo_data && flutter test`

```text
00:00 +114: All tests passed!
```

### `cd apps/today_echo && dart analyze`

```text
Analyzing today_echo...

   info - lib/l10n/app_localizations.dart:88:9 - 'GlobalMaterialLocalizations' is deprecated and shouldn't be used. Use GlobalMaterialLocalizations from package:material_ui/material_ui.dart instead. This feature was deprecated after v3.47.0-0.0.pre. Try replacing the use of the deprecated member with the replacement. - deprecated_member_use
   info - lib/l10n/app_localizations.dart:89:9 - 'GlobalCupertinoLocalizations' is deprecated and shouldn't be used. Use GlobalCupertinoLocalizations from package:cupertino_ui/cupertino_ui.dart instead. This feature was deprecated after v3.47.0-0.0.pre. Try replacing the use of the deprecated member with the replacement. - deprecated_member_use

2 issues found.
```

两条 info 都来自 `flutter gen-l10n` 生成的
`lib/l10n/app_localizations.dart`（Flutter 3.50 对 Material/Cupertino 本地化委托的
弃用提示），不是本期新增代码；本期新增文件零告警。

### 新增用例定点输出

```text
apps/today_echo/test/services/crash_report_storage_flow_test.dart
00:00 +1: All tests passed!

apps/today_echo/test/crash_report_prompt_test.dart
00:00 +3: All tests passed!

packages/echo_core/test/crash/crash_report_test.dart
00:00 +11: All tests passed!
```

### 格式化

```text
Formatted 49 files (0 changed)
Formatted 36 files (0 changed)
Formatted 144 files (0 changed)
```

## 涉及文件

- `packages/echo_core/lib/src/log/echo_log.dart`：可选 sink。
- `packages/echo_core/lib/src/crash/`：报告模型、脱敏、工单正文/链接截断。
- `packages/echo_core/lib/src/contracts/crash_report.dart`：存储契约。
- `packages/echo_data/lib/src/crash/`：文件存储、`report.json` 配置。
- `packages/echo_data/lib/src/log/rotating_file_log_sink.dart`：2MB 轮转与尾部读取。
- `packages/echo_data/lib/src/paths/echo_paths.dart`：`crashes` / `logs` / `reportConfigFile`。
- `apps/today_echo/lib/services/crash_report/`：捕获、上下文、上报、GitHub 客户端、URL 打开。
- `apps/today_echo/lib/ui/widgets/crash_report_prompt.dart`：启动提示与结果提示。
- `apps/today_echo/lib/ui/pages/settings/about_section.dart` + `.arb`：关于页 GitHub 行。
- Android `MainActivity.kt`：`openUrl` 平台通道。

CRASH_REPORT_DONE
