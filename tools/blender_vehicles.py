"""
Davutpaşa Run — Hacimli 3D Araç Üretim Betiği (3 Araç × 3 Şerit Görünümü = 9 PNG)
---------------------------------------------------------------------------------
Paylaşılan araç perspektif kamerası (30° FOV, 20° yükseklik) ve 3-nokta ışık +
AO + yumuşak temas gölgesi ayarlarını `tools/render_config.py` dosyasından okur.

Üretilen anahtarlar (512x512 şeffaf PNG, 500-3000 üçgen):
  - veh_bus_41at_front,  veh_bus_41at_front_left,  veh_bus_41at_front_right
  - veh_bus_ring_front,  veh_bus_ring_front_left,  veh_bus_ring_front_right
  - veh_metro_m1a_front, veh_metro_m1a_front_left, veh_metro_m1a_front_right

Her görünüm için YAZISIZ düz etiket panelinin kamera projeksiyonundan hesaplanan
`label_slot` (x, y, w, h) + perspektif dörtgen köşe noktaları (`corners`)
`tools/_build/phase4/vehicles/vehicles_meta.json` dosyasına yazılır.

Kullanım:
    "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --python tools/blender_vehicles.py
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path
from typing import Any

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render_config as rc

BUILD_DIR = rc.ROOT / "tools" / "_build" / "phase4" / "vehicles"


def add_wheel_with_arch(
    prefix: str,
    sx: float,
    y_pos: float,
    radius: float,
    width: float,
    body_half_w: float,
    m_tire,
    m_rim,
    m_arch,
) -> list[bpy.types.Object]:
    objs = []
    # Tekerlek yuvası (koyu çamurluk/arch derinliği)
    arch = rc.create_box(
        f"{prefix}_Arch",
        (0.18, radius * 2.25, radius * 1.35),
        (sx * (body_half_w - 0.04), y_pos, radius * 0.92),
        m_arch,
        bevel=0.05,
    )
    tire = rc.create_cylinder(
        f"{prefix}_Tire",
        radius,
        radius,
        width,
        (sx * (body_half_w - 0.14), y_pos, radius),
        (0, 90, 0),
        m_tire,
        segments=16,
    )
    rim = rc.create_cylinder(
        f"{prefix}_Rim",
        radius * 0.54,
        radius * 0.54,
        width + 0.03,
        (sx * (body_half_w - 0.14), y_pos, radius),
        (0, 90, 0),
        m_rim,
        segments=10,
    )
    objs.extend([arch, tire, rim])
    return objs


def add_recessed_window_frame(
    prefix: str,
    width: float,
    height: float,
    y_front: float,
    z_center: float,
    frame_t: float,
    depth: float,
    m_frame,
) -> list[bpy.types.Object]:
    """4 parçalı gerçek 3D girintili pencere çerçevesi oluşturur."""
    objs = [
        # Üst & Alt çerçeve
        rc.create_box(f"{prefix}_Top", (width + frame_t * 2, depth, frame_t), (0.0, y_front, z_center + height / 2 + frame_t / 2), m_frame, bevel=0.015),
        rc.create_box(f"{prefix}_Bot", (width + frame_t * 2, depth, frame_t), (0.0, y_front, z_center - height / 2 - frame_t / 2), m_frame, bevel=0.015),
        # Sol & Sağ dikme
        rc.create_box(f"{prefix}_L", (frame_t, depth, height), (-width / 2 - frame_t / 2, y_front, z_center), m_frame, bevel=0.015),
        rc.create_box(f"{prefix}_R", (frame_t, depth, height), (width / 2 + frame_t / 2, y_front, z_center), m_frame, bevel=0.015),
    ]
    return objs


def compute_label_slot_quad(scene, cam_obj, label_panel) -> dict[str, Any]:
    """
    Etiket panelinin ön yüzündeki 4 köşeyi (sol-üst, sağ-üst, sağ-alt, sol-alt)
    perspektif kamera projeksiyonuyla piksel koordinatlarına çevirir.
    """
    w = scene.render.resolution_x
    h = scene.render.resolution_y

    # Yerel bound_box köşelerinden ön yüze (y <= 0) ait 4 köşeyi seç
    front_corners_local = [Vector(c) for c in label_panel.bound_box if c[1] <= 0.0]
    # Yerel X (sol/sağ) ve Z (üst/alt) değerlerine göre sırala: TL, TR, BR, BL
    tl = min(front_corners_local, key=lambda v: (v.x, -v.z))
    tr = max(front_corners_local, key=lambda v: (v.x, v.z))
    br = max(front_corners_local, key=lambda v: (v.x, -v.z))
    bl = min(front_corners_local, key=lambda v: (v.x, v.z))

    corners_px: list[list[int]] = []
    for lc in (tl, tr, br, bl):
        wc = label_panel.matrix_world @ lc
        co_2d = world_to_camera_view(scene, cam_obj, wc)
        px = int(round(co_2d.x * w))
        py = int(round((1.0 - co_2d.y) * h))
        corners_px.append([px, py])

    xs = [c[0] for c in corners_px]
    ys = [c[1] for c in corners_px]
    x0, y0, x1, y1 = min(xs), min(ys), max(xs), max(ys)
    return {
        "x": x0,
        "y": y0,
        "w": x1 - x0,
        "h": y1 - y0,
        "corners": corners_px,
    }


def build_bus_41at():
    """İETT 41AT şehir otobüsü — tam uzunluk (8.4m), gerçek hacim ve detaylar."""
    m_yellow = rc.make_gradient_mat("IETT_Yellow", (196, 146, 22), (248, 206, 58), z_min=-1.3, z_max=1.3, roughness=0.52)
    m_yellow_d = rc.make_mat("IETT_YellowDark", (176, 128, 18), roughness=0.60)
    m_roof = rc.make_gradient_mat("RoofGreyWhite", (196, 204, 214), (228, 234, 240), z_min=-0.2, z_max=0.4, roughness=0.62)
    m_dark = rc.make_mat("ChassisDark", (34, 40, 48), roughness=0.72)
    m_bumper = rc.make_mat("BumperDark", (48, 54, 64), roughness=0.68)
    m_glass = rc.make_glass_mat("WindshieldGlass", (18, 34, 52), (76, 124, 166), z_min=-0.55, z_max=0.55)
    m_side_glass = rc.make_glass_mat("SideGlass", (16, 30, 46), (56, 94, 130), z_min=-0.5, z_max=0.5)
    m_headlight = rc.make_emissive_mat("HeadlightGlow", (255, 246, 204), strength=1.8)
    m_signal = rc.make_emissive_mat("SignalGlow", (248, 138, 32), strength=1.2)
    m_tire = rc.make_mat("Tire", (28, 32, 38), roughness=0.90)
    m_rim = rc.make_mat("Rim", (174, 182, 192), roughness=0.40)
    m_panel = rc.make_flat_mat("LabelPanelFlat", (20, 26, 36))

    objs = []
    # Tam uzunlukta ana gövde (8.4m) + üst eğimli tavan şapkası
    objs.append(rc.create_box("BodyMain", (2.54, 8.40, 2.48), (0.0, 4.20, 1.66), m_yellow, bevel=0.14))
    objs.append(rc.create_box("RoofCap", (2.38, 8.10, 0.24), (0.0, 4.22, 2.94), m_roof, bevel=0.10))
    # Tavan klima ünitesi + ön ızgara + tavan rayları
    objs.append(rc.create_box("RoofAC", (1.66, 2.80, 0.28), (0.0, 3.20, 3.16), m_roof, bevel=0.07))
    objs.append(rc.create_box("RoofACFront", (1.42, 0.14, 0.16), (0.0, 1.78, 3.16), m_dark, bevel=0.02))
    for sx in (-1.04, 1.04):
        objs.append(rc.create_box(f"RoofRail_{sx:+.0f}", (0.08, 7.60, 0.08), (sx, 4.25, 3.06), m_dark, bevel=0.02))

    # Çıkıntılı ön tampon & radyatör ızgarası
    objs.append(rc.create_box("FrontBumper", (2.60, 0.44, 0.44), (0.0, -0.02, 0.62), m_bumper, bevel=0.08))
    objs.append(rc.create_box("LowerValance", (2.42, 0.24, 0.18), (0.0, -0.02, 0.36), m_dark, bevel=0.04))
    objs.append(rc.create_box("GrilleRecess", (1.10, 0.08, 0.28), (0.0, -0.22, 0.64), m_dark, bevel=0.02))
    for gz in (0.56, 0.64, 0.72):
        objs.append(rc.create_box(f"GrilleSlat_{gz:.2f}", (0.98, 0.05, 0.03), (0.0, -0.25, gz), m_bumper, bevel=0.008))
    objs.append(rc.create_box("PlateBlank", (0.52, 0.04, 0.12), (0.0, -0.25, 0.46), m_roof, bevel=0.01))

    # Ön gövde alt şeridi & burun çıkıntısı
    objs.append(rc.create_box("FrontNose", (2.48, 0.22, 0.48), (0.0, -0.02, 1.04), m_yellow, bevel=0.06))
    objs.append(rc.create_box("NoseBelt", (2.56, 0.12, 0.10), (0.0, -0.04, 0.86), m_yellow_d, bevel=0.02))

    # Gerçek girintili ön cam çerçevesi + koyu degradeli cam + silecekler
    objs.extend(add_recessed_window_frame("WS", 2.16, 1.08, -0.04, 1.84, 0.12, 0.18, m_dark))
    objs.append(rc.create_box("Windshield", (2.18, 0.06, 1.10), (0.0, 0.02, 1.84), m_glass, bevel=0.01))
    objs.append(rc.create_box("WiperL", (0.62, 0.04, 0.035), (-0.48, -0.06, 1.38), m_dark, bevel=0.005, rot_deg=(0, 10, 0)))
    objs.append(rc.create_box("WiperR", (0.62, 0.04, 0.035), (0.48, -0.06, 1.38), m_dark, bevel=0.005, rot_deg=(0, -10, 0)))

    # Üst tabela çerçevesi + YAZISIZ düz tek renkli etiket paneli
    objs.append(rc.create_box("HeaderMask", (2.36, 0.16, 0.46), (0.0, -0.02, 2.58), m_dark, bevel=0.04))
    label_panel = rc.create_box("LabelPanel", (1.68, 0.06, 0.34), (0.0, -0.09, 2.58), m_panel, bevel=0.0)
    objs.append(label_panel)

    # Girintili far yuvaları + emissive farlar + yan aynalar + yan camlar + tekerlekler
    for side, sx in (("L", -1.0), ("R", 1.0)):
        objs.append(rc.create_box(f"HeadlightPod_{side}", (0.58, 0.12, 0.24), (sx * 0.94, -0.10, 0.98), m_dark, bevel=0.03))
        objs.append(rc.create_box(f"Headlight_{side}", (0.34, 0.06, 0.16), (sx * 0.88, -0.14, 0.98), m_headlight, bevel=0.02))
        objs.append(rc.create_box(f"Signal_{side}", (0.14, 0.06, 0.15), (sx * 1.14, -0.13, 0.98), m_signal, bevel=0.02))
        objs.append(rc.create_box(f"FogLight_{side}", (0.20, 0.06, 0.10), (sx * 0.92, -0.22, 0.58), m_headlight, bevel=0.015))

        # Yan dikiz aynaları
        objs.append(rc.create_box(f"MirrorArmTop_{side}", (0.38, 0.05, 0.05), (sx * 1.40, 0.14, 2.40), m_dark, bevel=0.01))
        objs.append(rc.create_box(f"MirrorArmBot_{side}", (0.30, 0.05, 0.05), (sx * 1.36, 0.14, 1.98), m_dark, bevel=0.01))
        objs.append(rc.create_box(f"MirrorHead_{side}", (0.14, 0.20, 0.46), (sx * 1.54, 0.08, 2.18), m_dark, bevel=0.03))

        # Yan pencere şeritleri & kapı çizgileri (yan şerit görünümlerinde net hacim!)
        objs.append(rc.create_box(f"SideWinBand_{side}", (0.08, 6.80, 1.06), (sx * 1.25, 4.45, 1.94), m_side_glass, bevel=0.02))
        for py in (2.40, 4.40, 6.40):
            objs.append(rc.create_box(f"SidePillar_{side}_{py:.1f}", (0.10, 0.14, 1.10), (sx * 1.26, py, 1.94), m_dark, bevel=0.015))
        objs.append(rc.create_box(f"SideSkirt_{side}", (0.06, 7.60, 0.14), (sx * 1.27, 4.20, 0.56), m_dark, bevel=0.015))

        # Tekerlek yuvaları & tekerlekler (ön ve arka)
        objs.extend(add_wheel_with_arch(f"WF_{side}", sx, 1.85, 0.48, 0.34, 1.27, m_tire, m_rim, m_dark))
        objs.extend(add_wheel_with_arch(f"WR_{side}", sx, 6.50, 0.48, 0.34, 1.27, m_tire, m_rim, m_dark))

    objs.append(rc.create_contact_shadow(3.30, 9.20, 4.20))
    return objs, label_panel, 9.4, 2.2, 1.65


def build_bus_ring():
    """YTÜ Kampüs İçi Ring midibüsü — daha az kutusal, eğimli burun, belirgin tekerlek/far/yan panel detayı."""
    m_white = rc.make_gradient_mat("RingWhite", (202, 212, 224), (242, 246, 250), z_min=-0.8, z_max=1.0, roughness=0.50)
    m_navy = rc.make_gradient_mat("RingNavy", (18, 50, 112), (44, 92, 174), z_min=-0.6, z_max=0.6, roughness=0.52)
    m_gold = rc.make_mat("RingGold", (236, 184, 42), roughness=0.42)
    m_dark = rc.make_mat("ChassisDark", (30, 36, 44), roughness=0.70)
    m_trim = rc.make_mat("TrimGrey", (142, 152, 166), roughness=0.48)
    m_glass = rc.make_glass_mat("WindshieldGlass", (16, 36, 60), (88, 144, 192), z_min=-0.45, z_max=0.45)
    m_side_glass = rc.make_glass_mat("SideGlass", (14, 30, 50), (62, 104, 146), z_min=-0.4, z_max=0.4)
    m_headlight = rc.make_emissive_mat("HeadlightGlow", (255, 248, 210), strength=2.0)
    m_signal = rc.make_emissive_mat("SignalGlow", (250, 148, 34), strength=1.4)
    m_tire = rc.make_mat("Tire", (26, 30, 36), roughness=0.90)
    m_rim = rc.make_mat("Rim", (196, 204, 214), roughness=0.38)
    m_panel = rc.make_flat_mat("LabelPanelFlat", (18, 30, 54))

    objs = []
    # Daha akıcı, daralan üst gövde + hafif öne çıkık eğimli burun (kutusal değil!)
    objs.append(rc.create_box("BodyUpper", (2.26, 6.20, 1.48), (0.0, 3.40, 1.92), m_white, bevel=0.22, taper_top=0.88))
    objs.append(rc.create_box("BodyLower", (2.38, 6.40, 0.88), (0.0, 3.35, 0.84), m_navy, bevel=0.14))
    # Eğimli burun kaputu & altın kampüs kuşağı
    objs.append(rc.create_box("NoseHood", (2.22, 0.68, 0.62), (0.0, 0.16, 0.94), m_navy, bevel=0.14, taper_top=0.88))
    objs.append(rc.create_box("GoldBand", (2.44, 6.50, 0.15), (0.0, 3.32, 1.24), m_gold, bevel=0.025))
    objs.append(rc.create_box("GoldNoseTrim", (2.26, 0.10, 0.08), (0.0, -0.18, 1.22), m_gold, bevel=0.015))
    # Aerodinamik kavisli tavan & ön vizör siperliği
    objs.append(rc.create_box("RoofDome", (1.84, 5.40, 0.26), (0.0, 3.55, 2.74), m_navy, bevel=0.12, taper_top=0.84))
    objs.append(rc.create_box("RoofVisor", (1.96, 0.36, 0.10), (0.0, 0.12, 2.64), m_navy, bevel=0.04))

    # Çıkıntılı sportif ön tampon + alt hava girişi + krom/altın ızgara çıtaları
    objs.append(rc.create_box("FrontBumper", (2.46, 0.46, 0.38), (0.0, -0.18, 0.54), m_dark, bevel=0.10))
    objs.append(rc.create_box("BumperLip", (2.24, 0.22, 0.12), (0.0, -0.32, 0.36), m_trim, bevel=0.03))
    objs.append(rc.create_box("GrilleBox", (1.16, 0.16, 0.34), (0.0, -0.20, 0.92), m_dark, bevel=0.04))
    for gz in (0.84, 0.92, 1.00):
        objs.append(rc.create_box(f"GrilleBar_{gz:.2f}", (1.02, 0.05, 0.035), (0.0, -0.28, gz), m_gold if gz == 0.92 else m_trim, bevel=0.008))
    objs.append(rc.create_box("PlateBlank", (0.50, 0.04, 0.12), (0.0, -0.41, 0.54), m_white, bevel=0.01))

    # Girintili ön cam çerçevesi + degradeli cam + silecekler
    objs.extend(add_recessed_window_frame("WS", 1.94, 0.88, 0.10, 1.78, 0.11, 0.18, m_dark))
    objs.append(rc.create_box("Windshield", (1.96, 0.06, 0.90), (0.0, 0.16, 1.78), m_glass, bevel=0.01))
    objs.append(rc.create_box("WiperL", (0.52, 0.035, 0.03), (-0.42, 0.06, 1.40), m_dark, bevel=0.005, rot_deg=(0, 8, 0)))
    objs.append(rc.create_box("WiperR", (0.52, 0.035, 0.03), (0.42, 0.06, 1.40), m_dark, bevel=0.005, rot_deg=(0, -8, 0)))

    # Üst tabela çerçevesi + YAZISIZ düz etiket paneli
    objs.append(rc.create_box("HeaderMask", (2.02, 0.16, 0.42), (0.0, 0.12, 2.40), m_dark, bevel=0.04))
    label_panel = rc.create_box("LabelPanel", (1.48, 0.06, 0.30), (0.0, 0.04, 2.40), m_panel, bevel=0.0)
    objs.append(label_panel)

    for side, sx in (("L", -1.0), ("R", 1.0)):
        # Belirgin girintili yuvarlak far yuvaları + sis lambası
        objs.append(rc.create_box(f"LightPod_{side}", (0.50, 0.14, 0.30), (sx * 0.86, -0.18, 0.92), m_dark, bevel=0.05))
        objs.append(rc.create_cylinder(f"RoundLight_{side}", 0.13, 0.13, 0.08, (sx * 0.78, -0.24, 0.92), (90, 0, 0), m_headlight, 14))
        objs.append(rc.create_cylinder(f"Signal_{side}", 0.075, 0.075, 0.08, (sx * 1.02, -0.22, 0.92), (90, 0, 0), m_signal, 10))
        objs.append(rc.create_cylinder(f"Fog_{side}", 0.075, 0.075, 0.06, (sx * 0.90, -0.39, 0.54), (90, 0, 0), m_headlight, 10))

        # Yan aynalar
        objs.append(rc.create_box(f"MirrorArm_{side}", (0.32, 0.05, 0.05), (sx * 1.24, 0.24, 1.94), m_dark, bevel=0.01))
        objs.append(rc.create_box(f"MirrorHead_{side}", (0.14, 0.18, 0.36), (sx * 1.40, 0.18, 2.00), m_navy, bevel=0.035))

        # Yan cam şeritleri + kapı çerçevesi + yan koruma çıtası
        objs.append(rc.create_box(f"SideWin_{side}", (0.08, 5.10, 0.86), (sx * 1.12, 3.65, 1.90), m_side_glass, bevel=0.02))
        objs.append(rc.create_box(f"SideDoor_{side}", (0.08, 0.92, 1.84), (sx * 1.18, 1.25, 1.38), m_dark, bevel=0.02))
        objs.append(rc.create_box(f"SideDoorGlass_{side}", (0.09, 0.74, 0.88), (sx * 1.19, 1.25, 1.82), m_side_glass, bevel=0.015))
        for py in (2.40, 3.80, 5.20):
            objs.append(rc.create_box(f"SidePillar_{side}_{py:.1f}", (0.10, 0.12, 0.90), (sx * 1.13, py, 1.90), m_dark, bevel=0.015))
        objs.append(rc.create_box(f"SideTrim_{side}", (0.08, 5.80, 0.12), (sx * 1.21, 3.40, 0.64), m_trim, bevel=0.02))

        # Daha belirgin tekerlekler ve çıkıntılı çamurluk kemerleri
        objs.extend(add_wheel_with_arch(f"WF_{side}", sx, 1.55, 0.46, 0.34, 1.22, m_tire, m_rim, m_dark))
        objs.extend(add_wheel_with_arch(f"WR_{side}", sx, 5.10, 0.46, 0.34, 1.22, m_tire, m_rim, m_dark))

    objs.append(rc.create_contact_shadow(3.10, 7.40, 3.30))
    return objs, label_panel, 8.7, 1.8, 1.48


def build_metro_m1a():
    """İstanbul M1A metro treni — tam uzunluk (9.2m), geniş & alçak raylı gövde, M1A kırmızı şerit."""
    m_silver = rc.make_gradient_mat("MetroSilver", (156, 166, 180), (218, 224, 232), z_min=-1.1, z_max=1.1, roughness=0.42, metallic=0.18)
    m_silver_d = rc.make_mat("MetroSilverDark", (142, 152, 166), roughness=0.50)
    m_red = rc.make_gradient_mat("M1A_Red", (166, 28, 38), (216, 46, 56), z_min=-0.2, z_max=0.2, roughness=0.45)
    m_dark = rc.make_mat("MetroDark", (30, 34, 42), roughness=0.70)
    m_glass = rc.make_glass_mat("CabGlass", (16, 30, 48), (74, 118, 158), z_min=-0.45, z_max=0.45)
    m_side_glass = rc.make_glass_mat("SideGlass", (14, 26, 42), (54, 88, 122), z_min=-0.45, z_max=0.45)
    m_light = rc.make_emissive_mat("TrainHeadlight", (255, 248, 214), strength=2.0)
    m_marker = rc.make_emissive_mat("RedMarker", (242, 46, 46), strength=1.6)
    m_panel = rc.make_flat_mat("LabelPanelFlat", (18, 22, 30))

    objs = []
    # Tam uzunlukta (9.2m) geniş & alçak metro gövdesi
    objs.append(rc.create_box("MetroBody", (3.06, 9.20, 2.18), (0.0, 4.60, 1.48), m_silver, bevel=0.16))
    objs.append(rc.create_box("MetroRoof", (2.78, 8.90, 0.22), (0.0, 4.62, 2.60), m_silver_d, bevel=0.10))
    objs.append(rc.create_box("RoofEquipFront", (1.92, 2.20, 0.18), (0.0, 2.50, 2.74), m_dark, bevel=0.04))
    objs.append(rc.create_box("RoofEquipRear", (1.92, 2.40, 0.18), (0.0, 6.20, 2.74), m_dark, bevel=0.04))

    # M1A ikonik kırmızı ön + yan şerit ve burun çıkıntısı
    objs.append(rc.create_box("M1A_RedBand", (3.12, 9.26, 0.28), (0.0, 4.60, 1.04), m_red, bevel=0.03))
    objs.append(rc.create_box("M1A_NoseShelf", (2.88, 0.28, 0.30), (0.0, -0.06, 0.72), m_red, bevel=0.05))

    # Gerçek girintili kabin camı çerçevesi + bölünmüş cam + orta direk
    objs.extend(add_recessed_window_frame("Cab", 2.68, 0.84, -0.02, 1.74, 0.12, 0.18, m_dark))
    objs.append(rc.create_box("CabCenterPillar", (0.14, 0.16, 0.88), (0.0, -0.02, 1.74), m_dark, bevel=0.02))
    objs.append(rc.create_box("CabGlass", (2.68, 0.06, 0.86), (0.0, 0.04, 1.74), m_glass, bevel=0.01))
    objs.append(rc.create_box("WiperL", (0.54, 0.04, 0.03), (-0.68, -0.05, 1.38), m_dark, bevel=0.005, rot_deg=(0, 12, 0)))

    # Üst hedef paneli çerçevesi + YAZISIZ düz etiket paneli
    objs.append(rc.create_box("HeaderMask", (2.84, 0.16, 0.42), (0.0, -0.02, 2.34), m_dark, bevel=0.04))
    label_panel = rc.create_box("LabelPanel", (1.88, 0.06, 0.30), (0.0, -0.09, 2.34), m_panel, bevel=0.0)
    objs.append(label_panel)

    # Alt şasi, eteklik (cowcatcher) ve merkezi 3D tren kuplörü
    objs.append(rc.create_box("Underframe", (2.86, 8.60, 0.34), (0.0, 4.50, 0.26), m_dark, bevel=0.04))
    objs.append(rc.create_box("Cowcatcher", (2.78, 0.34, 0.28), (0.0, -0.10, 0.24), m_dark, bevel=0.05))
    objs.append(rc.create_cylinder("CouplerShaft", 0.10, 0.10, 0.36, (0.0, -0.26, 0.44), (90, 0, 0), m_silver_d, 10))
    objs.append(rc.create_box("CouplerHead", (0.36, 0.20, 0.24), (0.0, -0.40, 0.44), m_dark, bevel=0.04))

    for side, sx in (("L", -1.0), ("R", 1.0)):
        # Girintili far yuvaları + emissive far + kırmızı konum lambaları
        objs.append(rc.create_box(f"LightPod_{side}", (0.50, 0.12, 0.24), (sx * 1.04, -0.18, 0.72), m_dark, bevel=0.03))
        objs.append(rc.create_cylinder(f"Headlight_{side}", 0.085, 0.085, 0.08, (sx * 0.94, -0.22, 0.72), (90, 0, 0), m_light, 12))
        objs.append(rc.create_cylinder(f"Marker_{side}", 0.065, 0.065, 0.08, (sx * 1.16, -0.22, 0.72), (90, 0, 0), m_marker, 10))
        objs.append(rc.create_box(f"TopMarker_{side}", (0.14, 0.06, 0.08), (sx * 1.24, -0.09, 2.34), m_marker, bevel=0.01))

        # Yan cam & metro sürgülü kapı çizgileri (yan şerit görünümlerinde net hacim!)
        objs.append(rc.create_box(f"SideWin_{side}", (0.08, 7.60, 0.92), (sx * 1.51, 4.75, 1.76), m_side_glass, bevel=0.02))
        for py in (2.30, 4.60, 6.90):
            objs.append(rc.create_box(f"SideDoorFrame_{side}_{py:.1f}", (0.10, 0.16, 1.96), (sx * 1.52, py, 1.44), m_dark, bevel=0.015))
        # Bogie & ray tekerlek blokları
        objs.append(rc.create_box(f"BogieFront_{side}", (0.28, 2.10, 0.26), (sx * 1.04, 2.10, 0.13), m_dark, bevel=0.03))
        objs.append(rc.create_box(f"BogieRear_{side}", (0.28, 2.10, 0.26), (sx * 1.04, 7.10, 0.13), m_dark, bevel=0.03))

    objs.append(rc.create_contact_shadow(3.70, 9.80, 4.60))
    return objs, label_panel, 9.8, 2.1, 1.46


VEHICLE_BUILDERS = {
    "veh_bus_41at": build_bus_41at,
    "veh_bus_ring": build_bus_ring,
    "veh_metro_m1a": build_metro_m1a,
}

# Sol şeritteki araç kameranın solundadır -> iç (ekranda sağ) yan yüzü görünür (-yaw)
# Sağ şeritteki araç kameranın sağındadır -> iç (ekranda sol) yan yüzü görünür (+yaw)
LANE_VIEWS = [
    ("front", 0.0),
    ("front_left", -rc.VEHICLE_CAMERA["lane_yaw_deg"]),
    ("front_right", rc.VEHICLE_CAMERA["lane_yaw_deg"]),
]


def render_vehicle_views(base_key: str) -> dict[str, Any]:
    rc.clear_scene()
    rc.setup_vehicle_render(512, 512)
    rc.setup_vehicle_lights()

    objs, label_panel, cam_dist, pivot_y, target_z = VEHICLE_BUILDERS[base_key]()

    # Tüm araç parçalarını ön üçte birlik merkez etrafında döndürmek için pivot empty'ye bağla
    pivot = bpy.data.objects.new("VehiclePivot", None)
    bpy.context.collection.objects.link(pivot)
    pivot.location = (0.0, pivot_y, 0.0)
    bpy.context.view_layer.update()

    for o in objs:
        world_m = o.matrix_world.copy()
        o.parent = pivot
        o.matrix_parent_inverse = pivot.matrix_world.inverted()
        o.matrix_world = world_m

    bpy.context.view_layer.update()
    tris = rc.count_scene_triangles()
    print(f"[{base_key}] Triangle count: {tris} (target: 500-3000)")
    if not (500 <= tris <= 3000):
        raise RuntimeError(f"{base_key} triangle count {tris} outside 500-3000!")

    results: dict[str, Any] = {}
    for suffix, yaw_deg in LANE_VIEWS:
        key = f"{base_key}_{suffix}"
        pivot.rotation_euler = (0.0, 0.0, math.radians(yaw_deg))
        # Yan şerit görünümlerinde araç hafif genişlediği için kamerayı %8 geri çek
        dist = cam_dist * (1.08 if abs(yaw_deg) > 0.1 else 1.0)
        cam_obj = rc.create_vehicle_persp_camera(
            f"Cam_{suffix}",
            dist=dist,
            target_y=pivot_y,
            target_z=target_z,
            fov_deg=rc.VEHICLE_CAMERA["fov_deg"],
            elev_deg=rc.VEHICLE_CAMERA["elev_deg"],
        )
        bpy.context.view_layer.update()

        slot = compute_label_slot_quad(bpy.context.scene, cam_obj, label_panel)
        out_png = BUILD_DIR / f"{key}.png"
        bpy.context.scene.render.filepath = str(out_png)
        bpy.ops.render.render(write_still=True)
        print(f"[RENDERED] {key} (yaw={yaw_deg:+.0f}deg) | label_slot={slot['x']},{slot['y']},{slot['w']}x{slot['h']}")
        results[key] = {
            "triangles": tris,
            "yaw_deg": yaw_deg,
            "label_slot": slot,
        }
        bpy.data.objects.remove(cam_obj, do_unlink=True)

    return results


def parse_args() -> list[str]:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--vehicles",
        nargs="+",
        default=list(VEHICLE_BUILDERS.keys()),
        choices=list(VEHICLE_BUILDERS.keys()),
    )
    return parser.parse_args(argv).vehicles


def main() -> None:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    meta_path = BUILD_DIR / "vehicles_meta.json"
    meta: dict[str, Any] = json.loads(meta_path.read_text(encoding="utf-8")) if meta_path.exists() else {}
    for base_key in parse_args():
        meta.update(render_vehicle_views(base_key))
    meta_path.write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
    print(f"[META] Wrote {meta_path} ({len(meta)} vehicle views)")


if __name__ == "__main__":
    main()
