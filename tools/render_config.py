"""
Davutpaşa Run — Paylaşılan Blender Render Yapılandırması (`tools/render_config.py`)
----------------------------------------------------------------------------------
Tüm Blender betikleri (karakterler, araçlar, özel çevre nesneleri ve Kenney GLB
çevre render'ları) kamera açısı, ortografik ölçek, ışık yönü/gücü ve temel
materyal/geometri yardımcılarını bu tek dosyadan okur.

Kamera açısı veya ışık ayarı değiştirildiğinde `python tools/rebuild_all.py` ile
tüm Blender varlıkları tutarlı biçimde tek komutta yeniden üretilebilir.
"""

from __future__ import annotations

import math
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BLENDER_EXE = Path(r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe")

# --- Paylaşılan Kamera & Işık Ayarları ---
CAMERA_ELEVATION_DEG = 18.0
PORTRAIT_ELEVATION_DEG = 8.0
BOTTOM_MARGIN_FRAC = 0.004  # Blender kadrajında alt-orta zemin payı
BOTTOM_PAD_PX = 1           # Alpha kanalına göre alt kenar boşluğu hedefi (<= 2 px)

ORTHO_SCALES = {
    "character": 2.35,
    "portrait": 0.92,
    "bus_41at": 4.65,
    "bus_ring": 4.25,
    "metro_m1a": 4.85,
    "env_default": 2.60,
}

LIGHTING = {
    "world_color": (0.85, 0.88, 0.94, 1.0),
    "world_strength": 0.75,
    "key_sun_energy": 2.6,
    "key_sun_angle_deg": 12.0,
    "key_sun_rot_deg": (42.0, -18.0, -35.0),
    "fill_sun_energy": 0.85,
    "fill_sun_rot_deg": (55.0, 20.0, 140.0),
}

RENDER_SETTINGS = {
    "engines": ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"),
    "view_transform": "Standard",
    "look": "None",
    "exposure": 0.0,
    "png_compression": 15,
}


def grounded_target_z(visible_h: float, z_bias: float = 0.0) -> float:
    """Z=0 zemin noktasını tuvalin alt kenarına (BOTTOM_MARGIN_FRAC) hizalayan target_z."""
    return (visible_h * 0.5) - (visible_h * BOTTOM_MARGIN_FRAC) + z_bias


def snap_bottom_to_canvas(png_path: Path, pad_px: int = BOTTOM_PAD_PX) -> int:
    """
    Şeffaf PNG içindeki en alt opak piksel satırını tuvalin alt kenarından
    tam `pad_px` (varsayılan 1 px, <= 2 px) yukarıya kaydırır.
    Dönüş değeri: uygulanan dikey piksel kaydırması (dy).
    """
    from PIL import Image

    with Image.open(png_path) as raw:
        im = raw.convert("RGBA")
        bbox = im.getbbox()
        if not bbox:
            return 0
        w, h = im.size
        current_gap = h - bbox[3]
        dy = current_gap - pad_px
        if dy == 0:
            return 0
        out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        # dy > 0 ise aşağı, dy < 0 ise yukarı kaydır (üstten taşmayı önle)
        if dy < 0 and bbox[1] + dy < 0:
            dy = -bbox[1]
        out.paste(im, (0, dy))
        out.save(png_path, format="PNG", optimize=True)
        return dy


def srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


# --- Blender Yardımcıları (yalnızca Blender ortamında import edildiğinde kullanılır) ---


def clear_scene() -> None:
    import bpy

    bpy.ops.wm.read_factory_settings(use_empty=True)


def setup_render(width: int, height: int) -> None:
    import bpy

    scene = bpy.context.scene
    for engine in RENDER_SETTINGS["engines"]:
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
    scene.render.image_settings.compression = RENDER_SETTINGS["png_compression"]

    scene.view_settings.view_transform = RENDER_SETTINGS["view_transform"]
    scene.view_settings.look = RENDER_SETTINGS["look"]
    scene.view_settings.exposure = RENDER_SETTINGS["exposure"]

    world = bpy.data.worlds.new("World")
    scene.world = world
    if world.node_tree:
        bg = world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs[0].default_value = LIGHTING["world_color"]
            bg.inputs[1].default_value = LIGHTING["world_strength"]


def setup_lights() -> None:
    import bpy

    sun_data = bpy.data.lights.new(name="KeySun", type="SUN")
    sun_data.energy = LIGHTING["key_sun_energy"]
    sun_data.angle = math.radians(LIGHTING["key_sun_angle_deg"])
    sun_obj = bpy.data.objects.new(name="KeySun", object_data=sun_data)
    bpy.context.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = tuple(math.radians(a) for a in LIGHTING["key_sun_rot_deg"])

    fill_data = bpy.data.lights.new(name="FillSun", type="SUN")
    fill_data.energy = LIGHTING["fill_sun_energy"]
    fill_obj = bpy.data.objects.new(name="FillSun", object_data=fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.rotation_euler = tuple(math.radians(a) for a in LIGHTING["fill_sun_rot_deg"])


def make_mat(name: str, rgb: tuple[int, int, int], roughness: float = 0.70):
    import bpy

    mat = bpy.data.materials.new(name=name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF") if mat.node_tree else None
    if bsdf is None:
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        r, g, b = (srgb_to_linear(v / 255.0) for v in rgb)
        bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.28
    return mat


def make_flat_mat(name: str, rgb: tuple[int, int, int]):
    """Etiket paneli için düz, gölgesiz, tek renkli (unlit) materyal."""
    import bpy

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


def create_box(
    name: str,
    size: tuple[float, float, float],
    loc: tuple[float, float, float],
    mat,
    bevel: float = 0.02,
    taper_top: float = 1.0,
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
):
    import bmesh
    import bpy

    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    sx, sy, sz = size
    for v in bm.verts:
        scale_xy = taper_top if v.co.z > 0 else 1.0
        v.co.x *= sx * scale_xy
        v.co.y *= sy * scale_xy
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


def create_ico(
    name: str,
    radius: float,
    scale: tuple[float, float, float],
    loc: tuple[float, float, float],
    mat,
    subdiv: int = 2,
):
    import bmesh
    import bpy

    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
    for v in bm.verts:
        v.co.x *= scale[0]
        v.co.y *= scale[1]
        v.co.z *= scale[2]
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = False
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.data.materials.append(mat)
    return obj


def create_cylinder(
    name: str,
    radius1: float,
    radius2: float,
    depth: float,
    loc: tuple[float, float, float],
    rot_deg: tuple[float, float, float],
    mat,
    segments: int = 10,
):
    import bmesh
    import bpy

    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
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


def create_ortho_camera(
    name: str,
    ortho_scale: float,
    elev_deg: float = CAMERA_ELEVATION_DEG,
    dist: float = 10.0,
    target_z: float = 1.0,
    from_front: bool = False,
):
    import bpy
    from mathutils import Vector

    cam_data = bpy.data.cameras.new(name)
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_scale
    cam_obj = bpy.data.objects.new(name, cam_data)
    bpy.context.collection.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj

    elev = math.radians(elev_deg)
    y_sign = 1.0 if from_front else -1.0
    cam_obj.location = (0.0, y_sign * dist * math.cos(elev), target_z + dist * math.sin(elev))
    direction = Vector((0.0, 0.0, target_z)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    return cam_obj


def count_scene_triangles() -> int:
    import bpy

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
