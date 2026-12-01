"""
Davutpaşa Run — Faz 4 Pilot: char_01 Blender 5.3 Üretim Betiği
--------------------------------------------------------------
Low-poly sırt çantalı öğrenci karakteri (char_01), kemik tabanlı (Armature)
iskelet ile kurar ve 18° sabit kamera + sol-üst yumuşak ışıkla 16 kareyi
(run 8, jump 2, slide 1, hit 2, binbin 2 arkadan + portrait önden)
tools/_build/pilot/characters/ altına 256x256 şeffaf PNG olarak render eder.

Kullanım:
    "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --python tools/blender_char_01.py
"""

from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

ROOT = Path(__file__).resolve().parent.parent
BUILD_DIR = ROOT / "tools" / "_build" / "pilot" / "characters"


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def setup_render(width: int = 256, height: int = 256) -> None:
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
    # Kenney çevre render'larıyla birebir aynı sol-üst yumuşak ışık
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


def make_mat(name: str, rgb: tuple[int, int, int], roughness: float = 0.72) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        r, g, b = (srgb_to_linear(v / 255.0) for v in rgb)
        bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.25
    return mat


def create_box(
    name: str,
    size: tuple[float, float, float],
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    bevel: float = 0.02,
    taper_top: float = 1.0,
) -> bpy.types.Object:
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
    obj.data.materials.append(mat)
    return obj


def create_ico(
    name: str,
    radius: float,
    scale: tuple[float, float, float],
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    subdiv: int = 2,
) -> bpy.types.Object:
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
    mat: bpy.types.Material,
    segments: int = 10,
) -> bpy.types.Object:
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


def attach_to_bone(obj: bpy.types.Object, arm_obj: bpy.types.Object, bone_name: str) -> None:
    """Objeyi dünya koordinatını koruyarak belirtilen kemiğe hatasız bağlar."""
    bpy.context.view_layer.update()
    world_mat = obj.matrix_world.copy()
    bone = arm_obj.data.bones[bone_name]
    # Blender'da BONE parent uzayı kemiğin tail noktasındadır
    bone_tail_mat = (
        arm_obj.matrix_world
        @ bone.matrix_local
        @ Matrix.Translation((0.0, bone.length, 0.0))
    )
    obj.parent = arm_obj
    obj.parent_type = "BONE"
    obj.parent_bone = bone_name
    obj.matrix_parent_inverse = Matrix.Identity(4)
    obj.matrix_basis = bone_tail_mat.inverted() @ world_mat


