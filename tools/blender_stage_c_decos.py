"""
Davutpaşa Run — Aşama C (3D): 18 Yol Kenarı Binası ve Cismi (Blender 5.3)
-------------------------------------------------------------------------
Tüm yol kenarı bina ve cisimleri (`deco_*`):
  - GERÇEK 3D PERSPEKTİF KAMERA (3/4 açı + 20° yukarıdan bakış, 32° dar FOV)
  - 3-NOKTA YÖNLÜ IŞIK + EEVEE GTAO (ön yüz sıcak aydınlık, yan yüz gölgeli,
    çatı/üst yüzey parlak -> belirgin 3D hacim ve derinlik hissi)
  - Yumuşak temas gölgesi (ContactShadow) + dikey ton geçişli materyaller
  - DIŞ HAT YOK (engellerden net ayrışır; görsel kontrat korunur)
  - 256x256 veya 256x512, alt-orta çapa (<= 2 px)

Üretilen 18 anahtar:
  deco_tree_01..04, deco_bench_01, deco_streetlamp_01, deco_metro_sign_01,
  deco_turnstile_01, deco_pergola_01, deco_fountain_01, deco_faculty_01,
  deco_stone_wall_01, deco_column_01, deco_lamp_warm_01, deco_library_facade_01,
  deco_campus_fence_01, deco_bus_stop_01, deco_direction_sign_01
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

BUILD_DIR = rc.ROOT / "tools" / "_build" / "stage_c" / "environment"
TEX_DIR = rc.ROOT / "tools" / "_build" / "stage_c" / "tex"


# ---------------------------------------------------------------------------
# Geometri ve 3D Kamera Yardımcıları
# ---------------------------------------------------------------------------


def create_arrow_blade(
    name: str,
    width: float,
    thickness: float,
    height: float,
    point_dir: int,
    loc: tuple[float, float, float],
    rot_z_deg: float,
    mat,
):
    """Kalınlığı ve pahlı kenarları olan 3D yön oku gövdesi (point_dir: +1 sağ, -1 sol)."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    hw = width * 0.5
    ht = thickness * 0.5
    hh = height * 0.5
    tip = 0.28

    if point_dir >= 0:
        pts2d = [(-hw, -hh), (hw - tip, -hh), (hw, 0.0), (hw - tip, hh), (-hw, hh)]
    else:
        pts2d = [(-hw + tip, -hh), (hw, -hh), (hw, hh), (-hw + tip, hh), (-hw, 0.0)]

    front_v = [bm.verts.new((x, -ht, z)) for x, z in pts2d]
    back_v = [bm.verts.new((x, ht, z)) for x, z in pts2d]
    bm.faces.new(front_v)
    bm.faces.new(list(reversed(back_v)))
    n = len(pts2d)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front_v[i], back_v[i], back_v[j], front_v[j]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(
        bm,
        geom=list(bm.edges),
        offset=0.015,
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
    obj.rotation_euler = (0.0, 0.0, math.radians(rot_z_deg))
    obj.data.materials.append(mat)
    return obj


def create_gable_roof(
    name: str,
    width: float,
    depth: float,
    height: float,
    loc: tuple[float, float, float],
    mat,
):
    """Üçgen kesitli 3D kırma/beşik çatı bloğu."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    hw, hd = width * 0.5, depth * 0.5
    v0 = bm.verts.new((-hw, -hd, 0.0))
    v1 = bm.verts.new((hw, -hd, 0.0))
    v2 = bm.verts.new((hw, hd, 0.0))
    v3 = bm.verts.new((-hw, hd, 0.0))
    r0 = bm.verts.new((-hw * 0.84, 0.0, height))
    r1 = bm.verts.new((hw * 0.84, 0.0, height))
    bm.faces.new((v3, v2, v1, v0))
    bm.faces.new((v0, v1, r1, r0))
    bm.faces.new((v2, v3, r0, r1))
    bm.faces.new((v3, v0, r0))
    bm.faces.new((v1, v2, r1))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(
        bm,
        geom=list(bm.edges),
        offset=0.025,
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


def collect_solid_points() -> list[Vector]:
    """ContactShadow hariç tüm mesh köşelerini dünya koordinatında toplar."""
    pts: list[Vector] = []
    bpy.context.view_layer.update()
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH" or obj.name.startswith("ContactShadow"):
            continue
        mw = obj.matrix_world
        for v in obj.data.vertices:
            pts.append(mw @ v.co)
    return pts


def auto_fit_persp_camera(
    width: int,
    height: int,
    yaw_deg: float,
    elev_deg: float = rc.DECO_CAMERA["elev_deg"],
    fov_deg: float = rc.DECO_CAMERA["fov_deg"],
    margin_x: float = 0.055,
    margin_top: float = 0.06,
    margin_bot: float = 0.035,
):
    """Sahnedeki 3D nesneyi kırpmadan, dengeli 3/4 perspektif kadraja oturtur."""
    pts = collect_solid_points()
    if not pts:
        return rc.create_deco_persp_camera("DecoCam", dist=8.0, target_z=1.5, yaw_deg=yaw_deg)

    xs = [p.x for p in pts]
    ys = [p.y for p in pts]
    zs = [p.z for p in pts]
    target = Vector(((min(xs) + max(xs)) * 0.5, (min(ys) + max(ys)) * 0.5, (min(zs) + max(zs)) * 0.5))

    elev = math.radians(elev_deg)
    yaw = math.radians(yaw_deg)
    # Kamera -> hedef birim yönü
    fwd = Vector((-math.cos(elev) * math.sin(yaw), math.cos(elev) * math.cos(yaw), -math.sin(elev))).normalized()
    right = fwd.cross(Vector((0.0, 0.0, 1.0))).normalized()
    up = right.cross(fwd).normalized()

    # Blender sensor_fit='AUTO' -> height >= width iken angle dikey FOV'dur
    tan_y = math.tan(math.radians(fov_deg) * 0.5)
    tan_x = tan_y * (width / float(height))
    kx = 1.0 - 2.0 * margin_x
    ky_top = 1.0 - 2.0 * margin_top
    ky_bot = 1.0 - 2.0 * margin_bot

    dist = 8.0
    for _ in range(3):
        req_dist = 2.0
        for p in pts:
            rel = p - target
            rx = rel.dot(right)
            ry = rel.dot(up)
            pd = rel.dot(fwd)
            dx = abs(rx) / (kx * tan_x) - pd
            dy = (ry / (ky_top * tan_y) - pd) if ry >= 0 else (-ry / (ky_bot * tan_y) - pd)
            if dx > req_dist:
                req_dist = dx
            if dy > req_dist:
                req_dist = dy
        dist = req_dist

        # Ekran projeksiyonunda yatayda tam ortala, dikeyde alt boşluğu hizala
        nxs = []
        nys = []
        for p in pts:
            rel = p - target
            depth = dist + rel.dot(fwd)
            nxs.append(rel.dot(right) / (depth * tan_x))
            nys.append(rel.dot(up) / (depth * tan_y))
        mid_nx = 0.5 * (min(nxs) + max(nxs))
        # Dikeyde nesneyi alt sınıra yakın, üstte doğal nefes payıyla hizala
        desired_bot = -1.0 + 2.0 * margin_bot
        shift_ny = min(nys) - desired_bot
        if max(nys) - shift_ny > (1.0 - 2.0 * margin_top):
            shift_ny = 0.5 * (min(nys) + max(nys))
        target = target + right * (mid_nx * dist * tan_x) + up * (shift_ny * dist * tan_y)

    return rc.create_deco_persp_camera(
        "DecoCam",
        dist=dist,
        target_z=target.z,
        yaw_deg=yaw_deg,
        fov_deg=fov_deg,
        elev_deg=elev_deg,
        target_x=target.x,
        target_y=target.y,
    )


# ---------------------------------------------------------------------------
# 18 Yol Kenarı 3D Bina ve Cisim Modelleri
# ---------------------------------------------------------------------------


def build_deco_faculty() -> tuple[int, int, float]:
    """YTÜ Fakülte Binası — derin 3D kütle, yan cephe pencereleri, çatı parapeti ve giriş saçağı."""
    m_wall = rc.make_gradient_mat("FacWall", (188, 180, 168), (222, 215, 204), 0.0, 3.6, roughness=0.72)
    m_plinth = rc.make_mat("FacPlinth", (138, 134, 128), roughness=0.80)
    m_trim = rc.make_mat("FacTrim", (158, 152, 144), roughness=0.68)
    m_roof = rc.make_gradient_mat("FacRoof", (102, 114, 130), (138, 150, 166), 3.3, 4.1, roughness=0.62)
    m_frame = rc.make_mat("FacFrame", (74, 82, 94), roughness=0.55)
    m_win = rc.make_glass_mat("FacWin", (42, 72, 102), (112, 154, 188), -0.35, 0.35)
    m_door = rc.make_mat("FacDoor", (78, 86, 98), roughness=0.48)
    m_hvac = rc.make_mat("FacHVAC", (166, 174, 182), roughness=0.58)

    # Ana 3D bina gövdesi (geniş + gerçek derinlik) + taş subasman
    rc.create_box("Plinth", (2.18, 1.88, 0.34), (0.0, 0.0, 0.17), m_plinth, 0.03)
    rc.create_box("Body", (2.06, 1.76, 3.36), (0.0, 0.0, 1.98), m_wall, 0.04)

    # Kat silmeleri (yatay 3D kuşaklar -> derinliği belirginleştirir)
    rc.create_box("Belt1", (2.14, 1.84, 0.10), (0.0, 0.0, 1.32), m_trim, 0.02)
    rc.create_box("Belt2", (2.14, 1.84, 0.10), (0.0, 0.0, 2.46), m_trim, 0.02)

    # Dikey köşe pilasterleri (mimari ritim)
    for px in (-0.98, 0.98):
        for py in (-0.84, 0.84):
            rc.create_box(f"Pil_{px:+.1f}_{py:+.1f}", (0.16, 0.16, 3.36), (px, py, 1.98), m_trim, 0.02)

    # Çıkıntılı çatı kornişi + parapet duvarı + çatı havalandırma ünitesi
    rc.create_box("Cornice", (2.28, 1.98, 0.18), (0.0, 0.0, 3.70), m_roof, 0.03)
    rc.create_box("Parapet", (2.12, 1.82, 0.24), (0.0, 0.0, 3.88), m_roof, 0.03)
    rc.create_box("RoofDeck", (1.92, 1.62, 0.12), (0.0, 0.0, 3.84), m_plinth, 0.02)
    rc.create_box("HVAC", (0.72, 0.56, 0.36), (-0.34, 0.18, 4.06), m_hvac, 0.03)

    # Ön cephe: 2 kat x 3 girintili/çerçeveli 3D pencere + denizlikler
    for rz in (1.88, 3.00):
        for wx in (-0.60, 0.0, 0.60):
            rc.create_box(f"WF_{rz:.1f}_{wx:+.1f}", (0.44, 0.10, 0.66), (wx, -0.87, rz), m_frame, 0.015)
            rc.create_box(f"WG_{rz:.1f}_{wx:+.1f}", (0.34, 0.08, 0.54), (wx, -0.89, rz), m_win, 0.01)
            rc.create_box(f"WS_{rz:.1f}_{wx:+.1f}", (0.50, 0.14, 0.06), (wx, -0.90, rz - 0.34), m_trim, 0.015)

    # Sağ yan cephe (+X): 3/4 açıda görünen gerçek yan pencereler!
    for rz in (1.88, 3.00):
        for wy in (-0.42, 0.42):
            rc.create_box(f"SWF_{rz:.1f}_{wy:+.1f}", (0.10, 0.46, 0.66), (1.02, wy, rz), m_frame, 0.015)
            rc.create_box(f"SWG_{rz:.1f}_{wy:+.1f}", (0.08, 0.36, 0.54), (1.04, wy, rz), m_win, 0.01)
            rc.create_box(f"SWS_{rz:.1f}_{wy:+.1f}", (0.14, 0.52, 0.06), (1.05, wy, rz - 0.34), m_trim, 0.015)

    # Zemin kat giriş portiği: merdiven, çerçeveli cam kapı, çıkıntılı saçak + iki kolon
    rc.create_box("Step1", (1.14, 0.52, 0.14), (0.0, -1.06, 0.07), m_plinth, 0.02)
    rc.create_box("DoorFrame", (0.76, 0.12, 1.02), (0.0, -0.87, 0.62), m_frame, 0.02)
    rc.create_box("DoorLeaf", (0.60, 0.08, 0.90), (0.0, -0.89, 0.58), m_door, 0.015)
    rc.create_box("Canopy", (1.18, 0.58, 0.14), (0.0, -1.10, 1.24), m_roof, 0.025)
    for cx in (-0.48, 0.48):
        rc.create_cylinder(f"Col_{cx:+.1f}", 0.055, 0.055, 1.06, (cx, -1.30, 0.65), (0, 0, 0), m_trim, 8)

    rc.create_contact_shadow(3.0, 2.7, -0.08)
    return 256, 512, 28.0


def build_deco_library_facade() -> tuple[int, int, float]:
    """Bölge 4 YTÜ Kütüphane Binası — derin 3D taş kütle, sıcak ışıklı uzun pencereler, kırma ahşap çatı."""
    m_cream = rc.make_gradient_mat("LibCream", (190, 174, 150), (224, 210, 186), 0.0, 3.6, roughness=0.74)
    m_stone = rc.make_mat("LibStone", (156, 142, 122), roughness=0.78)
    m_wood = rc.make_gradient_mat("LibWood", (92, 62, 44), (132, 94, 68), 0.0, 4.2, roughness=0.64)
    m_warm = rc.make_emissive_mat("LibWinWarm", (252, 216, 142), strength=1.35)
    m_dark = rc.make_mat("LibDark", (68, 48, 36), roughness=0.58)

    # Taş subasman ve ana 3D gövde
    rc.create_box("Base", (2.22, 1.92, 0.36), (0.0, 0.0, 0.18), m_stone, 0.03)
    rc.create_box("Body", (2.08, 1.78, 3.30), (0.0, 0.0, 1.96), m_cream, 0.04)

    # Taş payandalar / dikey kaburgalar (ön + yan cephede 3D kabartma)
    for px in (-0.98, -0.34, 0.34, 0.98):
        rc.create_box(f"ButtF_{px:+.2f}", (0.14, 0.14, 3.24), (px, -0.88, 1.94), m_stone, 0.02)
    for py in (-0.84, 0.0, 0.84):
        rc.create_box(f"ButtS_{py:+.2f}", (0.14, 0.14, 3.24), (1.03, py, 1.94), m_stone, 0.02)

    # Geniş ahşap saçak + 3D kırma çatı
    rc.create_box("Eave", (2.34, 2.04, 0.18), (0.0, 0.0, 3.64), m_wood, 0.03)
    create_gable_roof("GableRoof", 2.26, 1.96, 0.78, (0.0, 0.0, 3.72), m_wood)

    # Ön cephe: 3 uzun sıcak ışıklı girintili kütüphane penceresi + yatay kayıt + denizlik
    for wx in (-0.66, 0.0, 0.66):
        rc.create_box(f"WF_{wx:+.2f}", (0.44, 0.10, 1.72), (wx, -0.88, 2.38), m_wood, 0.02)
        rc.create_box(f"WG_{wx:+.2f}", (0.34, 0.06, 1.56), (wx, -0.925, 2.38), m_warm, 0.01)
        rc.create_box(f"WM_{wx:+.2f}", (0.38, 0.05, 0.06), (wx, -0.955, 2.46), m_dark, 0.01)
        rc.create_box(f"WS_{wx:+.2f}", (0.50, 0.16, 0.07), (wx, -0.94, 1.50), m_stone, 0.015)

    # Sağ yan cephe (+X): 2 uzun sıcak ışıklı kütüphane penceresi
    for wy in (-0.42, 0.42):
        rc.create_box(f"SWF_{wy:+.2f}", (0.10, 0.48, 1.72), (1.03, wy, 2.38), m_wood, 0.02)
        rc.create_box(f"SWG_{wy:+.2f}", (0.06, 0.36, 1.56), (1.075, wy, 2.38), m_warm, 0.01)
        rc.create_box(f"SWM_{wy:+.2f}", (0.05, 0.40, 0.06), (1.105, wy, 2.46), m_dark, 0.01)
        rc.create_box(f"SWS_{wy:+.2f}", (0.16, 0.54, 0.07), (1.09, wy, 1.50), m_stone, 0.015)

    # Giriş merdiveni + ahşap portik + çift kanatlı kapı
    rc.create_box("Steps", (1.16, 0.50, 0.16), (0.0, -1.08, 0.08), m_stone, 0.02)
    rc.create_box("EntFrame", (0.88, 0.16, 1.12), (0.0, -0.89, 0.70), m_wood, 0.025)
    rc.create_box("EntDoor", (0.68, 0.10, 0.96), (0.0, -0.91, 0.64), m_dark, 0.015)
    rc.create_box("EntCanopy", (1.22, 0.54, 0.14), (0.0, -1.10, 1.32), m_wood, 0.025)

    rc.create_contact_shadow(3.0, 2.7, -0.06)
    return 256, 512, 28.0


def build_deco_bus_stop() -> tuple[int, int, float]:
    """'41AT / RİNG' kampüs otobüs durağı — 3/4 derinlikli camlı modern durak + 3D perspektif tabela."""
    m_steel = rc.make_gradient_mat("BS_Steel", (72, 82, 96), (112, 124, 140), 0.0, 3.0, roughness=0.46)
    m_roof = rc.make_gradient_mat("BS_Roof", (82, 92, 108), (126, 138, 154), 2.5, 3.1, roughness=0.52)
    m_navy = rc.make_mat("BS_Navy", (32, 54, 102), roughness=0.45)
    m_yellow = rc.make_mat("BS_Yellow", (226, 178, 52), roughness=0.42)
    m_glass = rc.make_glass_mat("BS_Glass", (76, 122, 162), (156, 196, 224), -0.8, 0.8)
    m_wood = rc.make_gradient_mat("BS_Wood", (164, 122, 82), (206, 162, 114), 0.3, 0.9, roughness=0.68)
    m_slab = rc.make_mat("BS_Slab", (156, 162, 170), roughness=0.82)

    # Kaldırım platformu
    rc.create_box("Slab", (2.46, 1.36, 0.14), (0.0, 0.0, 0.07), m_slab, 0.02)

    # 4 ana çelik taşıyıcı kolon (ön + arka derinlikli)
    for cx in (-1.04, 1.04):
        for cy in (-0.48, 0.48):
            rc.create_box(f"Post_{cx:+.1f}_{cy:+.1f}", (0.11, 0.11, 2.66), (cx, cy, 1.44), m_steel, 0.015)
    rc.create_box("MidPost", (0.09, 0.09, 2.60), (0.0, 0.48, 1.42), m_steel, 0.015)

    # Arka cam panel + sağ yan cam panel (gerçek 3D derinlik hissi)
    rc.create_box("BackGlass", (1.98, 0.06, 2.18), (0.0, 0.46, 1.42), m_glass, 0.01)
    rc.create_box("SideGlassR", (0.06, 0.88, 2.18), (1.02, 0.0, 1.42), m_glass, 0.01)
    rc.create_box("SideGlassL", (0.06, 0.88, 2.18), (-1.02, 0.0, 1.42), m_glass, 0.01)
    # Alt & üst cam çıtaları
    rc.create_box("BackRailB", (2.06, 0.09, 0.08), (0.0, 0.48, 0.34), m_steel, 0.01)
    rc.create_box("SideRailBR", (0.09, 0.96, 0.08), (1.04, 0.0, 0.34), m_steel, 0.01)

    # Üst çıkıntılı çatı + lacivert alınlık kasası + sarı şerit + UV '41AT / RİNG' tabelası
    rc.create_box("Roof", (2.60, 1.56, 0.18), (0.0, -0.06, 2.90), m_roof, 0.03)
    rc.create_box("Fascia", (2.42, 1.32, 0.44), (0.0, -0.02, 2.60), m_navy, 0.02)
    rc.create_box("YellowTrim", (2.46, 1.36, 0.08), (0.0, -0.02, 2.81), m_yellow, 0.01)

    tex_path = TEX_DIR / "bus_stop_sign.png"
    if tex_path.exists():
        rc.create_textured_plate("SignPlate", 2.28, 0.40, (0.0, -0.69, 2.60), tex_path, roughness=0.40)

    # Durak içi 3D ahşap bank (oturak + sırtlık + ayaklar)
    for bx in (-0.64, 0.64):
        rc.create_box(f"BLeg_{bx:+.1f}", (0.08, 0.38, 0.44), (bx, 0.14, 0.34), m_steel, 0.01)
    for sy in (0.02, 0.24):
        rc.create_box(f"BSeat_{sy:.2f}", (1.56, 0.18, 0.07), (0.0, sy, 0.56), m_wood, 0.015)
    rc.create_box("BBack", (1.56, 0.07, 0.24), (0.0, 0.36, 0.84), m_wood, 0.015)

    rc.create_contact_shadow(3.1, 2.0, 0.0)
    return 256, 512, 22.0


def build_deco_pergola() -> tuple[int, int, float]:
    """Ahşap bahçe pergolası — 4 taş kaideli direk, çapraz kirişler, üst mertekler ve 3D sarmaşık."""
    m_w = rc.make_gradient_mat("PWood", (142, 104, 72), (186, 144, 104), 0.0, 3.2, roughness=0.72)
    m_wd = rc.make_mat("PWoodD", (112, 82, 56), roughness=0.75)
    m_st = rc.make_mat("PStone", (166, 160, 150), roughness=0.80)
    m_v1 = rc.make_mat("PVine1", (86, 138, 84), roughness=0.76)
    m_v2 = rc.make_mat("PVine2", (114, 164, 102), roughness=0.72)

    for sx in (-0.90, 0.90):
        for sy in (-0.64, 0.64):
            rc.create_box(f"Plinth_{sx:+.1f}_{sy:+.1f}", (0.28, 0.28, 0.34), (sx, sy, 0.17), m_st, 0.025)
            rc.create_box(f"Post_{sx:+.1f}_{sy:+.1f}", (0.15, 0.15, 2.66), (sx, sy, 1.62), m_wd, 0.02)
            # Üst köşe destek payandaları
            rc.create_box(
                f"Brace_{sx:+.1f}_{sy:+.1f}",
                (0.36, 0.10, 0.10),
                (sx * 0.80, sy, 2.68),
                m_wd,
                0.015,
                rot_deg=(0.0, 38.0 if sx < 0 else -38.0, 0.0),
            )

    # Yatay ana kirişler (ön, arka, sol, sağ)
    rc.create_box("BeamF", (2.28, 0.16, 0.20), (0.0, -0.64, 2.94), m_w, 0.02)
    rc.create_box("BeamB", (2.28, 0.16, 0.20), (0.0, 0.64, 2.94), m_w, 0.02)
    rc.create_box("BeamL", (0.14, 1.64, 0.16), (-0.90, 0.0, 2.86), m_wd, 0.02)
    rc.create_box("BeamR", (0.14, 1.64, 0.16), (0.90, 0.0, 2.86), m_wd, 0.02)

    # Üst çatı mertekleri (gölge oluşturan 5 derin ahşap çıta)
    for bx in (-0.88, -0.44, 0.0, 0.44, 0.88):
        rc.create_box(f"Rafter_{bx:+.2f}", (0.10, 1.76, 0.14), (bx, 0.0, 3.08), m_w, 0.02)

    # 3D katmanlı sarmaşık kümeleri
    rc.create_ico("V1", 0.34, (1.45, 0.95, 0.55), (-0.54, -0.48, 3.22), m_v1, 2)
    rc.create_ico("V2", 0.30, (1.35, 0.85, 0.52), (0.46, -0.36, 3.24), m_v2, 2)
    rc.create_ico("V3", 0.28, (1.20, 0.90, 0.50), (0.06, 0.28, 3.22), m_v1, 2)
    rc.create_ico("V4", 0.22, (0.85, 0.70, 0.95), (-0.86, -0.62, 2.66), m_v2, 1)

    rc.create_contact_shadow(2.7, 2.1, 0.0)
    return 256, 512, 25.0


def build_deco_stone_wall() -> tuple[int, int, float]:
    """Tarihi Davutpaşa sıcak taş bahçe duvarı — kalın 3D kütle, kabartma taşlar ve piramit başlıklı babalar."""
    m_st = rc.make_gradient_mat("SW1", (174, 154, 126), (212, 194, 166), 0.0, 1.5, roughness=0.80)
    m_st2 = rc.make_gradient_mat("SW2", (152, 134, 110), (188, 170, 144), 0.0, 1.6, roughness=0.82)
    m_base = rc.make_mat("SWBase", (138, 124, 106), roughness=0.86)

    rc.create_box("Plinth", (2.42, 0.78, 0.22), (0.0, 0.0, 0.11), m_base, 0.025)
    rc.create_box("Wall", (2.10, 0.60, 1.06), (0.0, 0.0, 0.68), m_st, 0.035)
    # Ön ve yan taş kabartma blokları
    for bx, bz in ((-0.46, 0.46), (0.32, 0.52), (-0.18, 0.86), (0.52, 0.88)):
        rc.create_box(f"Brick_{bx:+.2f}_{bz:.2f}", (0.44, 0.08, 0.22), (bx, -0.31, bz), m_st2, 0.018)
    rc.create_box("Cap", (2.26, 0.72, 0.16), (0.0, 0.0, 1.24), m_st2, 0.03)

    for sx in (-1.02, 1.02):
        rc.create_box(f"Pier_{sx:+.2f}", (0.42, 0.74, 1.48), (sx, 0.0, 0.74), m_st2, 0.03)
        rc.create_box(f"PierCap_{sx:+.2f}", (0.50, 0.82, 0.18), (sx, 0.0, 1.54), m_st, 0.03, taper_top=0.72)

    rc.create_contact_shadow(2.9, 1.35, 0.0)
    return 256, 256, 24.0


def build_deco_campus_fence() -> tuple[int, int, float]:
    """YTÜ kampüs demir/taş çiti — 3D kalın taş kaide, piramit başlıklı babalar ve mızraklı demir parmaklık."""
    m_stone = rc.make_gradient_mat("CF_Stone", (166, 166, 162), (204, 202, 196), 0.0, 1.5, roughness=0.78)
    m_cap = rc.make_mat("CF_Cap", (152, 152, 148), roughness=0.76)
    m_iron = rc.make_mat("CF_Iron", (56, 66, 78), roughness=0.44)

    rc.create_box("BaseWall", (2.28, 0.58, 0.52), (0.0, 0.0, 0.26), m_stone, 0.03)
    rc.create_box("BaseLedge", (2.36, 0.66, 0.10), (0.0, 0.0, 0.54), m_cap, 0.02)

    for sx in (-1.08, 1.08):
        rc.create_box(f"Pier_{sx:+.2f}", (0.38, 0.66, 1.38), (sx, 0.0, 0.69), m_stone, 0.03)
        rc.create_box(f"PierCap_{sx:+.2f}", (0.46, 0.74, 0.18), (sx, 0.0, 1.44), m_cap, 0.025, taper_top=0.76)

    # Yatay ferforje kuşaklar + dikey mızraklı çubuklar
    rc.create_box("RailBot", (1.92, 0.08, 0.07), (0.0, 0.0, 0.68), m_iron, 0.015)
    rc.create_box("RailTop", (1.92, 0.08, 0.08), (0.0, 0.0, 1.26), m_iron, 0.015)
    for i in range(7):
        px = -0.78 + i * 0.26
        rc.create_box(f"Bar_{i}", (0.055, 0.055, 0.72), (px, 0.0, 0.98), m_iron, 0.01)
        rc.create_cylinder(f"Tip_{i}", 0.045, 0.008, 0.14, (px, 0.0, 1.40), (0, 0, 0), m_iron, 4)

    rc.create_contact_shadow(2.9, 1.25, 0.0)
    return 256, 256, 22.0


def build_deco_column() -> tuple[int, int, float]:
    """Tarihi taş sütun (Bölge 3) — basamaklı kaide, yivli gövde ve klasik başlık."""
    m_st = rc.make_gradient_mat("ColSt", (184, 166, 138), (218, 202, 174), 0.0, 3.6, roughness=0.76)
    m_std = rc.make_mat("ColStD", (156, 140, 116), roughness=0.80)

    rc.create_box("Base1", (0.98, 0.98, 0.22), (0.0, 0.0, 0.11), m_std, 0.03)
    rc.create_box("Base2", (0.80, 0.80, 0.20), (0.0, 0.0, 0.30), m_st, 0.025)
    rc.create_cylinder("Torus", 0.36, 0.32, 0.16, (0.0, 0.0, 0.46), (0, 0, 0), m_std, 12)
    rc.create_cylinder("Shaft", 0.30, 0.25, 2.52, (0.0, 0.0, 1.78), (0, 0, 0), m_st, 12)
    rc.create_cylinder("Neck", 0.28, 0.34, 0.18, (0.0, 0.0, 3.10), (0, 0, 0), m_std, 12)
    rc.create_box("Abacus", (0.94, 0.94, 0.24), (0.0, 0.0, 3.30), m_st, 0.035)
    rc.create_box("Crown", (1.02, 1.02, 0.12), (0.0, 0.0, 3.46), m_std, 0.02)

    rc.create_contact_shadow(1.5, 1.5, 0.0)
    return 256, 512, 24.0


def build_deco_metro_sign() -> tuple[int, int, float]:
    """M1A metro yönlendirme totemi — kalın 3D çelik monolit + UV 'M1A' kırmızı başlık."""
    m_steel = rc.make_gradient_mat("MSteel", (128, 138, 152), (176, 186, 198), 0.2, 3.2, roughness=0.44, metallic=0.15)
    m_dark = rc.make_mat("MDark", (52, 60, 72), roughness=0.55)
    m_red = rc.make_gradient_mat("MRed", (166, 46, 52), (206, 66, 72), 2.8, 3.6, roughness=0.42)
    m_screen = rc.make_glass_mat("MScreen", (28, 38, 52), (58, 76, 98), -0.4, 0.4)

    rc.create_box("Plinth1", (0.96, 0.62, 0.16), (0.0, 0.0, 0.08), m_dark, 0.025)
    rc.create_box("Plinth2", (0.82, 0.48, 0.16), (0.0, 0.0, 0.24), m_dark, 0.025)
    rc.create_box("Body", (0.72, 0.34, 2.58), (0.0, 0.0, 1.60), m_steel, 0.04)
    # Yan dikey koyu dekor şeritleri (3D kalınlığı vurgular)
    for sx in (-0.36, 0.36):
        rc.create_box(f"SideTrim_{sx:+.2f}", (0.04, 0.24, 2.52), (sx, 0.0, 1.60), m_dark, 0.01)

    # Kırmızı üst küp + UV M1A rozeti
    rc.create_box("RedTop", (0.78, 0.38, 0.78), (0.0, 0.0, 3.24), m_red, 0.04)
    tex_path = TEX_DIR / "metro_m1a.png"
    if tex_path.exists():
        rc.create_textured_plate("M1APlate", 0.66, 0.66, (0.0, -0.20, 3.24), tex_path, roughness=0.38)

    # Girintili hat bilgi ekranı + alt yön şeridi
    rc.create_box("InfoFrame", (0.58, 0.08, 0.68), (0.0, -0.17, 2.18), m_dark, 0.015)
    rc.create_box("InfoGlass", (0.48, 0.06, 0.56), (0.0, -0.19, 2.18), m_screen, 0.01)
    rc.create_box("RedBand", (0.56, 0.06, 0.10), (0.0, -0.18, 1.48), m_red, 0.01)

    rc.create_contact_shadow(1.5, 1.2, 0.0)
    return 256, 512, 26.0


def build_deco_direction_sign() -> tuple[int, int, float]:
    """Kampüs yön tabelası — taş kaide, çelik direk, farklı açılı 3 kalın 3D yön oku + UV Türkçe yazılar."""
    m_base = rc.make_mat("DS_Base", (142, 150, 160), roughness=0.76)
    m_pole = rc.make_gradient_mat("DS_Pole", (58, 66, 78), (94, 104, 118), 0.2, 3.4, roughness=0.46)
    m_green = rc.make_mat("DS_Green", (56, 116, 76), roughness=0.52)
    m_ochre = rc.make_mat("DS_Ochre", (168, 126, 72), roughness=0.54)
    m_blue = rc.make_mat("DS_Blue", (52, 82, 130), roughness=0.52)

    rc.create_cylinder("Base", 0.34, 0.24, 0.34, (0.0, 0.0, 0.17), (0, 0, 0), m_base, 8)
    rc.create_cylinder("Pole", 0.075, 0.065, 3.12, (0.0, 0.0, 1.84), (0, 0, 0), m_pole, 8)
    rc.create_ico("Finial", 0.11, (1.0, 1.0, 1.15), (0.0, 0.0, 3.46), m_pole, 1)

    blades = [
        ("Top", 1, 2.90, 5.0, 0.08, m_green, "dir_orta_bahce.png"),
        ("Mid", -1, 2.38, -6.0, -0.08, m_ochre, "dir_tas_bina.png"),
        ("Bot", 1, 1.86, 4.0, 0.08, m_blue, "dir_kutuphane.png"),
    ]
    for label, pdir, z, rz, x_off, mat, tex_name in blades:
        # Okları direğin ön yüzüne (-Y) monte et ki direk yazının içinden geçmesin
        blade_y = -0.115
        create_arrow_blade(f"Blade_{label}", 1.56, 0.10, 0.38, pdir, (x_off, blade_y, z), rz, mat)
        tex_path = TEX_DIR / tex_name
        if tex_path.exists():
            rad = math.radians(rz)
            local_x = -0.10 if pdir > 0 else 0.10
            local_y = -0.056
            wx = x_off + local_x * math.cos(rad) - local_y * math.sin(rad)
            wy = blade_y + local_x * math.sin(rad) + local_y * math.cos(rad)
            rc.create_textured_plate(
                f"Text_{label}",
                1.22,
                0.31,
                (wx, wy, z),
                tex_path,
                rot_deg=(0.0, 0.0, rz),
                roughness=0.44,
            )

    rc.create_contact_shadow(1.2, 1.2, 0.0)
    return 256, 512, 18.0


def build_deco_turnstile() -> tuple[int, int, float]:
    """Metro paslanmaz turnike ünitesi — derin 3D metal gövdeler, kart okuyucu ve kırmızı kanatlar."""
    m_steel = rc.make_gradient_mat("TSteel", (142, 152, 166), (196, 206, 218), 0.0, 1.1, roughness=0.38, metallic=0.22)
    m_dark = rc.make_mat("TDark", (52, 60, 72), roughness=0.52)
    m_red = rc.make_glass_mat("TRedGlass", (166, 46, 52), (222, 92, 96), -0.35, 0.35)
    m_led = rc.make_emissive_mat("TLed", (82, 224, 134), strength=1.6)

    for sx in (-0.72, 0.72):
        rc.create_box(f"Pod_{sx:+.2f}", (0.38, 1.48, 0.96), (sx, 0.0, 0.48), m_steel, 0.05)
        rc.create_box(f"Top_{sx:+.2f}", (0.40, 1.50, 0.10), (sx, 0.0, 0.98), m_dark, 0.025)
        rc.create_box(f"Reader_{sx:+.2f}", (0.24, 0.26, 0.04), (sx, -0.46, 1.04), m_steel, 0.01)
        rc.create_box(f"Led_{sx:+.2f}", (0.18, 0.06, 0.05), (sx, -0.74, 0.88), m_led, 0.01)

    rc.create_box("FlapL", (0.50, 0.07, 0.66), (-0.28, -0.06, 0.56), m_red, 0.02)
    rc.create_box("FlapR", (0.50, 0.07, 0.66), (0.28, -0.06, 0.56), m_red, 0.02)

    rc.create_contact_shadow(2.3, 2.0, 0.0)
    return 256, 256, 24.0


def build_deco_bench() -> tuple[int, int, float]:
    """Yol kenarı 3D çıtalı ahşap kampüs bankı — dökme demir kolçaklar ve aralıklı ahşap çıtalar."""
    m_w = rc.make_gradient_mat("DBenchW", (156, 120, 84), (198, 162, 122), 0.3, 1.0, roughness=0.70)
    m_m = rc.make_mat("DBenchM", (66, 74, 86), roughness=0.48)

    for sx in (-0.86, 0.86):
        rc.create_box(f"LegF_{sx:+.2f}", (0.09, 0.10, 0.50), (sx, -0.22, 0.25), m_m, 0.015)
        rc.create_box(f"LegB_{sx:+.2f}", (0.09, 0.10, 0.50), (sx, 0.24, 0.25), m_m, 0.015)
        rc.create_box(f"SideBar_{sx:+.2f}", (0.09, 0.58, 0.08), (sx, 0.01, 0.46), m_m, 0.015)
        rc.create_box(f"BackPost_{sx:+.2f}", (0.08, 0.09, 0.54), (sx, 0.26, 0.72), m_m, 0.015, rot_deg=(-12.0, 0.0, 0.0))
        rc.create_box(f"Arm_{sx:+.2f}", (0.09, 0.52, 0.06), (sx, 0.02, 0.68), m_m, 0.015)

    # 3 ayrı oturak çıtası + 2 ayrı sırtlık çıtası
    for sy in (-0.20, 0.0, 0.20):
        rc.create_box(f"Seat_{sy:+.2f}", (2.12, 0.15, 0.065), (0.0, sy, 0.52), m_w, 0.015)
    rc.create_box("Back1", (2.12, 0.065, 0.14), (0.0, 0.26, 0.76), m_w, 0.015, rot_deg=(-12.0, 0.0, 0.0))
    rc.create_box("Back2", (2.12, 0.065, 0.14), (0.0, 0.30, 0.94), m_w, 0.015, rot_deg=(-12.0, 0.0, 0.0))

    rc.create_contact_shadow(2.6, 1.15, 0.0)
    return 256, 256, 26.0


def build_deco_fountain() -> tuple[int, int, float]:
    """Kampüs 3D kademeli taş süs havuzu — oyuk çanak, parlak su ve su fıskiyesi."""
    m_st = rc.make_gradient_mat("FStone", (162, 156, 146), (206, 200, 190), 0.0, 1.4, roughness=0.76)
    m_std = rc.make_mat("FStoneD", (134, 128, 120), roughness=0.80)
    m_wat = rc.make_glass_mat("FWater", (68, 138, 184), (146, 204, 236), -0.3, 0.3)

    rc.create_cylinder("StepBase", 1.18, 1.14, 0.14, (0.0, 0.0, 0.07), (0, 0, 0), m_std, 12)
    rc.create_cylinder("Basin", 1.02, 1.08, 0.38, (0.0, 0.0, 0.30), (0, 0, 0), m_st, 12)
    rc.create_cylinder("Rim", 1.12, 1.12, 0.08, (0.0, 0.0, 0.49), (0, 0, 0), m_st, 12)
    rc.create_cylinder("Water", 0.94, 0.94, 0.04, (0.0, 0.0, 0.535), (0, 0, 0), m_wat, 12)
    rc.create_cylinder("Pedestal", 0.30, 0.22, 0.68, (0.0, 0.0, 0.78), (0, 0, 0), m_std, 10)
    rc.create_cylinder("TopBowl", 0.26, 0.58, 0.24, (0.0, 0.0, 1.16), (0, 0, 0), m_st, 12)
    rc.create_cylinder("TopWater", 0.48, 0.48, 0.06, (0.0, 0.0, 1.26), (0, 0, 0), m_wat, 12)
    rc.create_ico("SplashMain", 0.18, (0.95, 0.95, 1.45), (0.0, 0.0, 1.46), m_wat, 2)
    rc.create_ico("SplashL", 0.10, (1.1, 0.9, 1.2), (-0.18, 0.0, 1.38), m_wat, 1)
    rc.create_ico("SplashR", 0.10, (1.1, 0.9, 1.2), (0.18, 0.0, 1.38), m_wat, 1)

    rc.create_contact_shadow(2.7, 2.7, 0.0)
    return 256, 256, 20.0


def build_deco_streetlamp() -> tuple[int, int, float]:
    """Modern kampüs sokak lambası — kademeli kaide, eğimli kol, 3D LED armatür başlığı."""
    m_pole = rc.make_gradient_mat("LPole", (76, 86, 100), (124, 136, 152), 0.0, 3.8, roughness=0.45, metallic=0.18)
    m_dark = rc.make_mat("LDark", (52, 60, 72), roughness=0.52)
    m_glow = rc.make_emissive_mat("LGlow", (252, 248, 224), strength=1.8)

    rc.create_cylinder("Base1", 0.26, 0.20, 0.22, (0.0, 0.0, 0.11), (0, 0, 0), m_dark, 8)
    rc.create_cylinder("Base2", 0.18, 0.12, 0.36, (0.0, 0.0, 0.38), (0, 0, 0), m_pole, 8)
    rc.create_cylinder("Pole", 0.085, 0.06, 3.16, (0.0, 0.0, 2.10), (0, 0, 0), m_pole, 10)
    rc.create_box("Arm", (0.96, 0.09, 0.09), (0.42, 0.0, 3.68), m_pole, 0.02, rot_deg=(0.0, -8.0, 0.0))
    rc.create_box("Brace", (0.44, 0.06, 0.06), (0.20, 0.0, 3.48), m_dark, 0.015, rot_deg=(0.0, -36.0, 0.0))
    rc.create_box("Head", (0.52, 0.28, 0.14), (0.80, 0.0, 3.70), m_dark, 0.03)
    rc.create_box("Bulb", (0.40, 0.20, 0.06), (0.80, 0.0, 3.62), m_glow, 0.01)

    rc.create_contact_shadow(1.1, 1.1, 0.0)
    return 256, 512, 22.0


def build_deco_lamp_warm() -> tuple[int, int, float]:
    """Klasik sıcak ışıklı kampüs fener lambası — dökme demir kaide, 4 direkli fener kafesi ve sivri çatı."""
    m_iron = rc.make_gradient_mat("WLIron", (48, 46, 46), (88, 84, 80), 0.0, 3.8, roughness=0.50, metallic=0.16)
    m_glow = rc.make_emissive_mat("WLGlow", (255, 214, 128), strength=2.0)

    rc.create_cylinder("Base1", 0.32, 0.24, 0.24, (0.0, 0.0, 0.12), (0, 0, 0), m_iron, 8)
    rc.create_cylinder("Base2", 0.22, 0.13, 0.42, (0.0, 0.0, 0.42), (0, 0, 0), m_iron, 8)
    rc.create_cylinder("Pole", 0.085, 0.06, 2.48, (0.0, 0.0, 1.82), (0, 0, 0), m_iron, 10)
    rc.create_cylinder("Tray", 0.14, 0.24, 0.14, (0.0, 0.0, 3.06), (0, 0, 0), m_iron, 6)
    rc.create_cylinder("LanternGlass", 0.18, 0.24, 0.42, (0.0, 0.0, 3.34), (0, 0, 0), m_glow, 6)
    # 4 köşe fener kafes çubuğu
    for ang in (45.0, 135.0, 225.0, 315.0):
        rad = math.radians(ang)
        rc.create_box(
            f"Cage_{int(ang)}",
            (0.04, 0.04, 0.44),
            (0.22 * math.cos(rad), 0.22 * math.sin(rad), 3.34),
            m_iron,
            0.008,
        )
    rc.create_cylinder("LanternCap", 0.34, 0.05, 0.26, (0.0, 0.0, 3.66), (0, 0, 0), m_iron, 6)
    rc.create_ico("Finial", 0.06, (1.0, 1.0, 1.3), (0.0, 0.0, 3.84), m_iron, 1)

    rc.create_contact_shadow(1.1, 1.1, 0.0)
    return 256, 512, 22.0


def build_deco_tree_01() -> tuple[int, int, float]:
    """Yuvarlak yumuşak kampüs ağacı — 3D katmanlı taç ve belirgin hacim."""
    m_tr = rc.make_gradient_mat("DTrunk1", (104, 76, 56), (144, 110, 84), 0.0, 2.0, roughness=0.82)
    m_l0 = rc.make_mat("DLeaf1d", (78, 126, 82), roughness=0.78)
    m_l1 = rc.make_mat("DLeaf1a", (102, 152, 102), roughness=0.74)
    m_l2 = rc.make_mat("DLeaf1b", (128, 178, 120), roughness=0.70)

    rc.create_cylinder("Root", 0.34, 0.22, 0.36, (0.0, 0.0, 0.18), (0, 0, 0), m_tr, 8)
    rc.create_cylinder("Trunk", 0.22, 0.14, 1.66, (0.0, 0.0, 1.08), (0, 0, 0), m_tr, 8)
    rc.create_ico("C_Bot", 0.88, (1.08, 1.00, 0.72), (0.04, 0.06, 2.08), m_l0, 2)
    rc.create_ico("C_Mid", 0.86, (1.04, 0.98, 0.86), (-0.06, -0.06, 2.48), m_l1, 2)
    rc.create_ico("C_L", 0.62, (1.00, 0.96, 0.90), (-0.54, -0.14, 2.66), m_l2, 2)
    rc.create_ico("C_R", 0.64, (1.00, 0.96, 0.88), (0.48, 0.10, 2.58), m_l1, 2)
    rc.create_ico("C_Top", 0.60, (1.02, 0.96, 0.86), (-0.04, -0.08, 3.08), m_l2, 2)

    rc.create_contact_shadow(2.2, 2.2, 0.0)
    return 256, 512, 20.0


def build_deco_tree_02() -> tuple[int, int, float]:
    """İnce uzun selvi / çam ağacı — 4 kademeli 3D koni yaprak katmanı."""
    m_tr = rc.make_gradient_mat("DTrunk2", (94, 70, 52), (132, 102, 78), 0.0, 1.4, roughness=0.84)
    m_l0 = rc.make_mat("DPine0", (64, 112, 82), roughness=0.78)
    m_l1 = rc.make_mat("DPine1", (84, 136, 98), roughness=0.74)
    m_l2 = rc.make_mat("DPine2", (106, 158, 116), roughness=0.70)

    rc.create_cylinder("Trunk", 0.22, 0.14, 1.24, (0.0, 0.0, 0.62), (0, 0, 0), m_tr, 8)
    rc.create_cylinder("Cone1", 0.94, 0.24, 1.10, (0.0, 0.0, 1.48), (0, 0, 0), m_l0, 9)
    rc.create_cylinder("Cone2", 0.78, 0.18, 1.06, (0.0, 0.0, 2.16), (0, 0, 0), m_l1, 9)
    rc.create_cylinder("Cone3", 0.60, 0.12, 0.98, (0.0, 0.0, 2.82), (0, 0, 0), m_l2, 9)
    rc.create_cylinder("Cone4", 0.40, 0.04, 0.84, (0.0, 0.0, 3.44), (0, 0, 0), m_l2, 9)

    rc.create_contact_shadow(2.1, 2.1, 0.0)
    return 256, 512, 18.0


def build_deco_tree_03() -> tuple[int, int, float]:
    """Bölge 3 altın saat / sonbahar tonlu 3D ağaç."""
    m_tr = rc.make_gradient_mat("DTrunk3", (102, 74, 54), (140, 104, 78), 0.0, 2.0, roughness=0.82)
    m_l0 = rc.make_mat("DAut0", (166, 114, 62), roughness=0.76)
    m_l1 = rc.make_mat("DAut1", (198, 146, 84), roughness=0.72)
    m_l2 = rc.make_mat("DAut2", (222, 178, 108), roughness=0.68)

    rc.create_cylinder("Root", 0.32, 0.22, 0.34, (0.0, 0.0, 0.17), (0, 0, 0), m_tr, 8)
    rc.create_cylinder("Trunk", 0.22, 0.14, 1.62, (0.0, 0.0, 1.04), (0, 0, 0), m_tr, 8)
    rc.create_ico("A_Bot", 0.86, (1.08, 0.98, 0.72), (0.05, 0.06, 2.06), m_l0, 2)
    rc.create_ico("A_Mid", 0.84, (1.06, 0.96, 0.82), (-0.04, -0.06, 2.46), m_l1, 2)
    rc.create_ico("A_L", 0.60, (1.00, 0.95, 0.88), (-0.52, -0.10, 2.60), m_l2, 2)
    rc.create_ico("A_R", 0.62, (1.00, 0.95, 0.86), (0.48, 0.08, 2.66), m_l1, 2)
    rc.create_ico("A_Top", 0.56, (1.00, 0.96, 0.84), (-0.06, -0.08, 3.04), m_l2, 2)

    rc.create_contact_shadow(2.2, 2.2, 0.0)
    return 256, 512, 20.0


def build_deco_tree_04() -> tuple[int, int, float]:
    """Geniş taçlı çınar ağacı — çatallı gövde ve 3D geniş yaprak katmanları."""
    m_tr = rc.make_gradient_mat("DTrunk4", (112, 90, 72), (148, 124, 102), 0.0, 2.2, roughness=0.82)
    m_l0 = rc.make_mat("DPlane0", (76, 124, 78), roughness=0.78)
    m_l1 = rc.make_mat("DPlane1", (98, 148, 96), roughness=0.74)
    m_l2 = rc.make_mat("DPlane2", (124, 172, 116), roughness=0.70)

    rc.create_cylinder("Root", 0.38, 0.28, 0.38, (0.0, 0.0, 0.19), (0, 0, 0), m_tr, 8)
    rc.create_cylinder("Trunk", 0.28, 0.20, 1.66, (0.0, 0.0, 1.08), (0, 0, 0), m_tr, 8)
    rc.create_cylinder("BranchL", 0.14, 0.10, 0.72, (-0.28, 0.0, 2.02), (0, -28, 0), m_tr, 7)
    rc.create_cylinder("BranchR", 0.14, 0.10, 0.72, (0.28, 0.0, 2.06), (0, 28, 0), m_tr, 7)

    rc.create_ico("P_BotL", 0.76, (1.22, 1.00, 0.68), (-0.48, 0.06, 2.34), m_l0, 2)
    rc.create_ico("P_BotR", 0.76, (1.20, 1.00, 0.68), (0.48, 0.08, 2.40), m_l0, 2)
    rc.create_ico("P_MidL", 0.72, (1.16, 0.96, 0.74), (-0.42, -0.10, 2.66), m_l1, 2)
    rc.create_ico("P_MidR", 0.70, (1.14, 0.96, 0.74), (0.44, -0.06, 2.74), m_l1, 2)
    rc.create_ico("P_Top", 0.72, (1.18, 0.98, 0.76), (0.0, -0.08, 3.10), m_l2, 2)

    rc.create_contact_shadow(2.5, 2.4, 0.0)
    return 256, 512, 20.0


DECO_BUILDERS = [
    ("deco_tree_01", build_deco_tree_01),
    ("deco_tree_02", build_deco_tree_02),
    ("deco_tree_03", build_deco_tree_03),
    ("deco_tree_04", build_deco_tree_04),
    ("deco_bench_01", build_deco_bench),
    ("deco_streetlamp_01", build_deco_streetlamp),
    ("deco_metro_sign_01", build_deco_metro_sign),
    ("deco_turnstile_01", build_deco_turnstile),
    ("deco_pergola_01", build_deco_pergola),
    ("deco_fountain_01", build_deco_fountain),
    ("deco_faculty_01", build_deco_faculty),
    ("deco_stone_wall_01", build_deco_stone_wall),
    ("deco_column_01", build_deco_column),
    ("deco_lamp_warm_01", build_deco_lamp_warm),
    ("deco_library_facade_01", build_deco_library_facade),
    ("deco_campus_fence_01", build_deco_campus_fence),
    ("deco_bus_stop_01", build_deco_bus_stop),
    ("deco_direction_sign_01", build_deco_direction_sign),
]


def main() -> None:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    for key, builder in DECO_BUILDERS:
        rc.clear_scene()
        w, h, yaw_deg = builder()
        rc.setup_deco_render(w, h)
        rc.setup_deco_lights()
        auto_fit_persp_camera(w, h, yaw_deg=yaw_deg)
        bpy.context.view_layer.update()
        bpy.context.scene.render.filepath = str(BUILD_DIR / f"{key}.png")
        bpy.ops.render.render(write_still=True)
        print(f"[RENDERED] {key} ({w}x{h}, 3D PERSP yaw={yaw_deg:.0f}deg)")


if __name__ == "__main__":
    main()
