"""
Davutpaşa Run — Aşama B: Öğrenci Kalabalığı Üreticisi (Blender 5.3)
-------------------------------------------------------------------
1. Yol kenarı ortam kalabalığı (128x256, önden, dış hatsız, DECOR):
   - crowd_01..05 × 2 kare (walk_00, walk_01) — biri laptop/kitap, biri kahve tutar
   - crowd_sit_01, crowd_sit_02 (128x192, oturan öğrenci, önden, DECOR)
2. Şerit tıkayan kalabalık engelleri (dış hatlı, HIGH_BLOCK):
   - env_crowd_large_01 (256x512, 2 sıra 7 öğrenci, yoğun, visible_h >= 1.5H)
   - env_crowd_01       (256x256, 3 kişilik sıkışık küçük grup, şeridi doldurur)

Kullanım:
    "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --python tools/blender_stage_b_crowds.py
"""

from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Any

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render_config as rc

BUILD_DIR = rc.ROOT / "tools" / "_build" / "stage_b" / "environment"


def build_student(
    prefix: str,
    loc: tuple[float, float, float],
    scale: float,
    top_rgb: tuple[int, int, int],
    pants_rgb: tuple[int, int, int],
    hair_rgb: tuple[int, int, int],
    skin_rgb: tuple[int, int, int],
    shoe_rgb: tuple[int, int, int],
    step_phase: float = 0.0,
    prop: str = "none",  # "none" | "laptop" | "coffee" | "bag" | "book"
    seated: bool = False,
    yaw_deg: float = 0.0,
) -> None:
    """Önden (-Y'ye) bakan sadeleştirilmiş low-poly kampüs öğrencisi kurar."""
    px, py, pz = loc
    s = scale
    m_top = rc.make_mat(f"{prefix}_Top", top_rgb)
    m_pants = rc.make_mat(f"{prefix}_Pants", pants_rgb)
    m_hair = rc.make_mat(f"{prefix}_Hair", hair_rgb)
    m_skin = rc.make_mat(f"{prefix}_Skin", skin_rgb)
    m_shoe = rc.make_mat(f"{prefix}_Shoe", shoe_rgb)
    m_eye = rc.make_mat(f"{prefix}_Eye", (30, 34, 42))

    if seated:
        # Oturan öğrenci (kendi küçük tabure/bank silüeti olmadan saf oturan poz, Z=0 ayak teması)
        for sx in (-0.11, 0.11):
            # Alt bacak dikey (Z=0..0.46)
            rc.create_box(f"{prefix}_Shin_{sx:+.1f}", (0.13 * s, 0.14 * s, 0.42 * s), (px + sx * s, py - 0.18 * s, pz + 0.25 * s), m_pants, bevel=0.02)
            rc.create_box(f"{prefix}_Shoe_{sx:+.1f}", (0.14 * s, 0.22 * s, 0.09 * s), (px + sx * s, py - 0.23 * s, pz + 0.045 * s), m_shoe, bevel=0.02)
            # Üst bacak yatay öne uzanır
            rc.create_box(f"{prefix}_Thigh_{sx:+.1f}", (0.15 * s, 0.36 * s, 0.14 * s), (px + sx * s, py - 0.04 * s, pz + 0.48 * s), m_pants, bevel=0.025)
        hip_z = pz + 0.50 * s
    else:
        # Ayakta / yürüyen öğrenci (2 kare hafif adım farkı)
        l_off = step_phase * 0.10 * s
        r_off = -step_phase * 0.10 * s
        for side, sx, y_off in (("L", -0.11, l_off), ("R", 0.11, r_off)):
            rc.create_box(f"{prefix}_Leg_{side}", (0.14 * s, 0.15 * s, 0.74 * s), (px + sx * s, py + y_off, pz + 0.45 * s), m_pants, bevel=0.025)
            rc.create_box(f"{prefix}_Shoe_{side}", (0.14 * s, 0.23 * s, 0.10 * s), (px + sx * s, py + y_off - 0.04 * s, pz + 0.05 * s), m_shoe, bevel=0.02)
        hip_z = pz + 0.84 * s

    # Gövde
    torso_z = hip_z + 0.26 * s
    rc.create_box(f"{prefix}_Torso", (0.40 * s, 0.24 * s, 0.48 * s), (px, py, torso_z), m_top, bevel=0.04, taper_top=1.06, rot_deg=(0, 0, yaw_deg))

    # Kollar
    arm_l_rot = (18 * step_phase, 0, 0) if not seated else (-36, 0, 0)
    arm_r_rot = (-18 * step_phase, 0, 0) if not seated else (-36, 0, 0)
    if prop in ("coffee", "laptop", "book"):
        arm_r_rot = (-48, 0, 0)
    if prop == "laptop":
        arm_l_rot = (-48, 0, 0)
    for side, sx, arot in (("L", -0.26, arm_l_rot), ("R", 0.26, arm_r_rot)):
        rc.create_box(f"{prefix}_Arm_{side}", (0.11 * s, 0.12 * s, 0.44 * s), (px + sx * s, py - (0.06 * s if arot[0] < -20 else 0.0), torso_z - 0.02 * s), m_top, bevel=0.025, rot_deg=arot)
        rc.create_ico(f"{prefix}_Hand_{side}", 0.05 * s, (1, 1, 1), (px + sx * s, py - (0.18 * s if arot[0] < -20 else 0.0), torso_z - 0.22 * s), m_skin, subdiv=1)

    # Kafa, saç, gözler (önden görünüm)
    head_z = hip_z + 0.68 * s
    rc.create_ico(f"{prefix}_Head", 0.16 * s, (1.0, 1.0, 1.06), (px, py, head_z), m_skin, subdiv=2)
    rc.create_ico(f"{prefix}_Hair", 0.174 * s, (1.04, 1.04, 0.94), (px, py + 0.03 * s, head_z + 0.06 * s), m_hair, subdiv=2)
    for sx in (-0.055, 0.055):
        rc.create_ico(f"{prefix}_Eye_{sx:+.2f}", 0.02 * s, (1.0, 0.7, 1.1), (px + sx * s, py - 0.15 * s, head_z + 0.01 * s), m_eye, subdiv=1)

    # Aksesuar / elde tutulan nesne
    if prop == "laptop":
        m_lap = rc.make_mat(f"{prefix}_Lap", (184, 192, 204), roughness=0.35)
        m_scr = rc.make_mat(f"{prefix}_Scr", (72, 138, 198), roughness=0.20)
        lz = hip_z + 0.10 * s if seated else torso_z - 0.14 * s
        ly = py - (0.22 * s if seated else 0.24 * s)
        rc.create_box(f"{prefix}_LapBase", (0.30 * s, 0.22 * s, 0.025 * s), (px, ly, lz), m_lap, bevel=0.005)
        rc.create_box(f"{prefix}_LapLid", (0.30 * s, 0.025 * s, 0.20 * s), (px, ly + 0.10 * s, lz + 0.10 * s), m_scr, bevel=0.005, rot_deg=(-12, 0, 0))
    elif prop == "coffee":
        m_cup = rc.make_mat(f"{prefix}_Cup", (236, 138, 42))
        m_lid = rc.make_mat(f"{prefix}_Lid", (244, 244, 248))
        rc.create_cylinder(f"{prefix}_Cup", 0.045 * s, 0.055 * s, 0.13 * s, (px + 0.26 * s, py - 0.22 * s, torso_z - 0.14 * s), (0, 0, 0), m_cup, 10)
        rc.create_cylinder(f"{prefix}_Lid", 0.058 * s, 0.055 * s, 0.025 * s, (px + 0.26 * s, py - 0.22 * s, torso_z - 0.065 * s), (0, 0, 0), m_lid, 10)
    elif prop == "book":
        m_bk = rc.make_mat(f"{prefix}_Bk", (48, 108, 176))
        rc.create_box(f"{prefix}_Book", (0.18 * s, 0.24 * s, 0.05 * s), (px + 0.24 * s, py - 0.18 * s, torso_z - 0.16 * s), m_bk, bevel=0.01, rot_deg=(15, 0, 0))
    elif prop == "bag":
        m_bag = rc.make_mat(f"{prefix}_Bag", (206, 152, 62))
        rc.create_box(f"{prefix}_Strap", (0.045 * s, 0.04 * s, 0.44 * s), (px, py - 0.13 * s, torso_z), m_bag, bevel=0.008, rot_deg=(0, 28, 0))


