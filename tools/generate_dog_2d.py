"""
Davutpaşa Run — Kampüs Köpeği (kovalayan) 2D koşu kareleri
---------------------------------------------------------
Arkadan / hafif çapraz görünen, koşan sarı-kahve İstanbul sokak köpeği
(kulağında turuncu belediye küpesi) için 2 kare üretir:
  assets/images/environment/env_dog_run_00.png
  assets/images/environment/env_dog_run_01.png
256x256, alt-orta çapa, 2 px koyu dış hat, alt boşluk <= 2 px.
manifest.json'a `env_cat_01`'in ardına ekler veya mevcut kaydı günceller (idempotent).

Bu makinede Blender olmadığı için Pillow ile çizilir.
"""

from __future__ import annotations

import json
import os
import shutil
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render_config as rc

BUILD_DIR = rc.ROOT / "tools" / "_build" / "dog_2d"
DST_DIR = rc.ROOT / "assets" / "images" / "environment"
MANIFEST_PATH = rc.ROOT / "assets" / "manifest.json"
KEYS = ("env_dog_run_00", "env_dog_run_01")
TARGET_H = 110

FUR = (214, 160, 82, 255)
FUR_DARK = (168, 112, 52, 255)
FUR_LIGHT = (240, 206, 146, 255)
EAR_INNER = (150, 96, 50, 255)
TAG = (249, 115, 22, 255)
COLLAR = (220, 38, 38, 255)
PAW = (120, 80, 40, 255)


def _leg(d: ImageDraw.ImageDraw, top: tuple[float, float], bottom: tuple[float, float], w: float, color) -> None:
    """Kalın, uçları yuvarlak bacak."""
    d.line([top, bottom], fill=color, width=int(w))
    r = w / 2
    d.ellipse([bottom[0] - r, bottom[1] - r * 0.8, bottom[0] + r, bottom[1] + r * 0.8], fill=PAW)


def draw_frame(frame: int) -> Image.Image:
    im = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ground = 498
    # Kare 0: sol arka bacak geride (uzun), sağ arka bacak toplanmış; kare 1 tersi.
    left_back = frame == 0

    # Zemin gölgesi (yarı saydam; dış hat çekilmez)
    d.ellipse([150, ground - 16, 360, ground + 8], fill=(0, 0, 0, 70))

    # Ön bacaklar (uzakta, arka bacakların arasında görünür)
    fl_lift = 0 if left_back else 22
    fr_lift = 22 if left_back else 0
    _leg(d, (232, 400), (226, 476 - fl_lift), 22, FUR_DARK)
    _leg(d, (278, 400), (286, 476 - fr_lift), 22, FUR_DARK)

    # Gövde (uzun sırt, öne doğru uzanır)
    d.ellipse([130, 250, 380, 420], fill=FUR)
    d.ellipse([200, 215, 360, 320], fill=FUR)  # omuzlar
    d.ellipse([170, 360, 340, 425], fill=FUR_LIGHT)

    # Boyun + tasma
    d.ellipse([240, 175, 340, 285], fill=FUR)
    d.rounded_rectangle([244, 236, 338, 258], radius=10, fill=COLLAR)

    # Baş: hafif sağa dönük, uzun burun yandan görünür
    d.ellipse([236, 118, 356, 226], fill=FUR)
    d.rounded_rectangle([318, 160, 418, 210], radius=24, fill=FUR)   # burun
    d.ellipse([336, 178, 420, 214], fill=FUR_LIGHT)                   # çene
    d.ellipse([398, 160, 426, 186], fill=(40, 32, 28, 255))           # burun ucu
    d.ellipse([312, 150, 330, 168], fill=(40, 32, 28, 255))           # göz
    # Sarkık, yuvarlak uçlu kulaklar
    d.polygon([(246, 140), (276, 124), (262, 200), (234, 196)], fill=FUR_DARK)
    d.ellipse([228, 180, 264, 210], fill=FUR_DARK)
    d.polygon([(296, 122), (326, 132), (318, 196), (292, 188)], fill=EAR_INNER)
    d.ellipse([288, 174, 322, 204], fill=EAR_INNER)
    # Belediye küpesi (sol kulak)
    d.rectangle([236, 160, 256, 176], fill=TAG)

    # Kalçalar (kameraya en yakın)
    d.ellipse([132, 300, 250, 430], fill=FUR)
    d.ellipse([260, 300, 378, 430], fill=FUR)
    d.ellipse([150, 330, 230, 420], fill=FUR_DARK)
    d.ellipse([280, 330, 360, 420], fill=FUR_DARK)

    # Arka bacaklar
    if left_back:
        _leg(d, (190, 410), (172, ground - 4), 34, FUR)
        _leg(d, (320, 410), (330, ground - 46), 34, FUR)
    else:
        _leg(d, (190, 410), (180, ground - 46), 34, FUR)
        _leg(d, (320, 410), (338, ground - 4), 34, FUR)

    # Kuyruk (yukarı kıvrık, sola sallanır)
    sway = -12 if left_back else 12
    tail = [(255, 300), (240 + sway, 250), (222 + sway, 200), (232 + sway, 168)]
    d.line(tail, fill=FUR_DARK, width=24, joint="curve")
    d.ellipse([220 + sway, 156, 246 + sway, 182], fill=FUR_LIGHT)
    return im


