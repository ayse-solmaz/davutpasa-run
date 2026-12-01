"""
Faz 4 Tam Paket — Önizleme (`tools/preview/full_sheet.png`) ve Atomik Dağıtım
-----------------------------------------------------------------------------
Varsayılan çalıştırma: tools/_build/phase4/ (ve char_01 için assets/) üzerinden
  - tools/preview/full_sheet.png (3 karakterin run_00 + portresi, 3 araç,
    4 yeni çevre nesnesi; çapa noktası ve label_slot işaretli)
üretir.

--deploy ile çalıştırıldığında:
  - tools/_build/phase4/ altındaki tüm PNG'leri assets/ altına atomik (os.replace)
    olarak taşır ve assets/manifest.json dosyasını günceller.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import shutil
import sys
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render_config as rc

ROOT = rc.ROOT
BUILD_DIR = ROOT / "tools" / "_build" / "phase4"
PREVIEW_DIR = ROOT / "tools" / "preview"
ASSETS_DIR = ROOT / "assets"
MANIFEST_PATH = ASSETS_DIR / "manifest.json"

ALL_VEH_KEYS = ["veh_bus_41at_front", "veh_bus_ring_front", "veh_metro_m1a_front"]
CUSTOM_ENV_KEYS = [
    "env_gazebo_01",
    "env_cat_01",
    "env_crowd_01",
    "env_vending_01",
    "env_metro_exit",
    "env_stone_arch",
]


def make_checker(w: int, h: int, cell: int = 12) -> Image.Image:
    im = Image.new("RGBA", (w, h), (222, 226, 234, 255))
    dr = ImageDraw.Draw(im)
    for y in range(0, h, cell):
        for x in range(0, w, cell):
            if ((x // cell) + (y // cell)) % 2 == 1:
                dr.rectangle([x, y, x + cell - 1, y + cell - 1], fill=(198, 204, 214, 255))
    return im


def resolve_png(category: str, key: str) -> Path:
    build_p = BUILD_DIR / category / f"{key}.png"
    if build_p.exists():
        return build_p
    return ASSETS_DIR / "images" / category / f"{key}.png"


def build_full_sheet() -> None:
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    meta_path = BUILD_DIR / "vehicles" / "vehicles_meta.json"
    veh_meta = json.loads(meta_path.read_text(encoding="utf-8")) if meta_path.exists() else {}

    # 6 karakter önizlemesi (3x run_00 + 3x portrait) + 3 araç + 4 yeni çevre = 13 kart
    entries: list[tuple[str, Path, str, dict[str, int] | None]] = []
    for cid in ("char_01", "char_02", "char_03"):
        entries.append((f"{cid}_run_00", resolve_png("characters", f"{cid}_run_00"), "bottom_center", None))
        entries.append((f"{cid}_portrait", resolve_png("characters", f"{cid}_portrait"), "center", None))
    for vk in ALL_VEH_KEYS:
        slot = veh_meta.get(vk, {}).get("label_slot")
        entries.append((vk, resolve_png("vehicles", vk), "bottom_center", slot))
    for ek in CUSTOM_ENV_KEYS:
        entries.append((ek, resolve_png("environment", ek), "bottom_center", None))

    cols = 5
    cell_w, cell_h = 236, 264
    box_s = 204
    pad = 16
    header_h = 52
    rows = math.ceil(len(entries) / cols)
    sheet_w = cols * cell_w + (cols + 1) * pad
    sheet_h = header_h + rows * cell_h + (rows + 1) * pad

    sheet = Image.new("RGBA", (sheet_w, sheet_h), (24, 28, 36, 255))
    draw = ImageDraw.Draw(sheet)
    draw.text(
        (pad, 16),
        "Davutpasa Run - Phase 4 Full Sheet (3 chars run_00 + portrait, 3 vehicles, 4 custom env) | Red cross = anchor, Cyan box = label_slot",
        fill=(242, 246, 252, 255),
    )

    checker = make_checker(box_s, box_s)

    for idx, (key, png_path, anchor_type, label_slot) in enumerate(entries):
        r = idx // cols
        c = idx % cols
        x0 = pad + c * (cell_w + pad)
        y0 = header_h + pad + r * (cell_h + pad)

        draw.rounded_rectangle(
            [x0, y0, x0 + cell_w, y0 + cell_h],
            radius=10,
            fill=(36, 42, 54, 255),
            outline=(72, 198, 132, 255),
            width=3,
        )

        bx = x0 + (cell_w - box_s) // 2
        by = y0 + 10
        sheet.paste(checker, (bx, by))

        src = Image.open(png_path).convert("RGBA")
        sw, sh = src.size
        scale = min(box_s / sw, box_s / sh)
        nw, nh = max(1, int(round(sw * scale))), max(1, int(round(sh * scale)))
        thumb = src.resize((nw, nh), Image.Resampling.LANCZOS)
        tx = bx + (box_s - nw) // 2
        ty = by + (box_s - nh) if anchor_type == "bottom_center" else by + (box_s - nh) // 2
        sheet.alpha_composite(thumb, (tx, ty))

        # Çapa işareti
        if anchor_type == "bottom_center":
            ax, ay = bx + box_s // 2, by + box_s - 2
        else:
            ax, ay = bx + box_s // 2, by + box_s // 2
        draw.line([(ax - 8, ay), (ax + 8, ay)], fill=(240, 56, 68, 255), width=2)
        draw.line([(ax, ay - 8), (ax, ay + 8)], fill=(240, 56, 68, 255), width=2)
        draw.ellipse([ax - 3, ay - 3, ax + 3, ay + 3], fill=(240, 56, 68, 255))

        if label_slot:
            lx0 = tx + int(round(label_slot["x"] * scale))
            ly0 = ty + int(round(label_slot["y"] * scale))
            lx1 = tx + int(round((label_slot["x"] + label_slot["w"]) * scale))
            ly1 = ty + int(round((label_slot["y"] + label_slot["h"]) * scale))
            draw.rectangle([lx0, ly0, lx1, ly1], outline=(56, 228, 240, 255), width=2)

        draw.text((x0 + 10, y0 + box_s + 16), key, fill=(242, 246, 252, 255))
        extra = ""
        if key in veh_meta:
            extra = f" | {veh_meta[key]['triangles']} tris"
        draw.text(
            (x0 + 10, y0 + box_s + 34),
            f"{sw}x{sh} | {anchor_type}{extra}",
            fill=(146, 224, 182, 255),
        )

    out_sheet = PREVIEW_DIR / "full_sheet.png"
    sheet.save(out_sheet, format="PNG", optimize=True)
    print(f"[PREVIEW] Wrote {out_sheet} ({sheet_w}x{sheet_h})")


def atomic_copy(src: Path, dst: Path) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    tmp = dst.with_suffix(dst.suffix + ".tmp")
    shutil.copy2(src, tmp)
    os.replace(tmp, dst)


def snap_all_build_bottoms() -> dict[str, Any]:
    """tools/_build/phase4/ içindeki tüm zemine oturan sprite'ları alt kenara (<= 2 px) hizalar."""
    meta_path = BUILD_DIR / "vehicles" / "vehicles_meta.json"
    veh_meta: dict[str, Any] = (
        json.loads(meta_path.read_text(encoding="utf-8")) if meta_path.exists() else {}
    )

    for cat in ("characters", "vehicles", "environment"):
        cat_dir = BUILD_DIR / cat
        if not cat_dir.exists():
            continue
        for png in sorted(cat_dir.glob("*.png")):
            key = png.stem
            if key.endswith("_portrait"):
                continue
            dy = rc.snap_bottom_to_canvas(png, pad_px=rc.BOTTOM_PAD_PX)
            if cat == "vehicles" and key in veh_meta and dy != 0:
                slot = veh_meta[key]["label_slot"]
                slot["y"] += dy
                if "corners" in slot:
                    slot["corners"] = [[cx, cy + dy] for cx, cy in slot["corners"]]

    if meta_path.exists():
        meta_path.write_text(json.dumps(veh_meta, indent=2) + "\n", encoding="utf-8")
    return veh_meta


