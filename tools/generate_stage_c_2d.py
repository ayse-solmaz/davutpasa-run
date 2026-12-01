"""
Davutpaşa Run — Aşama C (2D): Gökyüzü, Ufuk Silüeti, Zemin ve Kaldırım Dokuları
-------------------------------------------------------------------------------
tools/_build/stage_c/ground/ altına 16 adet stilize PNG üretir:
  - sky_zone1..4      (1024x512, yumuşak gradyan gökyüzü + stilize bulutlar; bölge 3 altın saat)
  - skyline_zone1..4  (1024x256, şeffaf, YATAYDA DİKİŞSİZ ufuk silüeti, atmosferik perspektif)
  - ground_zone1..4   (512x512,  yatay/dikey tileable detaylı zemin)
  - sidewalk_zone1..4 (512x128,  yatay tileable kaldırım + bordür kenarı)
"""

from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
BUILD_DIR = ROOT / "tools" / "_build" / "stage_c" / "ground"


def lerp_rgb(c0: tuple[int, int, int], c1: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    return (
        int(round(c0[0] + (c1[0] - c0[0]) * t)),
        int(round(c0[1] + (c1[1] - c0[1]) * t)),
        int(round(c0[2] + (c1[2] - c0[2]) * t)),
    )


def draw_wrapped_ellipse(draw: ImageDraw.ImageDraw, cx: float, cy: float, rx: float, ry: float, w: int, fill) -> None:
    for ox in (-w, 0, w):
        draw.ellipse([cx + ox - rx, cy - ry, cx + ox + rx, cy + ry], fill=fill)


def draw_wrapped_rect(draw: ImageDraw.ImageDraw, x0: float, y0: float, x1: float, y1: float, w: int, fill, outline=None) -> None:
    for ox in (-w, 0, w):
        draw.rectangle([x0 + ox, y0, x1 + ox, y1], fill=fill, outline=outline)


# ---------------------------------------------------------------------------
# Bölge 4: YTÜ Merkez Kütüphane İÇİ (kullanıcının paylaştığı referans foto):
# koyu açık tavan, gümüş spiral havalandırma kanalı, turuncu-kırmızı borular,
# uzun asma lambalar; siyah çerçeveli yerden tavana camlar ve dışarıda çim +
# beyaz modern kampüs binası; turuncu bölmeli çalışma masaları; beyaz kolonlar;
# açık renk laminat zemin.
# ---------------------------------------------------------------------------

def _ceiling_depth_y(k: float, h: int) -> float:
    """Tavanda k. derinlik adımının ekran y'si (ufuk = h, kamera üstü = 0)."""
    return h * (1.0 - 1.0 / (1.0 + 0.32 * k))


def _to_vp(x_top: float, y: float, vp: tuple[float, float]) -> float:
    """Üst kenarda x_top'tan kaçış noktasına giden çizginin y'deki x'i."""
    t = y / vp[1]
    return x_top + (vp[0] - x_top) * t


def draw_library_ceiling(w: int, h: int) -> Image.Image:
    """1024x512 tavan: kaçış noktası ufuk ortasında, her şey perspektifte."""
    ss = 2
    W, H = w * ss, h * ss
    img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    dr = ImageDraw.Draw(img)
    vp = (W / 2.0, float(H))

    # 1. Koyu tavan zemini; uzak uç cam duvardan gelen ışıkla hafif açık.
    for y in range(H):
        t = y / (H - 1)
        col = lerp_rgb((24, 27, 32), (78, 84, 92), t ** 2.2)
        dr.line([(0, y), (W, y)], fill=(*col, 255))

    # 2. Enine kirişler (derinlikle sıklaşır, incelir).
    for k in range(1, 40):
        y = _ceiling_depth_y(k, H)
        thick = max(1.0, 26.0 * ss * (1.0 - y / H))
        shade = lerp_rgb((12, 14, 18), (60, 64, 72), (y / H) ** 2)
        dr.rectangle([0, y - thick / 2, W, y + thick / 2], fill=(*shade, 255))

    # 3. Boyuna kirişler (kaçış noktasına koşar).
    for x_top in range(-1400 * ss, 2600 * ss, 260 * ss):
        dr.line([(x_top, 0), vp], fill=(10, 12, 16, 255), width=int(7 * ss))

    # 4. Turuncu-kırmızı sprinkler boruları.
    for x_top, col in ((-260 * ss, (214, 74, 50)), (380 * ss, (226, 92, 58)), (1300 * ss, (214, 74, 50))):
        dr.line([(x_top, 0), vp], fill=(*col, 255), width=int(5 * ss))

    # 5. Uzun asma lambalar: iki boyuna hat üzerinde, derinlik aralıklı.
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gdr = ImageDraw.Draw(glow)
    for x_top in (-700 * ss, 160 * ss, 900 * ss, 1760 * ss):
        for k in range(0, 16, 2):
            y0 = _ceiling_depth_y(k + 0.25, H)
            y1 = _ceiling_depth_y(k + 1.35, H)
            half0 = 7 * ss * (1.0 - y0 / H)
            half1 = 7 * ss * (1.0 - y1 / H)
            x0 = _to_vp(x_top, y0, vp)
            x1 = _to_vp(x_top, y1, vp)
            # Asma tel.
            dr.line([(x0, y0 - 20 * ss * (1 - y0 / H)), (x0, y0)], fill=(20, 22, 26, 255), width=max(1, int(2 * ss * (1 - y0 / H))))
            quad = [(x0 - half0 * 4, y0), (x0 + half0 * 4, y0), (x1 + half1 * 4, y1), (x1 - half1 * 4, y1)]
            gdr.polygon(quad, fill=(255, 244, 214, 150))
            dr.polygon(quad, fill=(250, 250, 246, 255))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=10 * ss))
    img.alpha_composite(glow)

    # 6. Büyük gümüş spiral havalandırma kanalı (sağ üstten içeri doğru).
    duct_top_l, duct_top_r = 700 * ss, 960 * ss
    dl = lambda y: _to_vp(duct_top_l, y, vp)
    drr = lambda y: _to_vp(duct_top_r, y, vp)
    y_end = _ceiling_depth_y(22, H)
    dr.polygon([(duct_top_l, 0), (duct_top_r, 0), (drr(y_end), y_end), (dl(y_end), y_end)], fill=(150, 156, 164, 255))
    # Silindir gölgelemesi: üst kenar parlak, alt kenar koyu şeritler.
    for frac, col in ((0.12, (206, 212, 218)), (0.28, (182, 188, 196)), (0.72, (118, 124, 132)), (0.88, (92, 98, 106))):
        x_a = duct_top_l + (duct_top_r - duct_top_l) * frac
        x_b = duct_top_l + (duct_top_r - duct_top_l) * min(1.0, frac + 0.12)
        dr.polygon([(x_a, 0), (x_b, 0), (_to_vp(x_b, y_end, vp), y_end), (_to_vp(x_a, y_end, vp), y_end)], fill=(*col, 255))
    # Spiral dikiş halkaları.
    k = 0.0
    while True:
        y = _ceiling_depth_y(k, H)
        if y >= y_end:
            break
        dr.line([(dl(y), y + 6 * ss * (1 - y / H)), (drr(y), y - 6 * ss * (1 - y / H))], fill=(96, 102, 110, 255), width=max(1, int(3 * ss * (1 - y / H))))
        k += 0.35

    # 7. Uzak uçta cam duvarın üstündeki aydınlık bant (ufka yakın).
    for y in range(int(H * 0.9), H):
        t = (y - H * 0.9) / (H * 0.1)
        dr.line([(0, y), (W, y)], fill=(*lerp_rgb((84, 90, 98), (150, 160, 168), t), 255))

    return img.resize((w, h), Image.Resampling.LANCZOS)