# 5 farklı ortam öğrencisi (hafif yumuşak/desatüre dekor paleti)
AMBIENT_STUDENTS = [
    ("crowd_01", (176, 86, 82), (62, 68, 80), (54, 42, 36), (232, 196, 168), (222, 226, 232), "laptop"),
    ("crowd_02", (72, 136, 132), (56, 64, 78), (126, 68, 44), (238, 204, 178), (64, 68, 76), "coffee"),
    ("crowd_03", (196, 156, 74), (66, 62, 58), (44, 38, 36), (224, 186, 156), (218, 222, 226), "bag"),
    ("crowd_04", (74, 104, 152), (58, 62, 72), (192, 162, 98), (236, 200, 174), (82, 76, 72), "book"),
    ("crowd_05", (92, 128, 86), (60, 58, 56), (48, 38, 34), (222, 182, 152), (176, 108, 68), "bag"),
]


def render_ambient_crowds() -> None:
    # 5 yürüyen/bekleyen öğrenci × 2 kare (128x256)
    for cid, top, pants, hair, skin, shoe, prop in AMBIENT_STUDENTS:
        for idx, phase in ((0, -1.0), (1, 1.0)):
            rc.clear_scene()
            rc.setup_render(128, 256)
            rc.setup_lights()
            build_student(cid, (0.0, 0.0, 0.0), 1.0, top, pants, hair, skin, shoe, step_phase=phase, prop=prop)
            ortho = 2.05
            rc.create_ortho_camera("Cam", ortho_scale=ortho, elev_deg=rc.CAMERA_ELEVATION_DEG, dist=8.0, target_z=rc.grounded_target_z(ortho))
            bpy.context.view_layer.update()
            key = f"{cid}_walk_{idx:02d}"
            bpy.context.scene.render.filepath = str(BUILD_DIR / f"{key}.png")
            bpy.ops.render.render(write_still=True)
            print(f"[RENDERED] {key} (128x256)")

    # 2 oturan öğrenci (128x192)
    sit_specs = [
        ("crowd_sit_01", (82, 114, 156), (56, 62, 74), (52, 40, 34), (234, 198, 170), (224, 228, 234), "laptop"),
        ("crowd_sit_02", (174, 92, 98), (64, 60, 58), (132, 74, 46), (238, 202, 176), (62, 66, 74), "coffee"),
    ]
    for key, top, pants, hair, skin, shoe, prop in sit_specs:
        rc.clear_scene()
        rc.setup_render(128, 192)
        rc.setup_lights()
        build_student(key, (0.0, 0.0, 0.0), 1.0, top, pants, hair, skin, shoe, prop=prop, seated=True)
        ortho = 1.65
        rc.create_ortho_camera("Cam", ortho_scale=ortho, elev_deg=rc.CAMERA_ELEVATION_DEG, dist=8.0, target_z=rc.grounded_target_z(ortho))
        bpy.context.view_layer.update()
        bpy.context.scene.render.filepath = str(BUILD_DIR / f"{key}.png")
        bpy.ops.render.render(write_still=True)
        print(f"[RENDERED] {key} (128x192)")


