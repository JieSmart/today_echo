# package 层测试补齐 · 第一批（test/coverage-zcode）

基线：`2b372f1`；分支：`test/coverage-zcode`；工作树：
`/Users/jiesmart/CodeProjects/today_echo/.worktrees/tests-zcode`。
本批只改 `packages/echo_{data,update,platform,audio}`；`apps/today_echo` 未改。

## 状态汇总

| # | 条目 | 状态 | 说明 |
|---|------|------|------|
| 1 | echo_data 设置损坏兜底 | 完成 | 非法 JSON / 非 Map / 已知字段类型错 → 默认设置 + 日志；真实文件 SQLite 覆盖 |
| 2 | echo_data FTS 假阳性 | 完成 | v1→v5 迁移补建 FTS；≥3 字查询真走 MATCH；索引缺失回退 LIKE 并记日志 |
| 3 | echo_update 安装链路 | **部分完成 / 阻塞** | 下载失败与截断包已覆盖；安装器与 `asset.size` 门在 app 层，按约束未改 |
| 4 | echo_platform bookmark | 完成 | 空 bookmark、解析失败、非 macOS、目录已删除、PlatformException；文件行覆盖 0% → 100% |
| 5 | echo_audio 磁盘满 | 完成 | 写到一半 ENOSPC：写入抛错、已写样本不虚增、残头可被 `repairWav` 修复 |

## 逐条改动与测试

### 1. echo_data 设置损坏兜底

生产代码（最小修复）：`lib/src/repositories/settings_repository.dart`

- `jsonDecode` 包 `try/on FormatException`，解析失败 `echoLogError` 后返回 `const AppSettings()`。
- 非 `Map<String, Object?>` 记日志后回落默认。
- 新增已知字段类型校验（int / bool / String / glossary 字符串列表）；任一已知字段类型不符即整份设置视为损坏，避免“部分旧值 + 部分默认值”的混合状态。未知字段不校验，保留向前兼容。
- 保留 `AppSettings.fromJson` 的兜底 catch，防未来新增字段崩启动。

测试：`test/summary_settings_repository_test.dart` 新增 6 例，使用**临时目录里的真实文件 SQLite**（`EchoDatabase(NativeDatabase(File(...)))`），不是 mock：

- 非法 JSON
- JSON 不是 Map（数组 / null）
- 已知字段类型错整体回落（`silenceTimeoutMinutes` 合法、`feishuEnabled` 为字符串）
- glossary 混入非字符串
- 未知字段 + 合法字段正常保留
- `watch()` 读到损坏 payload 发默认值

### 2. echo_data FTS 假阳性

生产代码（最小修复）：

- `lib/src/db/echo_database.dart`：`onUpgrade` 末尾补 `_createFts()`。此前 FTS 只在 `onCreate` 建，v1 旧库升级后 2 字查询走 LIKE 仍能“通过”，形成假阳性；3 字以上查询会直接 `no such table: utterances_fts`。创建失败时 `echoLogError` 并继续启动，不阻断升级。
- `lib/src/repositories/transcript_repository.dart`：≥3 字查询走 FTS 抛错时记日志并回退 LIKE 重查，索引缺失/损坏不再让长查询失效。

测试：`test/echo_database_test.dart`

- v1→v5 迁移用例新增断言：`sqlite_master` 中必须有 `utterances_fts`；写入文字稿后用 4 字查询 `迁移后` 真走 FTS 并命中。
- 新增“FTS 索引缺失时 3 字以上查询回退 LIKE 并记日志（创建失败路径）”：删除三个触发器和 FTS 虚表后，`search('索引缺')` 仍命中并记录 `FTS 查询失败`。

### 3. echo_update 安装链路（部分完成 / 阻塞）

已完成：`test/update_downloader_test.dart` 新增 2 例：

- HTTP 500：流以错误结束，无完成事件，不落文件。
- 声明 `Content-Length: 1024` 但只发 100 字节即断开：流以错误结束，最后进度 < 1024，文件 < 1024，调用方不会拿到正常完成。

**阻塞原因（事实，不是猜测）**：

- 任务点名的 `update_installer.dart` 不在 `packages/echo_update`，实际位于
  `apps/today_echo/lib/platform/update_installer.dart`。`docs/CONTRIBUTING.md:239` 也明确写“安装链：app 层 `lib/platform/update_installer.dart`”。
- “下载完成但 `asset.size` 不符 / 截断包不能进入可安装”的判定在
  `apps/today_echo/lib/services/update_controller.dart:104-120`：当前下载完成后无条件 `UpdateReady`，没有 `asset.size` 校验。
- 安装器的权限拒绝路径也无法只靠现有 Dart 代码测出：macOS 分支直接 `Process.run('/usr/bin/open')`；实测对 `chmod 000` 的文件 `open` 仍返回 0，要覆盖“权限拒绝”必须给安装器加文件存在/可读预检（生产代码改动）。
- 用户约束明确“不要碰 `apps/today_echo`”，因此未新增 app 测试、未改 app 生产代码。

