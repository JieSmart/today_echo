# echo_platform example

echo_platform 插件的示例宿主（macOS），供插件集成测试与手动验证使用。

- `lib/main.dart`：极简界面，手动验证休眠断言的 acquire / release 与开机自启的
  启用 / 查询；
- `integration_test/echo_platform_integration_test.dart`：在真实 macOS 应用进程中
  验证——acquire 后 `pmset -g assertions` 可见 `PreventUserIdleSystemSleep` 断言
  （named 字段含 reason）；重复 acquire / release 幂等；`isSleepAssertionActive`
  与原生状态一致；SMAppService 开机自启的启用 / 查询往返。

## 运行

```bash
cd packages/echo_platform/example
flutter test integration_test -d macos
```

Debug 构建关闭了 App Sandbox（`macos/Runner/DebugProfile.entitlements`），以便执行
`pmset -g assertions`。
