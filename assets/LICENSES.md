# Davutpaşa Run — Asset Lisansları

Bu belge projedeki tüm görsel ve ses varlıklarının kaynağını ve lisans durumunu takip eder.
Yalnızca **CC0 1.0 Universal** veya **orijinal üretim** varlıklar projeye eklenir.

## Durum Özeti (Faz 4 Tamamlandı + Hacimli Araçlar & Yan Şerit Varyantları)
- **Toplam Varlık:** 95 (**89 gerçek**, **6 placeholder**)
- **Gerçek (Orijinal Blender) Varlıklar (63 dosya):**
  - 3 karakter (`char_01`, `char_02`, `char_03`, her biri 16 kare = 48 dosya)
  - 3 araç × 3 şerit görünümü (`veh_bus_41at_front*`, `veh_bus_ring_front*`, `veh_metro_m1a_front*` = 9 dosya)
  - 6 özel çevre nesnesi (`env_gazebo_01`, `env_cat_01`, `env_crowd_01`, `env_vending_01`, `env_metro_exit`, `env_stone_arch` = 6 dosya)
- **Gerçek (CC0 Kenney) Varlıklar (26 dosya):** 7 çevre nesnesi, 6 UI varlığı, 4 zemin dokusu, 9 ses efekti.
- **Placeholder Kalanlar (6 dosya — yalnızca marka/kulüp ikonları, Faz 5):**
  `col_club_logo`, `col_binbin`, `col_21co`, `ui_icon_logo`, `ui_icon_binbin`, `ui_icon_21co`.

## Orijinal Blender Üretimleri (`original (Blender)`)

| Kategori | Dosyalar | Üretim Betiği | Lisans | Tarih |
|---|---|---|---|---|
| Karakterler | `assets/images/characters/char_01..03_*.png` (48 dosya) | `tools/blender_characters.py` (Blender 5.3, kemik tabanlı) | Original / Project Asset | 2026-12-01 |
| Araçlar | `veh_bus_41at_front/_left/_right` (2642 tris), `veh_bus_ring_front/_left/_right` (2054 tris), `veh_metro_m1a_front/_left/_right` (1662 tris) — 9 dosya | `tools/blender_vehicles.py` (Blender 5.3, 30° perspektif + 3-nokta ışık) | Original / Project Asset | 2026-12-01 |
| Özel Çevre | `env_gazebo_01`, `env_cat_01`, `env_crowd_01`, `env_vending_01`, `env_metro_exit`, `env_stone_arch` (6 dosya) | `tools/blender_env_custom.py` (Blender 5.3) | Original / Project Asset | 2026-12-01 |

## Harici CC0 Paketleri (Kenney.nl)

Tüm paketlerin hem web sayfasında hem de indirilen arşiv içindeki `License.txt` dosyasında **CC0 1.0 Universal (Public Domain)** lisansı doğrulandı. Ham arşivler `tools/_downloads/` altında tutulur ve `.gitignore` ile repo dışında bırakılır.

| Paket Adı | URL | Lisans | İndirme Tarihi | Projede Kullanılan Anahtarlar |
|---|---|---|---|---|
| Kenney Nature Kit | https://kenney.nl/assets/nature-kit | CC0 1.0 Universal | 2026-12-01 | `env_tree_01`, `env_railing_01` (GLB → Blender 18° ön render) |
| Kenney Furniture Kit | https://kenney.nl/assets/furniture-kit | CC0 1.0 Universal | 2026-12-01 | `env_bench_01`, `env_bookshelf_01`, `env_study_desk_01`, `env_desk_row_01` (GLB → Blender 18° ön render) |
| Kenney City Kit (Roads) | https://kenney.nl/assets/city-kit-roads | CC0 1.0 Universal | 2026-12-01 | `env_barrier_01` (GLB → Blender 18° ön render) |
| Kenney UI Pack | https://kenney.nl/assets/ui-pack | CC0 1.0 Universal | 2026-12-01 | `ui_btn_play`, `ui_btn_pause`, `ui_icon_mission`, `ui_panel`, `ui_bar_frame`, `ui_bar_fill` |
| Kenney Game Icons | https://kenney.nl/assets/game-icons | CC0 1.0 Universal | 2026-12-01 | `ui_btn_play`, `ui_btn_pause`, `ui_icon_mission` ikonları |
| Kenney Prototype Textures | https://kenney.nl/assets/prototype-textures | CC0 1.0 Universal | 2026-12-01 | `ground_zone1`, `ground_zone2`, `ground_zone3`, `ground_zone4` (512×512 seamless) |
| Kenney Interface Sounds | https://kenney.nl/assets/interface-sounds | CC0 1.0 Universal | 2026-12-01 | `sfx_collect_logo`, `sfx_zone`, `sfx_ui_click` |
| Kenney Digital Audio | https://kenney.nl/assets/digital-audio | CC0 1.0 Universal | 2026-12-01 | `sfx_jump`, `sfx_slide`, `sfx_binbin_on`, `sfx_coffee` |
| Kenney Impact Sounds | https://kenney.nl/assets/impact-sounds | CC0 1.0 Universal | 2026-12-01 | `sfx_hit`, `sfx_binbin_break` |

## Placeholder Kalan Varlıklar (Faz 5 Marka Görselleri)

| Kategori | Dosyalar | Kaynak | Lisans | Durum |
|---|---|---|---|---|
| Toplanabilirler | `col_club_logo.png`, `col_binbin.png`, `col_21co.png` | original (`tools/generate_placeholders.py`) | Original / Project Asset | Geometrik placeholder (Faz 5) |
| Marka UI İkonları | `ui_icon_logo.png`, `ui_icon_binbin.png`, `ui_icon_21co.png` | original (`tools/generate_placeholders.py`) | Original / Project Asset | Geometrik placeholder (Faz 5) |
