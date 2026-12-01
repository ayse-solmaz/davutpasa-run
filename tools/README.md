# Davutpaşa Run — Asset Üretim Araçları (`tools/`)

Bu klasör, `assets/` altındaki görsel ve ses varlıklarını indiren, işleyen, Blender ile render eden ve doğrulayan betikleri içerir.

## Ortam Notları
- **Python:** 3.14+ (`Pillow` kurulu)
- **FFmpeg / FFprobe:** Sistem PATH üzerinde erişilebilir (mono OGG Vorbis kodlama ve süre kontrolü)
- **Blender:** `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`
- **Geçici / Ham Klasörler:** `tools/_downloads/` ve `tools/_build/` (`.gitignore` içinde, repoya girmez; render'lar önce `tools/_build/` içine yazılıp `assets/` altına atomik taşınır)
- **Marka Görselleri:** Kullanıcı Masaüstü `logolar` klasörü (Faz 5'te işlenecek)

## Faz 4 Pilot — Blender Yeniden Çalıştırma Komutları

### 1. `char_01` (16 kare, kemik tabanlı, 256×256)
```powershell
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python tools/blender_char_01.py
```

### 2. `veh_bus_41at_front` (1760 üçgen, 512×512 + `label_slot` hesabı)
```powershell
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python tools/blender_veh_bus_41at.py
```

### 3. Pilot Önizleme (`pilot_sheet.png` + `char_01_run.gif`) ve Atomik Dağıtım
```powershell
# Sadece önizleme (assets/ altına dokunmaz):
python tools/finalize_pilot.py

# Önizleme + assets/ altına atomik taşıma + manifest.json güncelleme:
python tools/finalize_pilot.py --deploy
```

## Diğer Betikler
- `python tools/generate_placeholders.py` — Eksik placeholder PNG/OGG üretir (`placeholder: false` gerçek dosyaları korur, asla ezmez).
- `python tools/fetch_kenney.py` — Kenney.nl CC0 paketlerini lisans doğrulamasıyla `tools/_downloads/` altına indirir.
- `& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python tools/render_kenney_env.py` — Kenney 3D `.glb` çevre modellerini 18° sabit kameradan render eder.
- `python tools/import_kenney_assets.py` — Kenney UI, zemin ve ses varlıklarını işler ve `manifest.json` günceller.
- `python tools/make_contact_sheet.py` — `tools/preview/contact_sheet.png` üretir.
- `python tools/verify_assets.py` — Boyut, şeffaflık, KB/süre limitleri ve gerçek dosya korumasını (SHA-256) doğrular.
