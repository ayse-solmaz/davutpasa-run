"""
Davutpaşa Run — Aşama A: Yüksek Kontrastlı Engel Üreticisi (Blender 5.3)
------------------------------------------------------------------------
Tüm HIGH_BLOCK (256x512, görünür yükseklik >= 1.5H = 293px, genişlik >= %90)
ve LOW_JUMP (256x256, görünür yükseklik 0.25H..0.45H = 49..88px) engellerini
`tools/render_config.py` paylaşılan ışık/kamera ayarlarıyla
tools/_build/stage_a/environment/ altına render eder.

Kullanım:
    "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --python tools/blender_stage_a_hazards.py
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import bmesh
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render_config as rc

BUILD_DIR = rc.ROOT / "tools" / "_build" / "stage_a" / "environment"


def setup_hazard_lighting() -> None:
    """Engellerde yüksek hacim ve doygun kontrast için render_config ışığını kullanır."""
    rc.setup_vehicle_lights()


# ---------------------------------------------------------------------------
# HIGH_BLOCK (256x512 — görünür yükseklik >= 330px, genişlik >= 232px)
# ---------------------------------------------------------------------------


def build_high_barrier() -> tuple[float, int, int]:
    """env_barrier_01: Yüksek, ağır kırmızı-beyaz çapraz şeritli kampüs yol bariyeri."""
    m_red = rc.make_mat("HazardRed", (228, 38, 44), roughness=0.45)
    m_white = rc.make_mat("HazardWhite", (244, 246, 250), roughness=0.50)
    m_steel = rc.make_mat("SteelDark", (56, 64, 76), roughness=0.60)
    m_concrete = rc.make_mat("Concrete", (156, 162, 170), roughness=0.85)
    m_beacon = rc.make_emissive_mat("BeaconAmber", (255, 178, 28), strength=1.8)

    # Ağır beton ayaklar (Z=0)
    for sx in (-0.88, 0.88):
        rc.create_box(f"Foot_{sx:+.1f}", (0.52, 0.72, 0.42), (sx, 0.0, 0.21), m_concrete, bevel=0.04)
        rc.create_box(f"Post_{sx:+.1f}", (0.18, 0.22, 3.30), (sx, 0.0, 1.90), m_steel, bevel=0.025)
        rc.create_cylinder(f"BeaconBase_{sx:+.1f}", 0.11, 0.13, 0.12, (sx, 0.0, 3.60), (0, 0, 0), m_steel, 10)
        rc.create_ico(f"Beacon_{sx:+.1f}", 0.12, (1.0, 1.0, 1.15), (sx, 0.0, 3.76), m_beacon, subdiv=2)

    # Alt masif beton bariyer bloğu
    rc.create_box("ConcreteWall", (2.28, 0.56, 0.96), (0.0, 0.0, 0.48), m_concrete, bevel=0.06, taper_top=0.84)
    # Üst 3 büyük kırmızı-beyaz çapraz uyarı paneli (tüm şeridi ve boyu kapatır)
    for row_i, pz in enumerate((1.38, 2.18, 2.98)):
        rc.create_box(f"PanelFrame_{row_i}", (2.24, 0.18, 0.62), (0.0, -0.02, pz), m_steel, bevel=0.03)
        rc.create_box(f"PanelBg_{row_i}", (2.10, 0.12, 0.52), (0.0, -0.08, pz), m_white, bevel=0.01)
        for sx in (-0.78, -0.26, 0.26, 0.78):
            rc.create_box(
                f"Stripe_{row_i}_{sx:+.2f}",
                (0.24, 0.06, 0.56),
                (sx, -0.14, pz),
                m_red,
                bevel=0.005,
                rot_deg=(0, 26, 0),
            )
    # Üst yatay çelik korkuluk kirişi
    rc.create_box("TopBeam", (2.28, 0.22, 0.18), (0.0, 0.0, 3.48), m_red, bevel=0.03)
    return 4.55, 256, 512


def build_high_vending() -> tuple[float, int, int]:
    """env_vending_01: Yüksek, hacimli, parlak vitrinli kampüs otomatı."""
    m_body = rc.make_mat("VendBlue", (36, 84, 168), roughness=0.48)
    m_dark = rc.make_mat("VendDark", (30, 36, 46), roughness=0.68)
    m_red = rc.make_mat("VendRed", (226, 52, 46), roughness=0.45)
    m_glass = rc.make_mat("VendLight", (204, 232, 248), roughness=0.20)
    m_panel = rc.make_mat("VendPanel", (232, 238, 244), roughness=0.55)
    m_cans = [
        rc.make_mat("CanRed", (232, 46, 46)),
        rc.make_mat("CanGreen", (44, 186, 86)),
        rc.make_mat("CanYellow", (246, 194, 34)),
        rc.make_mat("CanOrange", (242, 122, 32)),
    ]

    for sx in (-0.82, 0.82):
        for sy in (-0.45, 0.45):
            rc.create_box(f"Foot_{sx:+.1f}_{sy:+.1f}", (0.24, 0.24, 0.16), (sx, sy, 0.08), m_dark, bevel=0.02)
    rc.create_box("Cabinet", (2.18, 1.24, 3.44), (0.0, 0.0, 1.88), m_body, bevel=0.08)
    rc.create_box("TopBanner", (2.00, 0.12, 0.36), (0.0, -0.62, 3.32), m_red, bevel=0.03)

    rc.create_box("WinFrame", (1.42, 0.14, 2.04), (-0.26, -0.60, 1.98), m_dark, bevel=0.03)
    rc.create_box("WinBack", (1.28, 0.06, 1.88), (-0.26, -0.64, 1.98), m_glass, bevel=0.01)
    for r_idx, rz in enumerate((2.64, 2.18, 1.72, 1.26)):
        rc.create_box(f"Shelf_{r_idx}", (1.24, 0.12, 0.05), (-0.26, -0.65, rz - 0.18), m_dark, bevel=0.01)
        for c_idx in range(4):
            cx = -0.68 + c_idx * 0.28
            rc.create_box(f"Can_{r_idx}_{c_idx}", (0.18, 0.12, 0.28), (cx, -0.66, rz - 0.01), m_cans[(r_idx + c_idx) % 4], bevel=0.025)

    rc.create_box("KeyPanel", (0.46, 0.10, 1.38), (0.72, -0.62, 2.10), m_dark, bevel=0.02)
    rc.create_box("Screen", (0.32, 0.05, 0.20), (0.72, -0.67, 2.58), m_glass, bevel=0.01)
    for r in range(3):
        for c in range(3):
            rc.create_box(f"Btn_{r}_{c}", (0.08, 0.04, 0.08), (0.60 + c * 0.12, -0.67, 2.26 - r * 0.12), m_panel, bevel=0.008)

    rc.create_box("Pickup", (1.54, 0.18, 0.52), (-0.12, -0.60, 0.56), m_dark, bevel=0.03)
    rc.create_box("PickupFlap", (1.36, 0.06, 0.34), (-0.12, -0.67, 0.56), m_panel, bevel=0.015)
    return 4.55, 256, 512


def build_high_bookshelf() -> tuple[float, int, int]:
    """env_bookshelf_01: Yüksek, masif kütüphane kitaplığı (Bölge 4 koyu ahşap + canlı kitaplar)."""
    m_wood = rc.make_mat("DarkWood", (102, 62, 38), roughness=0.72)
    m_wood_d = rc.make_mat("DarkWoodDeep", (66, 38, 24), roughness=0.78)
    m_trim = rc.make_mat("WoodCream", (156, 108, 68), roughness=0.65)
    book_mats = [
        rc.make_mat("BkRed", (206, 48, 52)),
        rc.make_mat("BkBlue", (42, 104, 184)),
        rc.make_mat("BkGreen", (46, 152, 86)),
        rc.make_mat("BkGold", (232, 176, 42)),
        rc.make_mat("BkPurple", (134, 62, 158)),
        rc.make_mat("BkCream", (236, 224, 194)),
    ]

    rc.create_box("BasePlinth", (2.26, 0.96, 0.24), (0.0, 0.0, 0.12), m_wood_d, bevel=0.03)
    rc.create_box("BackBoard", (2.18, 0.14, 3.38), (0.0, 0.36, 1.92), m_wood_d, bevel=0.02)
    for sx in (-1.04, 1.04):
        rc.create_box(f"Side_{sx:+.1f}", (0.18, 0.90, 3.44), (sx, 0.0, 1.92), m_wood, bevel=0.03)
    rc.create_box("TopCrown", (2.34, 1.02, 0.26), (0.0, -0.02, 3.68), m_trim, bevel=0.04)

    for s_idx, sz in enumerate((0.36, 1.12, 1.88, 2.64, 3.40)):
        rc.create_box(f"Shelf_{s_idx}", (2.06, 0.84, 0.10), (0.0, -0.02, sz), m_trim, bevel=0.015)
        if s_idx < 4:
            bx = -0.88
            bi = 0
            while bx < 0.82:
                bw = 0.16 + ((s_idx * 3 + bi) % 3) * 0.04
                bh = 0.44 + ((s_idx + bi * 2) % 3) * 0.09
                mat = book_mats[(s_idx * 5 + bi) % len(book_mats)]
                rc.create_box(f"Book_{s_idx}_{bi}", (bw - 0.015, 0.48, bh), (bx + bw / 2, -0.14, sz + 0.05 + bh / 2), mat, bevel=0.01)
                bx += bw
                bi += 1
    return 4.55, 256, 512


def build_high_gazebo() -> tuple[float, int, int]:
    """env_gazebo_01: Yüksek, şeridi dolduran masif kampüs çardağı (kamelya)."""
    m_wood = rc.make_mat("GazWood", (164, 106, 58), roughness=0.72)
    m_wood_d = rc.make_mat("GazWoodD", (112, 68, 36), roughness=0.78)
    m_roof = rc.make_mat("GazRoof", (202, 68, 46), roughness=0.62)
    m_roof_d = rc.make_mat("GazRoofD", (148, 44, 32), roughness=0.68)
    m_stone = rc.make_mat("GazStone", (174, 166, 152), roughness=0.84)

    rc.create_box("Base", (2.26, 1.80, 0.22), (0.0, 0.0, 0.11), m_stone, bevel=0.04)
    for sx in (-0.98, 0.98):
        for sy in (-0.74, 0.74):
            rc.create_box(f"Post_{sx:+.1f}_{sy:+.1f}", (0.18, 0.18, 2.28), (sx, sy, 1.32), m_wood_d, bevel=0.025)
    for sx in (-0.98, 0.98):
        rc.create_box(f"RailS_{sx:+.1f}", (0.10, 1.44, 0.16), (sx, 0.0, 1.06), m_wood, bevel=0.02)
        rc.create_box(f"BenchS_{sx:+.1f}", (0.42, 1.30, 0.14), (sx * 0.72, 0.0, 0.64), m_wood, bevel=0.02)
    rc.create_box("RailBack", (1.92, 0.10, 0.16), (0.0, 0.74, 1.06), m_wood, bevel=0.02)
    rc.create_box("TableTop", (0.94, 1.24, 0.12), (0.0, 0.0, 1.02), m_wood, bevel=0.025)
    rc.create_box("TableLeg", (0.22, 0.84, 0.78), (0.0, 0.0, 0.60), m_wood_d, bevel=0.02)
    rc.create_box("Eave", (2.30, 1.86, 0.20), (0.0, 0.0, 2.52), m_roof_d, bevel=0.03)

    mesh = bpy.data.meshes.new("GazRoofMesh")
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=4, radius1=1.74, radius2=0.10, depth=1.18)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = False
    roof = bpy.data.objects.new("GazRoof", mesh)
    bpy.context.collection.objects.link(roof)
    roof.location = (0.0, 0.0, 3.16)
    roof.rotation_euler = (0.0, 0.0, math.radians(45.0))
    roof.scale = (1.02, 0.90, 1.0)
    roof.data.materials.append(m_roof)
    rc.create_ico("Finial", 0.14, (1.0, 1.0, 1.0), (0.0, 0.0, 3.80), m_wood_d, subdiv=1)
    return 4.65, 256, 512


def build_high_tree() -> tuple[float, int, int]:
    """env_tree_01: Yüksek, gür, doygun yeşil kampüs ağacı (HIGH_BLOCK)."""
    m_trunk = rc.make_mat("Trunk", (126, 78, 44), roughness=0.82)
    m_leaf1 = rc.make_mat("LeafDeep", (38, 134, 58), roughness=0.68)
    m_leaf2 = rc.make_mat("LeafMid", (54, 164, 72), roughness=0.64)
    m_leaf3 = rc.make_mat("LeafBright", (82, 192, 86), roughness=0.60)

    rc.create_cylinder("TrunkMain", 0.34, 0.22, 1.90, (0.0, 0.0, 0.95), (0, 0, 0), m_trunk, 8)
    rc.create_cylinder("RootL", 0.16, 0.10, 0.55, (-0.28, -0.06, 0.14), (0, -52, 0), m_trunk, 6)
    rc.create_cylinder("RootR", 0.16, 0.10, 0.55, (0.28, -0.06, 0.14), (0, 52, 0), m_trunk, 6)
    # 3 katmanlı yoğun low-poly taç (şerit genişliğinin %90+ kısmını doldurur)
    rc.create_ico("CanopyBot", 1.12, (1.04, 0.92, 0.78), (0.0, 0.0, 2.18), m_leaf1, subdiv=2)
    rc.create_ico("CanopyL", 0.72, (1.0, 0.90, 0.86), (-0.56, -0.10, 2.52), m_leaf2, subdiv=2)
    rc.create_ico("CanopyR", 0.70, (1.0, 0.90, 0.86), (0.56, -0.08, 2.48), m_leaf2, subdiv=2)
    rc.create_ico("CanopyTop", 0.82, (1.0, 0.92, 0.92), (0.0, 0.0, 3.16), m_leaf3, subdiv=2)
    return 4.65, 256, 512


def build_high_railing() -> tuple[float, int, int]:
    """env_railing_01: Yüksek, aşılmaz ağır kampüs güvenlik korkuluğu/kapısı (HIGH_BLOCK)."""
    m_iron = rc.make_mat("IronDark", (48, 56, 68), roughness=0.58)
    m_red = rc.make_mat("WarnRed", (224, 42, 46), roughness=0.45)
    m_white = rc.make_mat("WarnWhite", (242, 246, 250), roughness=0.50)
    m_base = rc.make_mat("StoneBase", (142, 148, 158), roughness=0.84)

    rc.create_box("CurbBase", (2.28, 0.52, 0.44), (0.0, 0.0, 0.22), m_base, bevel=0.04)
    for sx in (-1.02, 0.0, 1.02):
        rc.create_box(f"Post_{sx:+.1f}", (0.18, 0.20, 3.22), (sx, 0.0, 1.98), m_iron, bevel=0.025)
    # Yoğun dikey demir parmaklıklar
    for bx in (-0.76, -0.50, -0.24, 0.24, 0.50, 0.76):
        rc.create_box(f"Bar_{bx:+.2f}", (0.08, 0.08, 2.86), (bx, 0.0, 1.88), m_iron, bevel=0.01)
    # Yatay kirişler + kırmızı-beyaz üst uyarı bandı
    for rz in (0.72, 1.96, 3.16):
        rc.create_box(f"Rail_{rz:.2f}", (2.22, 0.16, 0.14), (0.0, 0.0, rz), m_iron, bevel=0.02)
    rc.create_box("WarnBand", (2.24, 0.18, 0.36), (0.0, -0.04, 3.44), m_white, bevel=0.02)
    for sx in (-0.82, -0.28, 0.28, 0.82):
        rc.create_box(f"WStripe_{sx:+.2f}", (0.24, 0.06, 0.36), (sx, -0.12, 3.44), m_red, bevel=0.005, rot_deg=(0, 24, 0))
    return 4.55, 256, 512


# ---------------------------------------------------------------------------
# LOW_JUMP (256x256 — görünür yükseklik 49..88 px, hedef ~68..78 px)
# ---------------------------------------------------------------------------


def build_low_barrier() -> tuple[float, int, int]:
    """env_low_barrier_01: Alçak sarı-siyah çapraz şeritli atlanabilir bariyer çubuğu."""
    m_yellow = rc.make_mat("WarnYellow", (248, 202, 26), roughness=0.45)
    m_black = rc.make_mat("WarnBlack", (32, 36, 44), roughness=0.65)
    m_metal = rc.make_mat("MetalGrey", (118, 126, 138), roughness=0.55)

    for sx in (-0.88, 0.88):
        rc.create_box(f"Foot_{sx:+.1f}", (0.34, 0.50, 0.14), (sx, 0.0, 0.07), m_black, bevel=0.03)
        rc.create_box(f"Leg_{sx:+.1f}", (0.12, 0.12, 0.50), (sx, 0.0, 0.36), m_metal, bevel=0.02)
    rc.create_box("BarMain", (2.16, 0.18, 0.34), (0.0, 0.0, 0.56), m_yellow, bevel=0.03)
    for sx in (-0.78, -0.26, 0.26, 0.78):
        rc.create_box(f"BStripe_{sx:+.2f}", (0.22, 0.06, 0.34), (sx, -0.09, 0.56), m_black, bevel=0.005, rot_deg=(0, 28, 0))
    return 2.70, 256, 256


def build_cone_row() -> tuple[float, int, int]:
    """env_cone_row_01: 4 adet parlak turuncu-beyaz trafik konisi sırası (LOW_JUMP)."""
    m_orange = rc.make_mat("ConeOrange", (246, 102, 24), roughness=0.42)
    m_white = rc.make_mat("ConeReflect", (246, 248, 252), roughness=0.35)
    m_base = rc.make_mat("ConeBase", (36, 40, 48), roughness=0.75)

    for i, cx in enumerate((-0.87, -0.29, 0.29, 0.87)):
        rc.create_box(f"Base_{i}", (0.46, 0.46, 0.08), (cx, 0.0, 0.04), m_base, bevel=0.02)
        rc.create_cylinder(f"Cone_{i}", 0.19, 0.045, 0.66, (cx, 0.0, 0.41), (0, 0, 0), m_orange, 12)
        rc.create_cylinder(f"Stripe_{i}", 0.14, 0.10, 0.16, (cx, 0.0, 0.45), (0, 0, 0), m_white, 12)
    return 2.70, 256, 256


def build_low_cat() -> tuple[float, int, int]:
    """env_cat_01: Alçak, sevimli kampüs tekir kedisi (ARKADAN bakış, LOW_JUMP ~72px)."""
    m_fur = rc.make_mat("CatFur", (236, 152, 58), roughness=0.68)
    m_stripe = rc.make_mat("CatStripe", (166, 88, 28), roughness=0.72)
    m_cream = rc.make_mat("CatCream", (246, 228, 198), roughness=0.70)

    # Yatık/çömelmiş kedi gövdesi (alçak atlanabilir silüet!)
    rc.create_ico("Body", 0.34, (1.18, 1.24, 0.78), (0.0, 0.0, 0.26), m_fur, subdiv=2)
    for sy, sz in ((-0.28, 0.34), (-0.34, 0.22)):
        rc.create_box(f"Stripe_{sz:.2f}", (0.40, 0.08, 0.06), (0.0, sy, sz), m_stripe, bevel=0.02)
    for sx in (-0.24, 0.24):
        rc.create_ico(f"Paw_{sx:+.2f}", 0.10, (1.0, 1.3, 0.55), (sx, -0.06, 0.06), m_cream, subdiv=1)
    rc.create_ico("Head", 0.22, (1.08, 1.0, 0.94), (0.0, 0.10, 0.54), m_fur, subdiv=2)
    for sx in (-0.14, 0.14):
        rc.create_cylinder(f"Ear_{sx:+.2f}", 0.08, 0.015, 0.18, (sx, 0.08, 0.74), (0, -16 if sx < 0 else 16, 0), m_fur, 4)
    # Kıvrık kuyruk (yanlara doğru alçak)
    for i, (tx, ty, tz) in enumerate(((0.18, -0.32, 0.14), (0.34, -0.30, 0.22), (0.44, -0.26, 0.36), (0.42, -0.24, 0.52))):
        rc.create_ico(f"Tail_{i}", 0.058, (1.0, 1.0, 1.2), (tx, ty, tz), m_stripe if i % 2 == 1 else m_fur, subdiv=1)
    return 2.85, 256, 256


def build_low_desk_row() -> tuple[float, int, int]:
    """env_desk_row_01: Alçak sınıf sırası (LOW_JUMP ~72px)."""
    m_wood = rc.make_mat("DeskWood", (218, 168, 98), roughness=0.62)
    m_wood_d = rc.make_mat("DeskWoodD", (166, 118, 62), roughness=0.68)
    m_metal = rc.make_mat("DeskMetal", (52, 60, 72), roughness=0.58)

    for sx in (-0.96, 0.0, 0.96):
        rc.create_box(f"Leg_{sx:+.2f}", (0.10, 0.52, 0.56), (sx, 0.0, 0.28), m_metal, bevel=0.015)
    rc.create_box("FrontModesty", (2.06, 0.08, 0.34), (0.0, -0.20, 0.38), m_wood_d, bevel=0.015)
    rc.create_box("DeskTop", (2.22, 0.66, 0.10), (0.0, 0.0, 0.60), m_wood, bevel=0.025)
    return 2.65, 256, 256


def build_low_study_desk() -> tuple[float, int, int]:
    """env_study_desk_01: Alçak kütüphane çalışma masası + açık kitap (LOW_JUMP ~74px)."""
    m_wood = rc.make_mat("StudyWood", (142, 92, 54), roughness=0.66)
    m_wood_d = rc.make_mat("StudyWoodD", (94, 58, 34), roughness=0.72)
    m_page = rc.make_mat("BookPage", (244, 236, 214), roughness=0.75)
    m_lamp = rc.make_mat("GreenShade", (44, 152, 82), roughness=0.45)

    for sx in (-0.92, 0.92):
        rc.create_box(f"Leg_{sx:+.2f}", (0.14, 0.56, 0.56), (sx, 0.0, 0.28), m_wood_d, bevel=0.02)
    rc.create_box("DrawerBox", (0.52, 0.52, 0.26), (-0.56, 0.0, 0.40), m_wood_d, bevel=0.02)
    rc.create_box("Top", (2.14, 0.68, 0.10), (0.0, 0.0, 0.60), m_wood, bevel=0.025)
    rc.create_box("OpenBook", (0.48, 0.34, 0.05), (-0.18, -0.06, 0.67), m_page, bevel=0.01)
    rc.create_box("Lamp", (0.28, 0.20, 0.14), (0.58, -0.04, 0.72), m_lamp, bevel=0.02)
    return 2.85, 256, 256


def build_low_bench() -> tuple[float, int, int]:
    """env_bench_01: Alçak kampüs bankı (LOW_JUMP ~74px)."""
    m_wood = rc.make_mat("BenchWood", (196, 134, 72), roughness=0.68)
    m_iron = rc.make_mat("BenchIron", (48, 54, 64), roughness=0.60)

    for sx in (-0.86, 0.86):
        rc.create_box(f"Leg_{sx:+.2f}", (0.12, 0.54, 0.44), (sx, 0.0, 0.22), m_iron, bevel=0.02)
        rc.create_box(f"BackPost_{sx:+.2f}", (0.10, 0.10, 0.34), (sx, 0.22, 0.56), m_iron, bevel=0.015)
    rc.create_box("Seat", (2.14, 0.54, 0.10), (0.0, -0.02, 0.44), m_wood, bevel=0.02)
    rc.create_box("BackSlat", (2.14, 0.10, 0.18), (0.0, 0.22, 0.66), m_wood, bevel=0.02)
    return 2.75, 256, 256


HAZARD_SPECS = [
    # HIGH_BLOCK
    ("env_barrier_01", build_high_barrier, "HIGH_BLOCK", "front"),
    ("env_vending_01", build_high_vending, "HIGH_BLOCK", "front"),
    ("env_bookshelf_01", build_high_bookshelf, "HIGH_BLOCK", "front"),
    ("env_gazebo_01", build_high_gazebo, "HIGH_BLOCK", "front"),
    ("env_tree_01", build_high_tree, "HIGH_BLOCK", "front"),
    ("env_railing_01", build_high_railing, "HIGH_BLOCK", "front"),
    # LOW_JUMP
    ("env_low_barrier_01", build_low_barrier, "LOW_JUMP", "front"),
    ("env_cone_row_01", build_cone_row, "LOW_JUMP", "front"),
    ("env_cat_01", build_low_cat, "LOW_JUMP", "back"),
    ("env_desk_row_01", build_low_desk_row, "LOW_JUMP", "front"),
    ("env_study_desk_01", build_low_study_desk, "LOW_JUMP", "front"),
    ("env_bench_01", build_low_bench, "LOW_JUMP", "front"),
]


def main() -> None:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    for key, builder, hclass, _orient in HAZARD_SPECS:
        rc.clear_scene()
        ortho_scale, w, h = builder()
        rc.setup_vehicle_render(w, h)
        setup_hazard_lighting()

        target_z = rc.grounded_target_z(ortho_scale)
        rc.create_ortho_camera(
            "HazardCam",
            ortho_scale=ortho_scale,
            elev_deg=rc.CAMERA_ELEVATION_DEG,
            dist=10.0,
            target_z=target_z,
            from_front=False,
        )
        bpy.context.view_layer.update()

        out_png = BUILD_DIR / f"{key}.png"
        bpy.context.scene.render.filepath = str(out_png)
        bpy.ops.render.render(write_still=True)
        print(f"[RENDERED] {key} ({w}x{h}, {hclass})")


if __name__ == "__main__":
    main()