def finalize(raw: Image.Image, out: Path) -> tuple[int, int]:
    bbox = raw.getbbox()
    cropped = raw.crop(bbox)
    cw, ch = cropped.size
    tw = max(1, int(round(cw * (TARGET_H / float(ch)))))
    resized = cropped.resize((tw, TARGET_H), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    canvas.alpha_composite(resized, ((256 - tw) // 2, 256 - TARGET_H - 3))
    canvas.save(out, format="PNG", optimize=True)
    rc.apply_dark_outline(out, thickness=rc.OUTLINE_PX_256)
    rc.snap_bottom_to_canvas(out, pad_px=rc.BOTTOM_PAD_PX)
    return rc.measure_alpha_bbox(out)


def manifest_entry(key: str, vw: int, vh: int) -> dict:
    return {
        "key": key,
        "path": f"assets/images/environment/{key}.png",
        "type": "image",
        "category": "environment",
        "width": 256,
        "height": 256,
        "anchor": {"x": 0.5, "y": 1.0, "px": [128, 256]},
        "orientation": "back",
        "source": "original (PIL)",
        "placeholder": False,
        "visible_w": vw,
        "visible_h": vh,
        "hazard_class": "DECOR",
    }


def main() -> None:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    sizes: dict[str, tuple[int, int]] = {}
    for frame, key in enumerate(KEYS):
        built = BUILD_DIR / f"{key}.png"
        sizes[key] = finalize(draw_frame(frame), built)
        dst = DST_DIR / f"{key}.png"
        tmp = dst.with_suffix(".png.tmp")
        shutil.copy2(built, tmp)
        os.replace(tmp, dst)

    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    assets = manifest["assets"]
    for key in KEYS:
        entry = manifest_entry(key, *sizes[key])
        idx = next((i for i, a in enumerate(assets) if a["key"] == key), None)
        if idx is not None:
            assets[idx] = entry
        else:
            after = next(i for i, a in enumerate(assets) if a["key"] in ("env_cat_01", *KEYS))
            last = max(i for i, a in enumerate(assets) if a["key"] in ("env_cat_01", *KEYS))
            assets.insert(max(after, last) + 1, entry)

    tmp_m = MANIFEST_PATH.with_suffix(".json.tmp")
    tmp_m.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    os.replace(tmp_m, MANIFEST_PATH)
    for key in KEYS:
        print(f"[DOG] Deployed {key}.png (256x256, visible={sizes[key][0]}x{sizes[key][1]}, DECOR)")


if __name__ == "__main__":
    main()
