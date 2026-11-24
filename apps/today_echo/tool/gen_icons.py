#!/usr/bin/env python3
"""今日回响 · 应用图标生成器（DESIGN.md §2.6「录音墨块」；2026-11-24 换蓝后重生成）

概念：墨黑圆角方块 + 居中五根呼吸声纹——取自产品两个签名元素：
录音状态卡的墨块（DESIGN §4.2）与原型 `.wave` 呼吸声纹（docs/今日回响 产品设计原型/styles.css，
五根条高度 45/75/100/65/85%、宽 2 间距 2.5 比例）。

图标为生成产物（脚本渲染，4 倍超采样），修改设计需重生成全套，不手改单张 PNG。
以后换色只改下方色值即可复现（色值来自 apps/today_echo/lib/ui/theme/theme.dart 的 EchoColors）。

输出（覆盖现有文件）：
- macOS  AppIcon.appiconset/app_icon_{16,32,64,128,256,512,1024}.png（圆角方块 + 透明四角）
- Android mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png（全出血方形，48/72/96/144/192）

依赖：Python 3 + Pillow（无其他第三方依赖）。
运行：python3 tool/gen_icons.py（cwd 为 apps/today_echo 或任意位置，脚本按自身路径定位仓库）
"""

import os

from PIL import Image, ImageDraw

# ---------------------------------------------------------------------------
# 色值（来源：apps/today_echo/lib/ui/theme/theme.dart 的 EchoColors）
# ---------------------------------------------------------------------------
INK_BLOCK = (0x1C, 0x1B, 0x18)   # EchoColors.paperInk  墨黑方块底
WAVE_RGB = (0x3B, 0x82, 0xF6)   # EchoColors.recording 声纹色（2026-11-24 换蓝拍板；旧版琥珀 #E2A75C）
# ---------------------------------------------------------------------------
# 声纹几何（DESIGN §2.9 / 原型 styles.css .wave）
# ---------------------------------------------------------------------------
BAR_HEIGHTS = (0.45, 0.75, 1.00, 0.65, 0.85)  # 五根条高度（相对 100% 条）
BAR_WIDTH_FRAC = 0.0635                        # 单条宽 = 画布 × 此比例（≈ 旧图标 65/1024）
BAR_GAP_RATIO = 2.5 / 2.0                      # 条宽 : 间距 = 2 : 2.5
WAVE_MAX_H_FRAC = 0.45                         # 100% 条高 = 画布 × 45%（旧图标实测 460/1024）
MAC_CORNER_RADIUS_FRAC = 0.225                 # macOS 圆角半径 ≈ 22.5% 边长
SUPERSAMPLE = 4                                # 4 倍超采样渲染后缩小（抗锯齿）

MAC_SIZES = (16, 32, 64, 128, 256, 512, 1024)  # 与 Contents.json 文件名一一对应
ANDROID_DPIS = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}


def render_icon(size: int, rounded: bool) -> Image.Image:
    """渲染一张图标（4 倍超采样后 LANCZOS 缩小）。rounded=True 为 mac 圆角方块。"""
    ss = size * SUPERSAMPLE
    img = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    if rounded:
        r = int(MAC_CORNER_RADIUS_FRAC * ss)
        d.rounded_rectangle((0, 0, ss - 1, ss - 1), radius=r, fill=INK_BLOCK + (255,))
    else:
        d.rectangle((0, 0, ss - 1, ss - 1), fill=INK_BLOCK + (255,))

    # 声纹：五条竖直居中、整组水平居中、条端圆角（capsule）
    bar_w = int(BAR_WIDTH_FRAC * ss)
    gap = int(bar_w * BAR_GAP_RATIO)
    group_w = len(BAR_HEIGHTS) * bar_w + (len(BAR_HEIGHTS) - 1) * gap
    x0 = (ss - group_w) / 2.0
    cy = ss / 2.0
    max_h = WAVE_MAX_H_FRAC * ss
    radius = bar_w / 2.0
    x = x0
    for h_frac in BAR_HEIGHTS:
        h = max_h * h_frac
        y0 = cy - h / 2.0
        d.rounded_rectangle(
            (x, y0, x + bar_w, y0 + h), radius=radius, fill=WAVE_RGB + (255,)
        )
        x += bar_w + gap

    return img.resize((size, size), Image.LANCZOS)


def main() -> None:
    # 脚本位于 apps/today_echo/tool/，据此定位仓库内输出路径
    app_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    mac_dir = os.path.join(
        app_dir, "macos", "Runner", "Assets.xcassets", "AppIcon.appiconset"
    )
    res_dir = os.path.join(app_dir, "android", "app", "src", "main", "res")

    written = []
    for size in MAC_SIZES:
        out = os.path.join(mac_dir, f"app_icon_{size}.png")
        render_icon(size, rounded=True).save(out, "PNG")
        written.append(out)
    for dpi, size in sorted(ANDROID_DPIS.items()):
        out = os.path.join(res_dir, f"mipmap-{dpi}", "ic_launcher.png")
        render_icon(size, rounded=False).save(out, "PNG")
        written.append(out)

    print(f"生成 {len(written)} 张图标：")
    for p in written:
        print(" ", p)


if __name__ == "__main__":
    main()