def build_armature() -> bpy.types.Object:
    arm_data = bpy.data.armatures.new("Char01Armature")
    arm_obj = bpy.data.objects.new("Char01Armature", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def add_bone(
        name: str,
        head: tuple[float, float, float],
        tail: tuple[float, float, float],
        parent_name: str | None = None,
    ):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        if parent_name:
            b.parent = eb[parent_name]
        return b

    add_bone("root", (0.0, 0.0, 0.0), (0.0, 0.0, 0.18))
    add_bone("hips", (0.0, 0.0, 0.86), (0.0, 0.0, 0.98), "root")
    add_bone("spine", (0.0, 0.0, 0.98), (0.0, 0.0, 1.40), "hips")
    add_bone("head", (0.0, 0.0, 1.42), (0.0, 0.0, 1.76), "spine")

    # Sol (-X) ve Sağ (+X) kollar (karakter +Y'ye bakıyor)
    add_bone("upper_arm.L", (-0.25, 0.0, 1.35), (-0.29, 0.0, 1.07), "spine")
    add_bone("lower_arm.L", (-0.29, 0.0, 1.07), (-0.30, 0.0, 0.82), "upper_arm.L")
    add_bone("upper_arm.R", (0.25, 0.0, 1.35), (0.29, 0.0, 1.07), "spine")
    add_bone("lower_arm.R", (0.29, 0.0, 1.07), (0.30, 0.0, 0.82), "upper_arm.R")

    # Sol ve Sağ bacaklar
    add_bone("thigh.L", (-0.11, 0.0, 0.86), (-0.11, 0.0, 0.48), "hips")
    add_bone("shin.L", (-0.11, 0.0, 0.48), (-0.11, 0.0, 0.12), "thigh.L")
    add_bone("foot.L", (-0.11, 0.0, 0.12), (-0.11, 0.16, 0.04), "shin.L")

    add_bone("thigh.R", (0.11, 0.0, 0.86), (0.11, 0.0, 0.48), "hips")
    add_bone("shin.R", (0.11, 0.0, 0.48), (0.11, 0.0, 0.12), "thigh.R")
    add_bone("foot.R", (0.11, 0.0, 0.12), (0.11, 0.16, 0.04), "shin.R")

    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "XYZ"
    return arm_obj


def build_character_meshes(arm_obj: bpy.types.Object) -> list[bpy.types.Object]:
    # char_01 renk paleti: Lacivert hoodie, kehribar sırt çantası, koyu saç, beyaz spor ayakkabı
    m_hoodie = make_mat("Hoodie", (44, 84, 152))
    m_hoodie_dark = make_mat("HoodieDark", (32, 62, 118))
    m_pants = make_mat("Pants", (46, 52, 66))
    m_bag = make_mat("Backpack", (222, 156, 46))
    m_bag_dark = make_mat("BackpackDark", (174, 114, 28))
    m_hair = make_mat("Hair", (46, 36, 30))
    m_skin = make_mat("Skin", (234, 194, 164))
    m_shoe = make_mat("Shoe", (238, 242, 246))
    m_sole = make_mat("Sole", (44, 84, 152))
    m_eye = make_mat("Eye", (30, 34, 42))

    # Kalça
    hips_mesh = create_box("Hips", (0.36, 0.22, 0.16), (0.0, 0.0, 0.88), m_pants, bevel=0.03)
    attach_to_bone(hips_mesh, arm_obj, "hips")

    # Gövde (hoodie) + kapüşon + sırt çantası (spine)
    torso = create_box("Torso", (0.40, 0.24, 0.44), (0.0, 0.0, 1.18), m_hoodie, bevel=0.04, taper_top=1.08)
    attach_to_bone(torso, arm_obj, "spine")

    # Arkada katlı kapüşon (arkadan okunabilirlik için çok net silüet)
    hood = create_box("Hood", (0.28, 0.14, 0.12), (0.0, -0.10, 1.38), m_hoodie_dark, bevel=0.03)
    attach_to_bone(hood, arm_obj, "spine")

    # Sırt çantası (arkada -Y yönünde)
    bag_main = create_box("BagMain", (0.30, 0.16, 0.36), (0.0, -0.19, 1.16), m_bag, bevel=0.04, taper_top=0.90)
    bag_pocket = create_box("BagPocket", (0.24, 0.06, 0.16), (0.0, -0.28, 1.07), m_bag_dark, bevel=0.02)
    bag_handle = create_box("BagHandle", (0.10, 0.04, 0.05), (0.0, -0.19, 1.35), m_bag_dark, bevel=0.01)
    # Ön omuz askıları (portrede görünür)
    strap_l = create_box("StrapL", (0.055, 0.05, 0.36), (-0.13, 0.12, 1.19), m_bag, bevel=0.01)
    strap_r = create_box("StrapR", (0.055, 0.05, 0.36), (0.13, 0.12, 1.19), m_bag, bevel=0.01)
    for part in (bag_main, bag_pocket, bag_handle, strap_l, strap_r):
        attach_to_bone(part, arm_obj, "spine")

    # Kafa, boyun, saç, kulaklar ve ön yüz (portre için)
    neck = create_cylinder("Neck", 0.065, 0.06, 0.10, (0.0, 0.0, 1.44), (0, 0, 0), m_skin, segments=8)
    head = create_ico("Head", 0.165, (1.0, 1.04, 1.08), (0.0, 0.0, 1.61), m_skin, subdiv=2)
    hair_back = create_ico("HairBack", 0.178, (1.03, 1.06, 1.06), (0.0, -0.028, 1.645), m_hair, subdiv=2)
    hair_top = create_box("HairTop", (0.26, 0.24, 0.11), (0.0, 0.02, 1.75), m_hair, bevel=0.04)
    ear_l = create_ico("EarL", 0.04, (0.6, 0.9, 1.1), (-0.165, 0.0, 1.60), m_skin, subdiv=1)
    ear_r = create_ico("EarR", 0.04, (0.6, 0.9, 1.1), (0.165, 0.0, 1.60), m_skin, subdiv=1)
    eye_l = create_ico("EyeL", 0.022, (1.0, 0.7, 1.1), (-0.06, 0.155, 1.62), m_eye, subdiv=1)
    eye_r = create_ico("EyeR", 0.022, (1.0, 0.7, 1.1), (0.06, 0.155, 1.62), m_eye, subdiv=1)
    mouth = create_box("Mouth", (0.07, 0.02, 0.016), (0.0, 0.158, 1.54), m_hair, bevel=0.005)
    for part in (neck, head, hair_back, hair_top, ear_l, ear_r, eye_l, eye_r, mouth):
        attach_to_bone(part, arm_obj, "head")

    # Kollar
    for side, sx in (("L", -1.0), ("R", 1.0)):
        ua = create_box(
            f"UpperArm_{side}",
            (0.12, 0.12, 0.28),
            (sx * 0.27, 0.0, 1.21),
            m_hoodie,
            bevel=0.025,
        )
        la = create_box(
            f"LowerArm_{side}",
            (0.105, 0.105, 0.24),
            (sx * 0.295, 0.0, 0.95),
            m_hoodie_dark,
            bevel=0.02,
        )
        hand = create_ico(
            f"Hand_{side}",
            0.055,
            (0.95, 0.95, 1.0),
            (sx * 0.30, 0.0, 0.80),
            m_skin,
            subdiv=1,
        )
        attach_to_bone(ua, arm_obj, f"upper_arm.{side}")
        attach_to_bone(la, arm_obj, f"lower_arm.{side}")
        attach_to_bone(hand, arm_obj, f"lower_arm.{side}")

    # Bacaklar & Spor Ayakkabılar
    for side, sx in (("L", -1.0), ("R", 1.0)):
        th = create_box(
            f"Thigh_{side}",
            (0.15, 0.16, 0.38),
            (sx * 0.11, 0.0, 0.67),
            m_pants,
            bevel=0.03,
        )
        sh = create_box(
            f"Shin_{side}",
            (0.13, 0.14, 0.36),
            (sx * 0.11, 0.0, 0.30),
            m_pants,
            bevel=0.025,
        )
        shoe = create_box(
            f"Shoe_{side}",
            (0.14, 0.24, 0.10),
            (sx * 0.11, 0.04, 0.07),
            m_shoe,
            bevel=0.025,
        )
        sole = create_box(
            f"Sole_{side}",
            (0.15, 0.25, 0.035),
            (sx * 0.11, 0.04, 0.018),
            m_sole,
            bevel=0.01,
        )
        attach_to_bone(th, arm_obj, f"thigh.{side}")
        attach_to_bone(sh, arm_obj, f"shin.{side}")
        attach_to_bone(shoe, arm_obj, f"foot.{side}")
        attach_to_bone(sole, arm_obj, f"foot.{side}")

    # BinBin pozu için geometrik low-poly scooter (marka logosuz)
    m_scoot = make_mat("ScooterTeal", (38, 184, 168))
    m_scoot_dark = make_mat("ScooterDark", (40, 46, 54))
    scooter_parts = [
        create_box("ScootDeck", (0.24, 0.78, 0.06), (0.0, 0.10, 0.14), m_scoot, bevel=0.015),
        create_cylinder("ScootWheelBack", 0.10, 0.10, 0.07, (0.0, -0.26, 0.10), (0, 90, 0), m_scoot_dark, 12),
        create_cylinder("ScootWheelFront", 0.10, 0.10, 0.07, (0.0, 0.46, 0.10), (0, 90, 0), m_scoot_dark, 12),
        create_cylinder("ScootStem", 0.028, 0.024, 0.94, (0.0, 0.40, 0.62), (10, 0, 0), m_scoot_dark, 8),
        create_cylinder("ScootBar", 0.026, 0.026, 0.56, (0.0, 0.32, 1.07), (0, 90, 0), m_scoot, 8),
    ]
    for sp in scooter_parts:
        sp.hide_render = True
        sp.hide_viewport = True
    return scooter_parts


def reset_pose(arm_obj: bpy.types.Object) -> None:
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)


