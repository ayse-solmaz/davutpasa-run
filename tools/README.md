# Davutpaşa Run — Asset Üretim Araçları (`tools/`)

Bu klasör, `assets/` altındaki görsel ve ses varlıklarını indiren, işleyen, render eden ve doğrulayan betikleri içerir.

## Ortam Notları
- **Python:** 3.14+ (`Pillow` kurulu)
- **FFmpeg / FFprobe:** Sistem PATH üzerinde erişilebilir (mono OGG Vorbis kodlama ve süre kontrolü)
- **Blender:** `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`
- **Ham İndirmeler:** `tools/_downloads/` (`.gitignore` içinde, repoya girmez)
- **Marka Görselleri:** Kullanıcı Masaüstü `logolar` klasörü (Faz 5'te işlenecek)

## Betikler

1. **`tools/generate_placeholders.py`**
   Sözleşmedeki tüm anahtarlar için placeholder PNG ve mono OGG üretir. `assets/manifest.json` içinde `"placeholder": false` olan gerçek varlıkları **korur ve asla üzerine yazmaz**.
   ```powershell
   python tools/generate_placeholders.py
   ```

2. **`tools/fetch_kenney.py`**
   Kenney.nl paket sayfalarında CC0 1.0 lisansını doğrular ve ham zip dosyalarını `tools/_downloads/` altına indirip açar.
   ```powershell
   python tools/fetch_kenney.py
   ```

3. **`tools/render_kenney_env.py`**
   Kenney.nl CC0 3D kitlerindeki (`nature-kit`, `furniture-kit`, `city-kit-roads`) `.glb` modellerini Blender 5.3 ile 18° hafif yukarıdan sabit kamera, sol-üst yumuşak ışık, şeffaf arka plan ve alt-orta çapa ile sözleşme boyutlarında (`256×256` / `256×512`) render eder.
   ```powershell
   & "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python tools/render_kenney_env.py
   ```

4. **`tools/import_kenney_assets.py`**
   Kenney UI Pack + Game Icons, Prototype Textures (4 bölge paletine uyarlanmış 512×512 seamless zemin) ve 3 Kenney ses paketini (mono OGG, ≤ 1 sn) `assets/` altına işler ve `assets/manifest.json` dosyasını günceller.
   ```powershell
   python tools/import_kenney_assets.py
   ```

5. **`tools/make_contact_sheet.py`**
   Tüm `environment`, `ui` ve `ground` varlıklarını etiketli ızgara halinde `tools/preview/contact_sheet.png` olarak üretir.
   ```powershell
   python tools/make_contact_sheet.py
   ```

6. **`tools/verify_assets.py`**
   Tüm varlıkların dosya varlığını, boyutlarını, RGBA şeffaflığını, KB/süre limitlerini ve `generate_placeholders.py` çalıştırıldığında gerçek (`placeholder: false`) dosyaların SHA-256 ile ezilmediğini doğrular.
   ```powershell
   python tools/verify_assets.py
   ```
