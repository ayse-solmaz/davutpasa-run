"""
Davutpaşa Run — Faz 4 Pilot: veh_bus_41at_front Blender 5.3 Üretim Betiği
-------------------------------------------------------------------------
İETT 41AT şehir otobüsü için 500-3000 üçgen aralığında low-poly 3D model kurar,
18° sabit önden kamera + sol-üst yumuşak ışıkla 512x512 şeffaf PNG olarak
tools/_build/pilot/vehicles/veh_bus_41at_front.png dosyasına render eder.

Ön cam üstündeki düz, tek renkli, YAZISIZ etiket panelinin kamera projeksiyonundan
hesaplanan piksel koordinatlarını (label_slot: x, y, w, h) JSON olarak kaydeder.

Kullanım:
    "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --python tools/blender_veh_bus_41at.py
"""

from __future__ import annotations

import json
import math
from pathlib import Path

import bmesh
import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

ROOT = Path(__file__).resolve().parent.parent
BUILD_DIR = ROOT / "tools" / "_build" / "pilot" / "vehicles"


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def setup_render(width: int = 512, height: int = 512) -> None:
    scene = bpy.context.scene
    for engine in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
        try:
            scene.render.engine = engine
            break
        except Exception:
            continue

    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.compression = 15

    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.0

    world = bpy.data.worlds.new("World")
    scene.world = world
    if world.node_tree:
        bg = world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs[0].default_value = (0.85, 0.88, 0.94, 1.0)
            bg.inputs[1].default_value = 0.75