def set_bone_rot(arm_obj: bpy.types.Object, name: str, rx: float = 0, ry: float = 0, rz: float = 0) -> None:
    pb = arm_obj.pose.bones[name]
    pb.rotation_euler = (math.radians(rx), math.radians(ry), math.radians(rz))


def set_bone_loc(arm_obj: bpy.types.Object, name: str, wx: float = 0, wy: float = 0, wz: float = 0) -> None:
    """Dünya (wx, wy, wz) ötelemesini kemiğin kendi lokal eksenine çevirip uygular."""
    pb = arm_obj.pose.bones[name]
    bone = arm_obj.data.bones[name]
    local_vec = bone.matrix_local.to_3x3().inverted() @ Vector((wx, wy, wz))
    pb.location = local_vec


def apply_pose(arm_obj: bpy.types.Object, scooter_parts: list[bpy.types.Object], pose: str, idx: int) -> None:
    reset_pose(arm_obj)
    show_scooter = pose == "binbin"
    for sp in scooter_parts:
        sp.hide_render = not show_scooter
        sp.hide_viewport = not show_scooter

    if pose == "run":
        phase = (idx / 8.0) * math.tau
        swing = math.sin(phase)
        bob = abs(math.cos(phase)) * 0.06
        set_bone_loc(arm_obj, "hips", 0.0, 0.0, bob - 0.02)
        set_bone_rot(arm_obj, "spine", rx=-10.0, ry=swing * 5.0, rz=swing * 6.0)
        set_bone_rot(arm_obj, "head", rx=6.0)
        # Bacaklar: +X ileri/geri salınım (thigh aşağı baktığı için işaret ters)
        l_hip = swing * 34.0
        r_hip = -swing * 34.0
        l_knee = max(0.0, -swing * 48.0) + 10.0
        r_knee = max(0.0, swing * 48.0) + 10.0
        set_bone_rot(arm_obj, "thigh.L", rx=l_hip)
        set_bone_rot(arm_obj, "shin.L", rx=l_knee)
        set_bone_rot(arm_obj, "thigh.R", rx=r_hip)
        set_bone_rot(arm_obj, "shin.R", rx=r_knee)
        # Kollar bacaklara zıt fazda
        set_bone_rot(arm_obj, "upper_arm.L", rx=-swing * 34.0, rz=-8.0)
        set_bone_rot(arm_obj, "lower_arm.L", rx=-36.0 - max(0.0, swing * 20.0))
        set_bone_rot(arm_obj, "upper_arm.R", rx=swing * 34.0, rz=8.0)
        set_bone_rot(arm_obj, "lower_arm.R", rx=-36.0 - max(0.0, -swing * 20.0))

    elif pose == "jump":
        lift = 0.20 if idx == 0 else 0.34
        set_bone_loc(arm_obj, "hips", 0.0, 0.0, lift)
        set_bone_rot(arm_obj, "spine", rx=-8.0 if idx == 0 else -14.0)
        set_bone_rot(arm_obj, "thigh.L", rx=-38.0 if idx == 0 else -52.0)
        set_bone_rot(arm_obj, "shin.L", rx=48.0 if idx == 0 else 68.0)
        set_bone_rot(arm_obj, "thigh.R", rx=18.0 if idx == 0 else -26.0)
        set_bone_rot(arm_obj, "shin.R", rx=26.0 if idx == 0 else 54.0)
        set_bone_rot(arm_obj, "upper_arm.L", rx=-48.0 if idx == 0 else -78.0, rz=-20.0)
        set_bone_rot(arm_obj, "lower_arm.L", rx=-28.0)
        set_bone_rot(arm_obj, "upper_arm.R", rx=-48.0 if idx == 0 else -78.0, rz=20.0)
        set_bone_rot(arm_obj, "lower_arm.R", rx=-28.0)

    elif pose == "slide":
        set_bone_loc(arm_obj, "hips", 0.0, -0.05, -0.40)
        set_bone_rot(arm_obj, "hips", rx=12.0)
        set_bone_rot(arm_obj, "spine", rx=-30.0)
        set_bone_rot(arm_obj, "head", rx=16.0)
        set_bone_rot(arm_obj, "thigh.L", rx=-68.0, rz=-10.0)
        set_bone_rot(arm_obj, "shin.L", rx=84.0)
        set_bone_rot(arm_obj, "thigh.R", rx=-56.0, rz=10.0)
        set_bone_rot(arm_obj, "shin.R", rx=74.0)
        set_bone_rot(arm_obj, "upper_arm.L", rx=22.0, rz=-24.0)
        set_bone_rot(arm_obj, "lower_arm.L", rx=-42.0)
        set_bone_rot(arm_obj, "upper_arm.R", rx=22.0, rz=24.0)
        set_bone_rot(arm_obj, "lower_arm.R", rx=-42.0)

    elif pose == "hit":
        tilt = -16.0 if idx == 0 else 12.0
        set_bone_loc(arm_obj, "hips", -0.04 if idx == 0 else 0.03, -0.06, -0.05)
        set_bone_rot(arm_obj, "spine", rx=16.0, ry=tilt * 0.4, rz=tilt)
        set_bone_rot(arm_obj, "head", rx=10.0, rz=-tilt * 0.4)
        set_bone_rot(arm_obj, "thigh.L", rx=16.0 if idx == 0 else -20.0)
        set_bone_rot(arm_obj, "shin.L", rx=18.0)
        set_bone_rot(arm_obj, "thigh.R", rx=-22.0 if idx == 0 else 16.0)
        set_bone_rot(arm_obj, "shin.R", rx=22.0)
        set_bone_rot(arm_obj, "upper_arm.L", rx=-54.0, rz=-34.0)
        set_bone_rot(arm_obj, "upper_arm.R", rx=-44.0, rz=34.0)

    elif pose == "binbin":
        bob = 0.0 if idx == 0 else 0.025
        lean = -4.0 if idx == 0 else 4.0
        set_bone_loc(arm_obj, "hips", 0.0, 0.02, 0.16 + bob)
        set_bone_rot(arm_obj, "spine", rx=-10.0, rz=lean)
        set_bone_rot(arm_obj, "thigh.L", rx=-10.0)
        set_bone_rot(arm_obj, "shin.L", rx=14.0)
        set_bone_rot(arm_obj, "thigh.R", rx=8.0)
        set_bone_rot(arm_obj, "shin.R", rx=6.0)
        set_bone_rot(arm_obj, "upper_arm.L", rx=-54.0, rz=10.0)
        set_bone_rot(arm_obj, "lower_arm.L", rx=-18.0)
        set_bone_rot(arm_obj, "upper_arm.R", rx=-54.0, rz=-10.0)
        set_bone_rot(arm_obj, "lower_arm.R", rx=-18.0)

    elif pose == "portrait":
        set_bone_rot(arm_obj, "head", ry=-6.0)
        set_bone_rot(arm_obj, "upper_arm.L", rz=-8.0)
        set_bone_rot(arm_obj, "upper_arm.R", rz=8.0)

    bpy.context.view_layer.update()


