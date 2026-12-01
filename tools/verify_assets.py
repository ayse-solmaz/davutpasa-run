"""
assets/manifest.json ve üretilen tüm asset dosyalarını sözleşmeye göre doğrular.
Ayrıca generate_placeholders.py çalıştırıldığında placeholder:false olan gerçek
dosyaların ezilmediğini (SHA-256) doğrular.
"""

from __future__ import annotations

import hashlib
import json
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
MANIFEST_PATH = ROOT / "assets" / "manifest.json"


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def verify_real_protection(manifest: dict) -> list[str]:
    """generate_placeholders.py çalıştırıldığında gerçek dosyaların ezilmediğini doğrular."""
    real_before: dict[str, str] = {}
    for item in manifest["assets"]:
        if item.get("placeholder") is False:
            p = ROOT / item["path"]
            if p.exists():
                real_before[item["key"]] = sha256_file(p)

    if not real_before:
        return []

    subprocess.run(
        [sys.executable, str(ROOT / "tools" / "generate_placeholders.py")],
        check=True,
        capture_output=True,
        text=True,
    )

    after_manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    after_by_key = {item["key"]: item for item in after_manifest["assets"]}
    errs: list[str] = []
    for key, before_hash in real_before.items():
        after_item = after_by_key.get(key)
        if not after_item:
            errs.append(f"REAL_ASSET_DROPPED_FROM_MANIFEST: {key}")
            continue
        if after_item.get("placeholder") is not False:
            errs.append(f"REAL_ASSET_RESET_TO_PLACEHOLDER: {key}")
        p = ROOT / after_item["path"]
        if not p.exists() or sha256_file(p) != before_hash:
            errs.append(f"REAL_ASSET_OVERWRITTEN_BY_PLACEHOLDER_GEN: {key}")
    return errs


def main() -> int:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    errors: list[str] = []
    counts: dict[str, int] = {}
    max_png = 0
    max_ogg = 0
    real_count = 0
    placeholder_count = 0

    # Oyuncu görünür boyunu (H) char_01_run_00'dan ölç
    char_ref = ROOT / "assets" / "images" / "characters" / "char_01_run_00.png"
    with Image.open(char_ref) as cim:
        cbbox = cim.convert("RGBA").getbbox()
        player_h = (cbbox[3] - cbbox[1]) if cbbox else 0
    high_min = int(round(1.5 * player_h))
    low_min = int(round(0.25 * player_h))
    low_max = int(round(0.45 * player_h))

    for item in manifest["assets"]:
        rel = item["path"]
        p = ROOT / rel
        cat = item["category"]
        counts[cat] = counts.get(cat, 0) + 1
        if item.get("placeholder", False):
            placeholder_count += 1
        else:
            real_count += 1

        if not p.exists():
            errors.append(f"MISSING: {rel}")
            continue

        sz = p.stat().st_size
        if item["type"] == "image":
            max_png = max(max_png, sz)
            if sz > 300 * 1024:
                errors.append(f"PNG_TOO_LARGE ({sz} B): {rel}")
            with Image.open(p) as im:
                if im.size != (item["width"], item["height"]):
                    errors.append(
                        f"DIM_MISMATCH {im.size} != {(item['width'], item['height'])}: {rel}"
                    )
                if im.mode != "RGBA":
                    errors.append(f"NOT_RGBA ({im.mode}): {rel}")
                if cat != "ground":
                    if im.getpixel((0, 0))[3] != 0:
                        errors.append(f"CORNER_NOT_TRANSPARENT: {rel}")
                # Alt boşluk <= 2 px kontrolü:
                # Yalnızca zemine basan karakter (portre hariç), araç ve çevre sprite'larına uygulanır.
                # Toplanabilirler (col_club_logo, col_binbin, col_21co) ve UI ikonları (ui_icon_logo,
                # ui_icon_binbin, ui_icon_21co dahil) zemine basan nesne olmadığından muaftır.
                if cat in ("characters", "vehicles", "environment") and not item["key"].endswith("_portrait"):
                    bbox = im.getbbox()
                    bottom_gap = (im.height - bbox[3]) if bbox else im.height
                    if item.get("hazard_class") == "HIGH_DUCK":
                        top_gap = bbox[1] if bbox else im.height
                        if top_gap > 4:
                            errors.append(f"HIGH_DUCK_TOP_GAP_TOO_LARGE ({top_gap}px > 4px): {rel}")
                        if bottom_gap < 80:
                            errors.append(f"HIGH_DUCK_BOTTOM_CLEARANCE_TOO_SMALL ({bottom_gap}px < 80px): {rel}")
                    elif bottom_gap > 2:
                        errors.append(f"BOTTOM_GAP_TOO_LARGE ({bottom_gap}px > 2px): {rel}")

                # Görsel kontrat (HIGH_BLOCK >= 1.5H, LOW_JUMP in 0.25H..0.45H, HIGH_DUCK) + visible_w/h kontrolü
                if cat == "environment":
                    bbox = im.getbbox()
                    vis_w = (bbox[2] - bbox[0]) if bbox else 0
                    vis_h = (bbox[3] - bbox[1]) if bbox else 0
                    hclass = item.get("hazard_class")
                    if hclass not in ("HIGH_BLOCK", "LOW_JUMP", "HIGH_DUCK", "DECOR"):
                        errors.append(f"MISSING_HAZARD_CLASS: {rel}")
                    if item.get("visible_w") != vis_w or item.get("visible_h") != vis_h:
                        errors.append(
                            f"VISIBLE_BBOX_MISMATCH manifest=({item.get('visible_w')},{item.get('visible_h')}) "
                            f"actual=({vis_w},{vis_h}): {rel}"
                        )
                    if hclass == "HIGH_BLOCK":
                        if vis_h < high_min:
                            errors.append(
                                f"HIGH_BLOCK_TOO_SHORT ({vis_h}px < 1.5H={high_min}px): {rel}"
                            )
                    elif hclass == "LOW_JUMP":
                        if not (low_min <= vis_h <= low_max):
                            errors.append(
                                f"LOW_JUMP_HEIGHT_OUT_OF_RANGE ({vis_h}px not in {low_min}..{low_max}px): {rel}"
                            )
        elif item["type"] == "audio":
            max_ogg = max(max_ogg, sz)
            if sz > 100 * 1024:
                errors.append(f"OGG_TOO_LARGE ({sz} B): {rel}")
            if item.get("duration_sec", 0) > 1.0:
                errors.append(f"AUDIO_TOO_LONG ({item['duration_sec']}s): {rel}")

    prot_errors = verify_real_protection(manifest)
    errors.extend(prot_errors)

    print(
        f"Total assets : {len(manifest['assets'])} "
        f"(real={real_count}, placeholder={placeholder_count})"
    )
    print(f"Animations   : {len(manifest['animations'])}")
    print(f"By category  : {counts}")
    print(f"Player H     : {player_h} px (HIGH_BLOCK >= {high_min} px, LOW_JUMP {low_min}..{low_max} px)")
    print(f"Max PNG size : {max_png / 1024:.1f} KB (limit: 300 KB)")
    print(f"Max OGG size : {max_ogg / 1024:.1f} KB (limit: 100 KB)")
    print(
        f"Protection   : {'OK' if not prot_errors else 'FAILED'} "
        f"({real_count} real assets preserved across generate_placeholders.py)"
    )
    print(f"Errors       : {len(errors)}")
    for err in errors:
        print(f"  ! {err}")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
