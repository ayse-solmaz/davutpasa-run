# Davutpaşa Run — Asset Lisansları

Bu belge projedeki tüm görsel ve ses varlıklarının kaynağını ve lisans durumunu takip eder.
Harici varlıklar yalnızca **CC0 1.0 Universal** lisanslıdır; marka görselleri kullanıcı tarafından sağlanmıştır.

> **ÖNEMLİ HUKUKİ NOT:** Marka görselleri (SKY LAB, BinBin, 21co) sahiplerine aittir, mağaza yayınından önce ilgili marka/kurum sahiplerinden yazılı izin gerekir.

## Durum Özeti (142 Gerçek Varlık, 0 Placeholder)
- **Toplam Varlık:** 142 (**142 gerçek**, **0 placeholder**)
- **Orijinal Blender Varlıklar (104 dosya):**
  - 3 oyuncu karakteri (`char_01..03`, 48 kare)
  - 3 araç × 3 şerit görünümü (9 dosya, `#1B1F2A` dış hatlı, 30° perspektif)
  - 15 yüksek kontrastlı dış hatlı engel (`HIGH_BLOCK`, `LOW_JUMP`, `HIGH_DUCK`: `env_barrier_01`, `env_low_barrier_01`, `env_cone_row_01`, `env_overhead_beam_01`, `env_vending_01`, `env_bookshelf_01`, `env_gazebo_01`, `env_tree_01`, `env_railing_01`, `env_cat_01`, `env_desk_row_01`, `env_study_desk_01`, `env_bench_01`, `env_crowd_01`, `env_crowd_large_01`) + 2 kampüs dekoru (`env_metro_exit`, `env_stone_arch`)
  - 12 ortam öğrencisi (`crowd_01..05_walk_00..01`, `crowd_sit_01..02`)
  - 18 yol kenarı dekoru (`deco_tree_01..04`, `deco_bench_01`, `deco_streetlamp_01`, `deco_metro_sign_01`, `deco_turnstile_01`, `deco_pergola_01`, `deco_fountain_01`, `deco_faculty_01`, `deco_stone_wall_01`, `deco_column_01`, `deco_lamp_warm_01`, `deco_library_facade_01`, `deco_campus_fence_01`, `deco_bus_stop_01`, `deco_direction_sign_01`)
- **Orijinal 2D Stilize Varlıklar (16 dosya):** `sky_zone1..4`, `skyline_zone1..4`, `ground_zone1..4`, `sidewalk_zone1..4` (`tools/generate_stage_c_2d.py`).
- **CC0 Kenney Varlıklar (16 dosya):** 7 UI varlığı (`ui_btn_play`, `ui_btn_pause`, `ui_icon_mission`, `ui_shop_icon`, `ui_panel`, `ui_bar_frame`, `ui_bar_fill`), 9 ses efekti (`sfx_*`).
- **Kullanıcı Marka Görselleri (6 dosya):** `col_club_logo`, `col_binbin`, `col_21co`, `ui_icon_logo`, `ui_icon_binbin`, `ui_icon_21co`.

## Kullanıcı Marka Görselleri (`brand asset`)

Orijinal kaynak dosyalar `tools/_brand_originals/` altında tutulur ve `.gitignore` ile repo dışında bırakılır.

| Anahtar | Kaynak Dosya (Kullanıcı Sağladı) | Arka Plan İşlemi | Lisans / Hak Durumu | Tarih |
|---|---|---|---|---|
| `col_club_logo` | `skylablogo.png` (1275×1486, şeffaf PNG) | Şeffaf korundu + kontur/gölge | Marka görselleri sahiplerine aittir, mağaza yayınından önce izin gerekir | 2026-12-01 |
| `ui_icon_logo` | `skylablogo.png` (1275×1486, şeffaf PNG) | Şeffaf korundu (sade HUD) | Marka görselleri sahiplerine aittir, mağaza yayınından önce izin gerekir | 2026-12-01 |
| `col_binbin` | `binbinscooter.jpg` (1400×1400, JPEG) | Beyaz arka plan flood-fill + kontur/gölge | Marka görselleri sahiplerine aittir, mağaza yayınından önce izin gerekir | 2026-12-01 |
| `ui_icon_binbin` | `binbinlogosu.jpeg` (340×340, JPEG) | Dış beyaz flood-fill (sade HUD) | Marka görselleri sahiplerine aittir, mağaza yayınından önce izin gerekir | 2026-12-01 |
| `col_21co` | `21cobardakları.jpeg` (547×365, JPEG) | Kırpma + `rembg` (`bria-rmbg-2.0`) + kontur/gölge | Marka görselleri sahiplerine aittir, mağaza yayınından önce izin gerekir | 2026-12-01 |
| `ui_icon_21co` | `21cobardakları.jpeg` (547×365, JPEG) | Kırpma + `rembg` (`bria-rmbg-2.0`) (sade HUD) | Marka görselleri sahiplerine aittir, mağaza yayınından önce izin gerekir | 2026-12-01 |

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
