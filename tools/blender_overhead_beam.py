"""
Davutpaşa Run — Fix 2: env_overhead_beam_01 (HIGH_DUCK, 256x256, üst kenara hizalı)
-----------------------------------------------------------------------------------
Yolun üstünden geçen alçak kırmızı-beyaz uyarı şeritli kiriş/tabela.
Alt kısmı tamamen şeffaf boşluk bırakılarak altından eğilerek/kayarak geçilebildiği
net biçimde gösterilir.

Kullanım:
    "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --python tools/blender_overhead_beam.py
"""

from __future__ import annotations

import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render_config as rc

BUILD_DIR = rc.ROOT / "tools" / "_build" / "overhead"


def build_overhead_beam() -> None:
    m_steel = rc.make_mat("BeamSteel", (52, 60, 72), roughness=0.58)
    m_steel_l = rc.make_mat("BeamSteelLight", (94, 104, 118), roughness=0.50)
    m_red = rc.make_mat("WarnRed", (232, 38, 44), roughness=0.45)
    m_white = rc.make_mat("WarnWhite", (246, 248, 252), roughness=0.48)
    m_beacon = rc.make_emissive_mat("WarnAmber", (255, 182, 32), strength=1.8)

    # Üst askı braketleri (üst kenardan sarkan çelik ayaklar)
    for sx in (-0.96, 0.96):
        rc.create_box(f"Hanger_{sx:+.2f}", (0.18, 0.24, 0.34), (sx, 0.0, 0.96), m_steel, bevel=0.02)
        rc.create_box(f"Flange_{sx:+.2f}", (0.26, 0.30, 0.08), (sx, 0.0, 0.80), m_steel_l, bevel=0.015)

    # Ana ağır çelik üst kiriş gövdesi (tüm şeridi kaplar)
    rc.create_box("BeamMain", (2.34, 0.34, 0.72), (0.0, 0.0, 0.44), m_steel, bevel=0.04)
    rc.create_box("BeamTopCap", (2.40, 0.38, 0.10), (0.0, 0.0, 0.80), m_steel_l, bevel=0.02)
    rc.create_box("BeamBotLip", (2.40, 0.38, 0.09), (0.0, 0.0, 0.06), m_steel_l, bevel=0.02)

    # Ön kırmızı-beyaz çapraz uyarı levhası
    rc.create_box("SignBack", (2.18, 0.10, 0.56), (0.0, -0.15, 0.44), m_white, bevel=0.015)
    for sx in (-0.82, -0.28, 0.28, 0.82):
        rc.create_box(
            f"Stripe_{sx:+.2f}",
            (0.24, 0.06, 0.56),
            (sx, -0.20, 0.44),
            m_red,
            bevel=0.005,
            rot_deg=(0, 26, 0),
        )

    # İki yanda dikkat çekici amber uyarı lambası
    for sx in (-1.04, 1.04):
        rc.create_ico(f"Lamp_{sx:+.2f}", 0.09, (1.0, 0.8, 1.0), (sx, -0.20, 0.44), m_beacon, subdiv=2)


def main() -> None:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    rc.clear_scene()
    rc.setup_vehicle_render(256, 256)
    rc.setup_vehicle_lights()

    build_overhead_beam()
    # 256x256 tuvalde üst yarıya temiz oturan kadraj (alt ~135px tamamen şeffaf!)
    ortho_scale = 2.58
    rc.create_ortho_camera(
        "BeamCam",
        ortho_scale=ortho_scale,
        elev_deg=rc.CAMERA_ELEVATION_DEG,
        dist=10.0,
        target_z=-0.12,
        from_front=False,
    )
    bpy.context.view_layer.update()
    out_png = BUILD_DIR / "env_overhead_beam_01.png"
    bpy.context.scene.render.filepath = str(out_png)
    bpy.ops.render.render(write_still=True)
    print(f"[RENDERED] {out_png}")


if __name__ == "__main__":
    main()
