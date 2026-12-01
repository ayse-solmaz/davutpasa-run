# Davutpaşa Run — Asset Üretim Araçları (`tools/`)

Bu klasör, `assets/` altındaki tüm görsel ve ses varlıklarını tek paylaşılan yapılandırma üzerinden üreten, atomik olarak yerleştiren ve doğrulayan betikleri içerir.

## Ortam & Paylaşılan Yapılandırma
- **Paylaşılan Render Ayarları:** [`tools/render_config.py`](render_config.py) — kamera açısı (`18.0°`), portre açısı (`8.0°`), ortografik ölçekler, sol-üst güneş/dolgu ışığı yönü ve gücü tek yerde tanımlıdır. Tüm Blender betikleri bu dosyayı okur.
- **Blender:** `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`
- **Python / FFmpeg:** Python 3.14+ (`Pillow`), `ffmpeg` & `ffprobe`
- **Geçici Klasörler:** `tools/_downloads/` ve `tools/_build/` (`.gitignore` içinde; tüm render'lar önce `tools/_build/` altına yazılır, tamamlanınca `os.replace` ile `assets/` altına atomik taşınır).

## Hepsini Yeniden Üret (Tek Komut)
`tools/render_config.py` içinde kamera açısı veya ışık ayarı değiştirildiğinde tüm Blender + Kenney varlıklarını, önizleme sheet'lerini ve doğrulamayı tek seferde yeniden çalıştırır:
```powershell
python tools/rebuild_all.py
```

## Tekil Betik Komutları
```powershell
# 1. Tüm karakterler (char_01, char_02, char_03 — 48 PNG):
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python tools/blender_characters.py

# 2. Tüm araçlar (41AT, Ring, M1A Metro — 3 PNG + label_slot JSON):
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python tools/blender_vehicles.py

# 3. 4 özel çevre nesnesi (gazebo, cat, crowd, vending — 4 PNG):
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python tools/blender_env_custom.py

# 4. 7 Kenney GLB çevre nesnesi:
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python tools/render_kenney_env.py

# 5. Faz 4 önizleme (full_sheet.png) + atomik dağıtım + manifest güncelleme:
python tools/finalize_phase4.py --deploy

# 6. Doğrulama (boyut, şeffaflık, KB/süre ve gerçek dosya koruması):
python tools/verify_assets.py
```

## İETT 41AT Renk Referansı
- **Araştırma sonucu:** İstanbul **41AT (Ayazağa – Davutpaşa Y.T.Ü.)** hattı İETT'nin tek tip **sarı** kurumsal otobüs filosu ve sarı Özel Halk Otobüsü (ÖHO) standart rengiyle hizmet vermektedir.
- **Kaynaklar:** [iett.istanbul](https://iett.istanbul) (41AT hat bilgisi ve sefer türü tablosu), İETT tek tip sarı filo standardı. Mevcut sarı gövde (`RGB(238, 190, 38)`) gerçek 41AT rengiyle uyumlu olduğu için korundu.