def align_existing_kenney_env() -> None:
    """Mevcut Kenney GLB çevre sprite'larının alt boşluğunu da <= 2 px olacak şekilde atomik hizalar."""
    env_dir = ASSETS_DIR / "images" / "environment"
    tmp_dir = BUILD_DIR / "kenney_env_aligned"
    tmp_dir.mkdir(parents=True, exist_ok=True)
    for png in sorted(env_dir.glob("*.png")):
        if png.stem in CUSTOM_ENV_KEYS:
            continue
        staged = tmp_dir / png.name
        shutil.copy2(png, staged)
        dy = rc.snap_bottom_to_canvas(staged, pad_px=rc.BOTTOM_PAD_PX)
        if dy != 0:
            atomic_copy(staged, png)


def deploy_phase4() -> None:
    veh_meta = snap_all_build_bottoms()
    align_existing_kenney_env()

    deployed_keys: set[str] = set()
    for cat in ("characters", "vehicles", "environment"):
        cat_dir = BUILD_DIR / cat
        if not cat_dir.exists():
            continue
        for png in sorted(cat_dir.glob("*.png")):
            key = png.stem
            dst = ASSETS_DIR / "images" / cat / png.name
            atomic_copy(png, dst)
            deployed_keys.add(key)

    manifest: dict[str, Any] = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    manifest["phase"] = "4 (Complete Blender Characters, Vehicles, Custom Env & Foot Alignment)"
    by_key = {item["key"]: item for item in manifest["assets"]}

    # Yeni eklenen dekorlar ve yan şerit araç varyantları manifest'te yoksa ekle
    for new_key in ("env_metro_exit", "env_stone_arch"):
        if new_key not in by_key and new_key in deployed_keys:
            rel = f"assets/images/environment/{new_key}.png"
            with Image.open(ROOT / rel) as im:
                w, h = im.size
            entry = {
                "key": new_key,
                "path": rel,
                "type": "image",
                "category": "environment",
                "width": w,
                "height": h,
                "anchor": {"x": 0.5, "y": 1.0, "px": [w // 2, h]},
                "orientation": "front",
                "source": "original (Blender)",
                "placeholder": False,
            }
            manifest["assets"].append(entry)
            by_key[new_key] = entry

    for vk in sorted(veh_meta.keys()):
        if vk not in by_key and vk in deployed_keys:
            rel = f"assets/images/vehicles/{vk}.png"
            with Image.open(ROOT / rel) as im:
                w, h = im.size
            entry = {
                "key": vk,
                "path": rel,
                "type": "image",
                "category": "vehicles",
                "width": w,
                "height": h,
                "anchor": {"x": 0.5, "y": 1.0, "px": [w // 2, h]},
                "orientation": "front_left" if vk.endswith("_left") else ("front_right" if vk.endswith("_right") else "front"),
                "label_slot": veh_meta[vk]["label_slot"],
                "triangles": veh_meta[vk]["triangles"],
                "yaw_deg": veh_meta[vk].get("yaw_deg", 0.0),
                "source": "original (Blender)",
                "placeholder": False,
            }
            manifest["assets"].append(entry)
            by_key[vk] = entry

    for item in manifest["assets"]:
        key = item["key"]
        if key in deployed_keys:
            p = ROOT / item["path"]
            with Image.open(p) as im:
                item["width"], item["height"] = im.size
            item["anchor"] = (
                {"x": 0.5, "y": 0.5, "px": [item["width"] // 2, item["height"] // 2]}
                if key.endswith("_portrait")
                else {"x": 0.5, "y": 1.0, "px": [item["width"] // 2, item["height"]]}
            )
            item["source"] = "original (Blender)"
            item["placeholder"] = False
            if key in veh_meta:
                item["label_slot"] = veh_meta[key]["label_slot"]
                item["triangles"] = veh_meta[key]["triangles"]
                if "yaw_deg" in veh_meta[key]:
                    item["yaw_deg"] = veh_meta[key]["yaw_deg"]

    tmp_m = MANIFEST_PATH.with_suffix(".json.tmp")
    tmp_m.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    os.replace(tmp_m, MANIFEST_PATH)
    print(f"[DEPLOY] Atomically deployed {len(deployed_keys)} Phase 4 assets and updated manifest.json")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--deploy", action="store_true")
    args = parser.parse_args()
    if args.deploy:
        deploy_phase4()
        build_full_sheet()
    else:
        snap_all_build_bottoms()
        build_full_sheet()


if __name__ == "__main__":
    main()
