"""
Davutpaşa Run — Faz 1 & 2 Placeholder Asset Üretici
---------------------------------------------------
Tüm dosya sözleşmesi anahtarları için doğru tuval boyutlarında, şeffaf arka planlı,
alt-orta (bottom-center) çapa noktasına oturtulmuş placeholder PNG'ler, mono OGG ses
efektleri ve assets/manifest.json dosyasını üretir.

Kullanım:
    python tools/generate_placeholders.py
"""

from __future__ import annotations

import json
import math
import os
import random
import shutil
import struct
import subprocess
import tempfile
import wave
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
ASSETS_DIR = ROOT / "assets"
IMAGES_DIR = ASSETS_DIR / "images"
AUDIO_DIR = ASSETS_DIR / "audio"

SUBDIRS = [
    IMAGES_DIR / "characters",
    IMAGES_DIR / "vehicles",
    IMAGES_DIR / "environment",
    IMAGES_DIR / "collectibles",
    IMAGES_DIR / "ui",
    IMAGES_DIR / "ground",
    AUDIO_DIR,
]

# Ortak renk ve gölge sabitleri (hafif yukarıdan 15-20° açı, sol üstten yumuşak ışık)
SHADOW_RGBA = (18, 22, 32, 72)
OUTLINE_DARK = (32, 38, 48, 255)


def ensure_dirs() -> None:
    for d in SUBDIRS:
        d.mkdir(parents=True, exist_ok=True)


def new_canvas(w: int, h: int) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def save_png(img: Image.Image, path: Path) -> None:
    img.save(path, format="PNG", optimize=True)


def draw_ground_shadow(
    draw: ImageDraw.ImageDraw, cx: int, bottom_y: int, rx: int, ry: int
) -> None:
    draw.ellipse(
        [cx - rx, bottom_y - ry * 2, cx + rx, bottom_y],
        fill=SHADOW_RGBA,
    )


def shade(rgb: tuple[int, int, int], factor: float) -> tuple[int, int, int, int]:
    return (
        max(0, min(255, int(rgb[0] * factor))),
        max(0, min(255, int(rgb[1] * factor))),
        max(0, min(255, int(rgb[2] * factor))),
        255,
    )


# ---------------------------------------------------------------------------
# 1. KARAKTERLER (256x256, arkadan bakış + önden portre)
# ---------------------------------------------------------------------------

CHARACTERS = [
    {
        "id": "char_01",
        "name": "Öğrenci 01 (Lacivert Hoodie)",
        "top": (48, 86, 152),
        "pants": (45, 52, 66),
        "hair": (46, 36, 30),
        "bag": (218, 154, 46),
        "skin": (232, 192, 162),
        "shoes": (235, 238, 244),
    },
    {
        "id": "char_02",
        "name": "Öğrenci 02 (Bordo Ceket)",
        "top": (168, 54, 72),
        "pants": (54, 62, 78),
        "hair": (118, 58, 34),
        "bag": (228, 218, 192),
        "skin": (238, 200, 174),
        "shoes": (44, 48, 56),
    },
    {
        "id": "char_03",
        "name": "Öğrenci 03 (Zümrüt Kazak)",
        "top": (46, 134, 102),
        "pants": (58, 54, 52),
        "hair": (204, 166, 92),
        "bag": (78, 92, 114),
        "skin": (226, 184, 152),
        "shoes": (226, 108, 62),
    },
]


