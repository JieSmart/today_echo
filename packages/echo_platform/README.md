# echo_platform

今日回响的平台能力插件：macOS 阻止系统空闲休眠、开机自启动。

## 能力

### SleepGuard（echo_core 契约）

- macOS：`MacSleepGuard`，通过 `IOPMAssertionCreateWithName(
  kIOPMAssertionTypePreventUserIdleSystemSleep)` 阻止系统空闲休眠，
  允许屏幕熄灭（区别于 wakelock_plus 的屏幕常亮）。
- 其他平台：`NoopSleepGuard`（Android 侧由 app 层前台服务 +
  PARTIAL_WAKE_LOCK 处理）。

```dart
final guard = createSleepGuard();
await guard.acquire('录音中'); // reason 会出现在 pmset -g assertions 里
await guard.release();
```

`MacSleepGuard.isSleepAssertionActive()` 可查询原生侧断言状态。

### 开机自启动（macOS 13+）

```dart
await EchoPlatform.setLaunchAtLogin(true);
final enabled = await EchoPlatform.isLaunchAtLogin();
```

低于 macOS 13 时抛出 `PlatformException(code: 'unsupported')`。
内部使用 `SMAppService.mainApp`，无需在 Xcode 中额外配置。

## channel

`cn.jiedev.echo_platform`：`acquireSleepAssertion` / `releaseSleepAssertion` /
`isSleepAssertionActive` / `setLaunchAtLogin` / `isLaunchAtLogin`。

## 测试

- 单元测试：`flutter test`（本包目录）。
- macOS 集成测试：`cd example && flutter test integration_test -d macos`
  （example 的 Debug 构建关闭了 sandbox，以便执行 `pmset -g assertions`）。