def setup_back_camera() -> bpy.types.Object:
    cam_data = bpy.data.cameras.new("BackCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 2.45
    cam_obj = bpy.data.objects.new("BackCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj

    elev = math.radians(18.0)
    dist = 8.0
    # Z=0 zemin noktasının tuvalin tam alt-ortasına (bottom-center, %3 payla) oturması için:
    visible_h = cam_data.ortho_scale
    target_z = (visible_h * 0.5) - (visible_h * 0.03)
    cam_obj.location = (0.0, -dist * math.cos(elev), target_z + dist * math.sin(elev))
    direction = Vector((0.0, 0.0, target_z)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    return cam_obj


def setup_portrait_camera() -> bpy.types.Object:
    cam_data = bpy.data.cameras.new("PortraitCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 0.92
    cam_obj = bpy.data.objects.new("PortraitCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj

    elev = math.radians(8.0)
    dist = 5.0
    target_z = 1.48
    # Önden (+Y'den -Y'ye bakış)
    cam_obj.location = (0.0, dist * math.cos(elev), target_z + dist * math.sin(elev))
    direction = Vector((0.0, 0.0, target_z)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    return cam_obj


def main() -> None:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    clear_scene()
    setup_render(256, 256)
    setup_lights()

    arm_obj = build_armature()
    scooter_parts = build_character_meshes(arm_obj)
    back_cam = setup_back_camera()

    frames = [
        *[("run", i, f"char_01_run_{i:02d}") for i in range(8)],
        ("jump", 0, "char_01_jump_00"),
        ("jump", 1, "char_01_jump_01"),
        ("slide", 0, "char_01_slide_00"),
        ("hit", 0, "char_01_hit_00"),
        ("hit", 1, "char_01_hit_01"),
        ("binbin", 0, "char_01_binbin_00"),
        ("binbin", 1, "char_01_binbin_01"),
    ]

    bpy.context.scene.camera = back_cam
    for pose, idx, key in frames:
        apply_pose(arm_obj, scooter_parts, pose, idx)
        out_path = BUILD_DIR / f"{key}.png"
        bpy.context.scene.render.filepath = str(out_path)
        bpy.ops.render.render(write_still=True)
        print(f"[RENDERED] {key}")

    # Portre (önden bakış)
    portrait_cam = setup_portrait_camera()
    bpy.context.scene.camera = portrait_cam
    apply_pose(arm_obj, scooter_parts, "portrait", 0)
    out_path = BUILD_DIR / "char_01_portrait.png"
    bpy.context.scene.render.filepath = str(out_path)
    bpy.ops.render.render(write_still=True)
    print("[RENDERED] char_01_portrait")


if __name__ == "__main__":
    main()
