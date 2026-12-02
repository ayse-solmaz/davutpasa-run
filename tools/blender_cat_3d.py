"""
Davutpaşa Run — Sevimli 3D Kampüs Kedisi (`env_cat_01`)
-------------------------------------------------------
Eski arkadan/kaya görünümlü kedinin yerine;
  - 3/4 önden bakan sevimli, yumuşak gölgeli 3D sarman/tekir kampüs kedisi
  - Pembe iç kulaklar, büyük parlak yeşil gözler + beyaz ışık yansıması,
    pembe üçgen burun, krem yanak & göğüs, bıyıklar, kırmızı tasma + altın zil,
    beyaz patiler ve tek parça yumuşak kıvrık tekir kuyruk
  - 3D perspektif kamera + 3-nokta ışık + EEVEE GTAO + yumuşak temas gölgesi

Çıktı (yüksek çözünürlüklü ara render):
  tools/_build/cat_3d/env_cat_01_raw.png (512x512)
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

BUILD_DIR = rc.ROOT / "tools" / "_build" / "cat_3d"


def create_smooth_sphere(
    name: str,
    radius: float,
    scale: tuple[float, float, float],
    loc: tuple[float, float, float],
    mat,
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
    segments: int = 24,
    rings: int = 16,
):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=radius)
    for v in bm.verts:
        v.co.x *= scale[0]
        v.co.y *= scale[1]
        v.co.z *= scale[2]
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    obj.data.materials.append(mat)
    return obj


def create_smooth_cone(
    name: str,
    r1: float,
    r2: float,
    depth: float,
    scale: tuple[float, float, float],
    loc: tuple[float, float, float],
    rot_deg: tuple[float, float, float],
    mat,
    segments: int = 16,
):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=r1,
        radius2=r2,
        depth=depth,
    )
    for v in bm.verts:
        v.co.x *= scale[0]
        v.co.y *= scale[1]
        v.co.z *= scale[2]
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    obj.data.materials.append(mat)
    return obj


def create_smooth_tail(
    name: str,
    points: list[tuple[float, float, float]],
    radii: list[float],
    mat,
    segments: int = 14,
):
    """Tek parça yumuşak kıvrımlı 3D kedi kuyruğu (kopuk küreler yok)."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    rings: list[list] = []
    n_pts = len(points)

    for i, (pt, rad) in enumerate(zip(points, radii)):
        p = Vector(pt)
        if i == 0:
            t = (Vector(points[1]) - p).normalized()
        elif i == n_pts - 1:
            t = (p - Vector(points[i - 1])).normalized()
        else:
            t = (Vector(points[i + 1]) - Vector(points[i - 1])).normalized()
        up_ref = Vector((0.0, 0.0, 1.0)) if abs(t.z) < 0.9 else Vector((1.0, 0.0, 0.0))
        u = t.cross(up_ref).normalized()
        v = t.cross(u).normalized()
        ring = []
        for s in range(segments):
            ang = 2.0 * math.pi * s / segments
            pos = p + (u * math.cos(ang) + v * math.sin(ang)) * rad
            ring.append(bm.verts.new(pos))
        rings.append(ring)

    for i in range(n_pts - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(segments):
            sn = (s + 1) % segments
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def build_cute_campus_cat() -> None:
    # Sıcak sarman/tekir kedi paleti
    m_fur = rc.make_gradient_mat("CatFur", (218, 118, 38), (250, 174, 82), 0.05, 0.95, roughness=0.62)
    m_stripe = rc.make_mat("CatStripe", (164, 78, 22), roughness=0.68)
    m_cream = rc.make_mat("CatCream", (252, 240, 218), roughness=0.62)
    m_pink = rc.make_mat("CatPink", (242, 146, 156), roughness=0.45)
    m_eye_iris = rc.make_mat("CatIris", (62, 168, 86), roughness=0.12)
    m_eye_dark = rc.make_mat("CatPupil", (18, 22, 26), roughness=0.08)
    m_eye_shine = rc.make_emissive_mat("CatShine", (255, 255, 255), strength=1.8)
    m_collar = rc.make_mat("CatCollar", (212, 48, 56), roughness=0.42)
    m_bell = rc.make_mat("CatBell", (248, 204, 58), roughness=0.22)
    m_whisker = rc.make_mat("CatWhisker", (42, 34, 30), roughness=0.55)

    # 1. Tombul oturan 3D kedi gövdesi + krem göğüs tüyleri + sırt çizgileri
    create_smooth_sphere("Body", 0.34, (1.06, 1.18, 0.92), (0.0, 0.06, 0.31), m_fur)
    create_smooth_sphere("ChestBib", 0.22, (0.94, 0.72, 1.04), (0.0, -0.22, 0.33), m_cream)
    # Yan/sırt tekir çizgileri
    for sz, sy in ((0.44, 0.28), (0.32, 0.36), (0.20, 0.38)):
        create_smooth_sphere(f"BackStripe_{sz:.2f}", 0.16, (1.65, 0.42, 0.24), (0.0, sy, sz), m_stripe)

    # 2. Ön bacaklar & sevimli beyaz patiler + arka oturan butlar
    for sx in (-0.15, 0.15):
        create_smooth_sphere(f"FrontLeg_{sx:+.2f}", 0.10, (0.90, 0.95, 1.55), (sx, -0.23, 0.17), m_fur)
        create_smooth_sphere(f"FrontPaw_{sx:+.2f}", 0.095, (1.05, 1.25, 0.62), (sx, -0.28, 0.055), m_cream)
    for sx in (-0.28, 0.28):
        create_smooth_sphere(f"Haunch_{sx:+.2f}", 0.17, (0.85, 1.15, 0.88), (sx, 0.10, 0.17), m_fur)
        create_smooth_sphere(f"BackPaw_{sx:+.2f}", 0.09, (0.95, 1.25, 0.56), (sx * 1.02, -0.06, 0.05), m_cream)

    # 3. Kırmızı kampüs tasması + altın çıngırak
    create_smooth_cone("Collar", 0.21, 0.20, 0.075, (1.06, 1.02, 1.0), (0.0, -0.10, 0.51), (10.0, 0.0, 0.0), m_collar, 20)
    create_smooth_sphere("Bell", 0.058, (1.0, 1.0, 1.0), (0.0, -0.32, 0.465), m_bell, segments=16, rings=12)

    # 4. Sevimli yuvarlak 3D kedi kafası (hafif sevimli baş eğimi)
    head_z = 0.72
    head_y = -0.11
    create_smooth_sphere("Head", 0.27, (1.14, 1.02, 0.94), (0.0, head_y, head_z), m_fur, rot_deg=(0.0, 4.0, 0.0))

    # Alın tekir çizgileri (3 küçük şerit)
    for sx, rz in ((-0.07, 14.0), (0.0, 0.0), (0.07, -14.0)):
        create_smooth_sphere(
            f"ForeheadStripe_{sx:+.2f}",
            0.045,
            (0.45, 0.55, 1.65),
            (sx, head_y - 0.21, head_z + 0.16),
            m_stripe,
            rot_deg=(24.0, 0.0, rz),
        )

    # 5. Dik üçgen kulaklar + pembe iç kulaklar
    for sx in (-0.18, 0.18):
        tilt_y = -22.0 if sx < 0 else 22.0
        create_smooth_cone(
            f"EarOuter_{sx:+.2f}",
            0.115,
            0.018,
            0.24,
            (1.0, 0.65, 1.0),
            (sx, head_y + 0.02, head_z + 0.24),
            (6.0, tilt_y, 0.0),
            m_fur,
            segments=12,
        )
        create_smooth_cone(
            f"EarInner_{sx:+.2f}",
            0.075,
            0.012,
            0.17,
            (0.95, 0.55, 1.0),
            (sx * 0.97, head_y - 0.025, head_z + 0.235),
            (8.0, tilt_y, 0.0),
            m_pink,
            segments=10,
        )

    # 6. Büyük sevimli yeşil-siyah gözler + parlak beyaz göz yansıması
    for sx in (-0.115, 0.115):
        create_smooth_sphere(f"EyeIris_{sx:+.2f}", 0.068, (1.0, 0.68, 1.12), (sx, head_y - 0.245, head_z + 0.03), m_eye_iris, segments=16, rings=12)
        create_smooth_sphere(f"EyePupil_{sx:+.2f}", 0.048, (0.78, 0.65, 1.12), (sx, head_y - 0.270, head_z + 0.03), m_eye_dark, segments=16, rings=12)
        # Büyük & küçük ışık yansıması (canlı bakış!)
        create_smooth_sphere(f"EyeShine1_{sx:+.2f}", 0.019, (1.0, 0.8, 1.0), (sx - 0.020, head_y - 0.296, head_z + 0.056), m_eye_shine, segments=10, rings=8)
        create_smooth_sphere(f"EyeShine2_{sx:+.2f}", 0.010, (1.0, 0.8, 1.0), (sx + 0.018, head_y - 0.296, head_z + 0.012), m_eye_shine, segments=8, rings=6)

    # 7. Krem yanak/ağız yastıkları + pembe üçgen burun
    for sx in (-0.055, 0.055):
        create_smooth_sphere(f"Muzzle_{sx:+.2f}", 0.075, (1.15, 0.90, 0.88), (sx, head_y - 0.245, head_z - 0.072), m_cream, segments=14, rings=10)
    create_smooth_sphere("Chin", 0.055, (1.10, 0.85, 0.72), (0.0, head_y - 0.235, head_z - 0.125), m_cream, segments=12, rings=8)
    create_smooth_cone("Nose", 0.040, 0.010, 0.042, (1.15, 0.85, 0.90), (0.0, head_y - 0.305, head_z - 0.032), (-90.0, 0.0, 180.0), m_pink, segments=3)

    # 8. Her iki yanakta 3'er ince 3D bıyık
    for side in (-1.0, 1.0):
        for idx, (dz, ang_z) in enumerate(((0.015, 10.0), (-0.012, 0.0), (-0.038, -10.0))):
            create_smooth_cone(
                f"Whisker_{int(side)}_{idx}",
                0.008,
                0.004,
                0.22,
                (1.0, 1.0, 1.0),
                (side * 0.20, head_y - 0.23, head_z - 0.068 + dz),
                (0.0, 90.0 + side * ang_z, side * -12.0),
                m_whisker,
                segments=6,
            )

    # 9. Tek parça yumuşak kıvrımlı dik kuyruk + krem uç
    tail_pts = [
        (0.06, 0.36, 0.18),
        (0.24, 0.38, 0.22),
        (0.40, 0.32, 0.34),
        (0.48, 0.22, 0.54),
        (0.45, 0.16, 0.74),
        (0.36, 0.14, 0.85),
    ]
    tail_rads = [0.068, 0.064, 0.058, 0.052, 0.048, 0.042]
    create_smooth_tail("TailMain", tail_pts, tail_rads, m_fur, segments=14)
    create_smooth_sphere("TailTip", 0.046, (1.0, 1.0, 1.15), (0.35, 0.14, 0.86), m_cream, segments=12, rings=10)
    # Kuyruk halkaları
    for idx in (2, 4):
        create_smooth_sphere(f"TailRing_{idx}", tail_rads[idx] * 1.08, (1.05, 1.05, 0.65), tail_pts[idx], m_stripe, segments=12, rings=8)

    # 10. Yumuşak zemin temas gölgesi
    rc.create_contact_shadow(1.10, 1.10, 0.04)


def main() -> None:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    rc.clear_scene()
    build_cute_campus_cat()
    rc.setup_deco_render(512, 512)
    rc.setup_deco_lights()
    # 3/4 önden hafif yukarıdan bakan sıcak 3D perspektif kamera
    rc.create_deco_persp_camera(
        "CatCam",
        dist=2.85,
        target_z=0.46,
        yaw_deg=-16.0,  # Hafif soldan 3/4 bakış: kuyruk sağda tamamen görünür, yüz net!
        fov_deg=30.0,
        elev_deg=17.0,
        target_x=0.06,
        target_y=0.0,
    )
    bpy.context.view_layer.update()
    out_path = BUILD_DIR / "env_cat_01_raw.png"
    bpy.context.scene.render.filepath = str(out_path)
    bpy.ops.render.render(write_still=True)
    print(f"[RENDERED] {out_path}")


if __name__ == "__main__":
    main()
