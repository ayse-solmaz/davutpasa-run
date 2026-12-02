"""
Yol kenarı 3D tabela ve durak yüzeyleri için net UV doku PNG'leri üretir.
Çıktı: tools/_build/stage_c/tex/*.png (Blender tarafından 3D mesh'lere giydirilir).
"""

from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
TEX_DIR = ROOT / "tools" / "_build" / "stage_c" / "tex"


def load_font(size: int) -> ImageFont.FreeTypeFont:
    for path in (
        r"C:\Windows\Fonts\segoeuib.ttf",
        r"C:\Windows\Fonts\arialbd.ttf",
        r"C:\Windows\Fonts\calibrib.ttf",
    ):
        p = Path(path)
        if p.exists():
            return ImageFont.truetype(str(p), size)
    return ImageFont.load_default()


def make_plate_tex(
    out_path: Path,
    size: tuple[int, int],
    bg: tuple[int, int, int],
    text: str,
    text_color: tuple[int, int, int] = (248, 250, 255),
    font_size: int = 86,
    border_color: tuple[int, int, int] | None = None,
    top_stripe: tuple[int, int, int] | None = None,
) -> None:
    w, h = size
    im = Image.new("RGB", (w, h), bg)
    draw = ImageDraw.Draw(im)

    if top_stripe is not None:
        stripe_h = max(12, h // 6)
        draw.rectangle([0, 0, w, stripe_h], fill=top_stripe)

    if border_color is not None:
        draw.rectangle([4, 4, w - 5, h - 5], outline=border_color, width=5)

    font = load_font(font_size)
    bbox = draw.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    y_off = (h // 12) if top_stripe is not None else 0
    tx = (w - tw) // 2 - bbox[0]
    ty = (h - th) // 2 - bbox[1] + y_off

    # Hafif koyu gölge (okunurluk için)
    draw.text((tx + 3, ty + 3), text, font=font, fill=(14, 20, 32))
    draw.text((tx, ty), text, font=font, fill=text_color)
    im.save(out_path, format="PNG")


def main() -> None:
    TEX_DIR.mkdir(parents=True, exist_ok=True)
    # 1. Otobüs durağı alınlık tabelası
    make_plate_tex(
        TEX_DIR / "bus_stop_sign.png",
        size=(512, 160),
        bg=(32, 54, 102),
        text="41AT / RİNG",
        font_size=74,
        top_stripe=(226, 178, 52),
    )
    # 2. M1A metro totemi üst rozeti
    make_plate_tex(
        TEX_DIR / "metro_m1a.png",
        size=(256, 256),
        bg=(192, 56, 62),
        text="M1A",
        font_size=102,
        border_color=(232, 118, 122),
    )
    # 3. Kampüs yön tabelası 3 ok yüzeyi
    make_plate_tex(
        TEX_DIR / "dir_orta_bahce.png",
        size=(512, 128),
        bg=(56, 116, 76),
        text="Orta Bahçe",
        font_size=68,
    )
    make_plate_tex(
        TEX_DIR / "dir_tas_bina.png",
        size=(512, 128),
        bg=(168, 126, 72),
        text="Taş Bina",
        font_size=72,
    )
    make_plate_tex(
        TEX_DIR / "dir_kutuphane.png",
        size=(512, 128),
        bg=(52, 82, 130),
        text="Kütüphane",
        font_size=68,
    )
    print(f"[TEX] Generated 5 UV sign textures in {TEX_DIR}")


if __name__ == "__main__":
    main()
