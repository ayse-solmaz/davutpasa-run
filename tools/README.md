# Davutpaşa Run — Asset Üretim Araçları (`tools/`)

Bu klasör, `assets/` altındaki tüm görsel ve ses varlıklarını tek paylaşılan yapılandırma üzerinden üreten, atomik olarak yerleştiren ve doğrulayan betikleri içerir.

## Ortam & Paylaşılan Yapılandırma
- **Paylaşılan Render Ayarları:** [`tools/render_config.py`](render_config.py)
  - Karakter & çevre: `18°` ortografik kamera, sol-üst yumuşak güneş + dolgu.
  - Araçlar (`VEHICLE_CAMERA`, `VEHICLE_LIGHTING`): `30°` FOV, `20°` yükseklik gerçek perspektif kamera, `±15°` yan şerit görünümleri, 3-nokta ışık + EEVEE GTAO + yumuşak temas gölgesi.
- **Blender:** `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`
- **Python / FFmpeg / rembg:** Python 3.14+ (`Pillow`, `rembg`, `onnxruntime`), `ffmpeg` & `ffprobe`
- **Geçici / Kaynak Klasörler (`.gitignore` içinde):** `tools/_downloads/`, `tools/_build/`, `tools/_brand_originals/`

## Hepsini Yeniden Üret (Tek Komut)
```powershell
python tools/rebuild_all.py
```

## Marka Görselleri (`tools/process_brand.py`)
`tools/_brand_originals/` içindeki orijinallere dokunmadan 6 marka anahtarını (`col_club_logo`, `col_binbin`, `col_21co`, `ui_icon_logo`, `ui_icon_binbin`, `ui_icon_21co`) 128×128 (8 px kenar boşluğu) olarak işler, `tools/preview/brand_sheet.png` üretir ve `--deploy` ile atomik taşır:
```powershell
python tools/process_brand.py --deploy
```

## Doğrulama Kuralları (`tools/verify_assets.py`)
```powershell
python tools/verify_assets.py
```
- Tüm 95 varlık için dosya varlığı, tuval boyutu, RGBA şeffaflık, boyut limiti (PNG ≤ 300 KB, OGG ≤ 100 KB, ses ≤ 1.0 sn) ve `generate_placeholders.py` gerçek dosya koruması (SHA-256) denetlenir.
- **Alt boşluk ≤ 2 px kuralı:** Yalnızca zemine basan `characters` (`*_portrait` hariç), `vehicles` ve `environment` sprite'larına uygulanır. Zemine basan nesne olmayan `collectibles` (`col_club_logo`, `col_binbin`, `col_21co`) ve `ui` ikonları (`ui_icon_logo`, `ui_icon_binbin`, `ui_icon_21co` dahil) bu kontrolden **muaftır**.

## İETT 41AT Renk Referansı
- **Araştırma sonucu:** İstanbul **41AT (Ayazağa – Davutpaşa Y.T.Ü.)** hattı İETT'nin ana filosundaki standart **sarı** şehir otobüsleri (ve dönemsel ÖHO araçları) ile çalışmaktadır. İETT'nin resmi hat sayfasında (`https://iett.istanbul/RouteDetail?hkod=41AT`) hat için ayrı bir mor/turkuaz otobüs rengi bulunmamakta; sefer tablosundaki siyah/kırmızı renkler yalnızca İETT / ÖHO işletmecisini ayırmaktadır.
- **Karar:** Mevcut İETT sarı boya düzeni (`RGB(196, 146, 22)` → `RGB(248, 206, 58)`) gerçek 41AT filosuyla uyumlu olduğu için korundu.
