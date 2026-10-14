# today_echo（今日回响）

Android + macOS 的常驻录音助手：VAD 触发自动录音（预录 + 静音分段）、本地离线
语音识别、中文全文检索与每日 AI 总结，可发布飞书。项目文档在仓库根 `docs/`：
[PRODUCT.md](../../docs/PRODUCT.md) · [DESIGN.md](../../docs/DESIGN.md) ·
[CONTRIBUTING.md](../../docs/CONTRIBUTING.md)。

## 运行

```bash
flutter run -d macos                        # 真实入口（main.dart）
flutter run -t lib/main_demo.dart -d macos  # 演示入口（内存假实现，无需模型）
```

Android 通过 flutter_foreground_task 前台服务常驻，录音引擎跑在服务 isolate；
macOS 跑在主 isolate，带托盘与关窗隐藏。

## lib 结构

- `bootstrap/app_bootstrap.dart`：依赖装配——把各 packages 的真实实现接到
  Riverpod provider 并启动常驻服务（macOS / Android 两套装配策略）。
- `services/`：录音引擎、后处理流水线调度、保留策略执行、每日总结装配、睡眠
  看护、启动修复（repairWav）、开机自启、Android 前台服务代理与任务处理等。
- `platform/`：平台能力适配——Android 磁盘空间 / 电源状态 / 电池优化、桌面 shell、
  系统通知、权限网关。
- `ui/`：Riverpod + go_router 的界面（今日时间轴、模型安装、检索、片段详情、
  总结、设置、自适应布局、主题、演示后端）。
- `l10n/`：gen-l10n 产物。中文为模板语言（`l10n.yaml`），英文翻译见 `app_en.arb`。

## 测试

```bash
flutter test                             # 单元 + widget 测试（test/）
flutter test integration_test -d macos   # macOS 真实启动冒烟与整页截图
```

集成测试以注入方式启动完整 App（真实 drift 数据库与模型目录，模型目录软链到
`packages/echo_speech/.models/`），用 `say` + `afconvert` 生成的语音 WAV 驱动
真实 VAD 触发一段录音并验证片段出现在时间轴。

## 工具

```bash
python3 tool/gen_tray_icons.py   # 重新生成 macOS 托盘图标 assets/tray/*.png（需 Pillow）
```
