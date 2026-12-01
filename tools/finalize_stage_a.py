"""
Aşama A — Engel ve Araç Son İşleme (Koyu Dış Hat + Alt Hiza + Atomik Dağıtım)
-----------------------------------------------------------------------------
1. tools/_build/stage_a/environment/ içindeki 12 engele 2 px #1B1F2A dış hat ekler,
   alt boşluğu <= 2 px hizalar ve (visible_w, visible_h) ölçer.
2. tools/_build/phase4/vehicles/ içindeki 9 araç görünümüne 3 px #1B1F2A dış hat ekler,
   alt boşluğu <= 2 px hizalar ve label_slot/corners'ı günceller.
3. Hepsini assets/ altına atomik (os.replace) taşır, manifest.json'ı
   visible_w / visible_h / hazard_class alanlarıyla günceller.
"""

from __future__ import annotations

import json
import os
import shutil
import sys
from pathlib import Path
from typing import Any

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render_config as rc

ROOT = rc.ROOT
ENV_BUILD = ROOT / "tools" / "_build" / "stage_a" / "environment"
VEH_BUILD = ROOT / "tools" / "_build" / "phase4" / "vehicles"
ASSETS_DIR = ROOT / "assets"
MANIFEST_PATH = ASSETS_DIR / "manifest.json"

HAZARD_CLASSES: dict[str, tuple[str, str]] = {
    # key -> (hazard_class, orientation)
    "env_barrier_01": ("HIGH_BLOCK", "front"),
    "env_vending_01": ("HIGH_BLOCK", "front"),
    "env_bookshelf_01": ("HIGH_BLOCK", "front"),
    "env_gazebo_01": ("HIGH_BLOCK", "front"),
    "env_tree_01": ("HIGH_BLOCK", "front"),
    "env_railing_01": ("HIGH_BLOCK", "front"),
    "env_crowd_01": ("HIGH_BLOCK", "front"),
    "env_low_barrier_01": ("LOW_JUMP", "front"),
    "env_cone_row_01": ("LOW_JUMP", "front"),
    "env_cat_01": ("LOW_JUMP", "back"),
    "env_desk_row_01": ("LOW_JUMP", "front"),
    "env_study_desk_01": ("LOW_JUMP", "front"),
    "env_bench_01": ("LOW_JUMP", "front"),
    "env_metro_exit": ("DECOR", "front"),
    "env_stone_arch": ("DECOR", "front"),
}


def atomic_copy(src: Path, dst: Path) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    tmp = dst.with_suffix(dst.suffix + ".tmp")
    shutil.copy2(src, tmp)
    os.replace(tmp, dst)


def main() -> None:
    # 1. Stage A engellerine 2 px koyu dış hat + alt hiza + atomik kopya
    env_deployed: set[str] = set()
    for png in sorted(ENV_BUILD.glob("*.png")):
        key = png.stem
        rc.apply_dark_outline(png, thickness=rc.OUTLINE_PX_256)
        rc.snap_bottom_to_canvas(png, pad_px=rc.BOTTOM_PAD_PX)
        vw, vh = rc.measure_alpha_bbox(png)
        hclass = HAZARD_CLASSES.get(key, ("HIGH_BLOCK", "front"))[0]
        print(f"[ENV] {key:22s} | {hclass:10s} | visible={vw}x{vh}")
        atomic_copy(png, ASSETS_DIR / "images" / "environment" / png.name)
        env_deployed.add(key)

    # 2. 9 araç görünümüne 3 px koyu dış hat + alt hiza + label_slot güncelleme + atomik kopya
    meta_path = VEH_BUILD / "vehicles_meta.json"
    veh_meta: dict[str, Any] = json.loads(meta_path.read_text(encoding="utf-8"))
    veh_deployed: set[str] = set()
    for key, info in veh_meta.items():
        png = VEH_BUILD / f"{key}.png"
        if not png.exists():
            continue
        rc.apply_dark_outline(png, thickness=rc.OUTLINE_PX_512)
        dy = rc.snap_bottom_to_canvas(png, pad_px=rc.BOTTOM_PAD_PX)
        if dy != 0:
            slot = info["label_slot"]
            slot["y"] += dy
            if "corners" in slot:
                slot["corners"] = [[cx, cy + dy] for cx, cy in slot["corners"]]
        atomic_copy(png, ASSETS_DIR / "images" / "vehicles" / png.name)
        veh_deployed.add(key)
    meta_path.write_text(json.dumps(veh_meta, indent=2) + "\n", encoding="utf-8")

    # 3. manifest.json güncelle (yeni engelleri ekle, tüm env_ için visible_w/visible_h/hazard_class yaz)
    manifest: dict[str, Any] = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    manifest["phase"] = "Stage A (High-Contrast Outlined Hazards + Outlined Vehicles)"
    by_key = {a["key"]: a for a in manifest["assets"]}

    for key in sorted(env_deployed):
        rel = f"assets/images/environment/{key}.png"
        p = ROOT / rel
        with Image.open(p) as im:
            w, h = im.size
        vw, vh = rc.measure_alpha_bbox(p)
        hclass, orient = HAZARD_CLASSES.get(key, ("HIGH_BLOCK", "front"))
        if key not in by_key:
            entry = {
                "key": key,
                "path": rel,
                "type": "image",
                "category": "environment",
                "width": w,
                "height": h,
                "visible_w": vw,
                "visible_h": vh,
                "hazard_class": hclass,
                "anchor": {"x": 0.5, "y": 1.0, "px": [w // 2, h]},
                "orientation": orient,
                "source": "original (Blender)",
                "placeholder": False,
            }
            manifest["assets"].append(entry)
            by_key[key] = entry
        else:
            item = by_key[key]
            item["width"], item["height"] = w, h
            item["visible_w"], item["visible_h"] = vw, vh
            item["hazard_class"] = hclass
            item["anchor"] = {"x": 0.5, "y": 1.0, "px": [w // 2, h]}
            item["orientation"] = orient
            item["source"] = "original (Blender)"
            item["placeholder"] = False

    # Diğer mevcut env_ öğeleri için de visible_w/visible_h/hazard_class doldur
    for item in manifest["assets"]:
        key = item["key"]
        if item["category"] == "environment":
            p = ROOT / item["path"]
            vw, vh = rc.measure_alpha_bbox(p)
            item["visible_w"] = vw
            item["visible_h"] = vh
            if "hazard_class" not in item:
                item["hazard_class"] = HAZARD_CLASSES.get(key, ("DECOR", "front"))[0]
        elif key in veh_deployed:
            item["label_slot"] = veh_meta[key]["label_slot"]
            item["triangles"] = veh_meta[key]["triangles"]
            item["source"] = "original (Blender)"
            item["placeholder"] = False

    tmp_m = MANIFEST_PATH.with_suffix(".json.tmp")
    tmp_m.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    os.replace(tmp_m, MANIFEST_PATH)
    print(f"[STAGE A] Deployed {len(env_deployed)} hazards + {len(veh_deployed)} vehicles and updated manifest.json")


if __name__ == "__main__":
    main()
