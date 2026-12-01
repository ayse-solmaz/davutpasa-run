"""
Davutpaşa Run — Faz 4: Tüm Karakterler (char_01, char_02, char_03) Blender 5.3 Betiği
-------------------------------------------------------------------------------------
Paylaşılan kamera/ışık ayarlarını `tools/render_config.py` dosyasından okur.
Her karakter aynı kemik iskeletini (Armature) ve 16 karelik animasyon döngüsünü
(run 8, jump 2, slide 1, hit 2, binbin 2 arkadan + portrait önden) kullanır;
ancak saç stili, üst/alt renk, çanta tipi/yokluğu ve boy/yapı oranıyla net biçimde
birbirinden ayrılır.

Kullanım:
    "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --python tools/blender_characters.py
    # Sadece belirli karakterler için:
    "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --python tools/blender_characters.py -- --chars char_02 char_03
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path
from typing import Any

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render_config as rc

BUILD_DIR = rc.ROOT / "tools" / "_build" / "phase4" / "characters"

CHAR_PROFILES: dict[str, dict[str, Any]] = {
    "char_01": {
        "name": "Ogrenci 01 (Lacivert Hoodie + Kehribar Canta)",
        "width_scale": 1.00,
        "height_scale": 1.00,
        "top": (44, 84, 152),
        "top_dark": (32, 62, 118),
        "sleeve": (44, 84, 152),
        "pants": (46, 52, 66),
        "hair": (46, 36, 30),
        "hair_style": "short",
        "skin": (234, 194, 164),
        "shoe": (238, 242, 246),
        "sole": (44, 84, 152),
        "bag_type": "backpack",
        "bag": (222, 156, 46),
        "bag_dark": (174, 114, 28),
        "hood": True,
    },
    "char_02": {
        "name": "Ogrenci 02 (Bordo Varsity Ceket + At Kuyrugu + Krem Canta)",
        "width_scale": 0.92,
        "height_scale": 1.04,
        "top": (166, 46, 66),
        "top_dark": (124, 32, 48),
        "sleeve": (236, 228, 212),
        "pants": (44, 54, 74),
        "hair": (128, 58, 34),
        "hair_style": "ponytail",
        "skin": (240, 202, 176),
        "shoe": (52, 56, 66),
        "sole": (236, 228, 212),
        "bag_type": "satchel",
        "bag": (232, 220, 194),
        "bag_dark": (176, 158, 128),
        "hood": False,
    },
    "char_03": {
        "name": "Ogrenci 03 (Zumrut Kazak + Bere + Cantasiz)",
        "width_scale": 1.08,
        "height_scale": 0.97,
        "top": (42, 134, 98),
        "top_dark": (30, 98, 72),
        "sleeve": (42, 134, 98),
        "pants": (68, 60, 54),
        "hair": (212, 174, 96),
        "hair_style": "beanie",
        "beanie": (226, 152, 44),
        "beanie_rim": (182, 114, 28),
        "skin": (226, 184, 152),
        "shoe": (218, 102, 54),
        "sole": (240, 236, 226),
        "bag_type": "none",
        "hood": False,
    },
}


def attach_to_bone(obj: bpy.types.Object, arm_obj: bpy.types.Object, bone_name: str) -> None:
    bpy.context.view_layer.update()
    world_mat = obj.matrix_world.copy()
    bone = arm_obj.data.bones[bone_name]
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
    arm_data = bpy.data.armatures.new("CharArmature")
    arm_obj = bpy.data.objects.new("CharArmature", arm_data)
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

    add_bone("upper_arm.L", (-0.25, 0.0, 1.35), (-0.29, 0.0, 1.07), "spine")
    add_bone("lower_arm.L", (-0.29, 0.0, 1.07), (-0.30, 0.0, 0.82), "upper_arm.L")
    add_bone("upper_arm.R", (0.25, 0.0, 1.35), (0.29, 0.0, 1.07), "spine")
    add_bone("lower_arm.R", (0.29, 0.0, 1.07), (0.30, 0.0, 0.82), "upper_arm.R")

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


def build_character_meshes(arm_obj: bpy.types.Object, prof: dict[str, Any]) -> list[bpy.types.Object]:
    ws = prof["width_scale"]
    m_top = rc.make_mat("Top", prof["top"])
    m_top_dark = rc.make_mat("TopDark", prof["top_dark"])
    m_sleeve = rc.make_mat("Sleeve", prof["sleeve"])
    m_pants = rc.make_mat("Pants", prof["pants"])
    m_hair = rc.make_mat("Hair", prof["hair"])
    m_skin = rc.make_mat("Skin", prof["skin"])
    m_shoe = rc.make_mat("Shoe", prof["shoe"])
    m_sole = rc.make_mat("Sole", prof["sole"])
    m_eye = rc.make_mat("Eye", (30, 34, 42))
    m_collar = rc.make_mat("CollarWhite", (236, 238, 242))

    # Kalça
    hips_mesh = rc.create_box("Hips", (0.36 * ws, 0.22, 0.16), (0.0, 0.0, 0.88), m_pants, bevel=0.03)
    attach_to_bone(hips_mesh, arm_obj, "hips")

    # Gövde
    torso = rc.create_box(
        "Torso",
        (0.40 * ws, 0.24, 0.44),
        (0.0, 0.0, 1.18),
        m_top,
        bevel=0.04,
        taper_top=1.08,
    )
    attach_to_bone(torso, arm_obj, "spine")

    if prof.get("hood"):
        hood = rc.create_box("Hood", (0.28 * ws, 0.14, 0.12), (0.0, -0.10, 1.38), m_top_dark, bevel=0.03)
        attach_to_bone(hood, arm_obj, "spine")
    else:
        # Yaka / sırt çizgisi detayı
        collar = rc.create_box("Collar", (0.24 * ws, 0.18, 0.07), (0.0, 0.0, 1.39), m_collar, bevel=0.02)
        hem = rc.create_box("HemBand", (0.41 * ws, 0.25, 0.06), (0.0, 0.0, 0.98), m_top_dark, bevel=0.015)
        attach_to_bone(collar, arm_obj, "spine")
        attach_to_bone(hem, arm_obj, "spine")

    # Çanta varyasyonları
    bag_type = prof["bag_type"]
    if bag_type == "backpack":
        m_bag = rc.make_mat("Bag", prof["bag"])
        m_bag_d = rc.make_mat("BagDark", prof["bag_dark"])
        for part in (
            rc.create_box("BagMain", (0.30, 0.16, 0.36), (0.0, -0.19, 1.16), m_bag, bevel=0.04, taper_top=0.90),
            rc.create_box("BagPocket", (0.24, 0.06, 0.16), (0.0, -0.28, 1.07), m_bag_d, bevel=0.02),
            rc.create_box("BagHandle", (0.10, 0.04, 0.05), (0.0, -0.19, 1.35), m_bag_d, bevel=0.01),
            rc.create_box("StrapL", (0.055, 0.05, 0.36), (-0.13 * ws, 0.12, 1.19), m_bag, bevel=0.01),
            rc.create_box("StrapR", (0.055, 0.05, 0.36), (0.13 * ws, 0.12, 1.19), m_bag, bevel=0.01),
        ):
            attach_to_bone(part, arm_obj, "spine")
    elif bag_type == "satchel":
        # Çapraz askılı kompakt postacı çantası (arkada sağ kalçaya doğru eğik)
        m_bag = rc.make_mat("Bag", prof["bag"])
        m_bag_d = rc.make_mat("BagDark", prof["bag_dark"])
        for part in (
            rc.create_box("SatchelBody", (0.24, 0.11, 0.22), (0.11, -0.17, 1.02), m_bag, bevel=0.03),
            rc.create_box("SatchelFlap", (0.25, 0.05, 0.11), (0.11, -0.22, 1.07), m_bag_d, bevel=0.02),
            rc.create_box(
                "CrossStrapBack",
                (0.05, 0.04, 0.48),
                (0.0, -0.13, 1.20),
                m_bag_d,
                bevel=0.01,
                rot_deg=(0, 32, 0),
            ),
            rc.create_box(
                "CrossStrapFront",
                (0.05, 0.04, 0.48),
                (0.0, 0.13, 1.20),
                m_bag_d,
                bevel=0.01,
                rot_deg=(0, 32, 0),
            ),
        ):
            attach_to_bone(part, arm_obj, "spine")

    # Kafa, saç stili, yüz
    neck = rc.create_cylinder("Neck", 0.065, 0.06, 0.10, (0.0, 0.0, 1.44), (0, 0, 0), m_skin, segments=8)
    head = rc.create_ico("Head", 0.165, (1.0, 1.04, 1.08), (0.0, 0.0, 1.61), m_skin, subdiv=2)
    ear_l = rc.create_ico("EarL", 0.04, (0.6, 0.9, 1.1), (-0.165, 0.0, 1.60), m_skin, subdiv=1)
    ear_r = rc.create_ico("EarR", 0.04, (0.6, 0.9, 1.1), (0.165, 0.0, 1.60), m_skin, subdiv=1)
    eye_l = rc.create_ico("EyeL", 0.022, (1.0, 0.7, 1.1), (-0.06, 0.155, 1.62), m_eye, subdiv=1)
    eye_r = rc.create_ico("EyeR", 0.022, (1.0, 0.7, 1.1), (0.06, 0.155, 1.62), m_eye, subdiv=1)
    mouth = rc.create_box("Mouth", (0.07, 0.02, 0.016), (0.0, 0.158, 1.54), m_hair, bevel=0.005)
    head_parts = [neck, head, ear_l, ear_r, eye_l, eye_r, mouth]

    hstyle = prof["hair_style"]
    if hstyle == "short":
        head_parts.extend([
            rc.create_ico("HairBack", 0.178, (1.03, 1.06, 1.06), (0.0, -0.028, 1.645), m_hair, subdiv=2),
            rc.create_box("HairTop", (0.26, 0.24, 0.11), (0.0, 0.02, 1.75), m_hair, bevel=0.04),
        ])
    elif hstyle == "ponytail":
        m_tie = rc.make_mat("HairTie", prof["top"])
        head_parts.extend([
            rc.create_ico("HairBack", 0.180, (1.04, 1.06, 1.08), (0.0, -0.024, 1.645), m_hair, subdiv=2),
            rc.create_box("HairBangs", (0.28, 0.12, 0.10), (0.0, 0.11, 1.73), m_hair, bevel=0.03),
            rc.create_ico("HairTie", 0.055, (1.0, 0.8, 1.0), (0.0, -0.19, 1.63), m_tie, subdiv=1),
            rc.create_box("Ponytail", (0.11, 0.11, 0.30), (0.0, -0.23, 1.49), m_hair, bevel=0.04, taper_top=0.72),
        ])
    elif hstyle == "beanie":
        m_beanie = rc.make_mat("Beanie", prof["beanie"])
        m_brim = rc.make_mat("BeanieRim", prof["beanie_rim"])
        head_parts.extend([
            rc.create_ico("HairSide", 0.172, (1.02, 1.04, 0.90), (0.0, -0.02, 1.59), m_hair, subdiv=2),
            rc.create_ico("BeanieDome", 0.192, (1.04, 1.06, 0.96), (0.0, -0.01, 1.72), m_beanie, subdiv=2),
            rc.create_cylinder("BeanieRim", 0.188, 0.192, 0.075, (0.0, -0.01, 1.68), (0, 0, 0), m_brim, segments=12),
            rc.create_ico("BeaniePom", 0.055, (1.0, 1.0, 1.0), (0.0, -0.02, 1.90), m_brim, subdiv=1),
        ])

    for part in head_parts:
        attach_to_bone(part, arm_obj, "head")

    # Kollar
    for side, sx in (("L", -1.0), ("R", 1.0)):
        ua = rc.create_box(
            f"UpperArm_{side}",
            (0.12 * ws, 0.12, 0.28),
            (sx * (0.27 * ws), 0.0, 1.21),
            m_sleeve,
            bevel=0.025,
        )
        la = rc.create_box(
            f"LowerArm_{side}",
            (0.105 * ws, 0.105, 0.24),
            (sx * (0.295 * ws), 0.0, 0.95),
            m_sleeve if prof["sleeve"] != prof["top"] else m_top_dark,
            bevel=0.02,
        )
        hand = rc.create_ico(
            f"Hand_{side}",
            0.055,
            (0.95, 0.95, 1.0),
            (sx * (0.30 * ws), 0.0, 0.80),
            m_skin,
            subdiv=1,
        )
        attach_to_bone(ua, arm_obj, f"upper_arm.{side}")
        attach_to_bone(la, arm_obj, f"lower_arm.{side}")
        attach_to_bone(hand, arm_obj, f"lower_arm.{side}")

    # Bacaklar & Ayakkabılar
    for side, sx in (("L", -1.0), ("R", 1.0)):
        th = rc.create_box(
            f"Thigh_{side}",
            (0.15 * ws, 0.16, 0.38),
            (sx * 0.11, 0.0, 0.67),
            m_pants,
            bevel=0.03,
        )
        sh = rc.create_box(
            f"Shin_{side}",
            (0.13 * ws, 0.14, 0.36),
            (sx * 0.11, 0.0, 0.30),
            m_pants,
            bevel=0.025,
        )
        shoe = rc.create_box(
            f"Shoe_{side}",
            (0.14, 0.24, 0.10),
            (sx * 0.11, 0.04, 0.07),
            m_shoe,
            bevel=0.025,
        )
        sole = rc.create_box(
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

    # Boy farkı (root ölçeği, z=0 taban sabit kalır)
    arm_obj.scale = (1.0, 1.0, prof["height_scale"])

    # BinBin pozu için geometrik low-poly scooter
    m_scoot = rc.make_mat("ScooterTeal", (38, 184, 168))
    m_scoot_dark = rc.make_mat("ScooterDark", (40, 46, 54))
    scooter_parts = [
        rc.create_box("ScootDeck", (0.24, 0.78, 0.06), (0.0, 0.10, 0.14), m_scoot, bevel=0.015),
        rc.create_cylinder("ScootWheelBack", 0.10, 0.10, 0.07, (0.0, -0.26, 0.10), (0, 90, 0), m_scoot_dark, 12),
        rc.create_cylinder("ScootWheelFront", 0.10, 0.10, 0.07, (0.0, 0.46, 0.10), (0, 90, 0), m_scoot_dark, 12),
        rc.create_cylinder("ScootStem", 0.028, 0.024, 0.94, (0.0, 0.40, 0.62), (10, 0, 0), m_scoot_dark, 8),
        rc.create_cylinder("ScootBar", 0.026, 0.026, 0.56, (0.0, 0.32, 1.07), (0, 90, 0), m_scoot, 8),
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
    pb = arm_obj.pose.bones[name]
    bone = arm_obj.data.bones[name]
    pb.location = bone.matrix_local.to_3x3().inverted() @ Vector((wx, wy, wz))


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
        l_hip = swing * 34.0
        r_hip = -swing * 34.0
        l_knee = max(0.0, -swing * 48.0) + 10.0
        r_knee = max(0.0, swing * 48.0) + 10.0
        set_bone_rot(arm_obj, "thigh.L", rx=l_hip)
        set_bone_rot(arm_obj, "shin.L", rx=l_knee)
        set_bone_rot(arm_obj, "thigh.R", rx=r_hip)
        set_bone_rot(arm_obj, "shin.R", rx=r_knee)
        set_bone_rot(arm_obj, "upper_arm.L", rx=-swing * 34.0, rz=-8.0)
        set_bone_rot(arm_obj, "lower_arm.L", rx=-36.0 - max(0.0, swing * 20.0))
        set_bone_rot(arm_obj, "upper_arm.R", rx=swing * 34.0, rz=8.0)
        set_bone_rot(arm_obj, "lower_arm.R", rx=-36.0 - max(0.0, -swing * 20.0))

    elif pose == "jump":
        # Zıplama yüksekliğini Flame fiziği verir; sprite tabanı alt-orta çapada kalır
        set_bone_loc(arm_obj, "hips", 0.0, 0.0, 0.02 if idx == 0 else 0.04)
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


def render_character(cid: str) -> None:
    prof = CHAR_PROFILES[cid]
    rc.clear_scene()
    rc.setup_render(256, 256)
    rc.setup_lights()

    arm_obj = build_armature()
    scooter_parts = build_character_meshes(arm_obj, prof)

    visible_h = rc.ORTHO_SCALES["character"]
    target_z = rc.grounded_target_z(visible_h)
    back_cam = rc.create_ortho_camera(
        "BackCam",
        ortho_scale=visible_h,
        elev_deg=rc.CAMERA_ELEVATION_DEG,
        dist=8.0,
        target_z=target_z,
        from_front=False,
    )

    frames = [
        *[("run", i, f"{cid}_run_{i:02d}") for i in range(8)],
        ("jump", 0, f"{cid}_jump_00"),
        ("jump", 1, f"{cid}_jump_01"),
        ("slide", 0, f"{cid}_slide_00"),
        ("hit", 0, f"{cid}_hit_00"),
        ("hit", 1, f"{cid}_hit_01"),
        ("binbin", 0, f"{cid}_binbin_00"),
        ("binbin", 1, f"{cid}_binbin_01"),
    ]

    bpy.context.scene.camera = back_cam
    for pose, idx, key in frames:
        apply_pose(arm_obj, scooter_parts, pose, idx)
        out_png = BUILD_DIR / f"{key}.png"
        bpy.context.scene.render.filepath = str(out_png)
        bpy.ops.render.render(write_still=True)
        print(f"[RENDERED] {key}")

    # Portre (önden)
    portrait_cam = rc.create_ortho_camera(
        "PortraitCam",
        ortho_scale=rc.ORTHO_SCALES["portrait"],
        elev_deg=rc.PORTRAIT_ELEVATION_DEG,
        dist=5.0,
        target_z=1.48 * prof["height_scale"],
        from_front=True,
    )
    bpy.context.scene.camera = portrait_cam
    apply_pose(arm_obj, scooter_parts, "portrait", 0)
    bpy.context.scene.render.filepath = str(BUILD_DIR / f"{cid}_portrait.png")
    bpy.ops.render.render(write_still=True)
    print(f"[RENDERED] {cid}_portrait")


def parse_args() -> list[str]:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--chars",
        nargs="+",
        default=list(CHAR_PROFILES.keys()),
        choices=list(CHAR_PROFILES.keys()),
    )
    return parser.parse_args(argv).chars


def main() -> None:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    for cid in parse_args():
        render_character(cid)


if __name__ == "__main__":
    main()
