"""
Kenney.nl CC0 paketlerini lisans doğrulaması yaparak tools/_downloads/ altına indirir.
"""

from __future__ import annotations

import http.cookiejar
import json
import re
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DL_DIR = ROOT / "tools" / "_downloads"

CANDIDATE_PACKS = [
    "ui-pack",
    "game-icons",
    "interface-sounds",
    "impact-sounds",
    "digital-audio",
    "foliage-sprites",
    "prototype-textures",
    "city-kit-roads",
    "nature-kit",
    "furniture-kit",
]

UA = {"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"}
CJ = http.cookiejar.CookieJar()
OPENER = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(CJ))


def fetch_text(url: str, extra_headers: dict[str, str] | None = None) -> str:
    headers = dict(UA)
    if extra_headers:
        headers.update(extra_headers)
    req = urllib.request.Request(url, headers=headers)
    with OPENER.open(req, timeout=20) as resp:
        return resp.read().decode("utf-8", errors="ignore")


def download_file(url: str, dest: Path, referer: str) -> None:
    headers = dict(UA)
    headers["Referer"] = referer
    req = urllib.request.Request(url, headers=headers)
    with OPENER.open(req, timeout=90) as resp, dest.open("wb") as f:
        while True:
            chunk = resp.read(65536)
            if not chunk:
                break
            f.write(chunk)


def main() -> None:
    DL_DIR.mkdir(parents=True, exist_ok=True)
    results = []

    for slug in CANDIDATE_PACKS:
        page_url = f"https://kenney.nl/assets/{slug}"
        try:
            html = fetch_text(page_url)
        except Exception as e:
            print(f"[SKIP] {slug}: page fetch error: {e}")
            continue

        # Lisans doğrulaması (CC0 1.0 Universal)
        has_cc0 = (
            "creativecommons.org/publicdomain/zero/1.0" in html
            or "CC0 1.0" in html
            or "Public Domain" in html
        )
        dl_id_m = re.search(r"data-download-id=['\"]([a-f0-9]+)['\"]", html)
        title_m = re.search(r"<title>(.*?)</title>", html, re.S)
        title = title_m.group(1).strip().replace(" · Kenney", "") if title_m else slug

        if not has_cc0:
            print(f"[REJECT] {slug}: CC0 license not verified on page!")
            continue
        if not dl_id_m:
            print(f"[SKIP] {slug}: data-download-id not found")
            continue

        dl_id = dl_id_m.group(1)
        zip_path = DL_DIR / f"{slug}.zip"
        extract_dir = DL_DIR / slug
        zip_url = ""

        if not zip_path.exists():
            link_json = json.loads(
                fetch_text(
                    f"https://kenney.nl/download-link/{dl_id}",
                    extra_headers={"Referer": page_url, "Accept": "application/json"},
                )
            )
            zip_url = link_json.get("url") or link_json.get("download") or ""
            if not zip_url:
                print(f"[SKIP] {slug}: download-link response had no url: {link_json}")
                continue
            print(f"[DL] {slug} ({title})")
            download_file(zip_url, zip_path, referer=page_url)
        else:
            print(f"[CACHED] {slug}")

        if not extract_dir.exists():
            extract_dir.mkdir(parents=True, exist_ok=True)
            with zipfile.ZipFile(zip_path, "r") as zf:
                zf.extractall(extract_dir)

        # License.txt içini de kontrol et
        lic_files = list(extract_dir.rglob("License.txt"))
        lic_verified = False
        if lic_files:
            lic_txt = lic_files[0].read_text(encoding="utf-8", errors="ignore")
            lic_verified = "CC0" in lic_txt or "Creative Commons Zero" in lic_txt

        pngs = list(extract_dir.rglob("*.png"))
        oggs = list(extract_dir.rglob("*.ogg"))
        glbs = list(extract_dir.rglob("*.glb"))

        info = {
            "slug": slug,
            "title": title,
            "page_url": page_url,
            "zip_url": zip_url,
            "license_page_cc0": has_cc0,
            "license_file_cc0": lic_verified,
            "png_count": len(pngs),
            "ogg_count": len(oggs),
            "glb_count": len(glbs),
        }
        results.append(info)
        print(
            f"   OK: CC0(page={has_cc0}, file={lic_verified}) | "
            f"png={len(pngs)}, ogg={len(oggs)}, glb={len(glbs)}"
        )

    (DL_DIR / "packs_meta.json").write_text(
        json.dumps(results, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"\nSaved metadata for {len(results)} CC0 packs to tools/_downloads/packs_meta.json")


if __name__ == "__main__":
    main()
