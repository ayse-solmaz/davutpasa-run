# Davutpaşa Run — Asset Lisansları

Bu belge projedeki tüm görsel ve ses varlıklarının kaynağını ve lisans durumunu takip eder.
Yalnızca **CC0 1.0 Universal** veya **orijinal üretim** varlıklar projeye eklenir.

## Durum Özeti (Faz 4 Pilot: Blender `char_01` + `veh_bus_41at_front`)
- **Toplam Varlık:** 87 (**43 gerçek**, **44 placeholder**)
- **Gerçek (Orijinal Blender) Varlıklar (17 dosya):** `char_01` (16 kare: `run` 8, `jump` 2, `slide` 1, `hit` 2, `binbin` 2, `portrait` 1) + `veh_bus_41at_front` (1760 üçgen, 512×512).
- **Gerçek (CC0 Kenney) Varlıklar (26 dosya):** 7 çevre nesnesi, 6 UI varlığı, 4 zemin dokusu, 9 ses efekti.
- **Placeholder Kalanlar (44 dosya):** `char_02` & `char_03` (32 kare), `veh_bus_ring_front` & `veh_metro_m1a_front` (2 araç), 4 çevre nesnesi (`env_gazebo_01`, `env_cat_01`, `env_crowd_01`, `env_vending_01`), 3 toplanabilir ve 3 marka UI ikonu (Faz 5).

## Orijinal Blender Üretimleri (`original (Blender)`)

| Kategori | Dosyalar | Üretim Betiği | Lisans | Tarih |
|---|---|---|---|---|
| Karakter (Pilot) | `assets/images/characters/char_01_*.png` (16 dosya) | `tools/blender_char_01.py` (Blender 5.3, kemik tabanlı) | Original / Project Asset | 2026-12-01 |
| Araç (Pilot) | `assets/images/vehicles/veh_bus_41at_front.png` (1 dosya, 1760 üçgen) | `tools/blender_veh_bus_41at.py` (Blender 5.3) | Original / Project Asset | 2026-12-01 |

## Harici CC0 Paketleri (Kenney.nl)

Tüm paketlerin hem web sayfasında hem de indirilen arşiv içindeki `License.txt` dosyasında **CC0 1.0 Universal (Public Domain)** lisansı doğrulandı. Ham arşivler `tools/_downloads/` altında tutulur ve `.gitignore` ile repo dışında bırakılır.

| Paket Adı | URL | Lisans | İndirme Tarihi | Projede Kullanılan Anahtarlar |
|---|---|---|---|---|
| Kenney Nature Kit | https://kenney.nl/assets/nature-kit | CC0 1.0 Universal | 2026-12-01 | `env_tree_01`, `env_railing_01` (GLB → Blender 18° ön render) |
| Kenney Furniture Kit | https://kenney.nl/assets/furniture-kit | CC0 1.0 Universal | 2026-12-01 | `env_bench_01`, `env_bookshelf_01`, `env_study_desk_01`, `env_desk_row_01` (GLB → Blender 18° ön render) |
| Kenney City Kit (Roads) | https://kenney.nl/assets/city-kit-roads | CC0 1.0 Universal | 2026-12-01 | `env_barrier_01` (GLB → Blender 18° ön render) |
| Kenney UI Pack | https://kenney.nl/assets/ui-pack | CC0 1.0 Universal | 2026-12-01 | `ui_btn_play`, `ui_btn_pause`, `ui_icon_mission`, `ui_panel`, `ui_bar_frame`, `ui_bar_fill` |
| Kenney Game Icons | https://kenney.nl/assets/game-icons | CC0 1.0 Universal | 2026-12-01 | `ui_btn_play` (play ikonu), `ui_btn_pause` (pause ikonu), `ui_icon_mission` (trophy ikonu) |
| Kenney Prototype Textures | https://kenney.nl/assets/prototype-textures | CC0 1.0 Universal | 2026-12-01 | `ground_zone1`, `ground_zone2`, `ground_zone3`, `ground_zone4` (bölge paletine uyarlanmış 512×512 seamless doku) |
| Kenney Interface Sounds | https://kenney.nl/assets/interface-sounds | CC0 1.0 Universal | 2026-12-01 | `sfx_collect_logo`, `sfx_zone`, `sfx_ui_click` |
| Kenney Digital Audio | https://kenney.nl/assets/digital-audio | CC0 1.0 Universal | 2026-12-01 | `sfx_jump`, `sfx_slide`, `sfx_binbin_on`, `sfx_coffee` |
| Kenney Impact Sounds | https://kenney.nl/assets/impact-sounds | CC0 1.0 Universal | 2026-12-01 | `sfx_hit`, `sfx_binbin_break` |

## Placeholder Kalan Varlıklar

| Kategori | Dosyalar | Kaynak | Lisans | Durum / Not |
|---|---|---|---|---|
| Karakterler | `char_02_*`, `char_03_*` (32 dosya) | original (`tools/generate_placeholders.py`) | Original / Project Asset | Placeholder (Pilot onayı sonrası Blender) |
| Araçlar | `veh_bus_ring_front.png`, `veh_metro_m1a_front.png` (2 dosya) | original (`tools/generate_placeholders.py`) | Original / Project Asset | Placeholder (Pilot onayı sonrası Blender) |
| Çevre (kalan) | `env_gazebo_01`, `env_cat_01`, `env_crowd_01`, `env_vending_01` (4 dosya) | original (`tools/generate_placeholders.py`) | Original / Project Asset | Placeholder (Pilot onayı sonrası Blender) |
| Toplanabilirler | `col_club_logo`, `col_binbin`, `col_21co` (3 dosya) | original (`tools/generate_placeholders.py`) | Original / Project Asset | Geometrik placeholder (Faz 5 kullanıcı marka görselleri) |
| Marka UI İkonları | `ui_icon_logo`, `ui_icon_binbin`, `ui_icon_21co` (3 dosya) | original (`tools/generate_placeholders.py`) | Original / Project Asset | Geometrik placeholder (Faz 5 kullanıcı marka görselleri) |