def setup_lights() -> None:
    sun_data = bpy.data.lights.new(name="KeySun", type="SUN")
    sun_data.energy = 2.6
    sun_data.angle = math.radians(12.0)
    sun_obj = bpy.data.objects.new(name="KeySun", object_data=sun_data)
    bpy.context.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = (math.radians(42), math.radians(-18), math.radians(-35))

    fill_data = bpy.data.lights.new(name="FillSun", type="SUN")
    fill_data.energy = 0.85
    fill_obj = bpy.data.objects.new(name="FillSun", object_data=fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.rotation_euler = (math.radians(55), math.radians(20), math.radians(140))


def srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def make_mat(name: str, rgb: tuple[int, int, int], roughness: float = 0.65) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        r, g, b = (srgb_to_linear(v / 255.0) for v in rgb)
        bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.32
    return mat


def make_flat_mat(name: str, rgb: tuple[int, int, int]) -> bpy.types.Material:
    """Etiket paneli için düz, gölgesiz, tek renkli (emissive/unlit) materyal."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    em = nodes.new("ShaderNodeEmission")
    r, g, b = (srgb_to_linear(v / 255.0) for v in rgb)
    em.inputs["Color"].default_value = (r, g, b, 1.0)
    em.inputs["Strength"].default_value = 1.0
    links.new(em.outputs["Emission"], out.inputs["Surface"])
    return mat


def add_box(
    name: str,
    size: tuple[float, float, float],
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    bevel: float = 0.03,
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    sx, sy, sz = size
    for v in bm.verts:
        v.co.x *= sx
        v.co.y *= sy
        v.co.z *= sz
    if bevel > 0:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=bevel,
            segments=1,
            affect="EDGES",
            clamp_overlap=True,
        )
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = False
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    obj.data.materials.append(mat)
    return obj


def add_wheel(
    name: str,
    loc: tuple[float, float, float],
    radius: float,
    width: float,
    m_tire: bpy.types.Material,
    m_rim: bpy.types.Material,
) -> None:
    # Lastik
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=16,
        radius1=radius,
        radius2=radius,
        depth=width,
    )
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = False
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = (0.0, math.radians(90.0), 0.0)
    obj.data.materials.append(m_tire)

    # Jant
    rmesh = bpy.data.meshes.new(name + "_rim")
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=12,
        radius1=radius * 0.56,
        radius2=radius * 0.56,
        depth=width + 0.02,
    )
    bm.to_mesh(rmesh)
    bm.free()
    robj = bpy.data.objects.new(name + "_rim", rmesh)
    bpy.context.collection.objects.link(robj)
    robj.location = loc
    robj.rotation_euler = (0.0, math.radians(90.0), 0.0)
    robj.data.materials.append(m_rim)


def build_bus_41at() -> bpy.types.Object:
    """
    Otobüs -Y yönüne (kameraya) bakar; Z=0 zemin düzlemidir.
    Boyutlar (m): genişlik ~2.55, yükseklik ~3.10, uzunluk ~7.20
    """
    m_yellow = make_mat("IETT_Yellow", (238, 190, 38), roughness=0.55)
    m_yellow_dark = make_mat("IETT_YellowDark", (206, 158, 26), roughness=0.62)
    m_roof = make_mat("RoofWhite", (236, 238, 242), roughness=0.68)
    m_dark = make_mat("ChassisDark", (42, 48, 56), roughness=0.72)
    m_bumper = make_mat("BumperGrey", (58, 64, 74), roughness=0.75)
    m_glass = make_mat("Windshield", (46, 74, 102), roughness=0.22)
    m_glass_hi = make_mat("GlassHighlight", (98, 138, 174), roughness=0.18)
    m_headlight = make_mat("Headlight", (254, 246, 200), roughness=0.20)
    m_signal = make_mat("TurnSignal", (242, 136, 36), roughness=0.30)
    m_tire = make_mat("Tire", (34, 38, 44), roughness=0.88)
    m_rim = make_mat("Rim", (176, 184, 194), roughness=0.45)
    m_panel_flat = make_flat_mat("LabelPanelFlat", (24, 30, 40))

    # Ana gövde (alt sarı blok + üst tavan bloğu — 18° önden görünümde tavanı temiz kadrajlamak için 3.6m derinlik)
    add_box("BodyMain", (2.54, 3.60, 2.52), (0.0, 1.80, 1.68), m_yellow, bevel=0.10)
    add_box("RoofCap", (2.42, 3.45, 0.24), (0.0, 1.82, 2.98), m_roof, bevel=0.08)
    # Tavan klima ünitesi (otobüs silüetini anında belirginleştirir)
    add_box("RoofAC", (1.64, 1.60, 0.24), (0.0, 1.75, 3.16), m_roof, bevel=0.06)
    add_box("RoofACVent", (1.36, 0.24, 0.12), (0.0, 0.96, 3.16), m_dark, bevel=0.02)

    # Ön tampon & alt etek
    add_box("FrontBumper", (2.58, 0.36, 0.42), (0.0, 0.08, 0.62), m_bumper, bevel=0.06)
    add_box("FrontLowerSkirt", (2.36, 0.20, 0.20), (0.0, 0.04, 0.42), m_dark, bevel=0.03)
    # Ön ızgara çizgileri
    for gz in (0.56, 0.66, 0.76):
        add_box(f"Grille_{gz:.2f}", (0.96, 0.06, 0.045), (0.0, -0.09, gz), m_dark, bevel=0.01)

    # Ön yüz üst siyah çerçeve (cam + tabela çevresi)
    add_box("FrontMask", (2.38, 0.12, 1.56), (0.0, 0.02, 2.02), m_dark, bevel=0.04)

    # Panoramik ön cam
    add_box("Windshield", (2.22, 0.10, 1.04), (0.0, -0.01, 1.82), m_glass, bevel=0.02)
    # Cam üstünde hafif köşegen parlama şeridi
    add_box("GlassGlare", (0.42, 0.02, 0.92), (-0.64, -0.065, 1.82), m_glass_hi, bevel=0.0, rot_deg=(0, 16, 0))
    # İki ön silecek (şehir otobüsü detayı)
    add_box("WiperL", (0.58, 0.04, 0.035), (-0.48, -0.07, 1.38), m_dark, bevel=0.005, rot_deg=(0, 10, 0))
    add_box("WiperR", (0.58, 0.04, 0.035), (0.48, -0.07, 1.38), m_dark, bevel=0.005, rot_deg=(0, -10, 0))

    # YAZISIZ düz tek renkli etiket paneli (ön camın hemen üstünde)
    label_panel = add_box(
        "LabelPanel",
        (1.66, 0.06, 0.34),
        (0.0, -0.04, 2.56),
        m_panel_flat,
        bevel=0.0,
    )

    # Ön gövde sarı bant & İETT alt şeridi
    add_box("FrontNoseBand", (2.48, 0.14, 0.42), (0.0, 0.01, 1.04), m_yellow, bevel=0.04)
    add_box("FrontAccentStripe", (2.56, 0.10, 0.12), (0.0, 0.01, 0.88), m_yellow_dark, bevel=0.02)
    # Boş plaka alanı
    add_box("PlateBlank", (0.52, 0.04, 0.13), (0.0, -0.10, 0.62), m_roof, bevel=0.01)

    # Farlar & sinyaller
    for side, sx in (("L", -1.0), ("R", 1.0)):
        add_box(f"Headlight_{side}", (0.36, 0.08, 0.18), (sx * 0.92, -0.06, 0.96), m_headlight, bevel=0.02)
        add_box(f"Signal_{side}", (0.14, 0.08, 0.16), (sx * 1.15, -0.05, 0.96), m_signal, bevel=0.02)
        add_box(f"FogLight_{side}", (0.18, 0.06, 0.10), (sx * 0.94, -0.10, 0.56), m_headlight, bevel=0.015)

        # Yan dikiz aynaları (otobüs tanınabilirliği için kritik)
        add_box(f"MirrorArmTop_{side}", (0.34, 0.05, 0.05), (sx * 1.38, 0.12, 2.38), m_dark, bevel=0.01)
        add_box(f"MirrorArmBot_{side}", (0.28, 0.05, 0.05), (sx * 1.35, 0.12, 1.98), m_dark, bevel=0.01)
        add_box(f"MirrorHead_{side}", (0.14, 0.18, 0.44), (sx * 1.50, 0.08, 2.16), m_dark, bevel=0.025)

        # Yan cam şeritleri (18° perspektiften kenarlarda hafif görünür)
        add_box(f"SideWindows_{side}", (0.06, 2.80, 0.96), (sx * 1.26, 2.00, 1.92), m_glass, bevel=0.01)

    # Tekerlekler (Z=0 zemin teması: radius=0.46 -> center z=0.46)
    for sx in (-1.0, 1.0):
        add_wheel(f"WheelFront_{sx:+.0f}", (sx * 1.14, 1.05, 0.46), 0.46, 0.30, m_tire, m_rim)
        add_wheel(f"WheelRear_{sx:+.0f}", (sx * 1.14, 2.90, 0.46), 0.46, 0.30, m_tire, m_rim)

    return label_panel


def count_triangles() -> int:
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total = 0
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total += len(mesh.loop_triangles)
        eval_obj.to_mesh_clear()
    return total


def setup_front_camera() -> bpy.types.Object:
    cam_data = bpy.data.cameras.new("BusCam")
    cam_data.type = "ORTHO"
    # Otobüs genişliği ~3.15 (aynalarla), yüksekliği ~3.28 + 3.6m tavan projeksiyonu -> temiz üst/alt pay
    cam_data.ortho_scale = 4.65
    cam_obj = bpy.data.objects.new("BusCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj

    elev = math.radians(18.0)
    dist = 14.0
    visible_h = cam_data.ortho_scale
    # Ön tekerlek tabanını (y=1.05, z=0) tuvalin alt-orta çapa çizgisine (%2 payla) hizala
    target_z = (visible_h * 0.5) - (visible_h * 0.02) + 0.25
    cam_obj.location = (0.0, -dist * math.cos(elev), target_z + dist * math.sin(elev))
    direction = Vector((0.0, 0.0, target_z)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    return cam_obj


def compute_label_slot_px(
    scene: bpy.types.Scene,
    cam_obj: bpy.types.Object,
    label_panel: bpy.types.Object,
) -> dict[str, int]:
    w = scene.render.resolution_x
    h = scene.render.resolution_y
    xs: list[float] = []
    ys: list[float] = []
    for corner in label_panel.bound_box:
        wc = label_panel.matrix_world @ Vector(corner)
        # Sadece ön yüz (-Y) köşelerini al
        if corner[1] <= 0.0:
            co_2d = world_to_camera_view(scene, cam_obj, wc)
            xs.append(co_2d.x * w)
            ys.append((1.0 - co_2d.y) * h)
    x0 = int(round(min(xs)))
    y0 = int(round(min(ys)))
    x1 = int(round(max(xs)))
    y1 = int(round(max(ys)))
    return {"x": x0, "y": y0, "w": x1 - x0, "h": y1 - y0}


def main() -> None:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    clear_scene()
    setup_render(512, 512)
    setup_lights()

    label_panel = build_bus_41at()
    cam_obj = setup_front_camera()
    bpy.context.view_layer.update()

    tris = count_triangles()
    print(f"[BUS 41AT] Triangle count: {tris} (target: 500-3000)")
    if not (500 <= tris <= 3000):
        raise RuntimeError(f"Triangle count {tris} outside 500-3000 range!")

    slot = compute_label_slot_px(bpy.context.scene, cam_obj, label_panel)
    print(f"[BUS 41AT] label_slot (px): {slot}")

    out_png = BUILD_DIR / "veh_bus_41at_front.png"
    bpy.context.scene.render.filepath = str(out_png)
    bpy.ops.render.render(write_still=True)

    meta_path = BUILD_DIR / "veh_bus_41at_meta.json"
    meta_path.write_text(
        json.dumps({"triangles": tris, "label_slot": slot}, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"[RENDERED] {out_png}")


if __name__ == "__main__":
    main()
