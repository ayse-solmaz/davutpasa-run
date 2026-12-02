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
OUTLINE_COLOR = (27, 31, 42)  # #1B1F2A koyu engel dış hattı
OUTLINE_PX_256 = 2
OUTLINE_PX_512 = 3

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

# --- Araçlara Özel Perspektif Kamera & 3-Nokta Işık Ayarları (Çevre/Karakter Bozulmaz) ---
VEHICLE_CAMERA = {
    "fov_deg": 30.0,
    "elev_deg": 20.0,
    "lane_yaw_deg": 15.0,
}

VEHICLE_LIGHTING = {
    "world_color": (0.76, 0.82, 0.92, 1.0),
    "world_strength": 0.34,
    "key_sun_energy": 3.2,
    "key_sun_angle_deg": 8.0,
    "key_sun_rot_deg": (44.0, -22.0, -34.0),
    "fill_sun_energy": 0.38,
    "fill_sun_rot_deg": (58.0, 24.0, 145.0),
    "rim_sun_energy": 1.20,
    "rim_sun_rot_deg": (132.0, 14.0, 155.0),
    "exposure": -0.18,
}

# --- Yol Kenarı Bina ve Dekorlara Özel 3D Perspektif Kamera & Işık Ayarları ---
DECO_CAMERA = {
    "fov_deg": 32.0,
    "elev_deg": 20.0,
    "default_yaw_deg": 24.0,
}

