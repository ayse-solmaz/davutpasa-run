"""
Faz 3 — Kenney.nl CC0 paketlerinden UI, zemin dokuları, ses efektleri ve
Blender ile 18° önden render edilmiş çevre nesnelerini assets/ altına işler,
assets/manifest.json dosyasını günceller.
"""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path
from typing import Any

from PIL import Image, ImageChops, ImageEnhance

ROOT = Path(__file__).resolve().parent.parent
DL_DIR = ROOT / "tools" / "_downloads"
ASSETS_DIR = ROOT / "assets"
MANIFEST_PATH = ASSETS_DIR / "manifest.json"


def nine_slice_resize(src: Image.Image, target_w: int, target_h: int, border: int) -> Image.Image:
    """UI panel veya bar görselini köşeleri bozmadan hedef boyuta ölçekler."""
    src = src.convert("RGBA")
    sw, sh = src.size
    b = min(border, sw // 3, sh // 3, target_w // 3, target_h // 3)
    out = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))

    # 4 köşe
    out.paste(src.crop((0, 0, b, b)), (0, 0))
    out.paste(src.crop((sw - b, 0, sw, b)), (target_w - b, 0))
    out.paste(src.crop((0, sh - b, b, sh)), (0, target_h - b))
    out.paste(src.crop((sw - b, sh - b, sw, sh)), (target_w - b, target_h - b))

    # Kenarlar
    mid_w = target_w - 2 * b
    mid_h = target_h - 2 * b
    if mid_w > 0:
        out.paste(src.crop((b, 0, sw - b, b)).resize((mid_w, b), Image.Resampling.LANCZOS), (b, 0))
        out.paste(src.crop((b, sh - b, sw - b, sh)).resize((mid_w, b), Image.Resampling.LANCZOS), (b, target_h - b))
    if mid_h > 0:
        out.paste(src.crop((0, b, b, sh - b)).resize((b, mid_h), Image.Resampling.LANCZOS), (0, b))
        out.paste(src.crop((sw - b, b, sw, sh - b)).resize((b, mid_h), Image.Resampling.LANCZOS), (target_w - b, b))
    if mid_w > 0 and mid_h > 0:
        out.paste(src.crop((b, b, sw - b, sh - b)).resize((mid_w, mid_h), Image.Resampling.LANCZOS), (b, b))
    return out


def compose_ui_button(bg_path: Path, icon_path: Path, out_path: Path, icon_scale: float = 0.62) -> None:
    bg = Image.open(bg_path).convert("RGBA").resize((128, 128), Image.Resampling.LANCZOS)
    icon = Image.open(icon_path).convert("RGBA")
    isz = int(128 * icon_scale)
    icon = icon.resize((isz, isz), Image.Resampling.LANCZOS)
    ox = (128 - isz) // 2
    oy = (128 - isz) // 2 - 2  # derinlik gölgesini dengelemek için 2px yukarı
    bg.alpha_composite(icon, (ox, oy))
    bg.save(out_path, format="PNG", optimize=True)