def draw_library_window_wall(w: int, h: int) -> Image.Image:
    """1024x256 ufuk: yerden tavana cam duvar + dışarısı + çalışma masaları.

    Yatayda dikişsiz (tüm tekrarlar 1024'ü tam böler).
    """
    ss = 2
    W, H = w * ss, h * ss
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    s = float(ss)
    # Geniş ekranlarda ufuk resmi büyür; cam duvar alt kısımda kalsın ki
    # tavan her ekranda görünsün.
    top = 96 * s          # Cam duvar üst kenarı (üstü tavana açık)
    lawn_y = 184 * s      # Dışarıdaki çim hattı

    # 1. Dışarısı: açık gök, beyaz modern kampüs binası, ağaçlar, çim.
    for y in range(int(top), H):
        t = (y - top) / (lawn_y - top)
        col = lerp_rgb((214, 228, 238), (236, 240, 242), min(1.0, t))
        dr.line([(0, y), (W, y)], fill=(*col, 255))
    # Beyaz bina: uzun yatay şerit pencereli (referans fotoğraftaki gibi).
    for bx, bw, bt in ((60, 420, 126), (560, 380, 132)):
        x0, x1 = bx * s, (bx + bw) * s
        dr.rectangle([x0, bt * s, x1, lawn_y], fill=(232, 234, 236, 255))
        for ry in range(int(bt + 7), 180, 9):
            dr.rectangle([x0 + 6 * s, ry * s, x1 - 6 * s, (ry + 4) * s], fill=(150, 162, 174, 255))
        dr.rectangle([x0 - 4 * s, (bt - 5) * s, x1 + 4 * s, bt * s], fill=(204, 208, 212, 255))
    # Ağaç kümeleri (dikişsiz).
    for tx in range(0, w, 64):
        r = 12 + (tx * 13 % 8)
        for ox in (-w, 0, w):
            cx = (tx + ox + 20) * s
            dr.ellipse([cx - r * s, (lawn_y / s - r * 1.5) * s, cx + r * s, lawn_y + 4 * s], fill=(92, 138, 84, 255))
    dr.rectangle([0, lawn_y, W, H], fill=(112, 176, 84, 255))
    dr.rectangle([0, lawn_y, W, lawn_y + 6 * s], fill=(96, 156, 72, 255))

    # 2. Cam yansıması: hafif serin ton.
    tint = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(tint).rectangle([0, top, W, H], fill=(180, 200, 214, 38))
    img.alpha_composite(tint)

    # 3. Siyah doğrama: dikmeler (64 px), kalın ana dikmeler (128 px), kayıtlar.
    for x in range(0, w + 1, 64):
        thick = 7 if x % 128 == 0 else 4
        dr.rectangle([(x - thick / 2) * s, top, (x + thick / 2) * s, H], fill=(22, 24, 28, 255))
    for y in (top, 142 * s):
        dr.rectangle([0, y - 3 * s, W, y + 3 * s], fill=(22, 24, 28, 255))
    # Tavan alt kenarı / kiriş bandı.
    dr.rectangle([0, top - 10 * s, W, top - 2 * s], fill=(34, 36, 42, 255))

    # 4. Beyaz kolonlar (512 px aralık).
    for cx in (160, 672):
        dr.rectangle([(cx - 18) * s, top - 10 * s, (cx + 18) * s, H], fill=(236, 236, 232, 255))
        dr.rectangle([(cx + 10) * s, top - 10 * s, (cx + 18) * s, H], fill=(206, 206, 202, 255))

    # 5. Turuncu bölmeli çalışma masası sıraları (önde, dikişsiz).
    desk_y = 220 * s
    for x in range(0, w, 48):
        for ox in (-w, 0, w):
            px = (x + ox) * s
            # Bölme paneli (turuncu, koyu çerçeve).
            dr.rectangle([px + 2 * s, 186 * s, px + 44 * s, desk_y], fill=(36, 38, 42, 255))
            dr.rectangle([px + 4 * s, 188 * s, px + 42 * s, desk_y - 2 * s], fill=(234, 92, 40, 255))
            dr.rectangle([px + 4 * s, 188 * s, px + 42 * s, 192 * s], fill=(248, 128, 72, 255))
    # Masa tablası ve ayakları.
    dr.rectangle([0, desk_y, W, desk_y + 6 * s], fill=(238, 234, 226, 255))
    dr.rectangle([0, desk_y + 6 * s, W, desk_y + 8 * s], fill=(176, 170, 160, 255))
    for x in range(10, w, 96):
        for ox in (-w, 0, w):
            lx = (x + ox) * s
            dr.rectangle([lx, desk_y + 8 * s, lx + 3 * s, H], fill=(46, 48, 52, 255))
    # Dizüstüler (ekran ışığı) ve oturan öğrenci siluetleri.
    for x in range(30, w, 144):
        for ox in (-w, 0, w):
            lx = (x + ox) * s
            dr.polygon([(lx, desk_y), (lx + 22 * s, desk_y), (lx + 18 * s, desk_y - 14 * s), (lx + 4 * s, desk_y - 14 * s)], fill=(196, 206, 216, 255))
            hx = lx + 58 * s
            dr.ellipse([hx - 8 * s, 196 * s, hx + 8 * s, 212 * s], fill=(58, 46, 42, 255))
            dr.rounded_rectangle([hx - 15 * s, 210 * s, hx + 15 * s, desk_y + 30 * s], radius=int(8 * s), fill=(54, 62, 84, 255))
    # Gri sandalye sırtları (en önde).
    for x in range(20, w, 72):
        for ox in (-w, 0, w):
            cx = (x + ox) * s
            dr.rounded_rectangle([cx, 232 * s, cx + 26 * s, 252 * s], radius=int(4 * s), fill=(112, 116, 122, 255))
            dr.rectangle([cx + 2 * s, 252 * s, cx + 4 * s, H], fill=(70, 72, 78, 255))
            dr.rectangle([cx + 22 * s, 252 * s, cx + 24 * s, H], fill=(70, 72, 78, 255))

    return img.resize((w, h), Image.Resampling.LANCZOS)