DECO_LIGHTING = {
    "world_color": (0.78, 0.84, 0.94, 1.0),
    "world_strength": 0.36,
    "key_sun_energy": 3.1,
    "key_sun_angle_deg": 10.0,
    "key_sun_rot_deg": (44.0, -22.0, -34.0),
    "fill_sun_energy": 0.42,
    "fill_sun_rot_deg": (56.0, 22.0, 145.0),
    "rim_sun_energy": 0.95,
    "rim_sun_rot_deg": (130.0, 16.0, 155.0),
    "exposure": -0.15,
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


def apply_dark_outline(
    png_path: Path,
    thickness: int = OUTLINE_PX_256,
    color: tuple[int, int, int] = OUTLINE_COLOR,
) -> None:
    """
    Engel ve araç sprite'larına temiz, homojen koyu (#1B1F2A) dış hat ekler.
    Temas gölgesi gibi çok şeffaf (alpha < 150) piksellere dış hat çekmez.
    """
    from PIL import Image, ImageFilter

    with Image.open(png_path) as raw:
        im = raw.convert("RGBA")
        w, h = im.size
        alpha = im.getchannel("A")
        # Sadece gerçek katı gövde silüetinden (alpha >= 150) dış hat üret
        solid_mask = alpha.point(lambda v: 255 if v >= 150 else 0)
        ksize = thickness * 2 + 1
        dilated = solid_mask.filter(ImageFilter.MaxFilter(size=ksize))
        # Hafif anti-alias yumuşatma
        outline_alpha = dilated.filter(ImageFilter.GaussianBlur(radius=0.5))
        outline_layer = Image.new("RGBA", (w, h), (*color, 0))
        outline_layer.putalpha(outline_alpha)

        # Katı gövdeyi dış hattın üstüne koy; yarı-şeffaf gölgeyi en altta koru
        shadow_only = im.copy()
        spx = shadow_only.load()
        mpx = solid_mask.load()
        for y in range(h):
            for x in range(w):
                if mpx[x, y] > 0:
                    spx[x, y] = (0, 0, 0, 0)

        body_only = im.copy()
        bpx = body_only.load()
        for y in range(h):
            for x in range(w):
                if mpx[x, y] == 0:
                    bpx[x, y] = (0, 0, 0, 0)

        out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        out.alpha_composite(shadow_only)
        out.alpha_composite(outline_layer)
        out.alpha_composite(body_only)
        out.save(png_path, format="PNG", optimize=True)


def measure_alpha_bbox(png_path: Path) -> tuple[int, int]:
    """PNG içindeki şeffaf olmayan piksellerin (visible_w, visible_h) boyutunu döndürür."""
    from PIL import Image

    with Image.open(png_path) as raw:
        im = raw.convert("RGBA")
        bbox = im.getbbox()
        if not bbox:
            return 0, 0
        return bbox[2] - bbox[0], bbox[3] - bbox[1]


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


# --- Araçlara Özel Render, Işık, Malzeme ve Perspektif Kamera Yardımcıları ---


def setup_vehicle_render(width: int = 512, height: int = 512) -> None:
    import bpy

    setup_render(width, height)
    scene = bpy.context.scene
    scene.view_settings.exposure = VEHICLE_LIGHTING["exposure"]
    # EEVEE AO ve yumuşak gölge ayarları (Blender 5.x uyumlu)
    eevee = getattr(scene, "eevee", None)
    if eevee is not None:
        for attr, val in (
            ("use_gtao", True),
            ("gtao_distance", 0.9),
            ("gtao_factor", 1.15),
            ("use_shadows", True),
            ("use_soft_shadows", True),
            ("taa_render_samples", 48),
        ):
            if hasattr(eevee, attr):
                try:
                    setattr(eevee, attr, val)
                except Exception:
                    pass

    if scene.world and scene.world.node_tree:
        bg = scene.world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs[0].default_value = VEHICLE_LIGHTING["world_color"]
            bg.inputs[1].default_value = VEHICLE_LIGHTING["world_strength"]


def setup_vehicle_lights() -> None:
    import bpy

    # 1. Güçlü sol-üst ana güneş (tüm varlıklarla aynı ışık yönü)
    key_data = bpy.data.lights.new(name="VehKeySun", type="SUN")
    key_data.energy = VEHICLE_LIGHTING["key_sun_energy"]
    key_data.angle = math.radians(VEHICLE_LIGHTING["key_sun_angle_deg"])
    key_obj = bpy.data.objects.new(name="VehKeySun", object_data=key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.rotation_euler = tuple(math.radians(a) for a in VEHICLE_LIGHTING["key_sun_rot_deg"])

    # 2. Zayıf soğuk dolgu ışığı (gölge tarafını ezmeden derinlik bırakır)
    fill_data = bpy.data.lights.new(name="VehFillSun", type="SUN")
    fill_data.energy = VEHICLE_LIGHTING["fill_sun_energy"]
    fill_data.color = (0.82, 0.90, 1.0)
    fill_obj = bpy.data.objects.new(name="VehFillSun", object_data=fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.rotation_euler = tuple(math.radians(a) for a in VEHICLE_LIGHTING["fill_sun_rot_deg"])

    # 3. Hafif rim ışığı (arka-üst kenarı arka plandan ayırır)
    rim_data = bpy.data.lights.new(name="VehRimSun", type="SUN")
    rim_data.energy = VEHICLE_LIGHTING["rim_sun_energy"]
    rim_data.color = (0.95, 0.98, 1.0)
    rim_obj = bpy.data.objects.new(name="VehRimSun", object_data=rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.rotation_euler = tuple(math.radians(a) for a in VEHICLE_LIGHTING["rim_sun_rot_deg"])


def make_gradient_mat(
    name: str,
    bot_rgb: tuple[int, int, int],
    top_rgb: tuple[int, int, int],
    z_min: float = 0.2,
    z_max: float = 3.0,
    roughness: float = 0.56,
    metallic: float = 0.0,
):
    """Dikey Z ekseninde hafif ton geçişli low-poly araç boyası."""
    import bpy

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.42

    tex = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    mr = nodes.new("ShaderNodeMapRange")
    mr.clamp = True
    mr.inputs["From Min"].default_value = z_min
    mr.inputs["From Max"].default_value = z_max
    mr.inputs["To Min"].default_value = 0.0
    mr.inputs["To Max"].default_value = 1.0

    ramp = nodes.new("ShaderNodeValToRGB")
    c_bot = tuple(srgb_to_linear(v / 255.0) for v in bot_rgb) + (1.0,)
    c_top = tuple(srgb_to_linear(v / 255.0) for v in top_rgb) + (1.0,)
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = c_bot
    ramp.color_ramp.elements[1].position = 1.0
    ramp.color_ramp.elements[1].color = c_top

    links.new(tex.outputs["Object"], sep.inputs["Vector"])
    links.new(sep.outputs["Z"], mr.inputs["Value"])
    links.new(mr.outputs["Result"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def make_glass_mat(
    name: str,
    bot_rgb: tuple[int, int, int] = (22, 38, 56),
    top_rgb: tuple[int, int, int] = (74, 118, 158),
    z_min: float = -0.5,
    z_max: float = 0.5,
):
    """Cam yüzeyi için koyu-açık gökyüzü yansıma degradeli parlak low-poly cam."""
    mat = make_gradient_mat(
        name,
        bot_rgb=bot_rgb,
        top_rgb=top_rgb,
        z_min=z_min,
        z_max=z_max,
        roughness=0.14,
        metallic=0.12,
    )
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.65
        bsdf.inputs["Coat Roughness"].default_value = 0.08
    return mat


def make_emissive_mat(name: str, rgb: tuple[int, int, int], strength: float = 1.8):
    """Far ve kırmızı konum lambaları için hafif parlak emissive malzeme."""
    import bpy

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    r, g, b = (srgb_to_linear(v / 255.0) for v in rgb)
    bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.18
    if "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (r, g, b, 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def create_contact_shadow(width: float, length: float, center_y: float):
    """Aracın altında şeffaf tuval içine yumuşak radyal temas gölgesi oluşturur."""
    import bmesh
    import bpy

    mesh = bpy.data.meshes.new("ContactShadowMesh")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=0.5)
    for v in bm.verts:
        v.co.x *= width
        v.co.y *= length
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("ContactShadow", mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = (0.0, center_y, 0.004)
    if hasattr(obj, "visible_shadow"):
        obj.visible_shadow = False

    mat = bpy.data.materials.new("ContactShadowMat")
    mat.use_nodes = True
    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    mix = nodes.new("ShaderNodeMixShader")
    transp = nodes.new("ShaderNodeBsdfTransparent")
    dark = nodes.new("ShaderNodeEmission")
    dark.inputs["Color"].default_value = (0.015, 0.02, 0.035, 1.0)
    dark.inputs["Strength"].default_value = 1.0

    tex = nodes.new("ShaderNodeTexCoord")
    mapping = nodes.new("ShaderNodeMapping")
    mapping.inputs["Location"].default_value = (-0.5, -0.5, 0.0)
    mapping.inputs["Scale"].default_value = (2.0, 2.0, 1.0)
    grad = nodes.new("ShaderNodeTexGradient")
    grad.gradient_type = "QUADRATIC_SPHERE"
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.05
    ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    ramp.color_ramp.elements[1].position = 0.92
    ramp.color_ramp.elements[1].color = (0.58, 0.58, 0.58, 1.0)

    links.new(tex.outputs["Generated"], mapping.inputs["Vector"])
    links.new(mapping.outputs["Vector"], grad.inputs["Vector"])
    links.new(grad.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], mix.inputs["Fac"])
    links.new(transp.outputs["BSDF"], mix.inputs[1])
    links.new(dark.outputs["Emission"], mix.inputs[2])
    links.new(mix.outputs["Shader"], out.inputs["Surface"])

    obj.data.materials.append(mat)
    return obj


def create_vehicle_persp_camera(
    name: str,
    dist: float,
    target_y: float,
    target_z: float,
    fov_deg: float = VEHICLE_CAMERA["fov_deg"],
    elev_deg: float = VEHICLE_CAMERA["elev_deg"],
):
    """Dar FOV (30°) ve 20° yukarıdan bakan gerçek perspektifli araç kamerası."""
    import bpy
    from mathutils import Vector

    cam_data = bpy.data.cameras.new(name)
    cam_data.type = "PERSP"
    cam_data.lens_unit = "FOV"
    cam_data.angle = math.radians(fov_deg)
    cam_obj = bpy.data.objects.new(name, cam_data)
    bpy.context.collection.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj

    elev = math.radians(elev_deg)
    cam_obj.location = (
        0.0,
        target_y - dist * math.cos(elev),
        target_z + dist * math.sin(elev),
    )
    direction = Vector((0.0, target_y, target_z)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    return cam_obj


# --- Yol Kenarı Bina ve Dekorlara Özel 3D Perspektif Render & Kamera Yardımcıları ---


def setup_deco_render(width: int = 256, height: int = 512) -> None:
    import bpy

    setup_render(width, height)
    scene = bpy.context.scene
    scene.view_settings.exposure = DECO_LIGHTING["exposure"]
    eevee = getattr(scene, "eevee", None)
    if eevee is not None:
        for attr, val in (
            ("use_gtao", True),
            ("gtao_distance", 0.85),
            ("gtao_factor", 1.15),
            ("use_shadows", True),
            ("use_soft_shadows", True),
            ("taa_render_samples", 48),
        ):
            if hasattr(eevee, attr):
                try:
                    setattr(eevee, attr, val)
                except Exception:
                    pass

    if scene.world and scene.world.node_tree:
        bg = scene.world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs[0].default_value = DECO_LIGHTING["world_color"]
            bg.inputs[1].default_value = DECO_LIGHTING["world_strength"]


def setup_deco_lights() -> None:
    import bpy

    key_data = bpy.data.lights.new(name="DecoKeySun", type="SUN")
    key_data.energy = DECO_LIGHTING["key_sun_energy"]
    key_data.angle = math.radians(DECO_LIGHTING["key_sun_angle_deg"])
    key_obj = bpy.data.objects.new(name="DecoKeySun", object_data=key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.rotation_euler = tuple(math.radians(a) for a in DECO_LIGHTING["key_sun_rot_deg"])

    fill_data = bpy.data.lights.new(name="DecoFillSun", type="SUN")
    fill_data.energy = DECO_LIGHTING["fill_sun_energy"]
    fill_data.color = (0.80, 0.88, 1.0)
    fill_obj = bpy.data.objects.new(name="DecoFillSun", object_data=fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.rotation_euler = tuple(math.radians(a) for a in DECO_LIGHTING["fill_sun_rot_deg"])

    rim_data = bpy.data.lights.new(name="DecoRimSun", type="SUN")
    rim_data.energy = DECO_LIGHTING["rim_sun_energy"]
    rim_data.color = (0.96, 0.98, 1.0)
    rim_obj = bpy.data.objects.new(name="DecoRimSun", object_data=rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.rotation_euler = tuple(math.radians(a) for a in DECO_LIGHTING["rim_sun_rot_deg"])


def create_deco_persp_camera(
    name: str,
    dist: float,
    target_z: float,
    yaw_deg: float = DECO_CAMERA["default_yaw_deg"],
    fov_deg: float = DECO_CAMERA["fov_deg"],
    elev_deg: float = DECO_CAMERA["elev_deg"],
    target_x: float = 0.0,
    target_y: float = 0.0,
):
    """Yol kenarı bina ve cisimler için 3/4 açılı gerçek perspektifli 3D kamera."""
    import bpy
    from mathutils import Vector

    cam_data = bpy.data.cameras.new(name)
    cam_data.type = "PERSP"
    cam_data.lens_unit = "FOV"
    cam_data.angle = math.radians(fov_deg)
    cam_obj = bpy.data.objects.new(name, cam_data)
    bpy.context.collection.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj

    elev = math.radians(elev_deg)
    yaw = math.radians(yaw_deg)
    horiz = dist * math.cos(elev)
    cam_obj.location = (
        target_x + horiz * math.sin(yaw),
        target_y - horiz * math.cos(yaw),
        target_z + dist * math.sin(elev),
    )
    direction = Vector((target_x, target_y, target_z)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    return cam_obj


def create_textured_plate(
    name: str,
    width: float,
    height: float,
    loc: tuple[float, float, float],
    image_path: Path,
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
    roughness: float = 0.48,
):
    """-Y yönüne bakan UV eşlemeli 3D tabela yüzeyi (gerçek perspektifte net yazı)."""
    import bmesh
    import bpy

    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    hw, hh = width * 0.5, height * 0.5
    v0 = bm.verts.new((-hw, 0.0, -hh))
    v1 = bm.verts.new((hw, 0.0, -hh))
    v2 = bm.verts.new((hw, 0.0, hh))
    v3 = bm.verts.new((-hw, 0.0, hh))
    face = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.new("UVMap")
    uvs = ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0))
    for loop, uv in zip(face.loops, uvs):
        loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)

    mat = bpy.data.materials.new(name=f"{name}Mat")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.25

    tex_node = nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(str(image_path), check_existing=True)
    tex_node.image = img
    links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    obj.data.materials.append(mat)
    return obj
