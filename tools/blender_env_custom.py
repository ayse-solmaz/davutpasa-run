"""
Davutpaşa Run — Faz 4: 4 Özel Çevre Nesnesi Blender 5.3 Betiği
--------------------------------------------------------------
Kenney CC0 paketlerinde uygun perspektifli karşılığı bulunmayan 4 kampüs çevre
nesnesini `tools/render_config.py` paylaşılan kamera (18°) ve ışığıyla low-poly
olarak üretip 256x256 şeffaf PNG halinde tools/_build/phase4/environment/ altına
render eder:
  - env_gazebo_01 (çardak / kamelya, önden)
  - env_cat_01    (kampüs kedisi, ARKADAN bakış)
  - env_crowd_01  (3 öğrencilik kalabalık grup, önden)
  - env_vending_01 (içecek/atıştırmalık otomatı, önden)

Kullanım:
    "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --python tools/blender_env_custom.py
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render_config as rc

BUILD_DIR = rc.ROOT / "tools" / "_build" / "phase4" / "environment"


def build_gazebo() -> float:
    """Kampüs ahşap çardağı (kamelya), önden görünüm."""
    m_wood = rc.make_mat("WoodMain", (152, 102, 62))
    m_wood_d = rc.make_mat("WoodDark", (108, 70, 42))
    m_roof = rc.make_mat("RoofTile", (176, 72, 54))
    m_roof_trim = rc.make_mat("RoofTrim", (134, 52, 40))
    m_stone = rc.make_mat("BaseStone", (176, 168, 154))

    # Taş platform tabanı (Z=0 temas)
    rc.create_box("Base", (2.10, 1.80, 0.14), (0.0, 0.0, 0.07), m_stone, bevel=0.03)
    # 4 köşe ahşap direk
    for sx in (-0.88, 0.88):
        for sy in (-0.72, 0.72):
            rc.create_box(f"Post_{sx:+.1f}_{sy:+.1f}", (0.14, 0.14, 1.50), (sx, sy, 0.88), m_wood_d, bevel=0.02)
    # Yan korkuluklar & arka korkuluk
    for sx in (-0.88, 0.88):
        rc.create_box(f"RailSide_{sx:+.1f}", (0.08, 1.36, 0.10), (sx, 0.0, 0.72), m_wood, bevel=0.015)
        rc.create_box(f"BenchSide_{sx:+.1f}", (0.34, 1.24, 0.10), (sx * 0.74, 0.0, 0.48), m_wood, bevel=0.02)
    rc.create_box("RailBack", (1.68, 0.08, 0.10), (0.0, 0.72, 0.72), m_wood, bevel=0.015)
    # Orta piknik masası
    rc.create_box("TableTop", (0.84, 1.16, 0.09), (0.0, 0.0, 0.76), m_wood, bevel=0.02)
    rc.create_box("TableLeg", (0.16, 0.80, 0.62), (0.0, 0.0, 0.44), m_wood_d, bevel=0.02)

    # Üst çatı kirişi & piramit kiremit çatı
    rc.create_box("EaveFrame", (2.12, 1.84, 0.14), (0.0, 0.0, 1.66), m_roof_trim, bevel=0.02)
    mesh = bpy.data.meshes.new("GazeboRoof")
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=4,
        radius1=1.68,
        radius2=0.08,
        depth=0.92,
    )
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = False
    roof = bpy.data.objects.new("GazeboRoof", mesh)
    bpy.context.collection.objects.link(roof)
    roof.location = (0.0, 0.0, 2.16)
    roof.rotation_euler = (0.0, 0.0, math.radians(45.0))
    roof.scale = (1.06, 0.94, 1.0)
    roof.data.materials.append(m_roof)

    rc.create_ico("RoofFinial", 0.11, (1.0, 1.0, 1.0), (0.0, 0.0, 2.66), m_wood_d, subdiv=1)
    return 3.25


def build_cat_back() -> float:
    """Kampüs tekir/sarman kedisi — ARKADAN bakış (+Y'ye bakar, kamera -Y'den görür)."""
    m_fur = rc.make_mat("CatFur", (228, 154, 72))
    m_stripe = rc.make_mat("CatStripe", (168, 96, 38))
    m_cream = rc.make_mat("CatCream", (244, 224, 192))
    m_ear_in = rc.make_mat("EarInner", (226, 168, 158))

    # Oturan dolgun kedi gövdesi (Z=0 temas)
    rc.create_ico("Body", 0.34, (0.94, 1.05, 1.12), (0.0, 0.0, 0.36), m_fur, subdiv=2)
    # Sırt tekir şeritleri (arkadan çok okunaklı)
    for sz, sy in ((0.46, -0.27), (0.34, -0.31), (0.22, -0.29)):
        rc.create_box(f"Stripe_{sz:.2f}", (0.36, 0.10, 0.065), (0.0, sy, sz), m_stripe, bevel=0.02)
    # Arka patiler
    for sx in (-0.18, 0.18):
        rc.create_ico(f"Paw_{sx:+.2f}", 0.11, (0.95, 1.25, 0.65), (sx, -0.06, 0.07), m_cream, subdiv=1)

    # Kafa (arkadan)
    rc.create_ico("Head", 0.25, (1.06, 1.0, 0.96), (0.0, 0.06, 0.80), m_fur, subdiv=2)
    rc.create_box("HeadStripe", (0.14, 0.08, 0.12), (0.0, -0.17, 0.86), m_stripe, bevel=0.02)
    # Üçgen dik kulaklar
    for sx in (-0.15, 0.15):
        rc.create_cylinder(
            f"Ear_{sx:+.2f}",
            0.09,
            0.015,
            0.20,
            (sx, 0.04, 1.04),
            (0, -14 if sx < 0 else 14, 0),
            m_fur,
            segments=4,
        )
        rc.create_cylinder(
            f"EarTip_{sx:+.2f}",
            0.05,
            0.01,
            0.12,
            (sx, 0.06, 1.04),
            (0, -14 if sx < 0 else 14, 0),
            m_ear_in,
            segments=4,
        )

    # Arkadan yukarı kıvrılan sevimli kuyruk
    tail_pts = [
        (0.06, -0.30, 0.14, 0.065),
        (0.18, -0.34, 0.24, 0.060),
        (0.28, -0.32, 0.42, 0.056),
        (0.30, -0.28, 0.62, 0.052),
        (0.24, -0.26, 0.80, 0.050),
    ]
    for i, (tx, ty, tz, tr) in enumerate(tail_pts):
        mat = m_stripe if i % 2 == 1 else m_fur
        if i == len(tail_pts) - 1:
            mat = m_cream
        rc.create_ico(f"Tail_{i}", tr, (1.0, 1.0, 1.35), (tx, ty, tz), mat, subdiv=1)

    return 1.48


def build_crowd() -> float:
    """3 öğrenciden oluşan kampüs kalabalık grubu (sadeleştirilmiş low-poly char stili, önden)."""
    m_pants = rc.make_mat("CrowdPants", (50, 56, 68))
    m_skin1 = rc.make_mat("Skin1", (236, 198, 168))
    m_skin2 = rc.make_mat("Skin2", (224, 182, 150))
    m_shoe = rc.make_mat("Shoe", (232, 236, 240))

    specs = [
        # (x, y, height_s, top_rgb, hair_rgb, yaw_deg)
        (-0.56, 0.12, 0.96, (194, 78, 72), (56, 40, 32), 16.0),
        (0.56, 0.10, 0.98, (54, 142, 128), (146, 92, 48), -16.0),
        (0.00, -0.06, 1.03, (218, 162, 52), (42, 36, 34), 0.0),
    ]

    for idx, (px, py, hs, top_rgb, hair_rgb, yaw) in enumerate(specs):
        m_top = rc.make_mat(f"CrowdTop_{idx}", top_rgb)
        m_hair = rc.make_mat(f"CrowdHair_{idx}", hair_rgb)
        m_skin = m_skin1 if idx % 2 == 0 else m_skin2

        # Bacaklar & ayakkabılar
        for sx in (-0.10, 0.10):
            rc.create_box(f"C{idx}_Leg_{sx:+.1f}", (0.14, 0.14, 0.72 * hs), (px + sx, py, 0.42 * hs), m_pants, bevel=0.025)
            rc.create_box(f"C{idx}_Shoe_{sx:+.1f}", (0.14, 0.22, 0.10), (px + sx, py - 0.03, 0.05), m_shoe, bevel=0.02)
        # Gövde & kollar
        rc.create_box(f"C{idx}_Torso", (0.38, 0.22, 0.50 * hs), (px, py, 1.04 * hs), m_top, bevel=0.04, rot_deg=(0, 0, yaw))
        for sx in (-0.25, 0.25):
            rc.create_box(f"C{idx}_Arm_{sx:+.1f}", (0.11, 0.11, 0.44 * hs), (px + sx, py, 1.02 * hs), m_top, bevel=0.025)
        # Kafa & saç
        rc.create_ico(f"C{idx}_Head", 0.155, (1.0, 1.0, 1.06), (px, py, 1.46 * hs), m_skin, subdiv=2)
        rc.create_ico(f"C{idx}_Hair", 0.168, (1.04, 1.04, 0.96), (px, py + 0.02, 1.52 * hs), m_hair, subdiv=2)

    return 2.25


def build_vending() -> float:
    """Kampüs içecek/atıştırmalık otomatı (önden görünüm)."""
    m_body = rc.make_mat("VendBody", (52, 86, 142), roughness=0.55)
    m_dark = rc.make_mat("VendDark", (34, 40, 50), roughness=0.70)
    m_glass = rc.make_mat("VendGlass", (176, 214, 236), roughness=0.20)
    m_panel = rc.make_mat("VendPanel", (226, 232, 240), roughness=0.60)
    m_accent = rc.make_mat("VendAccent", (232, 92, 64), roughness=0.45)
    m_item_cols = [
        rc.make_mat("CanRed", (216, 64, 58)),
        rc.make_mat("CanGreen", (66, 168, 92)),
        rc.make_mat("CanYellow", (236, 186, 48)),
        rc.make_mat("CanBlue", (58, 134, 206)),
    ]

    # Ana gövde (Z=0 ayaklar)
    for sx in (-0.42, 0.42):
        for sy in (-0.32, 0.32):
            rc.create_box(f"Foot_{sx:+.1f}_{sy:+.1f}", (0.12, 0.12, 0.08), (sx, sy, 0.04), m_dark, bevel=0.01)
    rc.create_box("Cabinet", (1.12, 0.82, 1.88), (0.0, 0.0, 1.02), m_body, bevel=0.05)
    # Üst marka/ışık başlığı (yazısız temiz şerit)
    rc.create_box("TopBanner", (1.02, 0.06, 0.18), (0.0, -0.41, 1.82), m_accent, bevel=0.02)

    # Sol vitrin çerçevesi ve arka fon
    rc.create_box("WindowFrame", (0.72, 0.08, 1.12), (-0.14, -0.40, 1.12), m_dark, bevel=0.02)
    rc.create_box("WindowBack", (0.64, 0.04, 1.02), (-0.14, -0.42, 1.12), m_glass, bevel=0.01)

    # 3 raf ve renkli içecek/atıştırmalık kutuları
    for r_idx, rz in enumerate((1.42, 1.10, 0.78)):
        rc.create_box(f"Shelf_{r_idx}", (0.62, 0.08, 0.03), (-0.14, -0.43, rz - 0.11), m_dark, bevel=0.005)
        for c_idx in range(4):
            cx = -0.36 + c_idx * 0.145
            col = m_item_cols[(r_idx + c_idx) % len(m_item_cols)]
            rc.create_box(f"Item_{r_idx}_{c_idx}", (0.095, 0.07, 0.16), (cx, -0.44, rz - 0.01), col, bevel=0.015)

    # Sağ tuş takımı & ödeme paneli
    rc.create_box("KeypadPanel", (0.24, 0.06, 0.76), (0.37, -0.41, 1.18), m_dark, bevel=0.015)
    rc.create_box("Screen", (0.16, 0.04, 0.10), (0.37, -0.44, 1.44), m_glass, bevel=0.005)
    for row in range(3):
        for col_i in range(3):
            bx = 0.31 + col_i * 0.06
            bz = 1.28 - row * 0.065
            rc.create_box(f"Key_{row}_{col_i}", (0.04, 0.03, 0.04), (bx, -0.44, bz), m_panel, bevel=0.005)

    # Alt alım gözü
    rc.create_box("PickupBin", (0.76, 0.10, 0.28), (-0.06, -0.40, 0.34), m_dark, bevel=0.02)
    rc.create_box("PickupFlap", (0.66, 0.04, 0.18), (-0.06, -0.44, 0.34), m_panel, bevel=0.01)

    return 2.38


def build_metro_exit() -> tuple[float, int, int]:
    """Davutpaşa M1A metro çıkışı / girişi (önden görünüm, 256x256)."""
    m_steel = rc.make_mat("MetroSteel", (166, 176, 188), roughness=0.45)
    m_dark = rc.make_mat("MetroDark", (38, 44, 54), roughness=0.72)
    m_red = rc.make_mat("M1A_Red", (204, 42, 52), roughness=0.48)
    m_glass = rc.make_mat("MetroGlass", (142, 188, 218), roughness=0.22)
    m_stone = rc.make_mat("MetroConcrete", (196, 200, 206), roughness=0.78)
    m_step = rc.make_mat("StepGrey", (124, 132, 142), roughness=0.80)

    # Beton yan duvarlar & zemin tabanı (Z=0 temas)
    rc.create_box("BaseSlab", (2.40, 1.80, 0.10), (0.0, 0.0, 0.05), m_stone, bevel=0.02)
    for sx in (-1.08, 1.08):
        rc.create_box(f"SideWall_{sx:+.1f}", (0.22, 1.70, 0.96), (sx, 0.0, 0.54), m_stone, bevel=0.03)
        rc.create_box(f"GlassWall_{sx:+.1f}", (0.08, 1.56, 0.98), (sx, 0.0, 1.50), m_glass, bevel=0.01)
        rc.create_box(f"FrontPost_{sx:+.1f}", (0.14, 0.14, 1.98), (sx, -0.78, 1.04), m_steel, bevel=0.02)
        rc.create_box(f"BackPost_{sx:+.1f}", (0.14, 0.14, 1.98), (sx, 0.78, 1.04), m_steel, bevel=0.02)
        # Merdiven korkulukları
        rc.create_box(f"Handrail_{sx:+.1f}", (0.05, 1.20, 0.05), (sx * 0.78, -0.10, 0.72), m_steel, bevel=0.01)

    # İnen karanlık tünel arka planı ve basamaklar
    rc.create_box("TunnelVoid", (1.84, 0.18, 1.88), (0.0, 0.72, 1.02), m_dark, bevel=0.01)
    for i in range(4):
        sz = 0.14 + i * 0.10
        sy = -0.58 + i * 0.28
        rc.create_box(f"Step_{i}", (1.80, 0.26, 0.09), (0.0, sy, sz), m_step, bevel=0.01)

    # Modern çelik/cam metro kanopi çatısı
    rc.create_box("CanopyRoof", (2.52, 1.96, 0.16), (0.0, 0.0, 2.08), m_steel, bevel=0.04)
    rc.create_box("CanopyGlass", (2.10, 1.52, 0.06), (0.0, 0.04, 2.16), m_glass, bevel=0.01)

    # M1A ikonik kırmızı alın şeridi (yazısız temiz tabela bandı)
    rc.create_box("M1A_Fascia", (2.46, 0.12, 0.34), (0.0, -0.92, 2.08), m_red, bevel=0.03)
    rc.create_box("M1A_Trim", (2.48, 0.06, 0.06), (0.0, -0.96, 1.90), m_dark, bevel=0.01)

    return 2.95, 256, 256


def build_stone_arch() -> tuple[float, int, int]:
    """Davutpaşa tarihi taş kemer / geçit (Bölge 3 sıcak taş/bej paleti, önden, 256x512)."""
    m_stone = rc.make_mat("ArchStone", (206, 186, 152), roughness=0.82)
    m_stone_d = rc.make_mat("ArchStoneDark", (168, 148, 118), roughness=0.85)
    m_stone_l = rc.make_mat("ArchStoneLight", (224, 208, 178), roughness=0.78)

    # Z=0 kademeli taş kaideler
    for sx in (-0.98, 0.98):
        rc.create_box(f"PlinthBot_{sx:+.1f}", (0.64, 0.72, 0.24), (sx, 0.0, 0.12), m_stone_d, bevel=0.03)
        rc.create_box(f"PlinthTop_{sx:+.1f}", (0.56, 0.64, 0.16), (sx, 0.0, 0.32), m_stone_l, bevel=0.025)
        # Ana taş sütunlar (4 yatay kesme taş bloğu)
        for bi in range(5):
            bz = 0.62 + bi * 0.44
            mat = m_stone if bi % 2 == 0 else m_stone_l
            rc.create_box(f"Pillar_{sx:+.1f}_{bi}", (0.48, 0.56, 0.42), (sx, 0.0, bz), mat, bevel=0.025)
        # Sütun başlığı (impost)
        rc.create_box(f"Capital_{sx:+.1f}", (0.60, 0.66, 0.18), (sx, 0.0, 2.68), m_stone_d, bevel=0.03)

    # Yarım daire kemer taşları (voussoirs) — ortası tamamen açık şeffaf geçit
    arch_cz = 2.76
    arch_r = 0.98
    n_blocks = 9
    for i in range(n_blocks):
        ang = math.radians(12.0 + i * (156.0 / (n_blocks - 1)))
        ax = math.cos(ang) * arch_r
        az = arch_cz + math.sin(ang) * arch_r
        is_key = i == n_blocks // 2
        bw = 0.34 if is_key else 0.30
        bh = 0.56 if is_key else 0.44
        mat = m_stone_l if is_key else (m_stone if i % 2 == 0 else m_stone_d)
        rc.create_box(
            f"ArchBlock_{i}",
            (bw, 0.58 if is_key else 0.52, bh),
            (ax, 0.0, az),
            mat,
            bevel=0.025,
            rot_deg=(0.0, math.degrees(ang) - 90.0, 0.0),
        )

    # Üst korniş / alınlık duvarı
    rc.create_box("UpperSpandrelL", (0.62, 0.48, 0.56), (-0.98, 0.02, 3.58), m_stone, bevel=0.025)
    rc.create_box("UpperSpandrelR", (0.62, 0.48, 0.56), (0.98, 0.02, 3.58), m_stone, bevel=0.025)
    rc.create_box("Cornice", (2.72, 0.66, 0.24), (0.0, 0.0, 4.00), m_stone_d, bevel=0.035)
    rc.create_box("Crown", (2.56, 0.58, 0.16), (0.0, 0.0, 4.18), m_stone_l, bevel=0.03)

    return 4.65, 256, 512


ENV_BUILDERS = {
    "env_gazebo_01": lambda: (build_gazebo(), 256, 256),
    "env_cat_01": lambda: (build_cat_back(), 256, 256),
    "env_crowd_01": lambda: (build_crowd(), 256, 256),
    "env_vending_01": lambda: (build_vending(), 256, 256),
    "env_metro_exit": build_metro_exit,
    "env_stone_arch": build_stone_arch,
}


def render_env(key: str) -> None:
    rc.clear_scene()
    ortho_scale, width, height = ENV_BUILDERS[key]()
    rc.setup_render(width, height)
    rc.setup_lights()

    # Dikey (256x512) tuvalde Blender ORTHO ortho_scale büyük kenarı (height) temsil eder
    visible_h = ortho_scale
    target_z = rc.grounded_target_z(visible_h)
    rc.create_ortho_camera(
        "EnvCam",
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
    print(f"[RENDERED] {key} ({width}x{height})")


def main() -> None:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    for key in ENV_BUILDERS:
        render_env(key)


if __name__ == "__main__":
    main()
