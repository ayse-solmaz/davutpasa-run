"""
Davutpaşa Run — Faz 5: Marka Görselleri İşleme Betiği (`tools/process_brand.py`)
--------------------------------------------------------------------------------
`tools/_brand_originals/` altındaki kullanıcı marka dosyalarını (orijinallere
hiç dokunmadan) temizler, 128x128 şeffaf tuvale (8 px kenar boşluğu, oran
korunarak) ortalar, toplanabilirler için ince açık kontur + yumuşak gölge ekler.

Çıktılar:
  - tools/_build/brand/            (atomik dağıtım öncesi ara çıktı)
  - tools/preview/brand_sheet.png  (6 anahtar: eski placeholder vs koyu & açık zeminde yeni)

--deploy ile çalıştırıldığında:
  - tools/_build/brand/ içindeki 6 PNG'yi assets/ altına atomik (os.replace) taşır
  - assets/manifest.json dosyasını günceller (placeholder:false, source:"brand asset (kullanıcı sağladı: ...)")

Kullanım:
    python tools/process_brand.py
    python tools/process_brand.py --deploy
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
from collections import deque
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
ORIG_DIR = ROOT / "tools" / "_brand_originals"
BUILD_DIR = ROOT / "tools" / "_build" / "brand"
OLD_DIR = ROOT / "tools" / "_build" / "brand_old"
PREVIEW_DIR = ROOT / "tools" / "preview"
ASSETS_DIR = ROOT / "assets"
MANIFEST_PATH = ASSETS_DIR / "manifest.json"

CANVAS_SIZE = 128
EDGE_PAD = 8

# Orijinal dosya adı -> hedef anahtar eşleşme sözlüğü
BRAND_MAP: dict[str, dict[str, Any]] = {
    "col_club_logo": {
        "file": "skylablogo.png",
        "category": "collectibles",
        "bg_mode": "already_transparent",
        "contour": True,
    },
    "ui_icon_logo": {
        "file": "skylablogo.png",
        "category": "ui",
        "bg_mode": "already_transparent",
        "contour": False,
    },
    "col_binbin": {
        "file": "binbinscooter.jpg",
        "category": "collectibles",
        "bg_mode": "white_flood",
        "contour": True,
    },
    "ui_icon_binbin": {
        "file": "binbinlogosu.jpeg",
        "category": "ui",
        "bg_mode": "white_flood",
        "contour": False,
    },
    "col_21co": {
        "file": "21cobardakları.jpeg",
        "category": "collectibles",
        "bg_mode": "rembg",
        "crop_box": (156, 36, 366, 292),
        "contour": True,
    },
    "ui_icon_21co": {
        "file": "21cobardakları.jpeg",
        "category": "ui",
        "bg_mode": "rembg",
        "crop_box": (156, 36, 366, 292),
        "contour": False,
    },
}


def remove_white_flood(im: Image.Image, thresh: int = 232, chroma_max: int = 22) -> Image.Image:
    """
    Dış kenarlardan başlayarak yalnızca dış beyaz arka planı BFS ile temizler.
    Logo/scooter içindeki beyaz yazılar ve detaylar korunur.
    """
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    visited = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()

    def is_bg(r: int, g: int, b: int) -> bool:
        return min(r, g, b) >= thresh and (max(r, g, b) - min(r, g, b)) <= chroma_max

    for x in range(w):
        for y in (0, h - 1):
            r, g, b, _ = px[x, y]
            if is_bg(r, g, b):
                idx = y * w + x
                if not visited[idx]:
                    visited[idx] = 1
                    q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            r, g, b, _ = px[x, y]
            if is_bg(r, g, b):
                idx = y * w + x
                if not visited[idx]:
                    visited[idx] = 1
                    q.append((x, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (255, 255, 255, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                nidx = ny * w + nx
                if not visited[nidx]:
                    r, g, b, _ = px[nx, ny]
                    if is_bg(r, g, b):
                        visited[nidx] = 1
                        q.append((nx, ny))

    # 1 px kenar halo yumuşatma: şeffafa komşu çok açık gri/beyaz piksellerin alpha'sını kıs
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if min(r, g, b) >= 210 and (max(r, g, b) - min(r, g, b)) <= 24:
                if (
                    px[x - 1, y][3] == 0
                    or px[x + 1, y][3] == 0
                    or px[x, y - 1][3] == 0
                    or px[x, y + 1][3] == 0
                ):
                    px[x, y] = (r, g, b, 0)
    return rgba


def remove_with_rembg(im: Image.Image) -> Image.Image:
    from rembg import remove

    out = remove(im.convert("RGBA"))
    # Çok zayıf artık alpha lekelerini temizle
    px = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 32:
                px[x, y] = (0, 0, 0, 0)
    return out


def add_readability_halo(fg_canvas: Image.Image) -> Image.Image:
    """
    Toplanabilirler için marka görselinin renklerine dokunmadan etrafına
    ince açık kontur + hafif yumuşak koyu gölge ekler.
    """
    w, h = fg_canvas.size
    alpha = fg_canvas.getchannel("A")

    # 1. Yumuşak koyu gölge (açık zeminde okunabilirlik)
    shadow_alpha = alpha.filter(ImageFilter.GaussianBlur(radius=3.0))
    shadow_alpha = shadow_alpha.point(lambda v: int(v * 0.48))
    shadow = Image.new("RGBA", (w, h), (16, 22, 32, 0))
    shadow.putalpha(shadow_alpha)

    # 2. İnce açık kontur (koyu zeminde okunabilirlik)
    dilated = alpha.filter(ImageFilter.MaxFilter(size=5))
    contour_alpha = dilated.point(lambda v: int(v * 0.82))
    contour = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    contour.putalpha(contour_alpha)

    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.alpha_composite(shadow, (0, 2))
    out.alpha_composite(contour, (0, 0))
    out.alpha_composite(fg_canvas, (0, 0))
    return out


def fit_to_canvas(im: Image.Image, pad: int = EDGE_PAD) -> Image.Image:
    bbox = im.getbbox()
    if bbox:
        im = im.crop(bbox)
    sw, sh = im.size
    max_inner = CANVAS_SIZE - 2 * pad
    # 128 px'ten küçükse upscale etme
    scale = min(1.0, max_inner / max(sw, sh))
    nw = max(1, int(round(sw * scale)))
    nh = max(1, int(round(sh * scale)))
    if scale < 1.0:
        im = im.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), (0, 0, 0, 0))
    ox = (CANVAS_SIZE - nw) // 2
    oy = (CANVAS_SIZE - nh) // 2
    canvas.alpha_composite(im, (ox, oy))
    return canvas


def process_all() -> dict[str, Path]:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    cleaned_cache: dict[tuple[str, str], Image.Image] = {}
    outputs: dict[str, Path] = {}

    for key, spec in BRAND_MAP.items():
        fname = spec["file"]
        mode = spec["bg_mode"]
        src_path = ORIG_DIR / fname
        if not src_path.exists():
            raise FileNotFoundError(f"Orijinal marka dosyası bulunamadı: {src_path}")

        cache_key = (fname, mode, spec.get("crop_box"))
        if cache_key not in cleaned_cache:
            with Image.open(src_path) as raw:
                if spec.get("crop_box"):
                    raw = raw.crop(spec["crop_box"])
                if mode == "already_transparent":
                    cleaned = raw.convert("RGBA")
                elif mode == "white_flood":
                    cleaned = remove_white_flood(raw)
                elif mode == "rembg":
                    cleaned = remove_with_rembg(raw)
                else:
                    raise ValueError(f"Unknown bg_mode: {mode}")
                cleaned_cache[cache_key] = cleaned

        fitted = fit_to_canvas(cleaned_cache[cache_key], pad=EDGE_PAD)
        if spec["contour"]:
            final_im = add_readability_halo(fitted)
        else:
            final_im = fitted

        out_path = BUILD_DIR / f"{key}.png"
        final_im.save(out_path, format="PNG", optimize=True)
        outputs[key] = out_path
        print(f"[PROCESSED] {key:16s} <- {fname} ({mode}, contour={spec['contour']})")

    return outputs


def build_brand_sheet() -> None:
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    keys = list(BRAND_MAP.keys())

    # 6 satır × 3 sütun: [OLD Placeholder | NEW on DARK bg | NEW on LIGHT bg]
    col_w, row_h = 180, 176
    box_s = 128
    pad = 16
    header_h = 54
    label_col_w = 240

    sheet_w = label_col_w + 3 * col_w + 5 * pad
    sheet_h = header_h + len(keys) * row_h + (len(keys) + 1) * pad

    sheet = Image.new("RGBA", (sheet_w, sheet_h), (24, 28, 36, 255))
    draw = ImageDraw.Draw(sheet)
    draw.text(
        (pad, 16),
        "Davutpasa Run - Phase 5 Brand Sheet (OLD Placeholder vs NEW on Dark & Light Ground)",
        fill=(242, 246, 252, 255),
    )

    col_titles = ["OLD (Placeholder)", "NEW (Dark Ground)", "NEW (Light Ground)"]
    col_bgs = [(200, 206, 216, 255), (32, 38, 48, 255), (234, 224, 204, 255)]

    for r, key in enumerate(keys):
        y0 = header_h + pad + r * (row_h + pad)
        spec = BRAND_MAP[key]
        # Sol bilgi sütunu
        draw.rounded_rectangle(
            [pad, y0, pad + label_col_w - 8, y0 + row_h],
            radius=8,
            fill=(36, 42, 54, 255),
            outline=(72, 198, 132, 255),
            width=2,
        )
        draw.text((pad + 12, y0 + 26), key, fill=(242, 246, 252, 255))
        draw.text((pad + 12, y0 + 50), f"src: {spec['file']}", fill=(146, 224, 182, 255))
        draw.text((pad + 12, y0 + 72), f"bg: {spec['bg_mode']}", fill=(186, 198, 214, 255))
        draw.text(
            (pad + 12, y0 + 94),
            f"contour: {'yes' if spec['contour'] else 'no'} | 128x128",
            fill=(186, 198, 214, 255),
        )

        old_p = OLD_DIR / f"{key}.png"
        new_p = BUILD_DIR / f"{key}.png"
        imgs = [old_p, new_p, new_p]

        for c in range(3):
            x0 = pad + label_col_w + c * (col_w + pad)
            draw.rounded_rectangle(
                [x0, y0, x0 + col_w, y0 + row_h],
                radius=8,
                fill=(36, 42, 54, 255),
                outline=(88, 100, 118, 255),
                width=2,
            )
            bx = x0 + (col_w - box_s) // 2
            by = y0 + 12
            draw.rectangle([bx, by, bx + box_s, by + box_s], fill=col_bgs[c])
            if imgs[c].exists():
                im = Image.open(imgs[c]).convert("RGBA")
                sheet.alpha_composite(im, (bx, by))
            draw.text((x0 + 16, y0 + box_s + 22), col_titles[c], fill=(224, 232, 242, 255))

    out = PREVIEW_DIR / "brand_sheet.png"
    sheet.save(out, format="PNG", optimize=True)
    print(f"[PREVIEW] Wrote {out} ({sheet_w}x{sheet_h})")


def atomic_copy(src: Path, dst: Path) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    tmp = dst.with_suffix(dst.suffix + ".tmp")
    shutil.copy2(src, tmp)
    os.replace(tmp, dst)


def deploy_brand() -> None:
    manifest: dict[str, Any] = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    manifest["phase"] = "5 (Complete — Brand Assets Integrated, 0 Placeholders)"
    by_key = {item["key"]: item for item in manifest["assets"]}

    for key, spec in BRAND_MAP.items():
        cat = spec["category"]
        src = BUILD_DIR / f"{key}.png"
        dst = ASSETS_DIR / "images" / cat / f"{key}.png"
        atomic_copy(src, dst)
        if key in by_key:
            item = by_key[key]
            item["width"] = CANVAS_SIZE
            item["height"] = CANVAS_SIZE
            item["source"] = f"brand asset (kullanıcı sağladı: {spec['file']})"
            item["placeholder"] = False

    tmp_m = MANIFEST_PATH.with_suffix(".json.tmp")
    tmp_m.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    os.replace(tmp_m, MANIFEST_PATH)
    print(f"[DEPLOY] Atomically deployed {len(BRAND_MAP)} brand assets and updated manifest.json")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--deploy", action="store_true")
    args = parser.parse_args()
    process_all()
    build_brand_sheet()
    if args.deploy:
        deploy_brand()


if __name__ == "__main__":
    main()
