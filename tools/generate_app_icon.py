#!/usr/bin/env python3
"""Generate Android launcher icons (mipmap-*) from the master 1:1 app icon.

Usage:
    python tools/generate_app_icon.py [source_image]

Defaults to ``docs/app_icon.jpg`` and writes ``ic_launcher.png`` into each
``android/app/src/main/res/mipmap-*`` density bucket. Uses Pillow when
installed, otherwise falls back to Windows .NET System.Drawing via PowerShell.
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_SOURCE = ROOT / "docs" / "app_icon.jpg"
ANDROID_RES = ROOT / "android" / "app" / "src" / "main" / "res"

MIPMAP_SIZES: dict[str, int] = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}


def resize_with_pillow(src: Path, targets: list[tuple[Path, int]]) -> None:
    from PIL import Image  # type: ignore[import-not-found]

    with Image.open(src) as img:
        img = img.convert("RGBA")
        for dst, size in targets:
            dst.parent.mkdir(parents=True, exist_ok=True)
            resized = img.resize((size, size), Image.Resampling.LANCZOS)
            resized.save(dst, format="PNG", optimize=True)


def resize_with_dotnet(src: Path, targets: list[tuple[Path, int]]) -> None:
    lines = [
        "Add-Type -AssemblyName System.Drawing",
        f"$src = [System.Drawing.Image]::FromFile('{src.resolve()}')",
        "try {",
    ]
    for dst, size in targets:
        dst.parent.mkdir(parents=True, exist_ok=True)
        lines.extend(
            [
                f"  $bmp = New-Object System.Drawing.Bitmap({size}, {size})",
                "  $g = [System.Drawing.Graphics]::FromImage($bmp)",
                "  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic",
                "  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality",
                "  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality",
                "  $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality",
                f"  $g.DrawImage($src, 0, 0, {size}, {size})",
                f"  $bmp.Save('{dst.resolve()}', [System.Drawing.Imaging.ImageFormat]::Png)",
                "  $g.Dispose()",
                "  $bmp.Dispose()",
            ]
        )
    lines.extend(["} finally {", "  $src.Dispose()", "}"])

    script = "\n".join(lines)
    subprocess.run(
        ["powershell", "-NoProfile", "-Command", script],
        check=True,
    )


def main() -> int:
    src = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_SOURCE
    if not src.exists():
        print(f"Source icon not found: {src}", file=sys.stderr)
        return 1

    targets = [
        (ANDROID_RES / folder / "ic_launcher.png", size)
        for folder, size in MIPMAP_SIZES.items()
    ]

    try:
        resize_with_pillow(src, targets)
        backend = "Pillow"
    except ModuleNotFoundError:
        resize_with_dotnet(src, targets)
        backend = ".NET System.Drawing"

    for dst, size in targets:
        print(f"Wrote {dst.relative_to(ROOT)} ({size}x{size}) via {backend}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
