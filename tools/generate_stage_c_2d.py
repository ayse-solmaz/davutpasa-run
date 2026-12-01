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


def build_sky(zone: int) -> Image.Image:
    w, h = 1024, 512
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


def build_skyline(zone: int) -> Image.Image:
    """1024x256 şeffaf, yatayda dikişsiz atmosferik perspektifli ufuk silüeti."""
    w, h = 1024, 256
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

    elif zone == 2:
        # Fakülte binaları (geniş yatay kampüs blokları) + gür ağaç kümeleri
        for fx, fw, fh in ((40, 190, 118), (340, 220, 132), (680, 180, 112)):
            draw_wrapped_rect(dr, fx, h - fh, fx + fw, h, w, near_c)
            draw_wrapped_rect(dr, fx - 8, h - fh - 10, fx + fw + 8, h - fh, w, near_c)
        for tx in range(0, w, 38):
            r = rng.randint(24, 42)
            draw_wrapped_ellipse(dr, tx, h - r - 8, r * 1.1, r, w, near_c)

    elif zone == 3:
        # Tarihi Davutpaşa taş binaları, kemerler ve saat/gözetleme kulesi silüeti
        for fx, fw, fh in ((30, 220, 108), (360, 260, 120), (720, 210, 104)):
            draw_wrapped_rect(dr, fx, h - fh, fx + fw, h, w, near_c)
            # Çatı üçgeni / kalkan
            dr.polygon([(fx - 8, h - fh), (fx + fw // 2, h - fh - 34), (fx + fw + 8, h - fh)], fill=near_c)
        # Saat kulesi silüeti
        draw_wrapped_rect(dr, 500, h - 196, 548, h, w, near_c)
        dr.polygon([(494, h - 196), (524, h - 232), (554, h - 196)], fill=near_c)
        for tx in range(20, w, 64):
            r = rng.randint(22, 34)
            draw_wrapped_ellipse(dr, tx, h - r - 6, r, r, w, near_c)

    elif zone == 4:
        # Kütüphane cephesi (uzun kemerli pencereli kütle + kubbe/alınlık)
        for fx, fw, fh in ((24, 280, 134), (360, 300, 148), (720, 250, 130)):
            draw_wrapped_rect(dr, fx, h - fh, fx + fw, h, w, near_c)
            draw_wrapped_ellipse(dr, fx + fw / 2, h - fh, fw * 0.24, 28, w, near_c)
            # Hafif sıcak pencere ışıltısı
            for wx in range(fx + 22, fx + fw - 22, 34):
                draw_wrapped_rect(dr, wx, h - fh + 26, wx + 14, h - 42, w, (218, 198, 158, 110))

    return img


def build_ground(zone: int) -> Image.Image:
    """512x512 yatay ve dikey tileable detaylı stilize zemin dokusu."""
    w, h = 512, 512
    rng = random.Random(300 + zone * 41)

    if zone == 1:
        # Bölge 1: Mavi-gri asfalt + ince pürüz + derz/çatlak + sarı şerit vurgusu
        img = Image.new("RGBA", (w, h), (68, 78, 94, 255))
        dr = ImageDraw.Draw(img)
        for _ in range(900):
            x, y = rng.randint(0, w - 1), rng.randint(0, h - 1)
            c = rng.choice([(60, 70, 86, 255), (78, 88, 106, 255), (86, 98, 116, 255)])
            dr.rectangle([x, y, x + 2, y + 2], fill=c)
        # Yatay asfalt derz çizgileri
        for y in (128, 384):
            dr.line([(0, y), (w, y)], fill=(52, 60, 74, 220), width=2)
        # Hafif çatlak detayı
        for cx, cy in ((110, 64), (340, 290)):
            dr.line([(cx, cy), (cx + 22, cy + 12), (cx + 40, cy + 6), (cx + 58, cy + 20)], fill=(48, 56, 68, 190), width=2)
        # Kesikli sarı yol şeridi kenar vurgusu
        for y in range(16, h, 64):
            dr.rounded_rectangle([248, y, 264, y + 36], radius=3, fill=(242, 198, 48, 220))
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

    # Bölge 4: Sıcak koyu ahşap / krem kütüphane parkesi (dikişsiz)
    img = Image.new("RGBA", (w, h), (96, 64, 42, 255))
    dr = ImageDraw.Draw(img)
    plank_h = 32
    tones = [(126, 86, 56), (114, 76, 48), (138, 96, 64), (108, 72, 46)]
    for row in range(h // plank_h):
        y0 = row * plank_h
        c = tones[row % len(tones)]
        dr.rectangle([0, y0, w, y0 + plank_h - 2], fill=(*c, 255))
        # Krem ince derz çizgisi
        dr.line([(0, y0 + plank_h - 1), (w, y0 + plank_h - 1)], fill=(224, 206, 176, 120), width=2)
        # Ahşap tahta birleşim ekleri
        jx = (row * 128 + 48) % w
        dr.line([(jx, y0), (jx, y0 + plank_h - 2)], fill=(72, 46, 30, 220), width=2)
        # Hafif ahşap damar çizgisi
        dr.line([(0, y0 + 10), (w, y0 + 10)], fill=(154, 112, 76, 60), width=1)
    return img


def build_sidewalk(zone: int) -> Image.Image:
    """512x128 yatay tileable kaldırım + belirgin bordür kenarı."""
    w, h = 512, 128
    palettes = {
        1: ((146, 156, 170), (168, 178, 192), (106, 116, 130), (226, 184, 44)),   # Gri kaldırım + sarı uyarı bordür
        2: ((172, 182, 164), (192, 202, 182), (126, 138, 118), (94, 154, 82)),    # Bahçe taşı + yeşil bordür
        3: ((216, 194, 158), (232, 212, 178), (174, 152, 120), (186, 136, 82)),   # Sıcak taş kaldırım + altın bordür
        4: ((218, 204, 178), (234, 222, 198), (166, 146, 118), (104, 68, 44)),    # Krem kütüphane kenarı + koyu ahşap bordür
    }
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