def draw_character_back(
    palette: dict[str, Any],
    pose: str,
    frame_idx: int,
) -> Image.Image:
    w, h = 256, 256
    img, draw = new_canvas(w, h)
    cx = w // 2
    ground_y = h - 4

    top_c = palette["top"]
    pants_c = palette["pants"]
    hair_c = palette["hair"]
    bag_c = palette["bag"]
    skin_c = palette["skin"]
    shoe_c = palette["shoes"]

    # Poz parametreleri
    bob_y = 0
    tilt_x = 0
    left_leg_dy = 0
    right_leg_dy = 0
    left_arm_dy = 0
    right_arm_dy = 0
    crouch = 0
    air_lift = 0
    scooter = False

    if pose == "run":
        phase = (frame_idx / 8.0) * math.tau
        bob_y = int(abs(math.sin(phase)) * -10)
        left_leg_dy = int(math.sin(phase) * 14)
        right_leg_dy = int(-math.sin(phase) * 14)
        left_arm_dy = int(-math.sin(phase) * 10)
        right_arm_dy = int(math.sin(phase) * 10)
        tilt_x = int(math.cos(phase) * 3)
    elif pose == "jump":
        air_lift = 22 if frame_idx == 0 else 36
        left_leg_dy = -10 if frame_idx == 0 else -18
        right_leg_dy = -6 if frame_idx == 0 else -12
        left_arm_dy = -20
        right_arm_dy = -20
    elif pose == "slide":
        crouch = 48
        tilt_x = 6
    elif pose == "hit":
        tilt_x = -12 if frame_idx == 0 else 10
        bob_y = 8 if frame_idx == 0 else 4
        left_arm_dy = -16
        right_arm_dy = -12
    elif pose == "binbin":
        scooter = True
        bob_y = -2 if frame_idx == 0 else 2
        air_lift = 18

    # Zemin gölgesi (alt-orta çapa)
    shadow_rx = 44 if not scooter else 52
    if air_lift > 15 and not scooter:
        shadow_rx = 32
    draw_ground_shadow(draw, cx, ground_y, shadow_rx, 10)

    # Scooter tabanı (binbin pozu için — marka logosu olmadan geometrik scooter)
    if scooter:
        deck_y = ground_y - 16
        # Arka teker
        draw.rounded_rectangle(
            [cx - 8, ground_y - 24, cx + 8, ground_y - 2],
            radius=5,
            fill=(36, 40, 48, 255),
            outline=OUTLINE_DARK,
            width=2,
        )
        # Deck
        draw.rounded_rectangle(
            [cx - 26, deck_y - 8, cx + 26, deck_y + 6],
            radius=6,
            fill=(42, 182, 168, 255),
            outline=OUTLINE_DARK,
            width=2,
        )
        # Gidon direği ve tutamaçlar (karakterin önünde görünür)
        draw.rectangle(
            [cx - 4, deck_y - 98, cx + 4, deck_y - 6],
            fill=(56, 64, 74, 255),
        )
        draw.rounded_rectangle(
            [cx - 38, deck_y - 102, cx + 38, deck_y - 90],
            radius=4,
            fill=(42, 182, 168, 255),
            outline=OUTLINE_DARK,
            width=2,
        )

    base_y = ground_y - air_lift + bob_y

    # Bacaklar & Ayakkabılar
    leg_h = max(24, 62 - crouch // 2)
    hip_y = base_y - leg_h
    for side, ldy in [(-1, left_leg_dy), (1, right_leg_dy)]:
        lx = cx + side * 14 + tilt_x // 2
        foot_y = min(ground_y - 2, base_y - max(0, ldy))
        draw.rounded_rectangle(
            [lx - 10, hip_y, lx + 10, foot_y - 10],
            radius=6,
            fill=shade(pants_c, 1.0 if side == -1 else 0.88),
            outline=OUTLINE_DARK,
            width=2,
        )
        # Ayakkabı tabanı (arkadan)
        draw.rounded_rectangle(
            [lx - 12, foot_y - 14, lx + 12, foot_y],
            radius=5,
            fill=shade(shoe_c, 1.0),
            outline=OUTLINE_DARK,
            width=2,
        )

    # Gövde (üst giysi)
    torso_h = 68 - crouch // 3
    torso_top = hip_y - torso_h + 6
    torso_cx = cx + tilt_x
    draw.rounded_rectangle(
        [torso_cx - 30, torso_top, torso_cx + 30, hip_y + 8],
        radius=14,
        fill=shade(top_c, 1.0),
        outline=OUTLINE_DARK,
        width=2,
    )
    # Sol-üst ışık vurgusu
    draw.rounded_rectangle(
        [torso_cx - 26, torso_top + 4, torso_cx - 8, hip_y - 4],
        radius=8,
        fill=shade(top_c, 1.16),
    )

    # Kollar
    for side, ady in [(-1, left_arm_dy), (1, right_arm_dy)]:
        ax = torso_cx + side * 34
        ay0 = torso_top + 8
        ay1 = torso_top + 54 + ady
        if scooter:
            ay1 = torso_top + 38
        draw.rounded_rectangle(
            [ax - 9, ay0, ax + 9, ay1],
            radius=7,
            fill=shade(top_c, 0.94 if side == 1 else 1.05),
            outline=OUTLINE_DARK,
            width=2,
        )
        # El
        draw.ellipse(
            [ax - 7, ay1 - 8, ax + 7, ay1 + 6],
            fill=shade(skin_c, 0.95),
            outline=OUTLINE_DARK,
            width=2,
        )

    # Sırt çantası (arkadan görünümün karakteristik detayı)
    bag_top = torso_top + 10
    bag_bot = hip_y + 2
    draw.rounded_rectangle(
        [torso_cx - 22, bag_top, torso_cx + 22, bag_bot],
        radius=10,
        fill=shade(bag_c, 1.0),
        outline=OUTLINE_DARK,
        width=2,
    )
    # Çanta üst cep & ışık
    draw.rounded_rectangle(
        [torso_cx - 17, bag_top + 6, torso_cx + 17, bag_top + 22],
        radius=6,
        fill=shade(bag_c, 1.15),
    )
    draw.rounded_rectangle(
        [torso_cx - 16, bag_bot - 18, torso_cx + 16, bag_bot - 6],
        radius=5,
        fill=shade(bag_c, 0.85),
    )

    # Kafa (arkadan saç)
    head_r = 24
    head_cy = torso_top - head_r + 4
    # Boyun
    draw.rectangle(
        [torso_cx - 8, torso_top - 6, torso_cx + 8, torso_top + 6],
        fill=shade(skin_c, 0.92),
    )
    # Kulaklar
    draw.ellipse(
        [torso_cx - head_r - 4, head_cy - 5, torso_cx - head_r + 6, head_cy + 7],
        fill=shade(skin_c, 0.96),
        outline=OUTLINE_DARK,
        width=2,
    )
    draw.ellipse(
        [torso_cx + head_r - 6, head_cy - 5, torso_cx + head_r + 4, head_cy + 7],
        fill=shade(skin_c, 0.88),
        outline=OUTLINE_DARK,
        width=2,
    )
    # Baş / saç kütlesi
    draw.ellipse(
        [torso_cx - head_r, head_cy - head_r, torso_cx + head_r, head_cy + head_r],
        fill=shade(hair_c, 1.0),
        outline=OUTLINE_DARK,
        width=2,
    )
    # Saç ışık vurgusu (sol üst)
    draw.ellipse(
        [torso_cx - 14, head_cy - 18, torso_cx + 2, head_cy - 6],
        fill=shade(hair_c, 1.25),
    )

    # Çarpma pozu için küçük darbe yıldızı
    if pose == "hit":
        sx = torso_cx + (34 if frame_idx == 0 else -34)
        sy = head_cy - 16
        draw.polygon(
            [
                (sx, sy - 12),
                (sx + 4, sy - 4),
                (sx + 12, sy),
                (sx + 4, sy + 4),
                (sx, sy + 12),
                (sx - 4, sy + 4),
                (sx - 12, sy),
                (sx - 4, sy - 4),
            ],
            fill=(250, 210, 64, 255),
            outline=OUTLINE_DARK,
        )

    return img


def draw_character_portrait(palette: dict[str, Any]) -> Image.Image:
    w, h = 256, 256
    img, draw = new_canvas(w, h)
    cx, cy = w // 2, h // 2

    top_c = palette["top"]
    hair_c = palette["hair"]
    bag_c = palette["bag"]
    skin_c = palette["skin"]

    # Dairesel yumuşak rozet arka planı (şeffaf dış kenar)
    draw.ellipse(
        [16, 16, w - 16, h - 16],
        fill=shade(top_c, 0.35),
        outline=shade(bag_c, 1.0),
        width=6,
    )
    # Omuzlar (önden)
    draw.rounded_rectangle(
        [cx - 64, 164, cx + 64, 232],
        radius=28,
        fill=shade(top_c, 1.0),
        outline=OUTLINE_DARK,
        width=3,
    )
    # Çanta askıları (önden görünür)
    for side in (-1, 1):
        draw.rounded_rectangle(
            [cx + side * 32 - 8, 166, cx + side * 32 + 8, 226],
            radius=4,
            fill=shade(bag_c, 1.0),
            outline=OUTLINE_DARK,
            width=2,
        )
    # Boyun
    draw.rectangle([cx - 14, 142, cx + 14, 174], fill=shade(skin_c, 0.92))
    # Yüz
    draw.ellipse(
        [cx - 44, 66, cx + 44, 158],
        fill=shade(skin_c, 1.0),
        outline=OUTLINE_DARK,
        width=3,
    )
    # Saç (üst & yanlar)
    draw.pieslice(
        [cx - 48, 56, cx + 48, 134],
        start=185,
        end=355,
        fill=shade(hair_c, 1.0),
        outline=OUTLINE_DARK,
        width=3,
    )
    # Gözler & gülümseme
    for side in (-1, 1):
        draw.ellipse(
            [cx + side * 16 - 5, 104, cx + side * 16 + 5, 116],
            fill=(30, 34, 42, 255),
        )
    draw.arc([cx - 16, 122, cx + 16, 142], start=15, end=165, fill=OUTLINE_DARK, width=3)
    return img


# ---------------------------------------------------------------------------
# 2. ARAÇLAR (512x512, önden bakış, YAZISIZ düz etiket paneli + label_slot)
# ---------------------------------------------------------------------------

VEHICLES = [
    {
        "key": "veh_bus_41at_front",
        "body": (236, 188, 38),  # İETT sarısı
        "accent": (46, 52, 62),
        "roof": (246, 210, 86),
        "panel_bg": (28, 34, 44),
        "label_slot": {"x": 156, "y": 116, "w": 200, "h": 44},
        "style": "bus",
    },
    {
        "key": "veh_bus_ring_front",
        "body": (44, 108, 184),  # Kampüs ring mavisi
        "accent": (236, 240, 246),
        "roof": (232, 238, 246),
        "panel_bg": (24, 34, 52),
        "label_slot": {"x": 166, "y": 122, "w": 180, "h": 42},
        "style": "bus",
    },
    {
        "key": "veh_metro_m1a_front",
        "body": (214, 220, 228),  # M1A gümüş-beyaz
        "accent": (204, 48, 56),  # Metro kırmızı şerit
        "roof": (176, 184, 196),
        "panel_bg": (24, 28, 36),
        "label_slot": {"x": 166, "y": 102, "w": 180, "h": 44},
        "style": "metro",
    },
]


def draw_vehicle_front(spec: dict[str, Any]) -> Image.Image:
    w, h = 512, 512
    img, draw = new_canvas(w, h)
    cx = w // 2
    ground_y = h - 8

    body_c = spec["body"]
    accent_c = spec["accent"]
    roof_c = spec["roof"]
    panel_bg = spec["panel_bg"]
    slot = spec["label_slot"]
    style = spec["style"]

    # Gölge
    draw_ground_shadow(draw, cx, ground_y, 186, 20)

    # Tekerlekler (otobüs) veya ray alt gövdesi (metro)
    if style == "bus":
        for side in (-1, 1):
            wx = cx + side * 124
            draw.rounded_rectangle(
                [wx - 28, ground_y - 68, wx + 28, ground_y - 4],
                radius=10,
                fill=(32, 36, 42, 255),
                outline=OUTLINE_DARK,
                width=3,
            )
    else:
        draw.rounded_rectangle(
            [cx - 156, ground_y - 44, cx + 156, ground_y - 6],
            radius=10,
            fill=(44, 48, 56, 255),
            outline=OUTLINE_DARK,
            width=3,
        )

    # Ana gövde (15-20° üstten görünüm hissi için hafif tavan şeridi dahil)
    left, right = 92, 420
    top, bot = 66, ground_y - 34

    # Tavan (hafif üstten görünen düzlem)
    draw.polygon(
        [(left + 26, top), (right - 26, top), (right - 6, top + 34), (left + 6, top + 34)],
        fill=shade(roof_c, 1.06),
        outline=OUTLINE_DARK,
    )
    # Ön yüz
    draw.rounded_rectangle(
        [left, top + 24, right, bot],
        radius=26,
        fill=shade(body_c, 1.0),
        outline=OUTLINE_DARK,
        width=4,
    )
    # Sol ışık vurgusu
    draw.rounded_rectangle(
        [left + 10, top + 36, left + 46, bot - 16],
        radius=12,
        fill=shade(body_c, 1.12),
    )

    # Etiket paneli (YAZISIZ, tek renk düz panel — oyun kodu buraya yazar)
    draw.rounded_rectangle(
        [slot["x"], slot["y"], slot["x"] + slot["w"], slot["y"] + slot["h"]],
        radius=6,
        fill=(*panel_bg, 255),
        outline=OUTLINE_DARK,
        width=3,
    )

    # Ön cam
    glass_top = slot["y"] + slot["h"] + 16
    glass_bot = 320
    draw.rounded_rectangle(
        [left + 26, glass_top, right - 26, glass_bot],
        radius=14,
        fill=(48, 72, 98, 255),
        outline=OUTLINE_DARK,
        width=3,
    )
    # Cam yansıma çizgisi
    draw.polygon(
        [
            (left + 44, glass_top + 10),
            (left + 116, glass_top + 10),
            (left + 74, glass_bot - 10),
            (left + 36, glass_bot - 10),
        ],
        fill=(96, 134, 168, 120),
    )

    # Aynalar (otobüs)
    if style == "bus":
        for side in (-1, 1):
            mx = left - 20 if side == -1 else right + 4
            draw.rounded_rectangle(
                [mx, 196, mx + 16, 266],
                radius=6,
                fill=(42, 48, 56, 255),
                outline=OUTLINE_DARK,
                width=3,
            )

    # Gövde alt vurgu şeridi
    draw.rectangle(
        [left + 12, 344, right - 12, 376],
        fill=shade(accent_c, 1.0),
    )

    # Farlar
    for side in (-1, 1):
        hx = cx + side * 116
        draw.rounded_rectangle(
            [hx - 26, 392, hx + 26, 422],
            radius=8,
            fill=(254, 246, 196, 255),
            outline=OUTLINE_DARK,
            width=3,
        )

    # Ön tampon / ızgara
    draw.rounded_rectangle(
        [cx - 72, 396, cx + 72, 424],
        radius=6,
        fill=(44, 50, 60, 255),
        outline=OUTLINE_DARK,
        width=2,
    )

    return img


# ---------------------------------------------------------------------------
# 3. ÇEVRE NESNELERİ (256x256; ağaç & kitaplık 256x512)
# ---------------------------------------------------------------------------


def draw_env_tree() -> Image.Image:
    w, h = 256, 512
    img, draw = new_canvas(w, h)
    cx, gy = w // 2, h - 8
    draw_ground_shadow(draw, cx, gy, 72, 16)
    # Gövde
    draw.polygon(
        [(cx - 22, gy - 12), (cx + 22, gy - 12), (cx + 14, 270), (cx - 14, 270)],
        fill=(116, 78, 50, 255),
        outline=OUTLINE_DARK,
    )
    # Katmanlı low-poly yaprak kütlesi
    layers = [
        (280, 96, (52, 128, 66)),
        (206, 84, (64, 148, 76)),
        (134, 66, (82, 168, 88)),
    ]
    for cy, r, col in layers:
        draw.ellipse(
            [cx - r, cy - r, cx + r, cy + r],
            fill=shade(col, 1.0),
            outline=OUTLINE_DARK,
            width=3,
        )
        draw.ellipse(
            [cx - int(r * 0.65), cy - int(r * 0.7), cx + int(r * 0.1), cy - int(r * 0.1)],
            fill=shade(col, 1.15),
        )
    return img


def draw_env_bookshelf() -> Image.Image:
    w, h = 256, 512
    img, draw = new_canvas(w, h)
    cx, gy = w // 2, h - 8
    draw_ground_shadow(draw, cx, gy, 96, 14)
    # Kütüphane ahşap gövdesi (Bölge 4 koyu ahşap/krem paleti)
    draw.rounded_rectangle(
        [36, 44, 220, gy - 8],
        radius=8,
        fill=(94, 62, 42, 255),
        outline=OUTLINE_DARK,
        width=4,
    )
    # Üst yüzey (15-20° açı)
    draw.polygon(
        [(46, 30), (210, 30), (220, 48), (36, 48)],
        fill=(124, 86, 58, 255),
        outline=OUTLINE_DARK,
    )
    book_colors = [
        (182, 64, 64),
        (56, 108, 164),
        (68, 142, 94),
        (214, 168, 62),
        (136, 82, 148),
        (224, 212, 186),
    ]
    rng = random.Random(42)
    for shelf in range(5):
        sy = 72 + shelf * 82
        # Raf içi gölge
        draw.rectangle([48, sy, 208, sy + 64], fill=(56, 38, 28, 255))
        bx = 52
        while bx < 194:
            bw = rng.randint(14, 22)
            bh = rng.randint(42, 58)
            if bx + bw > 204:
                break
            col = rng.choice(book_colors)
            draw.rectangle(
                [bx, sy + 64 - bh, bx + bw - 2, sy + 64],
                fill=(*col, 255),
                outline=OUTLINE_DARK,
                width=1,
            )
            bx += bw
        # Raf tahtası
        draw.rectangle([44, sy + 64, 212, sy + 74], fill=(118, 80, 52, 255))
    return img


def draw_env_gazebo() -> Image.Image:
    w, h = 256, 256
    img, draw = new_canvas(w, h)
    cx, gy = w // 2, h - 6
    draw_ground_shadow(draw, cx, gy, 108, 16)
    # Direkler
    for px in (46, 210):
        draw.rectangle([px - 8, 104, px + 8, gy - 8], fill=(134, 90, 56, 255), outline=OUTLINE_DARK, width=2)
    # Korkuluk / masa
    draw.rectangle([46, 178, 210, 198], fill=(154, 108, 70, 255), outline=OUTLINE_DARK, width=2)
    draw.rectangle([76, 196, 180, gy - 8], fill=(120, 82, 52, 255), outline=OUTLINE_DARK, width=2)
    # Çatı
    draw.polygon(
        [(cx, 26), (236, 108), (20, 108)],
        fill=(172, 74, 56, 255),
        outline=OUTLINE_DARK,
    )
    draw.polygon(
        [(cx, 26), (cx - 10, 108), (20, 108)],
        fill=(196, 92, 70, 255),
        outline=OUTLINE_DARK,
    )
    return img


def draw_env_bench() -> Image.Image:
    w, h = 256, 256
    img, draw = new_canvas(w, h)
    cx, gy = w // 2, h - 6
    draw_ground_shadow(draw, cx, gy, 98, 14)
    # Demir ayaklar
    for px in (54, 202):
        draw.rectangle([px - 7, 178, px + 7, gy - 6], fill=(54, 60, 68, 255), outline=OUTLINE_DARK, width=2)
    # Oturak
    draw.rounded_rectangle([32, 166, 224, 190], radius=6, fill=(168, 114, 68, 255), outline=OUTLINE_DARK, width=3)
    # Sırtlık çıtaları
    draw.rounded_rectangle([36, 118, 220, 140], radius=5, fill=(182, 128, 78, 255), outline=OUTLINE_DARK, width=2)
    draw.rounded_rectangle([36, 144, 220, 162], radius=5, fill=(156, 104, 62, 255), outline=OUTLINE_DARK, width=2)
    return img


def draw_env_cat() -> Image.Image:
    """Kampüs kedisi — ARKADAN bakış (sözleşme gereği)."""
    w, h = 256, 256
    img, draw = new_canvas(w, h)
    cx, gy = w // 2, h - 6
    draw_ground_shadow(draw, cx, gy, 54, 12)
    fur = (224, 152, 74)
    stripe = (176, 104, 42)
    # Kuyruk (arkadan yukarı kıvrık)
    draw.arc([cx - 6, 108, cx + 62, 220], start=250, end=70, fill=shade(fur, 0.92), width=14)
    # Gövde
    draw.ellipse([cx - 42, 154, cx + 42, gy - 8], fill=shade(fur, 1.0), outline=OUTLINE_DARK, width=3)
    # Sırt çizgileri
    for y_off in (176, 194, 212):
        draw.line([(cx - 22, y_off), (cx + 22, y_off)], fill=shade(stripe, 1.0), width=5)
    # Kafa (arkadan)
    draw.ellipse([cx - 32, 106, cx + 32, 166], fill=shade(fur, 1.05), outline=OUTLINE_DARK, width=3)
    # Kulaklar
    draw.polygon([(cx - 28, 118), (cx - 34, 84), (cx - 8, 106)], fill=shade(fur, 0.95), outline=OUTLINE_DARK)
    draw.polygon([(cx + 28, 118), (cx + 34, 84), (cx + 8, 106)], fill=shade(fur, 0.95), outline=OUTLINE_DARK)
    return img


def draw_env_crowd() -> Image.Image:
    w, h = 256, 256
    img, draw = new_canvas(w, h)
    cx, gy = w // 2, h - 6
    draw_ground_shadow(draw, cx, gy, 106, 16)
    people = [
        (cx - 58, 18, (88, 118, 164)),
        (cx + 58, 14, (164, 96, 88)),
        (cx, 0, (78, 142, 116)),
    ]
    for px, dy, col in people:
        # Bacaklar
        draw.rounded_rectangle([px - 18, 184 + dy // 2, px + 18, gy - 6], radius=6, fill=(52, 58, 68, 255), outline=OUTLINE_DARK, width=2)
        # Gövde
        draw.rounded_rectangle([px - 28, 112 + dy, px + 28, 192 + dy // 2], radius=14, fill=(*col, 255), outline=OUTLINE_DARK, width=3)
        # Kafa
        draw.ellipse([px - 20, 68 + dy, px + 20, 108 + dy], fill=(228, 192, 164, 255), outline=OUTLINE_DARK, width=3)
    return img


def draw_env_barrier() -> Image.Image:
    w, h = 256, 256
    img, draw = new_canvas(w, h)
    cx, gy = w // 2, h - 6
    draw_ground_shadow(draw, cx, gy, 104, 14)
    # Ayaklar
    for px in (50, 206):
        draw.rectangle([px - 10, 134, px + 10, gy - 6], fill=(64, 70, 78, 255), outline=OUTLINE_DARK, width=3)
    # Yatay uyarı levhası
    draw.rounded_rectangle([24, 138, 232, 188], radius=8, fill=(232, 108, 38, 255), outline=OUTLINE_DARK, width=3)
    # Beyaz diyagonal şeritler
    for sx in (52, 110, 168):
        draw.polygon(
            [(sx, 141), (sx + 26, 141), (sx + 10, 185), (sx - 16, 185)],
            fill=(244, 246, 248, 255),
        )
    return img


def draw_env_vending() -> Image.Image:
    w, h = 256, 256
    img, draw = new_canvas(w, h)
    cx, gy = w // 2, h - 6
    draw_ground_shadow(draw, cx, gy, 76, 14)
    # Gövde
    draw.rounded_rectangle([54, 26, 202, gy - 6], radius=10, fill=(58, 92, 146, 255), outline=OUTLINE_DARK, width=4)
    # Vitrin camı
    draw.rounded_rectangle([68, 44, 162, 174], radius=6, fill=(182, 216, 238, 255), outline=OUTLINE_DARK, width=2)
    # Raflar ve ürün kutuları
    for ry in (74, 108, 142):
        draw.line([(70, ry), (160, ry)], fill=OUTLINE_DARK, width=2)
        for rx in (78, 102, 126, 144):
            draw.rectangle([rx, ry - 18, rx + 12, ry - 2], fill=(224, 92, 74, 255))
    # Tuş takımı & alım gözü
    draw.rectangle([170, 88, 192, 142], fill=(38, 44, 54, 255))
    draw.rounded_rectangle([72, 192, 184, 224], radius=6, fill=(32, 38, 48, 255), outline=OUTLINE_DARK, width=2)
    return img


def draw_env_railing() -> Image.Image:
    w, h = 256, 256
    img, draw = new_canvas(w, h)
    cx, gy = w // 2, h - 6
    draw_ground_shadow(draw, cx, gy, 110, 10)
    metal = (132, 144, 158, 255)
    # Dikmeler
    for px in (28, 92, 164, 228):
        draw.rectangle([px - 6, 126, px + 6, gy - 6], fill=metal, outline=OUTLINE_DARK, width=2)
    # Üst ve orta ray
    draw.rounded_rectangle([18, 118, 238, 134], radius=6, fill=(168, 180, 194, 255), outline=OUTLINE_DARK, width=3)
    draw.rectangle([24, 172, 232, 184], fill=metal, outline=OUTLINE_DARK, width=2)
    return img


def draw_env_desk_row() -> Image.Image:
    w, h = 256, 256
    img, draw = new_canvas(w, h)
    cx, gy = w // 2, h - 6
    draw_ground_shadow(draw, cx, gy, 110, 14)
    # Metal ayaklar
    for px in (44, 128, 212):
        draw.rectangle([px - 6, 152, px + 6, gy - 6], fill=(64, 70, 78, 255), outline=OUTLINE_DARK, width=2)
    # Ön panel
    draw.rectangle([28, 148, 228, 206], fill=(176, 138, 96, 255), outline=OUTLINE_DARK, width=3)
    # Masa üst yüzeyi (15-20° perspektif)
    draw.polygon(
        [(36, 122), (220, 122), (232, 150), (24, 150)],
        fill=(212, 176, 128, 255),
        outline=OUTLINE_DARK,
    )
    return img


def draw_env_study_desk() -> Image.Image:
    w, h = 256, 256
    img, draw = new_canvas(w, h)
    cx, gy = w // 2, h - 6
    draw_ground_shadow(draw, cx, gy, 98, 14)
    # Ayaklar
    for px in (48, 208):
        draw.rectangle([px - 8, 156, px + 8, gy - 6], fill=(92, 62, 42, 255), outline=OUTLINE_DARK, width=3)
    # Masa tablası
    draw.polygon(
        [(40, 134), (216, 134), (226, 160), (30, 160)],
        fill=(146, 102, 68, 255),
        outline=OUTLINE_DARK,
    )
    # Kütüphane çalışma lambası (yeşil abajur)
    draw.rectangle([168, 92, 176, 136], fill=(186, 156, 82, 255), outline=OUTLINE_DARK, width=2)
    draw.polygon([(148, 94), (196, 94), (186, 70), (158, 70)], fill=(54, 138, 86, 255), outline=OUTLINE_DARK)
    # Açık kitap
    draw.polygon([(74, 136), (112, 132), (112, 148), (74, 150)], fill=(244, 238, 220, 255), outline=OUTLINE_DARK)
    draw.polygon([(112, 132), (146, 136), (146, 150), (112, 148)], fill=(236, 228, 208, 255), outline=OUTLINE_DARK)
    return img


ENV_GENERATORS = [
    ("env_tree_01", draw_env_tree, "front"),
    ("env_gazebo_01", draw_env_gazebo, "front"),
    ("env_bench_01", draw_env_bench, "front"),
    ("env_cat_01", draw_env_cat, "back"),
    ("env_crowd_01", draw_env_crowd, "front"),
    ("env_barrier_01", draw_env_barrier, "front"),
    ("env_vending_01", draw_env_vending, "front"),
    ("env_railing_01", draw_env_railing, "front"),
    ("env_desk_row_01", draw_env_desk_row, "front"),
    ("env_bookshelf_01", draw_env_bookshelf, "front"),
    ("env_study_desk_01", draw_env_study_desk, "front"),
]


# ---------------------------------------------------------------------------
# 4. TOPLANABİLİRLER (128x128, basit geometrik placeholder — marka uydurulmaz)
# ---------------------------------------------------------------------------


def draw_geo_club_badge() -> Image.Image:
    w, h = 128, 128
    img, draw = new_canvas(w, h)
    cx, cy, r = 64, 64, 48
    pts = [
        (cx + r * math.cos(math.radians(60 * i - 30)), cy + r * math.sin(math.radians(60 * i - 30)))
        for i in range(6)
    ]
    draw.polygon(pts, fill=(46, 108, 198, 255), outline=OUTLINE_DARK)
    r2 = 28
    pts2 = [
        (cx + r2 * math.cos(math.radians(60 * i - 30)), cy + r2 * math.sin(math.radians(60 * i - 30)))
        for i in range(6)
    ]
    draw.polygon(pts2, fill=(244, 198, 64, 255), outline=OUTLINE_DARK)
    return img


def draw_geo_binbin_badge() -> Image.Image:
    w, h = 128, 128
    img, draw = new_canvas(w, h)
    draw.ellipse([14, 14, 114, 114], fill=(38, 186, 172, 255), outline=OUTLINE_DARK, width=4)
    # Geometrik çift teker / hız oku
    draw.ellipse([34, 72, 56, 94], fill=(244, 250, 250, 255), outline=OUTLINE_DARK, width=3)
    draw.ellipse([72, 72, 94, 94], fill=(244, 250, 250, 255), outline=OUTLINE_DARK, width=3)
    draw.polygon([(44, 64), (84, 64), (64, 34)], fill=(244, 250, 250, 255), outline=OUTLINE_DARK)
    return img


def draw_geo_coffee_badge() -> Image.Image:
    w, h = 128, 128
    img, draw = new_canvas(w, h)
    draw.ellipse([14, 14, 114, 114], fill=(116, 76, 52, 255), outline=OUTLINE_DARK, width=4)
    # Basit geometrik kahve bardağı silüeti
    draw.polygon([(42, 46), (86, 46), (78, 96), (50, 96)], fill=(244, 234, 214, 255), outline=OUTLINE_DARK)
    draw.rounded_rectangle([38, 36, 90, 48], radius=4, fill=(224, 168, 92, 255), outline=OUTLINE_DARK, width=2)
    draw.rectangle([47, 64, 81, 78], fill=(168, 112, 68, 255))
    return img


# ---------------------------------------------------------------------------
# 5. UI (ikonlar 128x128, panel 256x256, bar 256x64)
# ---------------------------------------------------------------------------


def draw_ui_btn_play() -> Image.Image:
    img, draw = new_canvas(128, 128)
    draw.rounded_rectangle([10, 10, 118, 118], radius=28, fill=(58, 174, 96, 255), outline=OUTLINE_DARK, width=4)
    draw.polygon([(48, 36), (94, 64), (48, 92)], fill=(250, 252, 250, 255), outline=OUTLINE_DARK)
    return img


def draw_ui_btn_pause() -> Image.Image:
    img, draw = new_canvas(128, 128)
    draw.rounded_rectangle([10, 10, 118, 118], radius=28, fill=(64, 92, 134, 255), outline=OUTLINE_DARK, width=4)
    draw.rounded_rectangle([38, 34, 56, 94], radius=5, fill=(250, 252, 250, 255), outline=OUTLINE_DARK, width=2)
    draw.rounded_rectangle([72, 34, 90, 94], radius=5, fill=(250, 252, 250, 255), outline=OUTLINE_DARK, width=2)
    return img


def draw_ui_icon_mission() -> Image.Image:
    img, draw = new_canvas(128, 128)
    draw.rounded_rectangle([18, 14, 110, 114], radius=16, fill=(238, 186, 56, 255), outline=OUTLINE_DARK, width=4)
    for y in (42, 64, 86):
        draw.ellipse([32, y - 6, 44, y + 6], fill=(56, 152, 86, 255), outline=OUTLINE_DARK, width=2)
        draw.rounded_rectangle([54, y - 4, 94, y + 4], radius=3, fill=(252, 250, 244, 255))
    return img


def draw_ui_panel() -> Image.Image:
    img, draw = new_canvas(256, 256)
    draw.rounded_rectangle([8, 8, 248, 248], radius=24, fill=(24, 34, 52, 224), outline=(148, 182, 224, 255), width=6)
    draw.rounded_rectangle([18, 18, 238, 238], radius=18, outline=(72, 102, 142, 160), width=2)
    return img


def draw_ui_bar_frame() -> Image.Image:
    img, draw = new_canvas(256, 64)
    draw.rounded_rectangle([6, 10, 250, 54], radius=18, fill=(24, 30, 42, 210), outline=(218, 228, 240, 255), width=4)
    return img


def draw_ui_bar_fill() -> Image.Image:
    img, draw = new_canvas(256, 64)
    draw.rounded_rectangle([12, 16, 244, 48], radius=12, fill=(64, 198, 144, 255))
    draw.rounded_rectangle([16, 18, 240, 28], radius=6, fill=(124, 228, 182, 255))
    return img


# ---------------------------------------------------------------------------
# 6. ZEMİNLER (512x512, yatay tile'lanabilir)
# ---------------------------------------------------------------------------

GROUND_ZONES = [
    ("ground_zone1", (74, 84, 98), (92, 104, 120), (144, 162, 184), "asphalt"),
    ("ground_zone2", (78, 138, 76), (94, 156, 88), (64, 118, 64), "garden"),
    ("ground_zone3", (196, 178, 146), (212, 196, 164), (168, 150, 120), "stone"),
    ("ground_zone4", (112, 78, 56), (132, 94, 68), (222, 206, 180), "wood"),
]


def draw_ground_tile(
    base_rgb: tuple[int, int, int],
    light_rgb: tuple[int, int, int],
    accent_rgb: tuple[int, int, int],
    kind: str,
) -> Image.Image:
    w, h = 512, 512
    img = Image.new("RGBA", (w, h), (*base_rgb, 255))
    draw = ImageDraw.Draw(img)

    if kind == "asphalt":
        # Yatay seamless asfalt dokusu ve hafif şerit çizgisi izi
        for y in range(0, h, 32):
            col = light_rgb if (y // 32) % 2 == 0 else base_rgb
            draw.rectangle([0, y, w, y + 16], fill=(*col, 255))
        for y in (128, 384):
            for x in range(0, w, 64):
                draw.rectangle([x + 8, y - 4, x + 44, y + 4], fill=(*accent_rgb, 180))
    elif kind == "garden":
        # Yatay tile'lanabilir bahçe çimi şeritleri ve çim tutamları
        for y in range(0, h, 64):
            draw.rectangle([0, y, w, y + 32], fill=(*light_rgb, 255))
        for row in range(8):
            ry = row * 64 + 24
            for col_i in range(8):
                rx = (col_i * 64 + (row % 2) * 32) % w
                draw.polygon([(rx, ry + 14), (rx + 6, ry), (rx + 12, ry + 14)], fill=(*accent_rgb, 255))
    elif kind == "stone":
        # Yatay tile'lanabilir taş bloklar (64px tam böler -> x=0 ve x=512 kusursuz eşleşir)
        tile_w, tile_h = 64, 64
        for row in range(h // tile_h):
            offset = (tile_w // 2) if (row % 2 == 1) else 0
            for col_i in range(-1, w // tile_w + 2):
                x0 = col_i * tile_w + offset
                y0 = row * tile_h
                c = light_rgb if (row + col_i) % 2 == 0 else base_rgb
                draw.rectangle([x0 + 2, y0 + 2, x0 + tile_w - 2, y0 + tile_h - 2], fill=(*c, 255), outline=(*accent_rgb, 255), width=2)
    elif kind == "wood":
        # Yatay tile'lanabilir ahşap parke tahtaları ve krem ince derzler
        plank_h = 32
        for row in range(h // plank_h):
            y0 = row * plank_h
            c = light_rgb if row % 2 == 0 else base_rgb
            draw.rectangle([0, y0, w, y0 + plank_h - 2], fill=(*c, 255))
            draw.line([(0, y0 + plank_h - 1), (w, y0 + plank_h - 1)], fill=(*accent_rgb, 110), width=2)
            joint_x = (row * 128) % w
            draw.line([(joint_x, y0), (joint_x, y0 + plank_h - 2)], fill=(78, 52, 36, 200), width=2)

    return img


# ---------------------------------------------------------------------------
# 7. SES EFEKTLERİ (mono OGG, <= 1.0 sn, < 100 KB)
# ---------------------------------------------------------------------------

AUDIO_SPECS = [
    ("sfx_collect_logo", 0.22, [(660, 0.0, 0.10), (990, 0.08, 0.22)], "sine"),
    ("sfx_jump", 0.24, [(280, 0.0, 0.24)], "sweep_up"),
    ("sfx_slide", 0.28, [(360, 0.0, 0.28)], "sweep_down"),
    ("sfx_hit", 0.26, [(140, 0.0, 0.26)], "hit"),
    ("sfx_binbin_on", 0.36, [(440, 0.0, 0.12), (554, 0.10, 0.22), (659, 0.20, 0.36)], "sine"),
    ("sfx_binbin_break", 0.32, [(420, 0.0, 0.32)], "sweep_down"),
    ("sfx_coffee", 0.34, [(523, 0.0, 0.12), (659, 0.10, 0.22), (784, 0.20, 0.34)], "sine"),
    ("sfx_zone", 0.48, [(392, 0.0, 0.18), (523, 0.14, 0.32), (659, 0.28, 0.48)], "sine"),
    ("sfx_ui_click", 0.09, [(820, 0.0, 0.09)], "sine"),
]


def synthesize_ogg(
    ffmpeg_bin: str,
    out_path: Path,
    duration: float,
    notes: list[tuple[float, float, float]],
    mode: str,
) -> None:
    sr = 22050
    n_samples = int(sr * duration)
    samples = [0.0] * n_samples
    rng = random.Random(1234)

    for i in range(n_samples):
        t = i / sr
        env = min(1.0, t / 0.01) * max(0.0, 1.0 - (t / duration) ** 1.6)
        val = 0.0
        if mode == "sine":
            for freq, t0, t1 in notes:
                if t0 <= t <= t1:
                    local_env = min(1.0, (t - t0) / 0.01) * max(0.0, 1.0 - (t - t0) / max(0.01, (t1 - t0)))
                    val += math.sin(math.tau * freq * t) * local_env * 0.55
        elif mode == "sweep_up":
            f0 = notes[0][0]
            freq = f0 + (f0 * 1.4) * (t / duration)
            val = math.sin(math.tau * freq * t) * env * 0.6
        elif mode == "sweep_down":
            f0 = notes[0][0]
            freq = max(90.0, f0 - (f0 * 0.65) * (t / duration))
            val = math.sin(math.tau * freq * t) * env * 0.55
        elif mode == "hit":
            f0 = notes[0][0]
            val = (math.sin(math.tau * f0 * t) * 0.55 + (rng.uniform(-1, 1) * 0.35)) * env
        samples[i] = max(-0.95, min(0.95, val))

    with tempfile.TemporaryDirectory() as tmpdir:
        wav_path = Path(tmpdir) / "tmp.wav"
        with wave.open(str(wav_path), "wb") as wf:
            wf.setnchannels(1)
            wf.setsampwidth(2)
            wf.setframerate(sr)
            raw = b"".join(struct.pack("<h", int(s * 32767)) for s in samples)
            wf.writeframes(raw)

        subprocess.run(
            [
                ffmpeg_bin,
                "-y",
                "-loglevel",
                "error",
                "-i",
                str(wav_path),
                "-ac",
                "1",
                "-c:a",
                "libvorbis",
                "-q:a",
                "3",
                str(out_path),
            ],
            check=True,
        )


def load_protected_entries() -> dict[str, dict[str, Any]]:
    """manifest.json içinde placeholder:false olan mevcut gerçek varlıkları yükler."""
    manifest_path = ASSETS_DIR / "manifest.json"
    if not manifest_path.exists():
        return {}
    data = json.loads(manifest_path.read_text(encoding="utf-8"))
    protected: dict[str, dict[str, Any]] = {}
    for item in data.get("assets", []):
        if item.get("placeholder") is False:
            p = ROOT / item["path"]
            if p.exists():
                protected[item["key"]] = item
    return protected


def main() -> None:
    ensure_dirs()
    ffmpeg_bin = shutil.which("ffmpeg")
    if not ffmpeg_bin:
        raise RuntimeError("ffmpeg bulunamadı; OGG üretimi için ffmpeg gerekli.")

    protected = load_protected_entries()
    prev_manifest_path = ASSETS_DIR / "manifest.json"
    prev_phase = "1-2 (Skeleton & Placeholder Pack)"
    prev_anims: dict[str, Any] = {}
    if prev_manifest_path.exists():
        prev_data = json.loads(prev_manifest_path.read_text(encoding="utf-8"))
        prev_phase = prev_data.get("phase", prev_phase)
        prev_anims = prev_data.get("animations", {})

    manifest_assets: list[dict[str, Any]] = []
    manifest_animations: dict[str, dict[str, Any]] = {}
    skipped_real = 0

    def register_image(
        key: str,
        rel_path: str,
        category: str,
        img: Image.Image,
        anchor_mode: str = "bottom_center",
        orientation: str = "front",
        label_slot: dict[str, int] | None = None,
    ) -> None:
        w, h = img.size
        if anchor_mode == "bottom_center":
            anchor = {"x": 0.5, "y": 1.0, "px": [w // 2, h]}
        else:
            anchor = {"x": 0.5, "y": 0.5, "px": [w // 2, h // 2]}

        entry: dict[str, Any] = {
            "key": key,
            "path": rel_path,
            "type": "image",
            "category": category,
            "width": w,
            "height": h,
            "anchor": anchor,
            "orientation": orientation,
            "source": "original (placeholder)",
            "placeholder": True,
        }
        if label_slot is not None:
            entry["label_slot"] = label_slot
        manifest_assets.append(entry)

    def handle_image(
        key: str,
        rel_path: str,
        category: str,
        build_fn,
        anchor_mode: str = "bottom_center",
        orientation: str = "front",
        label_slot: dict[str, int] | None = None,
    ) -> None:
        nonlocal skipped_real
        if key in protected:
            manifest_assets.append(protected[key])
            skipped_real += 1
            return
        img = build_fn()
        save_png(img, ROOT / rel_path)
        register_image(key, rel_path, category, img, anchor_mode, orientation, label_slot)

    # 1. Karakterler
    anim_defs = [
        ("run", 8, 12),
        ("jump", 2, 6),
        ("slide", 1, 1),
        ("hit", 2, 8),
        ("binbin", 2, 8),
    ]
    for ch in CHARACTERS:
        cid = ch["id"]
        for anim_name, count, fps in anim_defs:
            frame_keys = []
            for idx in range(count):
                key = f"{cid}_{anim_name}_{idx:02d}"
                rel = f"assets/images/characters/{key}.png"
                handle_image(
                    key,
                    rel,
                    "characters",
                    lambda c=ch, a=anim_name, i=idx: draw_character_back(c, a, i),
                    "bottom_center",
                    "back",
                )
                frame_keys.append(key)
            manifest_animations[f"{cid}_{anim_name}"] = {
                "character": cid,
                "animation": anim_name,
                "frames": frame_keys,
                "frame_count": count,
                "fps": fps,
                "loop": anim_name in ("run", "binbin"),
                "anchor": {"x": 0.5, "y": 1.0, "px": [128, 256]},
            }

        # Portre (önden bakış)
        pkey = f"{cid}_portrait"
        prel = f"assets/images/characters/{pkey}.png"
        handle_image(
            pkey,
            prel,
            "characters",
            lambda c=ch: draw_character_portrait(c),
            "center",
            "front",
        )

    # 2. Araçlar
    for vspec in VEHICLES:
        key = vspec["key"]
        rel = f"assets/images/vehicles/{key}.png"
        handle_image(
            key,
            rel,
            "vehicles",
            lambda vs=vspec: draw_vehicle_front(vs),
            "bottom_center",
            "front",
            label_slot=vspec["label_slot"],
        )

    # 3. Çevre nesneleri
    for key, fn, orient in ENV_GENERATORS:
        rel = f"assets/images/environment/{key}.png"
        handle_image(key, rel, "environment", fn, "bottom_center", orient)

    # 4. Toplanabilirler (basit geometrik placeholder)
    col_specs = [
        ("col_club_logo", draw_geo_club_badge),
        ("col_binbin", draw_geo_binbin_badge),
        ("col_21co", draw_geo_coffee_badge),
    ]
    for key, fn in col_specs:
        rel = f"assets/images/collectibles/{key}.png"
        handle_image(key, rel, "collectibles", fn, "bottom_center", "front")

    # 5. UI
    ui_specs = [
        ("ui_btn_play", draw_ui_btn_play),
        ("ui_btn_pause", draw_ui_btn_pause),
        ("ui_icon_logo", draw_geo_club_badge),
        ("ui_icon_binbin", draw_geo_binbin_badge),
        ("ui_icon_21co", draw_geo_coffee_badge),
        ("ui_icon_mission", draw_ui_icon_mission),
        ("ui_panel", draw_ui_panel),
        ("ui_bar_frame", draw_ui_bar_frame),
        ("ui_bar_fill", draw_ui_bar_fill),
    ]
    for key, fn in ui_specs:
        rel = f"assets/images/ui/{key}.png"
        handle_image(key, rel, "ui", fn, "center", "ui")

    # 6. Zeminler
    for key, base_rgb, light_rgb, accent_rgb, kind in GROUND_ZONES:
        rel = f"assets/images/ground/{key}.png"
        handle_image(
            key,
            rel,
            "ground",
            lambda b=base_rgb, l=light_rgb, a=accent_rgb, k=kind: draw_ground_tile(b, l, a, k),
            "center",
            "tile",
        )

    # 7. Ses efektleri
    for key, dur, notes, mode in AUDIO_SPECS:
        rel = f"assets/audio/{key}.ogg"
        if key in protected:
            manifest_assets.append(protected[key])
            skipped_real += 1
            continue
        synthesize_ogg(ffmpeg_bin, ROOT / rel, dur, notes, mode)
        manifest_assets.append(
            {
                "key": key,
                "path": rel,
                "type": "audio",
                "category": "audio",
                "duration_sec": dur,
                "channels": 1,
                "source": "original (placeholder)",
                "placeholder": True,
            }
        )

    # Sözleşmeye sonradan eklenen gerçek (placeholder:false) varlıkları da koru
    seen_keys = {a["key"] for a in manifest_assets}
    for pkey, pentry in protected.items():
        if pkey not in seen_keys:
            manifest_assets.append(pentry)
            skipped_real += 1

    # Ek animasyonları (örn. crowd_01..05_walk) koru
    for akey, aval in prev_anims.items():
        if akey not in manifest_animations:
            manifest_animations[akey] = aval

    manifest = {
        "schema_version": 1,
        "project": "Davutpaşa Run",
        "phase": prev_phase,
        "generated_at": "2026-12-01",
        "camera": {
            "angle_deg": 18,
            "lighting": "soft_top_left",
            "style": "flat_low_poly",
        },
        "notes": {
            "blender_path": r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe",
            "brand_assets_folder": r"Desktop\logolar (not touched in phase 1-3)",
        },
        "animations": manifest_animations,
        "assets": manifest_assets,
    }

    manifest_path = ASSETS_DIR / "manifest.json"
    manifest_path.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(
        f"Processed {len(manifest_assets)} assets "
        f"(protected real={skipped_real}, generated placeholder={len(manifest_assets) - skipped_real})"
    )


if __name__ == "__main__":
    main()
