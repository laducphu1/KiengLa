"""Vẽ app icon Kiểng lá (hướng D2: lá tim đốm nửa trăng, nghiêng) ra PNG.

Chạy từ thư mục app/:
    python3 tool/make_app_icon.py
rồi:
    dart run flutter_launcher_icons
    dart run flutter_native_splash:create

Sinh ra trong assets/icon/:
- icon.png             1024x1024, nền đặc (iOS, Android bản cũ)
- icon_foreground.png  1024x1024, nền trong, lá nằm trong vùng an toàn của icon adaptive
- icon_monochrome.png  1024x1024, một màu (icon theo chủ đề của Android 13+)

và trong assets/splash/ (màn khởi động, nền #173A19):
- leaf.png             576x576, chỉ có lá, ở mật độ 4x (hiện cỡ 144pt). Màn tải
                       của Flutter (SplashLoading) dùng lại đúng ảnh này để lá không xê dịch.
- leaf_android12.png   960x960, lá nhỏ hơn cho khung icon tròn của Android 12+

Chỉ cần Pillow. Hình học viết theo hệ toạ độ 0..100 giống bản thiết kế trên canvas.
"""

import math
import os

from PIL import Image, ImageDraw

BG = (0x17, 0x3A, 0x19)
LEAF = (0x6F, 0xBF, 0x67)
CREAM = (0xF3, 0xEF, 0xD9)
VEIN = (0x3C, 0x69, 0x39)

HEART = [
    ((50, 30), (42, 18), (22, 20), (20, 38)),
    ((20, 38), (18, 58), (36, 76), (50, 90)),
    ((50, 90), (64, 76), (82, 58), (80, 38)),
    ((80, 38), (78, 20), (58, 18), (50, 30)),
]
# Nửa trái của lá (phần kem) khép lại bằng gân giữa.
HALF = HEART[:2]
PETIOLE = [((50, 31), (51, 22), (54, 14), (60, 8))]
MIDRIB = [((50, 32), (50, 88))]
VEINS = [((50, 50), (64, 42)), ((50, 64), (66, 58))]

ANGLE = math.radians(-18)
PIVOT = (50, 56)
SS = 4  # vẽ to gấp 4 rồi thu nhỏ cho mịn cạnh


def bezier(seg, steps=48):
    p0, p1, p2, p3 = seg
    out = []
    for i in range(steps + 1):
        t = i / steps
        a, b, c, d = (1 - t) ** 3, 3 * (1 - t) ** 2 * t, 3 * (1 - t) * t**2, t**3
        out.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0],
                    a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return out


def path(segs):
    pts = []
    for s in segs:
        pts += bezier(s) if len(s) == 4 else list(s)
    return pts


def rotate(pts):
    cx, cy = PIVOT
    ca, sa = math.cos(ANGLE), math.sin(ANGLE)
    return [(cx + (x - cx) * ca - (y - cy) * sa, cy + (x - cx) * sa + (y - cy) * ca) for x, y in pts]


SHAPES = {
    "heart": rotate(path(HEART)),
    "half": rotate(path(HALF)),
    "petiole": rotate(path(PETIOLE)),
    "midrib": rotate(path(MIDRIB)),
    "veins": [rotate(list(v)) for v in VEINS],
}


def bbox():
    pts = SHAPES["heart"] + SHAPES["petiole"]
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    return min(xs), min(ys), max(xs), max(ys)


def render(size, fill, background=None, mono=False):
    """fill: phần chiều rộng khung mà hình lá chiếm (theo cạnh dài của khung bao)."""
    n = size * SS
    img = Image.new("RGBA", (n, n), background + (255,) if background else (0, 0, 0, 0))
    x0, y0, x1, y1 = bbox()
    k = fill * n / max(x1 - x0, y1 - y0)
    ox = n / 2 - (x0 + x1) / 2 * k
    oy = n / 2 - (y0 + y1) / 2 * k

    def tf(pts):
        return [(ox + x * k, oy + y * k) for x, y in pts]

    if mono:
        # Mặt nạ một màu: lá đặc, nửa đốm nhạt hơn, gân khoét trong suốt.
        layer = Image.new("L", (n, n), 0)
        d = ImageDraw.Draw(layer)
        d.polygon(tf(SHAPES["heart"]), fill=255)
        d.polygon(tf(SHAPES["half"]), fill=150)
        stroke(d, tf(SHAPES["petiole"]), 3.5 * k, 255)
        stroke(d, tf(SHAPES["midrib"]), 2 * k, 0)
        for v in SHAPES["veins"]:
            stroke(d, tf(v), 1.6 * k, 0)
        white = Image.new("RGBA", (n, n), (255, 255, 255, 255))
        img.paste(white, mask=layer)
    else:
        d = ImageDraw.Draw(img)
        stroke(d, tf(SHAPES["petiole"]), 3.5 * k, LEAF)
        d.polygon(tf(SHAPES["heart"]), fill=LEAF)
        d.polygon(tf(SHAPES["half"]), fill=CREAM)
        stroke(d, tf(SHAPES["midrib"]), 2 * k, VEIN)
        for v in SHAPES["veins"]:
            stroke(d, tf(v), 1.6 * k, VEIN)
    return img.resize((size, size), Image.LANCZOS)


def stroke(d, pts, width, color):
    d.line(pts, fill=color, width=max(1, round(width)), joint="curve")
    r = width / 2
    for x, y in (pts[0], pts[-1]):
        d.ellipse((x - r, y - r, x + r, y + r), fill=color)


def main():
    out = os.path.join(os.path.dirname(__file__), "..", "assets", "icon")
    os.makedirs(out, exist_ok=True)
    render(1024, 0.74, background=BG).convert("RGB").save(os.path.join(out, "icon.png"))
    # Vùng an toàn của icon adaptive là 66/108 ở giữa; để lá chiếm ~54% cho chắc.
    render(1024, 0.54).save(os.path.join(out, "icon_foreground.png"))
    render(1024, 0.54, mono=True).save(os.path.join(out, "icon_monochrome.png"))
    splash = os.path.join(os.path.dirname(__file__), "..", "assets", "splash")
    os.makedirs(splash, exist_ok=True)
    render(576, 0.70).save(os.path.join(splash, "leaf.png"))
    # Android 12+ hiện ảnh 960px trong khung 240dp; 0.42 cho lá to bằng bản 144pt ở trên.
    render(960, 0.42).save(os.path.join(splash, "leaf_android12.png"))
    print("Đã ghi", os.path.abspath(out), "và", os.path.abspath(splash))


if __name__ == "__main__":
    main()
