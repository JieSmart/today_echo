#!/usr/bin/env bash
# 切到 windowing 轨道用的 main channel Flutter SDK（今日回响 HUD 独立窗口构建用）。
# 用法：source tool/use-flutter-main.sh  （之后 flutter 命令走 ~/development/flutter_main）
# 恢复 stable：新开终端，或 vfox use flutter@3.47.7
export PATH="$HOME/development/flutter_main/bin:$PATH"
echo "flutter -> $(command -v flutter)"
flutter --version 2>/dev/null | head -1
echo "提示：windowing 特性已开启（enable-windowing）；macOS 真机构建请用此 SDK"