需要决定（三选一）：

1. 授权在 `apps/today_echo/test/platform/update_installer_test.dart` 加测试，并对 app 安装器做最小修复（存在/可读预检）+ 在 `update_controller` 用 `asset.size` 校验后再进入 `UpdateReady`；
2. 授权把安装器契约/实现迁入 `echo_update`（app 只改 import/装配），在包层测试；
3. 本批暂不覆盖安装器，只保留已完成的下载失败路径，后续单独一批处理。

### 4. echo_platform bookmark

生产代码（最小修复）：`lib/src/security_bookmark.dart`

- `save('')` 直接返回 null + 日志，不打通道。
- `resolve('')` 直接返回 null + 日志，不打通道。
- `resolve` 得到路径后检查目录是否存在；已删除则记日志返回 null，避免上层拿死路径。
- 原有 `PlatformException` / `MissingPluginException` 降级路径保留。

测试：`test/echo_platform_test.dart` 新增 `SecurityBookmarks` 组 10 例：

- save 成功与参数
- 空路径不打通道
- 原生返回 null / 空串
- save PlatformException
- 非 macOS（MissingPluginException）save/resolve 静默 null
- resolve 空 bookmark 不打通道
- resolve 成功返回已存在目录
- resolve 原生 null / 空串
- resolve 目录已删除 → null + 日志
- resolve PlatformException → null + 日志

### 5. echo_audio 磁盘满

生产代码（最小修复）：`lib/src/wav_segment_writer.dart`

- 新增 `WavWriterFactory` 注入口（`writerFactory`，生产不传走默认）。仅用于在测试中模拟“写到一半 ENOSPC”，不改变正常写盘路径。

测试：`test/wav_segment_writer_test.dart` 新增 1 例：

- 第一块 100 样本成功，第二块抛 `FileSystemException(ENOSPC)`；
- `writtenSamples` 仍为 100，不把失败块计入；
- 未 close 的残文件 data 大小字段为 0（不虚报未落盘数据）；
- 手动释放句柄模拟崩溃遗留后，`repairWav` 回填 data 大小 = 200 字节，`wav` 包读回 100 个样本、采样率 16000。

## 覆盖率（行覆盖，`flutter test --coverage` + lcov）

| 包 | 改动前 | 改动后 | 变化 |
|----|--------|--------|------|
| echo_data | 1000 / 2242 = 44.60% | 1020 / 2263 = 45.07% | +0.47pp |
| echo_update | 108 / 122 = 88.52% | 110 / 122 = 90.16% | +1.64pp |
| echo_platform | 32 / 48 = 66.67% | 54 / 54 = 100.00% | +33.33pp |
| echo_audio | 236 / 248 = 95.16% | 238 / 250 = 95.20% | +0.04pp |

重点文件：

| 文件 | 改动前 | 改动后 |
|------|--------|--------|
| `echo_data/.../settings_repository.dart` | 19/19 = 100% | 33/34 = 97.1%（新增防御 catch 未触发） |
| `echo_data/.../echo_database.dart` | 40/47 = 85.1% | 42/49 = 85.7% |
| `echo_update/.../update_downloader.dart` | 32/36 = 88.9% | 34/36 = 94.4% |
| `echo_platform/.../security_bookmark.dart` | 0/16 = 0% | 22/22 = 100% |
| `echo_audio/.../wav_segment_writer.dart` | 117/123 = 95.1% | 119/125 = 95.2% |

> echo_data 总覆盖率偏低主要是 `echo_database.g.dart`（drift 生成代码，1654 行）计入分母；本批未改生成代码。

## 测试输出

执行环境补充：本机 `flutter` 包装脚本因沙箱无法写 SDK 缓存，使用工作树内可写的 SDK 镜像
（`.dart_tool/flutter_sdk_mirror`，仅环境变通，未进仓库）跑真实 `flutter test`。

```text
packages/echo_data:     00:02 +121: All tests passed!
packages/echo_update:   00:00 +22: All tests passed!
packages/echo_platform: 00:00 +24: All tests passed!
packages/echo_audio:    00:00 +57: All tests passed!
```

最终验收循环（从工作树根）：

```bash
for p in packages/echo_{data,update,platform,audio}; do (cd $p && flutter test) || exit 1; done
```

结果：4 个包全部退出码 0。

`dart format .`：4 个包均无 diff。
`dart analyze`：echo_data / echo_update / echo_audio 无问题；echo_platform 仅有
`example/lib/main.dart` 的既有 `material.dart` deprecated info（非本批改动，exit 0）。

## 未完成项

- echo_update 安装器测试：macOS 非 0 / 文件不存在 / 权限拒绝 / `open` 失败，Android 分支 fake platform；
- `asset.size` 不符 / 截断包不得进入 `UpdateReady` 的控制器级测试；
- 以上均需改 `apps/today_echo` 或先做安装器迁移，等待范围确认。

PACKAGE_TESTS_A_BLOCKED_ON_UPDATE_INSTALLER
