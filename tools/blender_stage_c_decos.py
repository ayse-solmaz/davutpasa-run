"""
Davutpaşa Run — Aşama C (3D): 15 Bölgeye Özel Yol Kenarı Dekoru (Blender 5.3)
-----------------------------------------------------------------------------
Yol kenarı dekorları (`deco_*`):
  - DIŞ HAT YOK (engellerden net ayrışır)
  - Hafif desatüre ve yumuşak renk dili
  - 256x256 veya 256x512, alt-orta çapa (<= 2 px), 18° sabit kamera

Üretilen 15 anahtar:
  deco_tree_01..04, deco_bench_01, deco_streetlamp_01, deco_metro_sign_01,
  deco_turnstile_01, deco_pergola_01, deco_fountain_01, deco_faculty_01,
  deco_stone_wall_01, deco_column_01, deco_lamp_warm_01, deco_library_facade_01
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import bmesh
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render_config as rc

BUILD_DIR = rc.ROOT / "tools" / "_build" / "stage_c" / "environment"


def build_deco_tree_01() -> tuple[float, int, int]:
    """Yuvarlak yumuşak kampüs ağacı (hafif desatüre yeşil)."""
    m_tr = rc.make_mat("DTrunk1", (134, 102, 78))
    m_l1 = rc.make_mat("DLeaf1a", (102, 152, 104))
    m_l2 = rc.make_mat("DLeaf1b", (122, 172, 118))
    rc.create_cylinder("Trunk", 0.22, 0.14, 1.80, (0, 0, 0.90), (0, 0, 0), m_tr, 8)
    rc.create_ico("C1", 0.92, (1.0, 0.92, 0.88), (0, 0, 2.25), m_l1, 2)
    rc.create_ico("C2", 0.64, (1.0, 0.92, 0.90), (-0.42, -0.08, 2.55), m_l2, 2)
    rc.create_ico("C3", 0.68, (1.0, 0.92, 0.90), (0.38, 0.04, 2.75), m_l2, 2)
    return 4.30, 256, 512


def build_deco_tree_02() -> tuple[float, int, int]:
    """İnce uzun selvi / çam ağacı."""
    m_tr = rc.make_mat("DTrunk2", (120, 92, 72))
    m_l1 = rc.make_mat("DPine1", (82, 132, 98))
    m_l2 = rc.make_mat("DPine2", (98, 152, 112))
    rc.create_cylinder("Trunk", 0.18, 0.12, 1.20, (0, 0, 0.60), (0, 0, 0), m_tr, 8)
    rc.create_cylinder("Cone1", 0.86, 0.18, 1.20, (0, 0, 1.60), (0, 0, 0), m_l1, 8)
    rc.create_cylinder("Cone2", 0.68, 0.12, 1.15, (0, 0, 2.40), (0, 0, 0), m_l2, 8)
    rc.create_cylinder("Cone3", 0.46, 0.04, 1.00, (0, 0, 3.16), (0, 0, 0), m_l2, 8)
    return 4.40, 256, 512


def build_deco_tree_03() -> tuple[float, int, int]:
    """Bölge 3 altın saat / sonbahar tonlu ağaç."""
    m_tr = rc.make_mat("DTrunk3", (132, 98, 74))
    m_l1 = rc.make_mat("DAut1", (196, 146, 86))
    m_l2 = rc.make_mat("DAut2", (214, 174, 108))
    rc.create_cylinder("Trunk", 0.22, 0.14, 1.75, (0, 0, 0.88), (0, 0, 0), m_tr, 8)
    rc.create_ico("C1", 0.90, (1.05, 0.90, 0.82), (0, 0, 2.20), m_l1, 2)
    rc.create_ico("C2", 0.66, (1.0, 0.90, 0.88), (0.36, -0.06, 2.68), m_l2, 2)
    rc.create_ico("C3", 0.58, (1.0, 0.90, 0.88), (-0.42, 0.04, 2.52), m_l2, 2)
    return 4.30, 256, 512


def build_deco_tree_04() -> tuple[float, int, int]:
    """Geniş taçlı çınar ağacı."""
    m_tr = rc.make_mat("DTrunk4", (138, 114, 92))
    m_l1 = rc.make_mat("DPlane1", (96, 146, 94))
    m_l2 = rc.make_mat("DPlane2", (118, 166, 112))
    rc.create_cylinder("Trunk", 0.28, 0.20, 1.85, (0, 0, 0.92), (0, 0, 0), m_tr, 8)
    rc.create_ico("C1", 0.86, (1.28, 0.92, 0.72), (-0.36, 0, 2.38), m_l1, 2)
    rc.create_ico("C2", 0.82, (1.22, 0.92, 0.72), (0.40, 0, 2.48), m_l1, 2)
    rc.create_ico("C3", 0.76, (1.15, 0.90, 0.78), (0.0, -0.06, 2.94), m_l2, 2)
    return 4.45, 256, 512


def build_deco_bench() -> tuple[float, int, int]:
    """Yumuşak tonlu yol kenarı ahşap bankı."""
    m_w = rc.make_mat("DBenchW", (184, 152, 118))
    m_m = rc.make_mat("DBenchM", (96, 104, 114))
    for sx in (-0.82, 0.82):
        rc.create_box(f"L_{sx:+.1f}", (0.10, 0.52, 0.50), (sx, 0, 0.25), m_m, 0.02)
        rc.create_box(f"BP_{sx:+.1f}", (0.08, 0.08, 0.44), (sx, 0.22, 0.68), m_m, 0.015)
    rc.create_box("Seat", (2.00, 0.52, 0.09), (0, -0.02, 0.50), m_w, 0.02)
    rc.create_box("Back", (2.00, 0.08, 0.24), (0, 0.22, 0.80), m_w, 0.02)
    return 2.45, 256, 256


def build_deco_streetlamp() -> tuple[float, int, int]:
    """Modern kampüs sokak lambası."""
    m_pole = rc.make_mat("LPole", (102, 112, 126))
    m_glow = rc.make_emissive_mat("LGlow", (246, 248, 232), strength=1.5)
    rc.create_cylinder("Base", 0.20, 0.14, 0.34, (0, 0, 0.17), (0, 0, 0), m_pole, 10)
    rc.create_cylinder("Pole", 0.07, 0.055, 3.30, (0, 0, 1.92), (0, 0, 0), m_pole, 10)
    rc.create_box("Arm", (0.86, 0.08, 0.08), (0.38, 0, 3.52), m_pole, 0.02)
    rc.create_box("Head", (0.44, 0.22, 0.12), (0.68, 0, 3.46), m_pole, 0.025)
    rc.create_box("Bulb", (0.34, 0.16, 0.05), (0.68, 0, 3.39), m_glow, 0.01)
    return 4.20, 256, 512


def build_deco_metro_sign() -> tuple[float, int, int]:
    """M1A metro yönlendirme totemi (yazısız temiz kırmızı-gri totem)."""
    m_steel = rc.make_mat("MSteel", (152, 162, 174))
    m_dark = rc.make_mat("MDark", (64, 72, 84))
    m_red = rc.make_mat("MRedSoft", (192, 74, 78))
    rc.create_box("Base", (0.76, 0.46, 0.22), (0, 0, 0.11), m_dark, 0.03)
    rc.create_box("Body", (0.64, 0.24, 2.90), (0, 0, 1.66), m_steel, 0.04)
    rc.create_box("RedTop", (0.68, 0.26, 0.72), (0, 0, 3.22), m_red, 0.04)
    rc.create_box("InfoBand", (0.52, 0.05, 0.42), (0, -0.13, 2.24), m_dark, 0.015)
    return 4.25, 256, 512


def build_deco_turnstile() -> tuple[float, int, int]:
    """Metro paslanmaz turnike ünitesi."""
    m_steel = rc.make_mat("TSteel", (174, 184, 196), roughness=0.45)
    m_dark = rc.make_mat("TDark", (68, 76, 88))
    m_red = rc.make_mat("TRed", (194, 82, 82))
    for sx in (-0.72, 0.72):
        rc.create_box(f"Pod_{sx:+.1f}", (0.36, 1.24, 0.96), (sx, 0, 0.48), m_steel, 0.05)
        rc.create_box(f"Top_{sx:+.1f}", (0.38, 1.26, 0.10), (sx, 0, 0.98), m_dark, 0.02)
    rc.create_box("FlapL", (0.48, 0.06, 0.62), (-0.28, -0.10, 0.56), m_red, 0.02)
    rc.create_box("FlapR", (0.48, 0.06, 0.62), (0.28, -0.10, 0.56), m_red, 0.02)
    return 2.35, 256, 256


def build_deco_pergola() -> tuple[float, int, int]:
    """Ahşap bahçe pergolası + üst yeşil sarmaşık."""
    m_w = rc.make_mat("PWood", (166, 128, 92))
    m_wd = rc.make_mat("PWoodD", (124, 92, 64))
    m_v = rc.make_mat("PVine", (102, 152, 96))
    for sx in (-0.88, 0.88):
        for sy in (-0.56, 0.56):
            rc.create_box(f"Post_{sx:+.1f}_{sy:+.1f}", (0.14, 0.14, 2.86), (sx, sy, 1.43), m_wd, 0.02)
    for bx in (-0.84, -0.42, 0.0, 0.42, 0.84):
        rc.create_box(f"Rafter_{bx:+.2f}", (0.10, 1.56, 0.14), (bx, 0, 2.94), m_w, 0.02)
    rc.create_box("CrossF", (2.16, 0.14, 0.16), (0, -0.56, 2.82), m_w, 0.02)
    rc.create_box("CrossB", (2.16, 0.14, 0.16), (0, 0.56, 2.82), m_w, 0.02)
    rc.create_ico("Vine1", 0.36, (1.4, 0.8, 0.5), (-0.56, -0.42, 3.08), m_v, 1)
    rc.create_ico("Vine2", 0.34, (1.5, 0.8, 0.5), (0.44, -0.36, 3.08), m_v, 1)
    return 4.10, 256, 512


def build_deco_fountain() -> tuple[float, int, int]:
    """Kampüs taş süs havuzu / çeşme."""
    m_st = rc.make_mat("FStone", (184, 178, 168))
    m_std = rc.make_mat("FStoneD", (148, 142, 134))
    m_wat = rc.make_mat("FWater", (116, 176, 212), roughness=0.22)
    rc.create_cylinder("Basin", 1.04, 1.08, 0.42, (0, 0, 0.21), (0, 0, 0), m_st, 12)
    rc.create_cylinder("Water", 0.90, 0.90, 0.08, (0, 0, 0.39), (0, 0, 0), m_wat, 12)
    rc.create_cylinder("Pedestal", 0.28, 0.20, 0.72, (0, 0, 0.66), (0, 0, 0), m_std, 10)
    rc.create_cylinder("TopBowl", 0.54, 0.22, 0.24, (0, 0, 1.06), (0, 0, 0), m_st, 12)
    rc.create_ico("Splash", 0.18, (1.0, 1.0, 1.4), (0, 0, 1.32), m_wat, 1)
    return 2.45, 256, 256


def build_deco_faculty() -> tuple[float, int, int]:
    """Yol kenarı stilize YTÜ fakülte binası cephesi."""
    m_wall = rc.make_mat("FacWall", (214, 206, 194))
    m_trim = rc.make_mat("FacTrim", (166, 158, 148))
    m_roof = rc.make_mat("FacRoof", (128, 138, 152))
    m_win = rc.make_mat("FacWin", (102, 136, 164), roughness=0.35)
    rc.create_box("Body", (2.10, 1.30, 3.20), (0, 0, 1.60), m_wall, 0.05)
    rc.create_box("Roof", (2.22, 1.42, 0.26), (0, 0, 3.30), m_roof, 0.04)
    rc.create_box("Door", (0.56, 0.10, 0.86), (0, -0.64, 0.43), m_trim, 0.02)
    for rz in (1.42, 2.38):
        for wx in (-0.64, 0.0, 0.64):
            rc.create_box(f"W_{rz:.1f}_{wx:+.1f}", (0.42, 0.08, 0.56), (wx, -0.64, rz), m_win, 0.015)
    return 4.20, 256, 512


def build_deco_stone_wall() -> tuple[float, int, int]:
    """Tarihi Davutpaşa sıcak taş bahçe duvarı."""
    m_st = rc.make_mat("SW1", (198, 180, 152))
    m_st2 = rc.make_mat("SW2", (176, 158, 132))
    rc.create_box("Wall", (2.10, 0.52, 1.12), (0, 0, 0.56), m_st, 0.04)
    rc.create_box("Cap", (2.22, 0.62, 0.18), (0, 0, 1.18), m_st2, 0.03)
    for sx in (-0.96, 0.96):
        rc.create_box(f"Pier_{sx:+.1f}", (0.34, 0.64, 1.42), (sx, 0, 0.71), m_st2, 0.03)
    return 2.45, 256, 256


def build_deco_column() -> tuple[float, int, int]:
    """Tarihi taş sütun (Bölge 3)."""
    m_st = rc.make_mat("ColSt", (206, 190, 162))
    m_std = rc.make_mat("ColStD", (174, 158, 132))
    rc.create_box("Base", (0.76, 0.76, 0.34), (0, 0, 0.17), m_std, 0.03)
    rc.create_cylinder("Shaft", 0.28, 0.24, 2.76, (0, 0, 1.72), (0, 0, 0), m_st, 12)
    rc.create_box("Cap", (0.78, 0.78, 0.28), (0, 0, 3.22), m_std, 0.04)
    return 4.10, 256, 512


def build_deco_lamp_warm() -> tuple[float, int, int]:
    """Sıcak ışıklı klasik kampüs fener lambası (Bölge 3 & 4)."""
    m_iron = rc.make_mat("WLIron", (72, 68, 66))
    m_glow = rc.make_emissive_mat("WLGlow", (255, 214, 128), strength=1.8)
    rc.create_cylinder("Base", 0.24, 0.14, 0.44, (0, 0, 0.22), (0, 0, 0), m_iron, 10)
    rc.create_cylinder("Pole", 0.075, 0.055, 2.70, (0, 0, 1.75), (0, 0, 0), m_iron, 10)
    rc.create_cylinder("LanternGlass", 0.16, 0.22, 0.38, (0, 0, 3.26), (0, 0, 0), m_glow, 6)
    rc.create_cylinder("LanternCap", 0.28, 0.04, 0.22, (0, 0, 3.54), (0, 0, 0), m_iron, 6)
    return 4.25, 256, 512


def build_deco_library_facade() -> tuple[float, int, int]:
    """Bölge 4 kütüphane cephesi (koyu ahşap, krem taş ve sıcak ışıklı pencereler)."""
    m_cream = rc.make_mat("LibCream", (214, 198, 174))
    m_wood = rc.make_mat("LibWood", (118, 84, 62))
    m_warm = rc.make_emissive_mat("LibWinWarm", (246, 212, 146), strength=1.2)
    rc.create_box("Facade", (2.14, 1.24, 3.28), (0, 0, 1.64), m_cream, 0.05)
    rc.create_box("Roof", (2.28, 1.36, 0.28), (0, 0, 3.38), m_wood, 0.04)
    for wx in (-0.64, 0.0, 0.64):
        rc.create_box(f"WinFrame_{wx:+.1f}", (0.44, 0.10, 1.54), (wx, -0.60, 1.96), m_wood, 0.02)
        rc.create_box(f"WinGlow_{wx:+.1f}", (0.34, 0.06, 1.40), (wx, -0.64, 1.96), m_warm, 0.01)
    rc.create_box("Entrance", (0.74, 0.12, 0.92), (0, -0.60, 0.46), m_wood, 0.025)
    return 4.25, 256, 512


DECO_BUILDERS = [
    ("deco_tree_01", build_deco_tree_01),
    ("deco_tree_02", build_deco_tree_02),
    ("deco_tree_03", build_deco_tree_03),
    ("deco_tree_04", build_deco_tree_04),
    ("deco_bench_01", build_deco_bench),
    ("deco_streetlamp_01", build_deco_streetlamp),
    ("deco_metro_sign_01", build_deco_metro_sign),
    ("deco_turnstile_01", build_deco_turnstile),
    ("deco_pergola_01", build_deco_pergola),
    ("deco_fountain_01", build_deco_fountain),
    ("deco_faculty_01", build_deco_faculty),
    ("deco_stone_wall_01", build_deco_stone_wall),
    ("deco_column_01", build_deco_column),
    ("deco_lamp_warm_01", build_deco_lamp_warm),
    ("deco_library_facade_01", build_deco_library_facade),
]


def main() -> None:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    for key, builder in DECO_BUILDERS:
        rc.clear_scene()
        ortho_scale, w, h = builder()
        rc.setup_render(w, h)
        rc.setup_lights()
        rc.create_ortho_camera(
            "DecoCam",
            ortho_scale=ortho_scale,
            elev_deg=rc.CAMERA_ELEVATION_DEG,
            dist=10.0,
            target_z=rc.grounded_target_z(ortho_scale),
            from_front=False,
        )
        bpy.context.view_layer.update()
        bpy.context.scene.render.filepath = str(BUILD_DIR / f"{key}.png")
        bpy.ops.render.render(write_still=True)
        print(f"[RENDERED] {key} ({w}x{h}, DECOR)")


if __name__ == "__main__":
    main()