def build_ui() -> dict[str, str]:
    ui_dir = ASSETS_DIR / "images" / "ui"
    uip = DL_DIR / "ui-pack" / "PNG"
    gic = DL_DIR / "game-icons" / "PNG" / "White" / "2x"
    sources: dict[str, str] = {}

    # 1. Play & Pause & Mission buton/ikonları (UI Pack + Game Icons)
    compose_ui_button(
        uip / "Green" / "Double" / "button_round_depth_flat.png",
        gic / "right.png",
        ui_dir / "ui_btn_play.png",
        icon_scale=0.64,
    )
    sources["ui_btn_play"] = "Kenney UI Pack + Kenney Game Icons (CC0)"

    compose_ui_button(
        uip / "Blue" / "Double" / "button_round_depth_flat.png",
        gic / "pause.png",
        ui_dir / "ui_btn_pause.png",
        icon_scale=0.60,
    )
    sources["ui_btn_pause"] = "Kenney UI Pack + Kenney Game Icons (CC0)"

    compose_ui_button(
        uip / "Yellow" / "Double" / "button_round_depth_flat.png",
        gic / "trophy.png",
        ui_dir / "ui_icon_mission.png",
        icon_scale=0.58,
    )
    sources["ui_icon_mission"] = "Kenney UI Pack + Kenney Game Icons (CC0)"

    # 2. Panel (256x256, 9-slice)
    panel_src = Image.open(uip / "Blue" / "Double" / "button_square_depth_border.png").convert("RGBA")
    panel = nine_slice_resize(panel_src, 256, 256, border=24)
    panel.save(ui_dir / "ui_panel.png", format="PNG", optimize=True)
    sources["ui_panel"] = "Kenney UI Pack (CC0)"

    # 3. Bar frame & Bar fill (256x64)
    frame_src = Image.open(uip / "Grey" / "Double" / "button_rectangle_depth_border.png").convert("RGBA")
    bar_frame = nine_slice_resize(frame_src, 256, 64, border=16)
    bar_frame.save(ui_dir / "ui_bar_frame.png", format="PNG", optimize=True)
    sources["ui_bar_frame"] = "Kenney UI Pack (CC0)"

    fill_src = Image.open(uip / "Green" / "Double" / "button_rectangle_flat.png").convert("RGBA")
    bar_fill_inner = nine_slice_resize(fill_src, 240, 44, border=12)
    bar_fill = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    bar_fill.alpha_composite(bar_fill_inner, (8, 8))
    bar_fill.save(ui_dir / "ui_bar_fill.png", format="PNG", optimize=True)
    sources["ui_bar_fill"] = "Kenney UI Pack (CC0)"

    # NOT: ui_icon_logo, ui_icon_binbin, ui_icon_21co marka ikonudur -> placeholder kalır!
    return sources


def tint_tile(src_path: Path, target_rgb: tuple[int, int, int], out_path: Path) -> None:
    """Seamless Kenney Prototype Texture'ı bölge paletine uyarlayıp 512x512 RGBA kaydeder."""
    im = Image.open(src_path).convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)
    # Gri tonlamaya çevir, kontrastı hafifçe yumuşat, hedef paletle çarp
    gray = im.convert("L")
    gray = ImageEnhance.Contrast(gray).enhance(0.65)
    # Parlaklığı normalize et ki renk koyu/soluk kalmasın
    lo, hi = gray.getextrema()
    span = max(1, hi - lo)
    # 0.78 .. 1.05 aralığında doku varyasyonu
    lut = [int(max(0, min(255, (0.80 + 0.25 * ((v - lo) / span)) * 255))) for v in range(256)]
    norm = gray.point(lut)
    tint = Image.new("RGB", (512, 512), target_rgb)
    colored = ImageChops.multiply(tint, norm.convert("RGB"))
    colored.convert("RGBA").save(out_path, format="PNG", optimize=True)


def build_ground() -> dict[str, str]:
    gdir = ASSETS_DIR / "images" / "ground"
    pt = DL_DIR / "prototype-textures" / "PNG"
    specs = [
        # Bölge 1: Asfalt / metro gri-mavi
        ("ground_zone1", pt / "Dark" / "texture_08.png", (76, 90, 110)),
        # Bölge 2: Yeşil bahçe
        ("ground_zone2", pt / "Green" / "texture_09.png", (86, 152, 82)),
        # Bölge 3: Sıcak taş / bej
        ("ground_zone3", pt / "Light" / "texture_08.png", (206, 186, 150)),
        # Bölge 4: Koyu ahşap / krem
        ("ground_zone4", pt / "Orange" / "texture_09.png", (126, 88, 62)),
    ]
    sources: dict[str, str] = {}
    for key, src, rgb in specs:
        tint_tile(src, rgb, gdir / f"{key}.png")
        sources[key] = "Kenney Prototype Textures (CC0)"
    return sources


