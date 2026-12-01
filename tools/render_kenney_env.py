"""
Blender 5.3 headless betiği: Kenney.nl CC0 GLB çevre modellerini
sabit 18° hafif yukarıdan kamera, sol-üst yumuşak ışık, şeffaf arka plan ve
alt-orta (bottom-center) çapa ile sözleşme boyutlarında render eder.

Kullanım:
    blender --background --python tools/render_kenney_env.py
"""

from __future__ import annotations

import math
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parent.parent
DL_DIR = ROOT / "tools" / "_downloads"
OUT_DIR = ROOT / "assets" / "images" / "environment"

# (key, rel_glb_path, width, height, extra_yaw_deg)
MODELS = [
    ("env_tree_01", "nature-kit/Models/GLTF format/tree_detailed.glb", 256, 512, 0.0),
    ("env_bench_01", "furniture-kit/Models/GLTF format/bench.glb", 256, 256, 0.0),
    ("env_bookshelf_01", "furniture-kit/Models/GLTF format/bookcaseClosed.glb", 256, 512, 0.0),
    ("env_study_desk_01", "furniture-kit/Models/GLTF format/desk.glb", 256, 256, 0.0),
    ("env_desk_row_01", "furniture-kit/Models/GLTF format/table.glb", 256, 256, 0.0),
    ("env_barrier_01", "city-kit-roads/Models/GLB format/construction-barrier.glb", 256, 256, 0.0),
    ("env_railing_01", "nature-kit/Models/GLTF format/fence_simple.glb", 256, 256, 0.0),
]


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def setup_render(width: int, height: int) -> None:
    scene = bpy.context.scene
    # EEVEE (Blender 5.x: BLENDER_EEVEE_NEXT veya BLENDER_EEVEE)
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

    # Renk yönetimi (canlı, temiz flat/low-poly tonlar)
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.0

    # Yumuşak ortam ışığı
    world = bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.85, 0.88, 0.94, 1.0)
        bg.inputs[1].default_value = 0.75


def setup_lights() -> None:
    # Sol-üst yumuşak güneş ışığı (tüm nesnelerde tutarlı yön)
    sun_data = bpy.data.lights.new(name="KeySun", type="SUN")
    sun_data.energy = 2.6
    sun_data.angle = math.radians(12.0)
    sun_obj = bpy.data.objects.new(name="KeySun", object_data=sun_data)
    bpy.context.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = (math.radians(42), math.radians(-18), math.radians(-35))

    # Hafif dolgu ışığı (sağ alttan sert gölgeleri yumuşatır)
    fill_data = bpy.data.lights.new(name="FillSun", type="SUN")
    fill_data.energy = 0.85
    fill_obj = bpy.data.objects.new(name="FillSun", object_data=fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.rotation_euler = (math.radians(55), math.radians(20), math.radians(140))


def get_mesh_bounds(objs: list[bpy.types.Object]) -> tuple[Vector, Vector]:
    min_v = Vector((1e9, 1e9, 1e9))
    max_v = Vector((-1e9, -1e9, -1e9))
    for obj in objs:
        if obj.type != "MESH":
            continue
        for corner in obj.bound_box:
            wc = obj.matrix_world @ Vector(corner)
            min_v.x = min(min_v.x, wc.x)
            min_v.y = min(min_v.y, wc.y)
            min_v.z = min(min_v.z, wc.z)
            max_v.x = max(max_v.x, wc.x)
            max_v.y = max(max_v.y, wc.y)
            max_v.z = max(max_v.z, wc.z)
    return min_v, max_v


def render_model(key: str, rel_glb: str, width: int, height: int, yaw_deg: float) -> None:
    glb_path = DL_DIR / rel_glb
    if not glb_path.exists():
        raise FileNotFoundError(glb_path)

    clear_scene()
    setup_render(width, height)
    setup_lights()

    existing = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(glb_path))
    bpy.context.view_layer.update()

    imported = [o for o in bpy.context.scene.objects if o not in existing]
    meshes = [o for o in imported if o.type == "MESH"]
    roots = [o for o in imported if o.parent is None]

    # Dünya Z ekseninde temiz dönüş için pivot empty kullan
    pivot = bpy.data.objects.new("Pivot", None)
    bpy.context.collection.objects.link(pivot)
    for r in roots:
        r.parent = pivot

    # Geniş kenar X eksenine gelsin, ardından modele özel yaw_deg uygula
    min_v, max_v = get_mesh_bounds(meshes)
    size = max_v - min_v
    auto_yaw = 90.0 if size.y > size.x * 1.15 else 0.0
    pivot.rotation_euler = (0.0, 0.0, math.radians(auto_yaw + yaw_deg))
    bpy.context.view_layer.update()

    # Alt-orta (0, 0, 0) noktasına oturt
    min_v, max_v = get_mesh_bounds(meshes)
    cx = (min_v.x + max_v.x) * 0.5
    cy = (min_v.y + max_v.y) * 0.5
    cz = min_v.z
    pivot.location = (-cx, -cy, -cz)
    bpy.context.view_layer.update()

    min_v, max_v = get_mesh_bounds(meshes)
    size = max_v - min_v

    # Sabit 18° hafif yukarıdan ortografik/dar-perspektif kamera (sahte 3D uyumlu)
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.type = "ORTHO"
    cam_obj = bpy.data.objects.new("Cam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj

    elev = math.radians(18.0)
    dist = max(size.x, size.y, size.z) * 4.0 + 2.0
    # Kamera -Y yönünden +Y'ye bakar, 18° yukarıdan
    target_z = size.z * 0.5
    cam_obj.location = (0.0, -dist * math.cos(elev), target_z + dist * math.sin(elev))
    direction = Vector((0.0, 0.0, target_z)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Nesne tuvale sığsın ve alt kenara (bottom-center) otursun
    # Blender ORTHO kamerada ortho_scale, büyük kenarı (max(w, h)) temsil eder
    aspect = width / height
    proj_h = size.z * math.cos(elev) + size.y * math.sin(elev)
    proj_w = size.x
    margin = 1.22
    if width >= height:
        cam_data.ortho_scale = max(proj_w * margin, (proj_h * margin) * aspect)
        visible_h = cam_data.ortho_scale / aspect
    else:
        cam_data.ortho_scale = max((proj_w * margin) / aspect, proj_h * margin)
        visible_h = cam_data.ortho_scale

    # Alt-orta hizalama: nesnenin tabanını tuvalin en alt %3'lük çizgisine indir
    shift_up = (visible_h * 0.5) - (proj_h * 0.5) - (visible_h * 0.03)
    cam_obj.location.z += shift_up * math.cos(elev)
    cam_obj.location.y += shift_up * math.sin(elev)

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    out_path = OUT_DIR / f"{key}.png"
    bpy.context.scene.render.filepath = str(out_path)
    bpy.ops.render.render(write_still=True)
    print(f"[RENDERED] {key} ({width}x{height}) <- {rel_glb}")


def main() -> None:
    for spec in MODELS:
        render_model(*spec)


if __name__ == "__main__":
    main()
