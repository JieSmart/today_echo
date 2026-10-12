"""生成 macOS 托盘图标（assets/tray/*.png）。

菜单栏 template image：纯黑 + alpha 通道，系统按明暗主题自动反色；
18pt 逻辑尺寸，2x/3x 内置高分辨率。运行：python3 tool/gen_tray_icons.py
"""

import math
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets" / "tray"

BASE = 18  # 逻辑 pt
SCALE = 4  # 4x 超采样后缩回，保证边缘平滑
SIZE = BASE * SCALE
BLACK = (0, 0, 0, 255)
TRANSPARENT = (0, 0, 0, 0)


def new_canvas() -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (SIZE, SIZE), TRANSPARENT)
    return img, ImageDraw.Draw(img)


def s(v: float) -> float:
    """把 0..18 的逻辑坐标换算成像素。"""
    return v * SCALE


def draw_mic(draw: ImageDraw.ImageDraw, filled_body: bool) -> None:
    """简洁麦克风：胶囊机身 + 支架弧线 + 底座横线。"""
    body_l, body_t, body_r, body_b = s(6.5), s(2), s(11.5), s(9.5)
    radius = s(2.5)
    if filled_body:
        draw.rounded_rectangle(
            [body_l, body_t, body_r, body_b], radius=radius, fill=BLACK
        )
    else:
        draw.rounded_rectangle(
            [body_l, body_t, body_r, body_b], radius=radius, outline=BLACK, width=s(1.2).__int__() or 1
        )
    # 支架弧线
    arc_box = [s(4), s(4.5), s(14), s(13.5)]
    width = max(1, round(s(1.2)))
    draw.arc(arc_box, start=15, end=165, fill=BLACK, width=width)
    # 竖杆
    draw.line([s(9), s(13.5), s(9), s(15.5)], fill=BLACK, width=width)
    # 底座
    draw.line([s(6.5), s(16), s(11.5), s(16)], fill=BLACK, width=width)


def overlay_recording(draw: ImageDraw.ImageDraw) -> None:
    """右下角实心圆点：录音中。"""
    cx, cy, r = s(14), s(14), s(2.6)
    draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=BLACK)


def overlay_pause(draw: ImageDraw.ImageDraw) -> None:
    """右下角横杠：已暂停。"""
    width = max(1, round(s(1.6)))
    draw.line([s(11.5), s(14), s(16.5), s(14)], fill=BLACK, width=width)


def overlay_slash(draw: ImageDraw.ImageDraw) -> None:
    """整条斜杠：已停止。"""
    width = max(1, round(s(1.6)))
    draw.line([s(2.5), s(15.5), s(15.5), s(2.5)], fill=BLACK, width=width)


def save(img: Image.Image, name: str) -> None:
    img = img.resize((BASE * 2, BASE * 2), Image.LANCZOS)  # 2x @2pt/px
    OUT.mkdir(parents=True, exist_ok=True)
    img.save(OUT / name)
    print(f"wrote {OUT / name}")


def main() -> None:
    # 监听中：实心麦克风
    img, draw = new_canvas()
    draw_mic(draw, filled_body=True)
    save(img, "listening_template.png")

    # 录音中：实心麦克风 + 圆点
    img, draw = new_canvas()
    draw_mic(draw, filled_body=True)
    overlay_recording(draw)
    save(img, "recording_template.png")

    # 已暂停：空心麦克风 + 横杠
    img, draw = new_canvas()
    draw_mic(draw, filled_body=False)
    overlay_pause(draw)
    save(img, "paused_template.png")

    # 未开始：空心麦克风
    img, draw = new_canvas()
    draw_mic(draw, filled_body=False)
    save(img, "idle_template.png")


if __name__ == "__main__":
    main()