def build_audio() -> dict[str, tuple[str, float]]:
    ffmpeg = shutil.which("ffmpeg")
    ffprobe = shutil.which("ffprobe")
    if not ffmpeg or not ffprobe:
        raise RuntimeError("ffmpeg/ffprobe gerekli")

    adir = ASSETS_DIR / "audio"
    mapping = [
        ("sfx_collect_logo", "interface-sounds/Audio/confirmation_002.ogg", "Kenney Interface Sounds (CC0)"),
        ("sfx_jump", "digital-audio/Audio/phaseJump1.ogg", "Kenney Digital Audio (CC0)"),
        ("sfx_slide", "digital-audio/Audio/phaserDown1.ogg", "Kenney Digital Audio (CC0)"),
        ("sfx_hit", "impact-sounds/Audio/impactGeneric_light_002.ogg", "Kenney Impact Sounds (CC0)"),
        ("sfx_binbin_on", "digital-audio/Audio/powerUp2.ogg", "Kenney Digital Audio (CC0)"),
        ("sfx_binbin_break", "impact-sounds/Audio/impactMetal_heavy_001.ogg", "Kenney Impact Sounds (CC0)"),
        ("sfx_coffee", "digital-audio/Audio/powerUp7.ogg", "Kenney Digital Audio (CC0)"),
        ("sfx_zone", "interface-sounds/Audio/maximize_006.ogg", "Kenney Interface Sounds (CC0)"),
        ("sfx_ui_click", "interface-sounds/Audio/click_002.ogg", "Kenney Interface Sounds (CC0)"),
    ]
    sources: dict[str, tuple[str, float]] = {}
    for key, rel, pack_label in mapping:
        src = DL_DIR / rel
        out = adir / f"{key}.ogg"
        subprocess.run(
            [
                ffmpeg,
                "-y",
                "-loglevel",
                "error",
                "-i",
                str(src),
                "-t",
                "0.95",
                "-ac",
                "1",
                "-c:a",
                "libvorbis",
                "-q:a",
                "3",
                str(out),
            ],
            check=True,
        )
        dur_str = subprocess.check_output(
            [
                ffprobe,
                "-v",
                "error",
                "-show_entries",
                "format=duration",
                "-of",
                "default=noprint_wrappers=1:nokey=1",
                str(out),
            ]
        ).decode().strip()
        sources[key] = (pack_label, round(float(dur_str), 3))
    return sources


ENV_RENDERED_SOURCES = {
    "env_tree_01": "Kenney Nature Kit (CC0, Blender 18deg front render)",
    "env_bench_01": "Kenney Furniture Kit (CC0, Blender 18deg front render)",
    "env_bookshelf_01": "Kenney Furniture Kit (CC0, Blender 18deg front render)",
    "env_study_desk_01": "Kenney Furniture Kit (CC0, Blender 18deg front render)",
    "env_desk_row_01": "Kenney Furniture Kit (CC0, Blender 18deg front render)",
    "env_barrier_01": "Kenney City Kit Roads (CC0, Blender 18deg front render)",
    "env_railing_01": "Kenney Nature Kit (CC0, Blender 18deg front render)",
}


def update_manifest(
    ui_sources: dict[str, str],
    ground_sources: dict[str, str],
    audio_sources: dict[str, tuple[str, float]],
) -> None:
    manifest: dict[str, Any] = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    manifest["phase"] = "3 (Kenney.nl CC0 Environment, UI, Ground & Audio)"

    for item in manifest["assets"]:
        key = item["key"]
        p = ROOT / item["path"]
        if key in ENV_RENDERED_SOURCES and p.exists():
            with Image.open(p) as im:
                item["width"], item["height"] = im.size
            item["source"] = ENV_RENDERED_SOURCES[key]
            item["placeholder"] = False
        elif key in ui_sources:
            with Image.open(p) as im:
                item["width"], item["height"] = im.size
            item["source"] = ui_sources[key]
            item["placeholder"] = False
        elif key in ground_sources:
            with Image.open(p) as im:
                item["width"], item["height"] = im.size
            item["source"] = ground_sources[key]
            item["placeholder"] = False
        elif key in audio_sources:
            src_label, dur = audio_sources[key]
            item["source"] = src_label
            item["duration_sec"] = dur
            item["channels"] = 1
            item["placeholder"] = False

    MANIFEST_PATH.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )


def main() -> None:
    ui_sources = build_ui()
    ground_sources = build_ground()
    audio_sources = build_audio()
    update_manifest(ui_sources, ground_sources, audio_sources)
    print(
        f"Imported Kenney CC0 assets: env={len(ENV_RENDERED_SOURCES)}, "
        f"ui={len(ui_sources)}, ground={len(ground_sources)}, audio={len(audio_sources)}"
    )


if __name__ == "__main__":
    main()
