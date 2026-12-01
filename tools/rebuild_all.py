"""
Davutpaşa Run — Tek Komutla Tüm Asset'leri Yeniden Üret (`tools/rebuild_all.py`)
-------------------------------------------------------------------------------
`tools/render_config.py` ayarları (kamera açısı, ışık yönü/gücü vb.) değiştiğinde
tüm Blender varlıklarını (Kenney GLB çevre + 3 karakter + 3 araç + 4 özel çevre),
Kenney UI/zemin/ses varlıklarını, önizleme sheet'lerini ve doğrulamayı tek seferde
yeniden çalıştırır.

Kullanım:
    python tools/rebuild_all.py
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render_config as rc

ROOT = rc.ROOT
BLENDER = str(rc.BLENDER_EXE)
PY = sys.executable


def run(cmd: list[str], label: str) -> None:
    print(f"\n=== [{label}] ===")
    subprocess.run(cmd, cwd=str(ROOT), check=True)


def main() -> None:
    run([BLENDER, "--background", "--python", "tools/render_kenney_env.py"], "Kenney GLB Env (7)")
    run([PY, "tools/import_kenney_assets.py"], "Kenney UI + Ground + Audio")
    run([BLENDER, "--background", "--python", "tools/blender_characters.py"], "Blender Characters (char_01..03)")
    run([BLENDER, "--background", "--python", "tools/blender_vehicles.py"], "Blender Vehicles (41AT, Ring, M1A)")
    run([BLENDER, "--background", "--python", "tools/blender_env_custom.py"], "Blender Custom Env (4)")
    run([PY, "tools/finalize_phase4.py", "--deploy"], "Atomic Deploy + Full Sheet")
    run([PY, "tools/make_contact_sheet.py"], "Contact Sheet")
    run([PY, "tools/verify_assets.py"], "Verify All Assets")
    print("\nALL ASSETS REBUILT AND VERIFIED.")


if __name__ == "__main__":
    main()