def draw_library_floor(w: int, h: int, light: bool) -> Image.Image:
    """Açık renk laminat parke (dikişsiz): 32 px tahtalar, kaydırmalı ekler."""
    img = Image.new("RGBA", (w, h), (170, 158, 140, 255))
    dr = ImageDraw.Draw(img)
    plank_h = 32
    tones = [(198, 186, 166), (188, 176, 156), (206, 194, 174), (182, 170, 152)]
    if not light:
        tones = [lerp_rgb(t, (120, 112, 104), 0.25) for t in tones]
    for row in range(h // plank_h):
        y0 = row * plank_h
        c = tones[row % len(tones)]
        dr.rectangle([0, y0, w, y0 + plank_h - 2], fill=(*c, 255))
        dr.line([(0, y0 + plank_h - 1), (w, y0 + plank_h - 1)], fill=(150, 138, 122, 200), width=2)
        for j in range(2):
            jx = (row * 176 + 60 + j * (w // 2)) % w
            dr.line([(jx, y0), (jx, y0 + plank_h - 2)], fill=(150, 138, 122, 220), width=2)
        for gy in (8, 19):
            dr.line([(0, y0 + gy), (w, y0 + gy)], fill=(*lerp_rgb(c, (150, 136, 118), 0.4), 90), width=1)
    return img



def build_sky(zone: int) -> Image.Image:
    w, h = 1024, 512
    if zone == 4:
        return draw_library_ceiling(w, h)
    palettes = {
        # (top, mid, horizon, cloud_main, cloud_hi, sun_opt)
        1: ((72, 134, 212), (132, 184, 236), (206, 228, 246), (242, 248, 255, 215), (255, 255, 255, 235), None),
        2: ((54, 148, 226), (118, 196, 244), (206, 238, 248), (248, 252, 255, 225), (255, 255, 255, 240), (820, 128, 44, (255, 248, 206, 210))),
        3: ((76, 86, 152), (194, 126, 118), (252, 194, 114), (252, 214, 162, 210), (255, 236, 198, 230), (512, 340, 74, (255, 232, 156, 220))),
        4: ((66, 78, 128), (138, 118, 146), (228, 186, 148), (236, 214, 196, 195), (248, 232, 214, 215), None),
    }
    top, mid, hor, c_main, c_hi, sun = palettes[zone]
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    dr = ImageDraw.Draw(img)
    for y in range(h):
        t = y / (h - 1)
        col = lerp_rgb(top, mid, t / 0.55) if t < 0.55 else lerp_rgb(mid, hor, (t - 0.55) / 0.45)
        dr.line([(0, y), (w, y)], fill=(*col, 255))

    if sun:
        sx, sy, sr, scol = sun
        glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        gdr = ImageDraw.Draw(glow)
        gdr.ellipse([sx - sr * 2.4, sy - sr * 2.4, sx + sr * 2.4, sy + sr * 2.4], fill=(scol[0], scol[1], scol[2], 70))
        gdr.ellipse([sx - sr, sy - sr, sx + sr, sy + sr], fill=scol)
        glow = glow.filter(ImageFilter.GaussianBlur(radius=10))
        img.alpha_composite(glow)

    # Yatayda dikişsiz stilize bulut kümeleri
    cloud_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    cdr = ImageDraw.Draw(cloud_layer)
    rng = random.Random(100 + zone * 17)
    for _ in range(7):
        cx = rng.randint(0, w - 1)
        cy = rng.randint(76, 260)
        bw = rng.randint(70, 130)
        bh = rng.randint(24, 42)
        draw_wrapped_ellipse(cdr, cx, cy, bw, bh, w, c_main)
        draw_wrapped_ellipse(cdr, cx - bw * 0.42, cy + 6, bw * 0.55, bh * 0.72, w, c_main)
        draw_wrapped_ellipse(cdr, cx + bw * 0.42, cy + 6, bw * 0.58, bh * 0.76, w, c_main)
        draw_wrapped_ellipse(cdr, cx - bw * 0.12, cy - bh * 0.25, bw * 0.52, bh * 0.58, w, c_hi)
    img.alpha_composite(cloud_layer)
    return img


def _haze(rgb: tuple[int, int, int], haze: tuple[int, int, int], t: float, a: int = 255) -> tuple[int, int, int, int]:
    """Atmosferik perspektif: rengi ufuk pusuna doğru karıştırır."""
    return (*lerp_rgb(rgb, haze, t), a)


def _arched_window(dr: ImageDraw.ImageDraw, x0: float, y0: float, ww: float, wh: float, fill, frame=None) -> None:
    """Yarım daire kemerli pencere/kapı (x0, y0 = sol üst)."""
    r = ww / 2.0
    if frame is not None:
        pad = max(2.0, ww * 0.14)
        dr.ellipse([x0 - pad, y0 - pad, x0 + ww + pad, y0 + ww + pad], fill=frame)
        dr.rectangle([x0 - pad, y0 + r, x0 + ww + pad, y0 + wh], fill=frame)
    dr.ellipse([x0, y0, x0 + ww, y0 + ww], fill=fill)
    dr.rectangle([x0, y0 + r, x0 + ww, y0 + wh], fill=fill)


def _umbrella_pine(dr: ImageDraw.ImageDraw, x: float, ground: float, height: float, color, trunk) -> None:
    """İstanbul fıstık çamı: ince gövde + geniş, yassı tepe."""
    dr.rectangle([x - height * 0.03, ground - height * 0.72, x + height * 0.03, ground], fill=trunk)
    cw = height * 0.62
    top = ground - height
    for ox, oy, rx, ry in ((0, 0.10, 1.0, 0.20), (-0.45, 0.20, 0.55, 0.16), (0.45, 0.18, 0.58, 0.17), (0.05, 0.02, 0.6, 0.14)):
        cx = x + ox * cw
        cy = top + oy * height + height * 0.12
        dr.ellipse([cx - rx * cw * 0.5, cy - ry * height * 0.5, cx + rx * cw * 0.5, cy + ry * height * 0.5], fill=color)


def _cypress(dr: ImageDraw.ImageDraw, x: float, ground: float, height: float, color) -> None:
    w = height * 0.16
    dr.polygon([(x, ground - height), (x + w * 0.55, ground - height * 0.55), (x + w * 0.5, ground), (x - w * 0.5, ground), (x - w * 0.55, ground - height * 0.55)], fill=color)


def draw_davutpasa_kisla(w: int, h: int, cx: int) -> Image.Image:
    """Davutpaşa Kışlası cephesi (gün batımı ışığında, uzak mesafe pusu ile).

    2x çözünürlükte çizilip küçültülür (yumuşak kemer kenarları için).
    """
    ss = 2
    layer = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    dr = ImageDraw.Draw(layer)
    haze = (232, 178, 128)  # bölge 3 gün batımı ufuk tonu
    wall = _haze((236, 222, 194), haze, 0.22)
    wall_shade = _haze((206, 186, 158), haze, 0.25)
    pilaster = _haze((246, 236, 214), haze, 0.18)
    cornice = _haze((190, 170, 146), haze, 0.25)
    roof = _haze((128, 120, 124), haze, 0.30)
    glass = _haze((58, 54, 66), haze, 0.20)
    glass_lit = _haze((255, 214, 150), haze, 0.10)
    frame = _haze((250, 242, 224), haze, 0.15)
    pine = _haze((46, 66, 56), haze, 0.28)
    pine_far = _haze((70, 88, 78), haze, 0.42)
    trunk = _haze((70, 54, 44), haze, 0.30)

    s = float(ss)
    ground = h * s
    # Ana ölçüler (1x piksel): uzun kanatlar + öne çıkan orta kütle.
    wing_w, wing_h = 620.0, 84.0
    pav_w, pav_h = 168.0, 104.0
    left = (cx - wing_w / 2) * s
    right = (cx + wing_w / 2) * s
    wing_top = ground - wing_h * s
    pav_l = (cx - pav_w / 2) * s
    pav_r = (cx + pav_w / 2) * s
    pav_top = ground - pav_h * s

    # Arka sıradaki uzak çamlar (binanın arkasından taşan tepeler).
    for tx in (cx - 300, cx - 230, cx - 120, cx + 130, cx + 240, cx + 310):
        _umbrella_pine(dr, tx * s, wing_top + 30 * s, 58 * s, pine_far, pine_far)
    # Kışlanın iki yanında devam eden kampüs ağaç hattı (yatayda dikişsiz).
    for tx in range(-20, w + 40, 46):
        if cx - wing_w / 2 - 30 < tx < cx + wing_w / 2 + 30:
            continue
        th = 60 + (tx * 37 % 23)
        for ox in (-w, 0, w):
            _umbrella_pine(dr, (tx + ox) * s, ground, th * s, pine_far, trunk)

    # Kanatlar: duvar, saçak, çatı çizgisi, iki kat kemerli pencereler.
    dr.rectangle([left, wing_top, right, ground], fill=wall)
    dr.rectangle([left, wing_top - 5 * s, right, wing_top], fill=roof)
    dr.rectangle([left - 2 * s, wing_top, right + 2 * s, wing_top + 5 * s], fill=cornice)
    dr.rectangle([left, ground - wing_h * 0.5 * s, right, ground - wing_h * 0.5 * s + 3 * s], fill=cornice)
    win_w, win_h = 9.0, 22.0
    step = 21.0
    x = cx - wing_w / 2 + 12
    while x < cx + wing_w / 2 - 12:
        if not (cx - pav_w / 2 - 8 < x + win_w and x < cx + pav_w / 2 + 8):
            for floor_y in (wing_top / s + 12, ground / s - wing_h * 0.5 + 9):
                lit = (int(x) // 21) % 7 == 3
                _arched_window(dr, x * s, floor_y * s, win_w * s, win_h * s, glass_lit if lit else glass, frame)
        x += step

    # Orta giriş kütlesi: hafif öne çıkık, pilastrlı üç bölme.
    dr.rectangle([pav_l - 4 * s, pav_top, pav_l, ground], fill=wall_shade)
    dr.rectangle([pav_l, pav_top, pav_r, ground], fill=wall)
    dr.rectangle([pav_l - 6 * s, pav_top - 6 * s, pav_r + 6 * s, pav_top], fill=roof)
    dr.rectangle([pav_l - 4 * s, pav_top, pav_r + 4 * s, pav_top + 7 * s], fill=cornice)
    mid_band = ground - pav_h * 0.46 * s
    dr.rectangle([pav_l, mid_band, pav_r, mid_band + 4 * s], fill=cornice)
    bay = pav_w / 3.0
    for i in range(4):
        px = cx - pav_w / 2 + i * bay
        dr.rectangle([(px - 4) * s, pav_top + 7 * s, (px + 4) * s, ground], fill=pilaster)
    for i in range(3):
        bx = cx - pav_w / 2 + i * bay + bay / 2
        # Üst kat: uzun kemerli pencere.
        _arched_window(dr, (bx - 10) * s, pav_top + 16 * s, 20 * s, 34 * s, glass, frame)
        # Zemin kat: büyük kemerli kapı.
        _arched_window(dr, (bx - 15) * s, mid_band + 12 * s, 30 * s, (ground / s - (mid_band / s + 12)) * s, glass, frame)

    # Ön plandaki çamlar ve servi (fotoğraftaki gibi girişin iki yanında).
    for tx, th in ((cx - 268, 118), (cx - 182, 96), (cx + 196, 104), (cx + 286, 124)):
        _umbrella_pine(dr, tx * s, ground, th * s, pine, trunk)
    for tx, th in ((cx - 112, 70), (cx + 114, 74)):
        _cypress(dr, tx * s, ground, th * s, pine)

    return layer.resize((w, h), Image.Resampling.LANCZOS)


def draw_orta_bahce(w: int, h: int) -> Image.Image:
    """Orta Bahçe (kullanıcının paylaştığı referans foto): geniş çim avlunun
    ardında uzanan Kışla kanadı — açık sarı cephe, kırmızı kiremitli kırma
    çatı, sıra sıra pencereler — önünde uzun yapraklı ağaçlar ve direkler.

    1024x256, yatayda dikişsiz (tüm tekrarlar 1024'ü tam böler).
    """
    ss = 2
    W, H = w * ss, h * ss
    s = float(ss)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    rng = random.Random(4242)

    haze = (206, 226, 240)
    wall = _haze((238, 222, 168), haze, 0.12)
    wall_shade = _haze((214, 196, 142), haze, 0.14)
    roof = _haze((190, 84, 50), haze, 0.12)
    roof_dark = _haze((150, 64, 40), haze, 0.14)
    sill = _haze((248, 240, 214), haze, 0.10)
    glass = _haze((86, 96, 108), haze, 0.16)
    lawn = (104, 168, 72, 255)
    lawn_far = (122, 176, 86, 255)

    roof_top = 92 * s
    eave = 120 * s
    base = 226 * s

    # 1. Kırma çatı (kiremit sıraları) ve saçak.
    dr.rectangle([0, roof_top, W, eave], fill=roof)
    for y in range(int(roof_top), int(eave), int(5 * s)):
        dr.line([(0, y), (W, y)], fill=roof_dark, width=max(1, int(s)))
    dr.rectangle([0, roof_top - 2 * s, W, roof_top + 2 * s], fill=roof_dark)
    dr.rectangle([0, eave, W, eave + 4 * s], fill=sill)

    # 2. Cephe: üç kat, katlar arası silme, pencere aksları her 32 px.
    dr.rectangle([0, eave + 4 * s, W, base], fill=wall)
    for fy in (156, 192):
        dr.rectangle([0, fy * s, W, (fy + 3) * s], fill=wall_shade)
    for x in range(0, w, 32):
        for ox in (0, w):
            px = (x + ox + 10) * s
            if px > W:
                continue
            # Üst iki kat dikdörtgen, zemin kat kemerli pencere.
            for wy, wh in ((128, 22), (163, 22)):
                dr.rectangle([px - 1 * s, (wy - 1) * s, px + 13 * s, (wy + wh + 2) * s], fill=sill)
                dr.rectangle([px, wy * s, px + 12 * s, (wy + wh) * s], fill=glass)
            _arched_window(dr, px, 198 * s, 12 * s, 24 * s, glass, sill)
    # Hafif köşe/çıkıntı gölgeleri (256 px'de bir) cepheyi böler.
    for x in range(0, w, 256):
        dr.rectangle([x * s, eave + 4 * s, (x + 5) * s, base], fill=wall_shade)

    # 3. Çim avlu (uzaktan yakına iki ton) ve patika.
    dr.rectangle([0, base, W, H], fill=lawn_far)
    dr.rectangle([0, base + 12 * s, W, H], fill=lawn)
    dr.rectangle([0, base + 6 * s, W, base + 9 * s], fill=(214, 206, 186, 255))

    # 4. Uzun yapraklı ağaçlar (çınar/akasya), gövdeli; dikişsiz.
    def tree(cx: float, height: float, spread: float, sparse: bool) -> None:
        ground = base + 10 * s
        trunk = (94, 78, 62, 255)
        dr.line([(cx, ground), (cx + 3 * s, ground - height * 0.72)], fill=trunk, width=int(3 * s))
        dr.line([(cx + 2 * s, ground - height * 0.45), (cx + spread * 0.35, ground - height * 0.8)], fill=trunk, width=int(2 * s))
        dr.line([(cx + 2 * s, ground - height * 0.5), (cx - spread * 0.3, ground - height * 0.85)], fill=trunk, width=int(2 * s))
        greens = [(84, 132, 62), (104, 150, 70), (70, 116, 54)]
        blobs = 5 if sparse else 9
        for i in range(blobs):
            bx = cx + rng.uniform(-spread * 0.5, spread * 0.5)
            by = ground - height * rng.uniform(0.62, 0.98)
            r = spread * rng.uniform(0.16, 0.28)
            dr.ellipse([bx - r, by - r * 0.85, bx + r, by + r * 0.85], fill=(*rng.choice(greens), 255))

    for tx in (40, 150, 236, 330, 452, 560, 650, 760, 868, 960):
        th = rng.uniform(120, 168) * s
        sp = rng.uniform(60, 96) * s
        sparse = rng.random() < 0.35
        for ox in (-w, 0, w):
            tree((tx + ox) * s, th, sp, sparse)

    # 5. Aydınlatma direkleri.
    for lx in (100, 612):
        for ox in (-w, 0, w):
            x = (lx + ox) * s
            dr.rectangle([x, base - 96 * s, x + 2 * s, base + 10 * s], fill=(70, 76, 84, 255))
            dr.rectangle([x - 3 * s, base - 99 * s, x + 6 * s, base - 95 * s], fill=(70, 76, 84, 255))

    # 6. Çimde oturan öğrenci grupları (küçük siluetler).
    shirts = [(226, 74, 60), (238, 236, 230), (60, 70, 96), (214, 120, 140), (52, 60, 70)]
    for gx in (190, 520, 840):
        for i in range(3):
            x = (gx + i * 11) * s
            y = base + 16 * s
            dr.ellipse([x - 3 * s, y - 15 * s, x + 3 * s, y - 9 * s], fill=(70, 52, 42, 255))
            dr.rounded_rectangle([x - 5 * s, y - 10 * s, x + 5 * s, y], radius=int(2 * s), fill=(*shirts[(gx + i) % len(shirts)], 255))
            dr.rectangle([x - 7 * s, y - 2 * s, x + 7 * s, y + 1 * s], fill=(48, 56, 72, 255))

    return img.resize((w, h), Image.Resampling.LANCZOS)


def _gate_font(size: int):
    """Kapı yazısı için Türkçe karakter destekli bir font (yoksa Pillow varsayılanı)."""
    from PIL import ImageFont
    for name in ("arialbd.ttf", "arial.ttf", "DejaVuSans-Bold.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default(size=size)


def _star(cx: float, cy: float, r: float) -> list[tuple[float, float]]:
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * 0.42
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    return pts


def draw_campus_gate(w: int, h: int) -> Image.Image:
    """Kampüs Yolu & Metro (kullanıcının paylaştığı referans foto): YTÜ
    Davutpaşa kampüs girişi — brüt beton anıtsal kapı, eğimli çatı plağı,
    üst kirişte "YILDIZ TEKNİK ÜNİVERSİTESİ" yazısı, altında renkli
    turnikeler ve önünde geniş merdiven. Arkada ağaç hattı ve alçak binalar.

    Resmi YTÜ logosu kopyalanmaz; yerine sade bir yıldız amblemi çizilir.
    1024x256, yatayda dikişsiz (kapı ortada tek, ağaçlar/binalar sarılır).
    """
    ss = 2
    W, H = w * ss, h * ss
    s = float(ss)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    rng = random.Random(1907)
    haze = (196, 214, 232)

    ground = 236 * s
    # 1. Arka plan: alçak kampüs binaları ve ağaç hattı (dikişsiz).
    for bx, bw, bh in ((20, 120, 46), (260, 90, 38), (760, 150, 52), (930, 80, 40)):
        for ox in (-w, 0, w):
            x0 = (bx + ox) * s
            dr.rectangle([x0, ground - bh * s, x0 + bw * s, ground], fill=_haze((176, 182, 190), haze, 0.35))
            for ry in range(int(bh - 10), 6, -12):
                dr.rectangle([x0 + 6 * s, ground - ry * s, x0 + (bw - 6) * s, ground - (ry - 4) * s], fill=_haze((120, 132, 146), haze, 0.35))
    for tx in range(0, w, 26):
        r = rng.uniform(16, 30)
        for ox in (-w, 0, w):
            cx = (tx + ox) * s
            dr.ellipse([cx - r * s, ground - (r * 1.9) * s, cx + r * s, ground - 2 * s], fill=_haze((60, 96, 58), haze, 0.30))
    dr.rectangle([0, ground - 6 * s, W, H], fill=(118, 150, 92, 255))

    concrete = (198, 196, 190, 255)
    concrete_dark = (164, 162, 156, 255)
    concrete_light = (216, 214, 208, 255)
    seam = (178, 176, 170, 255)

    def board_lines(x0: float, y0: float, x1: float, y1: float) -> None:
        # Ahşap kalıp izi (brüt beton yatay çizgileri).
        y = y0 + 7 * s
        while y < y1:
            dr.line([(x0, y), (x1, y)], fill=seam, width=max(1, int(s)))
            y += 9 * s

    left_x0, left_x1 = 300 * s, 346 * s
    right_x0, right_x1 = 652 * s, 718 * s
    head_y0, head_y1 = 104 * s, 154 * s

    # 2. Eğimli çatı plağı (soldan sağa yükselen).
    slab = [(286 * s, 104 * s), (724 * s, 46 * s), (724 * s, 70 * s), (286 * s, 120 * s)]
    dr.polygon(slab, fill=concrete_light)
    dr.polygon([(286 * s, 114 * s), (724 * s, 62 * s), (724 * s, 70 * s), (286 * s, 120 * s)], fill=concrete_dark)

    # 3. Sağ ana ayak (yüksek kutu) ve sol ayak.
    dr.rectangle([right_x0, 64 * s, right_x1, ground], fill=concrete)
    dr.rectangle([right_x0, 64 * s, right_x0 + 10 * s, ground], fill=concrete_dark)
    board_lines(right_x0, 64 * s, right_x1, ground)
    dr.rectangle([left_x0, head_y1, left_x1, ground], fill=concrete)
    dr.rectangle([left_x1 - 8 * s, head_y1, left_x1, ground], fill=concrete_dark)
    board_lines(left_x0, head_y1, left_x1, ground)

    # 4. Üst kiriş: yazı ve amblem.
    dr.rectangle([left_x0, head_y0 + 6 * s, right_x0, head_y1], fill=concrete)
    board_lines(left_x0, head_y0 + 6 * s, right_x0, head_y1)
    dr.rectangle([left_x0, head_y1 - 6 * s, right_x0, head_y1], fill=concrete_dark)
    ink = (112, 110, 106, 255)
    ex, ey, er = 384 * s, 130 * s, 16 * s
    dr.ellipse([ex - er, ey - er, ex + er, ey + er], outline=ink, width=int(2 * s))
    dr.polygon(_star(ex, ey, er * 0.7), fill=ink)
    font = _gate_font(int(15 * s))
    dr.text((410 * s, 122 * s), "YILDIZ TEKNİK ÜNİVERSİTESİ", font=font, fill=ink)

    # 5. Geçit altı: gölgeli iç, ince sundurma, renkli turnikeler.
    dr.rectangle([left_x1, head_y1, right_x0, ground], fill=(92, 98, 104, 255))
    # Arkadaki kampüs görüntüsü (geçidin içinden).
    dr.rectangle([left_x1, 172 * s, right_x0, ground], fill=_haze((96, 130, 84), haze, 0.25))
    dr.rectangle([left_x1, 200 * s, right_x0, 204 * s], fill=concrete_light)
    for i, col in enumerate([(40, 110, 200), (40, 110, 200), (232, 196, 40), (220, 64, 56), (60, 160, 90),
                             (40, 110, 200), (232, 196, 40), (220, 64, 56), (60, 160, 90), (40, 110, 200)]):
        tx = (400 + i * 24) * s
        dr.rectangle([tx, 212 * s, tx + 9 * s, ground], fill=(*col, 255))
        dr.rectangle([tx, 212 * s, tx + 9 * s, 215 * s], fill=(240, 240, 236, 255))

    # 6. Önde geniş merdiven.
    for i, y in enumerate(range(int(ground), H, int(5 * s))):
        shade = (186, 184, 178, 255) if i % 2 == 0 else (168, 166, 160, 255)
        dr.rectangle([272 * s, y, 740 * s, y + 5 * s], fill=shade)

    return img.resize((w, h), Image.Resampling.LANCZOS)


def build_skyline(zone: int) -> Image.Image:
    """1024x256 şeffaf, yatayda dikişsiz atmosferik perspektifli ufuk silüeti."""
    w, h = 1024, 256
    if zone == 4:
        return draw_library_window_wall(w, h)
    if zone == 2:
        return draw_orta_bahce(w, h)
    if zone == 1:
        return draw_campus_gate(w, h)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)

    # Atmosferik perspektif: uzak katman açık, yakın katman hafif daha koyu mavi-gri/sıcak gri
    tones = {
        1: ((156, 176, 202, 215), (124, 146, 176, 245)),
        2: ((148, 178, 186, 215), (112, 148, 152, 245)),
        3: ((176, 162, 168, 215), (144, 126, 138, 245)),
        4: ((144, 148, 172, 215), (110, 114, 142, 245)),
    }
    far_c, near_c = tones[zone]
    rng = random.Random(200 + zone * 31)

    # 1. Uzak tepe/bina hattı (dikişsiz sinüs + bloklar)
    pts = []
    for x in range(0, w + 1, 8):
        ang = (x / w) * math.tau
        y = 148 - int(22 * math.sin(ang * 2) + 14 * math.cos(ang * 5 + zone))
        pts.append((x, y))
    pts.extend([(w, h), (0, h)])
    dr.polygon(pts, fill=far_c)

    if zone == 1:
        # Metro kanopileri + şehir binaları + ağaç hattı
        x = 12
        while x < w:
            bw = rng.randint(44, 88)
            bh = rng.randint(76, 148)
            draw_wrapped_rect(dr, x, h - bh, x + bw, h, w, near_c)
            if rng.random() < 0.45:
                draw_wrapped_rect(dr, x + 10, h - bh - 12, x + bw - 10, h - bh, w, near_c)
            x += bw + rng.randint(14, 34)
        for tx in range(0, w, 46):
            r = rng.randint(20, 32)
            draw_wrapped_ellipse(dr, tx, h - r - 12, r, r, w, near_c)

    elif zone == 3:
        # Gerçek referans: Davutpaşa Kışlası (Taş Bina, 1826-1832). Uzun iki katlı
        # krem cephe, pilastrlı üç bölmeli orta giriş kütlesi, altta üç büyük
        # kemerli kapı, üstte üç kemerli pencere; çevresinde çam ağaçları.
        # Bkz. commons.wikimedia.org/wiki/Category:Davutpaşa_Barracks
        img.alpha_composite(draw_davutpasa_kisla(w, h, cx=512))
        return img

    return img


def build_ground(zone: int) -> Image.Image:
    """512x512 yatay ve dikey tileable detaylı stilize zemin dokusu."""
    w, h = 512, 512
    rng = random.Random(300 + zone * 41)

    if zone == 1:
        # Bölge 1: Sade, dikişsiz mavi-gri asfalt + ince pürüz.
        # Şerit çizgileri, derzler ve çatlaklar dokuya BASILMAZ: doku şerit başına
        # yan yana döşendiği için bunlar yolda tekrar eden bozulmalar üretir.
        # Şerit ayırıcılar oyun kodunda perspektife uygun olarak çizilir.
        img = Image.new("RGBA", (w, h), (68, 78, 94, 255))
        dr = ImageDraw.Draw(img)
        for _ in range(900):
            x, y = rng.randint(0, w - 1), rng.randint(0, h - 1)
            c = rng.choice([(62, 72, 88, 255), (74, 84, 100, 255), (78, 88, 104, 255)])
            # Kenardan taşan pürüzleri karşı kenara sar -> yatay & dikey dikişsiz.
            for ox in (-w, 0, w):
                for oy in (-h, 0, h):
                    dr.rectangle([x + ox, y + oy, x + ox + 2, y + oy + 2], fill=c)
        return img

    if zone == 2:
        # Bölge 2: Canlı yeşil çim + farklı yeşil tonlarda çim tutamları
        img = Image.new("RGBA", (w, h), (76, 162, 74, 255))
        dr = ImageDraw.Draw(img)
        # Hafif biçilmiş çim bantları (tileable)
        for y in range(0, h, 128):
            dr.rectangle([0, y, w, y + 64], fill=(86, 174, 82, 255))
        # Çim tutamları & küçük yonca lekeleri
        for _ in range(140):
            tx, ty = rng.randint(0, w - 1), rng.randint(0, h - 1)
            col = rng.choice([(56, 134, 56, 255), (104, 194, 92, 255), (64, 146, 62, 255)])
            for ox in (-w, 0, w):
                dr.polygon([(tx + ox, ty + 12), (tx + ox + 5, ty), (tx + ox + 10, ty + 12)], fill=col)
                dr.polygon([(tx + ox + 6, ty + 12), (tx + ox + 12, ty + 2), (tx + ox + 16, ty + 12)], fill=col)
        return img

    if zone == 3:
        # Bölge 3: Sıcak taş / altın saat taş parke deseni (tam 64px bölünür -> dikişsiz)
        img = Image.new("RGBA", (w, h), (168, 146, 114, 255))
        dr = ImageDraw.Draw(img)
        tw, th = 64, 64
        tones = [(214, 188, 146), (224, 198, 156), (202, 176, 136), (218, 192, 148)]
        for row in range(h // th):
            off = (tw // 2) if row % 2 == 1 else 0
            for col_i in range(-1, w // tw + 2):
                x0 = col_i * tw + off
                y0 = row * th
                c = tones[(row * 3 + col_i * 5) % len(tones)]
                dr.rounded_rectangle([x0 + 3, y0 + 3, x0 + tw - 3, y0 + th - 3], radius=6, fill=(*c, 255))
                dr.line([(x0 + 6, y0 + 5), (x0 + tw - 8, y0 + 5)], fill=(238, 218, 182, 160), width=2)
        return img

    # Bölge 4: kütüphane içi açık renk laminat parke.
    return draw_library_floor(w, h, light=True)


def build_sidewalk(zone: int) -> Image.Image:
    """512x128 yatay tileable kaldırım + belirgin bordür kenarı."""
    w, h = 512, 128
    palettes = {
        1: ((146, 156, 170), (168, 178, 192), (106, 116, 130), (226, 184, 44)),   # Gri kaldırım + sarı uyarı bordür
        2: ((172, 182, 164), (192, 202, 182), (126, 138, 118), (94, 154, 82)),    # Bahçe taşı + yeşil bordür
        3: ((216, 194, 158), (232, 212, 178), (174, 152, 120), (186, 136, 82)),   # Sıcak taş kaldırım + altın bordür
        4: ((218, 204, 178), (234, 222, 198), (166, 146, 118), (104, 68, 44)),    # Krem kütüphane kenarı + koyu ahşap bordür
    }
    if zone == 4:
        # Kütüphane içi: koridor parkesi + koyu süpürgelik "bordür".
        img = draw_library_floor(w, h, light=False)
        dr = ImageDraw.Draw(img)
        dr.rectangle([0, h - 24, w, h], fill=(64, 66, 72, 255))
        dr.line([(0, h - 24), (w, h - 24)], fill=(200, 200, 204, 140), width=2)
        return img
    base, hi, grout, curb = palettes[zone]
    img = Image.new("RGBA", (w, h), (*base, 255))
    dr = ImageDraw.Draw(img)

    # Kaldırım taş derzleri (64px tam böler -> dikişsiz)
    for x in range(0, w, 64):
        dr.rectangle([x + 2, 4, x + 62, h - 26], fill=(*hi, 255), outline=(*grout, 255), width=2)
    # Alt kenarda belirgin bordür taşı (24px)
    dr.rectangle([0, h - 24, w, h], fill=(*curb, 255))
    for x in range(0, w, 64):
        dr.line([(x, h - 24), (x, h)], fill=(*grout, 220), width=2)
    dr.line([(0, h - 24), (w, h - 24)], fill=(255, 255, 255, 110), width=2)
    dr.line([(0, h - 2), (w, h - 2)], fill=(30, 34, 42, 150), width=2)
    return img


def main() -> None:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    for z in range(1, 5):
        build_sky(z).save(BUILD_DIR / f"sky_zone{z}.png", format="PNG", optimize=True)
        build_skyline(z).save(BUILD_DIR / f"skyline_zone{z}.png", format="PNG", optimize=True)
        build_ground(z).save(BUILD_DIR / f"ground_zone{z}.png", format="PNG", optimize=True)
        build_sidewalk(z).save(BUILD_DIR / f"sidewalk_zone{z}.png", format="PNG", optimize=True)
        print(f"[STAGE C 2D] Generated zone {z}: sky, skyline, ground, sidewalk")


if __name__ == "__main__":
    main()
