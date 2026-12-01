"""
Davutpaşa Run — Faz 4: Tüm Araçlar (41AT, Ring, M1A Metro) Blender 5.3 Betiği
-----------------------------------------------------------------------------
Paylaşılan kamera/ışık ayarlarını `tools/render_config.py` dosyasından okur.
Her araç 500-3000 üçgen aralığında low-poly modellenir, 512x512 şeffaf PNG olarak
tools/_build/phase4/vehicles/ altına render edilir ve YAZISIZ düz etiket panelinin
kamera projeksiyonundan hesaplanan `label_slot` (x, y, w, h) piksel koordinatları
`vehicles_meta.json` dosyasına yazılır.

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

import bmesh
import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render_config as rc

BUILD_DIR = rc.ROOT / "tools" / "_build" / "phase4" / "vehicles"


def add_wheel(
    name: str,
    loc: tuple[float, float, float],
    radius: float,
    width: float,
    m_tire,
    m_rim,
) -> None:
    rc.create_cylinder(name, radius, radius, width, loc, (0, 90, 0), m_tire, segments=16)
    rc.create_cylinder(
        name + "_rim", radius * 0.56, radius * 0.56, width + 0.02, loc, (0, 90, 0), m_rim, segments=12
    )


def compute_label_slot_px(scene, cam_obj, label_panel) -> dict[str, int]:
    w = scene.render.resolution_x
    h = scene.render.resolution_y
    xs: list[float] = []
    ys: list[float] = []
    for corner in label_panel.bound_box:
        wc = label_panel.matrix_world @ Vector(corner)
        if corner[1] <= 0.0:
            co_2d = world_to_camera_view(scene, cam_obj, wc)
            xs.append(co_2d.x * w)
            ys.append((1.0 - co_2d.y) * h)
    x0, y0 = int(round(min(xs))), int(round(min(ys)))
    x1, y1 = int(round(max(xs))), int(round(max(ys)))
    return {"x": x0, "y": y0, "w": x1 - x0, "h": y1 - y0}


def build_bus_41at():
    """İETT 41AT şehir otobüsü (gerçek İETT / ÖHO sarı kurumsal renk düzeni)."""
    m_yellow = rc.make_mat("IETT_Yellow", (238, 190, 38), roughness=0.55)
    m_yellow_d = rc.make_mat("IETT_YellowDark", (206, 158, 26), roughness=0.62)
    m_roof = rc.make_mat("RoofWhite", (236, 238, 242), roughness=0.68)
    m_dark = rc.make_mat("ChassisDark", (42, 48, 56), roughness=0.72)
    m_bumper = rc.make_mat("BumperGrey", (58, 64, 74), roughness=0.75)
    m_glass = rc.make_mat("Windshield", (46, 74, 102), roughness=0.22)
    m_glass_hi = rc.make_mat("GlassHi", (98, 138, 174), roughness=0.18)
    m_light = rc.make_mat("Headlight", (254, 246, 200), roughness=0.20)
    m_signal = rc.make_mat("TurnSignal", (242, 136, 36), roughness=0.30)
    m_tire = rc.make_mat("Tire", (34, 38, 44), roughness=0.88)
    m_rim = rc.make_mat("Rim", (176, 184, 194), roughness=0.45)
    m_panel = rc.make_flat_mat("LabelPanelFlat", (24, 30, 40))

    rc.create_box("BodyMain", (2.54, 3.60, 2.52), (0.0, 1.80, 1.68), m_yellow, bevel=0.10)
    rc.create_box("RoofCap", (2.42, 3.45, 0.24), (0.0, 1.82, 2.98), m_roof, bevel=0.08)
    rc.create_box("RoofAC", (1.64, 1.60, 0.24), (0.0, 1.75, 3.16), m_roof, bevel=0.06)
    rc.create_box("RoofACVent", (1.36, 0.24, 0.12), (0.0, 0.96, 3.16), m_dark, bevel=0.02)

    rc.create_box("FrontBumper", (2.58, 0.36, 0.42), (0.0, 0.08, 0.62), m_bumper, bevel=0.06)
    rc.create_box("FrontLowerSkirt", (2.36, 0.20, 0.20), (0.0, 0.04, 0.42), m_dark, bevel=0.03)
    for gz in (0.56, 0.66, 0.76):
        rc.create_box(f"Grille_{gz:.2f}", (0.96, 0.06, 0.045), (0.0, -0.09, gz), m_dark, bevel=0.01)

    rc.create_box("FrontMask", (2.38, 0.12, 1.56), (0.0, 0.02, 2.02), m_dark, bevel=0.04)
    rc.create_box("Windshield", (2.22, 0.10, 1.04), (0.0, -0.01, 1.82), m_glass, bevel=0.02)
    rc.create_box("GlassGlare", (0.42, 0.02, 0.92), (-0.64, -0.065, 1.82), m_glass_hi, bevel=0.0, rot_deg=(0, 16, 0))
    rc.create_box("WiperL", (0.58, 0.04, 0.035), (-0.48, -0.07, 1.38), m_dark, bevel=0.005, rot_deg=(0, 10, 0))
    rc.create_box("WiperR", (0.58, 0.04, 0.035), (0.48, -0.07, 1.38), m_dark, bevel=0.005, rot_deg=(0, -10, 0))

    label_panel = rc.create_box("LabelPanel", (1.66, 0.06, 0.34), (0.0, -0.04, 2.56), m_panel, bevel=0.0)

    rc.create_box("FrontNoseBand", (2.48, 0.14, 0.42), (0.0, 0.01, 1.04), m_yellow, bevel=0.04)
    rc.create_box("FrontAccentStripe", (2.56, 0.10, 0.12), (0.0, 0.01, 0.88), m_yellow_d, bevel=0.02)
    rc.create_box("PlateBlank", (0.52, 0.04, 0.13), (0.0, -0.10, 0.62), m_roof, bevel=0.01)

    for side, sx in (("L", -1.0), ("R", 1.0)):
        rc.create_box(f"Headlight_{side}", (0.36, 0.08, 0.18), (sx * 0.92, -0.06, 0.96), m_light, bevel=0.02)
        rc.create_box(f"Signal_{side}", (0.14, 0.08, 0.16), (sx * 1.15, -0.05, 0.96), m_signal, bevel=0.02)
        rc.create_box(f"FogLight_{side}", (0.18, 0.06, 0.10), (sx * 0.94, -0.10, 0.56), m_light, bevel=0.015)
        rc.create_box(f"MirrorArmTop_{side}", (0.34, 0.05, 0.05), (sx * 1.38, 0.12, 2.38), m_dark, bevel=0.01)
        rc.create_box(f"MirrorArmBot_{side}", (0.28, 0.05, 0.05), (sx * 1.35, 0.12, 1.98), m_dark, bevel=0.01)
        rc.create_box(f"MirrorHead_{side}", (0.14, 0.18, 0.44), (sx * 1.50, 0.08, 2.16), m_dark, bevel=0.025)
        rc.create_box(f"SideWindows_{side}", (0.06, 2.80, 0.96), (sx * 1.26, 2.00, 1.92), m_glass, bevel=0.01)
        add_wheel(f"WheelFront_{side}", (sx * 1.14, 1.05, 0.46), 0.46, 0.30, m_tire, m_rim)
        add_wheel(f"WheelRear_{side}", (sx * 1.14, 2.90, 0.46), 0.46, 0.30, m_tire, m_rim)

    return label_panel, rc.ORTHO_SCALES["bus_41at"], 0.25


def build_bus_ring():
    """YTÜ Kampüs İçi Ring otobüsü (beyaz + YTÜ lacivert-altın şerit, daha kompakt midibüs formu)."""
    m_white = rc.make_mat("RingWhite", (236, 240, 246), roughness=0.55)
    m_navy = rc.make_mat("RingNavy", (30, 68, 138), roughness=0.58)
    m_gold = rc.make_mat("RingGold", (218, 174, 52), roughness=0.50)
    m_dark = rc.make_mat("ChassisDark", (38, 44, 54), roughness=0.72)
    m_glass = rc.make_mat("Windshield", (44, 78, 112), roughness=0.22)
    m_glass_hi = rc.make_mat("GlassHi", (108, 152, 188), roughness=0.18)
    m_light = rc.make_mat("Headlight", (254, 248, 210), roughness=0.20)
    m_signal = rc.make_mat("TurnSignal", (242, 146, 42), roughness=0.30)
    m_tire = rc.make_mat("Tire", (34, 38, 44), roughness=0.88)
    m_rim = rc.make_mat("Rim", (190, 198, 208), roughness=0.45)
    m_panel = rc.make_flat_mat("LabelPanelFlat", (20, 32, 56))

    # Daha kompakt ve yuvarlatılmış kampüs ring gövdesi (41AT'den net ayrışır)
    rc.create_box("BodyUpper", (2.30, 3.20, 1.56), (0.0, 1.65, 1.94), m_white, bevel=0.14, taper_top=0.92)
    rc.create_box("BodyLower", (2.36, 3.30, 0.88), (0.0, 1.65, 0.86), m_navy, bevel=0.10)
    # Altın kampüs kuşağı
    rc.create_box("GoldBand", (2.40, 3.34, 0.14), (0.0, 1.65, 1.24), m_gold, bevel=0.02)
    # Kompakt kavisli tavan (kutu klima yok, ince mavi tavan şeridi var)
    rc.create_box("RoofStreamline", (1.96, 2.80, 0.22), (0.0, 1.75, 2.74), m_navy, bevel=0.08)

    # Ön tampon & yuvarlatılmış burun ızgarası
    rc.create_box("FrontBumper", (2.38, 0.34, 0.36), (0.0, 0.04, 0.56), m_dark, bevel=0.07)
    rc.create_box("GrilleFrame", (1.10, 0.08, 0.30), (0.0, -0.05, 0.94), m_dark, bevel=0.03)
    rc.create_box("GrilleTrim", (0.98, 0.05, 0.05), (0.0, -0.09, 0.98), m_gold, bevel=0.01)
    rc.create_box("PlateBlank", (0.48, 0.04, 0.12), (0.0, -0.12, 0.56), m_white, bevel=0.01)

    # Ön cam & boş etiket paneli
    rc.create_box("WindshieldFrame", (2.10, 0.12, 1.18), (0.0, 0.04, 1.88), m_dark, bevel=0.05)
    rc.create_box("Windshield", (1.96, 0.10, 0.86), (0.0, 0.01, 1.76), m_glass, bevel=0.02)
    rc.create_box("GlassGlare", (0.36, 0.02, 0.78), (-0.54, -0.045, 1.76), m_glass_hi, bevel=0.0, rot_deg=(0, 18, 0))
    rc.create_box("WiperL", (0.50, 0.035, 0.03), (-0.42, -0.05, 1.38), m_dark, bevel=0.005, rot_deg=(0, 8, 0))
    rc.create_box("WiperR", (0.50, 0.035, 0.03), (0.42, -0.05, 1.38), m_dark, bevel=0.005, rot_deg=(0, -8, 0))

    label_panel = rc.create_box("LabelPanel", (1.50, 0.06, 0.30), (0.0, -0.02, 2.38), m_panel, bevel=0.0)

    # Yuvarlak/çift farlar ve kompakt aynalar
    for side, sx in (("L", -1.0), ("R", 1.0)):
        rc.create_cylinder(f"RoundLight_{side}", 0.13, 0.13, 0.08, (sx * 0.84, -0.06, 0.92), (90, 0, 0), m_light, 12)
        rc.create_cylinder(f"Signal_{side}", 0.075, 0.075, 0.08, (sx * 1.05, -0.04, 0.92), (90, 0, 0), m_signal, 10)
        rc.create_box(f"MirrorArm_{side}", (0.26, 0.045, 0.045), (sx * 1.24, 0.16, 1.92), m_dark, bevel=0.01)
        rc.create_box(f"MirrorHead_{side}", (0.12, 0.14, 0.32), (sx * 1.36, 0.12, 1.98), m_navy, bevel=0.025)
        rc.create_box(f"SideWin_{side}", (0.05, 2.40, 0.78), (sx * 1.15, 1.80, 1.88), m_glass, bevel=0.01)
        add_wheel(f"WheelFront_{side}", (sx * 1.04, 0.95, 0.40), 0.40, 0.26, m_tire, m_rim)
        add_wheel(f"WheelRear_{side}", (sx * 1.04, 2.65, 0.40), 0.40, 0.26, m_tire, m_rim)

    return label_panel, rc.ORTHO_SCALES["bus_ring"], 0.20


def build_metro_m1a():
    """İstanbul M1A metro treni ön yüzü: daha geniş ve alçak, gümüş-gri + M1A kırmızı şerit, kuplörlü."""
    m_silver = rc.make_mat("MetroSilver", (206, 214, 224), roughness=0.45)
    m_silver_d = rc.make_mat("MetroSilverDark", (162, 172, 186), roughness=0.52)
    m_red = rc.make_mat("M1A_Red", (204, 42, 52), roughness=0.48)
    m_dark = rc.make_mat("MetroDark", (36, 40, 48), roughness=0.70)
    m_glass = rc.make_mat("CabGlass", (38, 62, 88), roughness=0.20)
    m_glass_hi = rc.make_mat("GlassHi", (96, 134, 168), roughness=0.16)
    m_light = rc.make_mat("TrainHeadlight", (254, 248, 214), roughness=0.18)
    m_marker = rc.make_mat("RedMarker", (236, 54, 54), roughness=0.25)
    m_panel = rc.make_flat_mat("LabelPanelFlat", (20, 24, 32))

    # Daha geniş (3.08m) ve alçak (2.56m) raylı araç gövdesi
    rc.create_box("MetroBody", (3.08, 3.60, 2.16), (0.0, 1.80, 1.46), m_silver, bevel=0.14)
    rc.create_box("MetroRoof", (2.82, 3.40, 0.22), (0.0, 1.82, 2.58), m_silver_d, bevel=0.08)
    # Tavan pantograf/ekipman kaidesi
    rc.create_box("RoofEquip", (1.90, 1.40, 0.16), (0.0, 1.75, 2.72), m_dark, bevel=0.03)

    # M1A ikonik kırmızı ön ve yan şerit
    rc.create_box("M1A_RedBand", (3.14, 3.64, 0.28), (0.0, 1.80, 1.06), m_red, bevel=0.03)
    rc.create_box("M1A_RedNose", (2.86, 0.16, 0.24), (0.0, -0.02, 0.72), m_red, bevel=0.03)

    # Geniş karanlık kabin maskesi & bölünmüş panoramik tren ön camı
    rc.create_box("CabMask", (2.88, 0.14, 1.30), (0.0, 0.02, 1.86), m_dark, bevel=0.05)
    rc.create_box("CabGlassL", (1.24, 0.10, 0.80), (-0.68, -0.02, 1.74), m_glass, bevel=0.02)
    rc.create_box("CabGlassR", (1.24, 0.10, 0.80), (0.68, -0.02, 1.74), m_glass, bevel=0.02)
    rc.create_box("GlassGlareL", (0.28, 0.02, 0.72), (-0.94, -0.075, 1.74), m_glass_hi, bevel=0.0, rot_deg=(0, 16, 0))
    rc.create_box("GlassGlareR", (0.28, 0.02, 0.72), (0.42, -0.075, 1.74), m_glass_hi, bevel=0.0, rot_deg=(0, 16, 0))

    # YAZISIZ düz tek renkli hat/hedef paneli
    label_panel = rc.create_box("LabelPanel", (1.88, 0.06, 0.30), (0.0, -0.04, 2.34), m_panel, bevel=0.0)

    # Alt şasi / bogie eteği & merkezi tren kuplörü (Z=0 zemin teması)
    rc.create_box("Underframe", (2.94, 3.20, 0.34), (0.0, 1.65, 0.28), m_dark, bevel=0.04)
    rc.create_box("Cowcatcher", (2.76, 0.26, 0.26), (0.0, -0.06, 0.26), m_dark, bevel=0.04)
    rc.create_cylinder("CouplerShaft", 0.10, 0.10, 0.30, (0.0, -0.18, 0.44), (90, 0, 0), m_silver_d, 10)
    rc.create_box("CouplerHead", (0.34, 0.18, 0.22), (0.0, -0.30, 0.44), m_dark, bevel=0.03)

    # Tren ön farları & üst kırmızı konum lambaları
    for side, sx in (("L", -1.0), ("R", 1.0)):
        rc.create_box(f"LightPod_{side}", (0.46, 0.10, 0.22), (sx * 1.06, -0.06, 0.74), m_dark, bevel=0.02)
        rc.create_cylinder(f"Headlight_{side}", 0.085, 0.085, 0.08, (sx * 0.96, -0.10, 0.74), (90, 0, 0), m_light, 12)
        rc.create_cylinder(f"Marker_{side}", 0.065, 0.065, 0.08, (sx * 1.18, -0.10, 0.74), (90, 0, 0), m_marker, 10)
        rc.create_box(f"TopMarker_{side}", (0.14, 0.06, 0.08), (sx * 1.24, -0.05, 2.34), m_marker, bevel=0.01)
        # Yan kapı/cam izi
        rc.create_box(f"SideGlass_{side}", (0.06, 2.80, 0.86), (sx * 1.54, 1.90, 1.76), m_glass, bevel=0.01)
        # Ray tekerlek blokları (Z=0 temas)
        rc.create_box(f"BogieRail_{side}", (0.28, 2.80, 0.22), (sx * 0.92, 1.60, 0.11), m_dark, bevel=0.02)

    return label_panel, rc.ORTHO_SCALES["metro_m1a"], 0.14


VEHICLE_BUILDERS = {
    "veh_bus_41at_front": build_bus_41at,
    "veh_bus_ring_front": build_bus_ring,
    "veh_metro_m1a_front": build_metro_m1a,
}


def render_vehicle(key: str) -> dict[str, Any]:
    rc.clear_scene()
    rc.setup_render(512, 512)
    rc.setup_lights()

    label_panel, ortho_scale, z_bias = VEHICLE_BUILDERS[key]()
    visible_h = ortho_scale
    target_z = (visible_h * 0.5) - (visible_h * 0.02) + z_bias
    cam_obj = rc.create_ortho_camera(
        "VehCam",
        ortho_scale=ortho_scale,
        elev_deg=rc.CAMERA_ELEVATION_DEG,
        dist=14.0,
        target_z=target_z,
        from_front=False,
    )
    bpy.context.view_layer.update()

    tris = rc.count_scene_triangles()
    print(f"[{key}] Triangle count: {tris} (target: 500-3000)")
    if not (500 <= tris <= 3000):
        raise RuntimeError(f"{key} triangle count {tris} outside 500-3000!")

    slot = compute_label_slot_px(bpy.context.scene, cam_obj, label_panel)
    print(f"[{key}] label_slot (px): {slot}")

    out_png = BUILD_DIR / f"{key}.png"
    bpy.context.scene.render.filepath = str(out_png)
    bpy.ops.render.render(write_still=True)
    return {"triangles": tris, "label_slot": slot}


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
    for key in parse_args():
        meta[key] = render_vehicle(key)
    meta_path.write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
    print(f"[META] Wrote {meta_path}")


if __name__ == "__main__":
    main()