def render_hazard_crowds() -> None:
    # 1. env_crowd_large_01: 2 sıra 7 öğrenci, yoğun doygun renkler, 256x512, visible_h >= 1.5H (>=293px)
    rc.clear_scene()
    rc.setup_vehicle_render(256, 512)
    rc.setup_vehicle_lights()

    # Ön sıra (4 öğrenci) + arka sıra (3 biraz daha uzun/yükseltilmiş öğrenci -> 2 sıra derinlik ve >= 1.5H boy!)
    large_specs = [
        # Arka sıra (y=+0.45, daha uzun silüet + hafif yükselti)
        ((-0.66, 0.48, 0.35), 1.52, (218, 56, 62), (42, 48, 60), (48, 36, 30), (236, 198, 170), (236, 240, 244), "none", 8.0),
        ((0.00, 0.52, 0.42), 1.58, (42, 118, 204), (48, 52, 64), (186, 146, 74), (230, 190, 160), (48, 52, 60), "none", 0.0),
        ((0.66, 0.48, 0.35), 1.52, (46, 162, 102), (52, 50, 48), (118, 56, 34), (240, 204, 178), (236, 240, 244), "none", -8.0),
        # Ön sıra (4 öğrenci, şerit genişliğini tamamen doldurur)
        ((-0.86, -0.10, 0.0), 1.38, (238, 168, 36), (44, 50, 62), (42, 34, 30), (228, 188, 158), (236, 240, 244), "bag", 12.0),
        ((-0.28, -0.18, 0.0), 1.42, (158, 56, 174), (40, 46, 58), (128, 64, 38), (238, 202, 174), (52, 56, 66), "coffee", 4.0),
        ((0.28, -0.18, 0.0), 1.42, (232, 92, 44), (48, 54, 66), (44, 38, 34), (224, 184, 154), (238, 242, 246), "book", -4.0),
        ((0.86, -0.10, 0.0), 1.38, (44, 156, 158), (46, 50, 60), (206, 168, 88), (236, 198, 172), (222, 96, 52), "bag", -12.0),
    ]
    for i, (loc, sc, top, pants, hair, skin, shoe, prop, yaw) in enumerate(large_specs):
        build_student(f"L{i}", loc, sc, top, pants, hair, skin, shoe, prop=prop, yaw_deg=yaw)

    ortho = 4.65
    rc.create_ortho_camera("Cam", ortho_scale=ortho, elev_deg=rc.CAMERA_ELEVATION_DEG, dist=10.0, target_z=rc.grounded_target_z(ortho))
    bpy.context.view_layer.update()
    bpy.context.scene.render.filepath = str(BUILD_DIR / "env_crowd_large_01.png")
    bpy.ops.render.render(write_still=True)
    print("[RENDERED] env_crowd_large_01 (256x512, HIGH_BLOCK)")

    # 2. env_crowd_01: 8 kişilik sıkışık yoğun grup (256x512, visible_h >= 1.5H, HIGH_BLOCK)
    rc.clear_scene()
    rc.setup_vehicle_render(256, 512)
    rc.setup_vehicle_lights()
    crowd01_specs = [
        # Arka sıra (4 öğrenci, yükseltilmiş derinlik -> visible_h >= 340px)
        ((-0.82, 0.56, 0.36), 1.48, (46, 134, 198), (44, 50, 62), (52, 38, 32), (236, 198, 170), (236, 240, 244), "none", 10.0),
        ((-0.26, 0.62, 0.44), 1.56, (226, 78, 52), (42, 48, 60), (42, 34, 30), (228, 188, 158), (48, 52, 60), "none", 4.0),
        ((0.28, 0.62, 0.44), 1.56, (238, 184, 38), (48, 54, 66), (132, 68, 40), (240, 204, 178), (236, 240, 244), "none", -4.0),
        ((0.82, 0.56, 0.36), 1.48, (142, 66, 168), (46, 50, 60), (196, 158, 82), (232, 194, 166), (52, 56, 66), "none", -10.0),
        # Ön sıra (4 öğrenci, şerit genişliğini tamamen kapatır)
        ((-0.86, -0.10, 0.0), 1.36, (218, 54, 62), (44, 50, 62), (48, 36, 30), (234, 196, 168), (236, 240, 244), "bag", 12.0),
        ((-0.28, -0.18, 0.0), 1.40, (44, 158, 118), (40, 46, 58), (118, 58, 34), (238, 202, 174), (52, 56, 66), "coffee", 5.0),
        ((0.28, -0.18, 0.0), 1.40, (242, 148, 36), (48, 54, 66), (44, 38, 34), (224, 184, 154), (238, 242, 246), "laptop", -5.0),
        ((0.86, -0.10, 0.0), 1.36, (54, 108, 186), (46, 50, 60), (206, 168, 88), (236, 198, 172), (222, 96, 52), "book", -12.0),
    ]
    for i, (loc, sc, top, pants, hair, skin, shoe, prop, yaw) in enumerate(crowd01_specs):
        build_student(f"S{i}", loc, sc, top, pants, hair, skin, shoe, prop=prop, yaw_deg=yaw)

    ortho_s = 4.65
    rc.create_ortho_camera("Cam", ortho_scale=ortho_s, elev_deg=rc.CAMERA_ELEVATION_DEG, dist=10.0, target_z=rc.grounded_target_z(ortho_s))
    bpy.context.view_layer.update()
    bpy.context.scene.render.filepath = str(BUILD_DIR / "env_crowd_01.png")
    bpy.ops.render.render(write_still=True)
    print("[RENDERED] env_crowd_01 (256x512, HIGH_BLOCK >=1.5H)")


def main() -> None:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    render_ambient_crowds()
    render_hazard_crowds()


if __name__ == "__main__":
    main()
