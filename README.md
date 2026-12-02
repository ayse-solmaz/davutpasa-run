# Davutpaşa Run

YTÜ Davutpaşa kampüsünde geçen, Flutter + [Flame](https://flame-engine.org/) ile yazılmış 3 şeritli sonsuz koşu oyunu.
Oyuncu dört bölgeden geçer (Kampüs Yolu & Metro → Orta Bahçe → Taş Bina → Kütüphane), engellerden kaçar,
kulüp logoları toplar, BinBin scooter ve 21co kahve güçlendirmelerini kullanır, görevleri tamamlar.

## Çalıştırma

```powershell
flutter pub get
flutter run                 # bağlı cihaz / emülatör
flutter run -d windows      # masaüstü (Visual Studio "Desktop development with C++" gerekir)
flutter run -d chrome       # web
```

Ortam sorunlarını görmek için: `flutter doctor`.

## Kontroller

| Eylem | Klavye | Dokunmatik |
|---|---|---|
| Sola / sağa şerit | `A` `D` / `←` `→` | yatay kaydırma |
| Zıpla | `W` / `↑` | yukarı kaydırma |
| Kay | `S` / `↓` | aşağı kaydırma |
| BinBin kullan | `Space` / `E` | HUD'daki BinBin düğmesi |
| Duraklat / devam | `Esc` / `P` | HUD'daki duraklat düğmesi |
| Başla / tekrar oyna | `Enter` / `Space` | menü düğmeleri |

Yalnızca debug derlemelerinde: `1` `2` `3` karakter değiştir, `C` karakter seçimi, `N` sonraki bölge,
`G` tüm güçlendirmeler, `V` araç vitrini, `O` engel vitrini.

## Proje yapısı

```
lib/
├─ main.dart                  Uygulama girişi, GameWidget ve overlay kayıtları
├─ ui/                        Flutter overlay'leri: menü, karakter seçimi, HUD (ui/hud/), duraklat, oyun sonu
├─ core/
│  ├─ game.dart               Oyun döngüsü; sistemleri koordine eder, oyun komutlarını sunar
│  ├─ game_state.dart         UI'nin izlediği anlık durum (ChangeNotifier) — diske yazmaz
│  ├─ progression_service.dart  Sistemler ↔ GameState ↔ SaveSystem köprüsü (tek geçiş noktası)
│  ├─ render/world_renderer.dart  Gökyüzü, yol, sis, derinliğe göre sıralı çizim
│  ├─ input/game_input.dart       Klavye ve swipe → oyun komutları
│  ├─ input/touch_gesture_tracker.dart  Ham dokunuş → swipe ve çift dokunma (BinBin)
│  └─ debug/game_debug.dart       Debug kısayolları (game.dart'ın `part`'ı)
├─ systems/                   Oyun kuralları: spawner, çarpışma, bölge, zorluk, görev, güçlendirme
│                             süreleri, parçacık, kalabalık, yol kenarı nesneleri
├─ entities/                  Çizilen/hareket eden nesneler: oyuncu (+ şerit hareketi), engel,
│                             toplanabilir, çevre nesnesi
├─ services/                  Platform G/Ç: asset_registry (manifest + sprite), save_system
│                             (SharedPreferences), audio_system (flame_audio)
├─ data/                      Saf veri: bölgeler, engeller, karakterler, görev havuzu
└─ shared/                    Sabitler ve perspektif projeksiyonu (hiçbir proje dosyasına bağlı değil)
```

Klasörler yukarıdan aşağıya katmandır: bir dosya yalnızca kendi katmanını veya **altındakileri** import edebilir
(`ui → core → systems → entities → services → data → shared`). Bu kural `test/architecture_test.dart` ile
denetlenir; ters yönde bir import eklenirse test kırılır.

Diğer klasörler:
- `assets/`: görseller, sesler ve `manifest.json` (asset anahtarları buradan okunur)
- `tools/`: asset üretim ve doğrulama betikleri (Blender/Python), bkz. [tools/README.md](tools/README.md)
- `docs/screenshots/`: aşama aşama görsel doğrulama ekran görüntüleri
- `test/`: birim, widget ve headless oyun döngüsü testleri

## Test ve analiz

```powershell
flutter analyze
flutter test
flutter test test/game_loop_smoke_test.dart   # oyunu ekransız yükleyip ~10 sn oynatır
```

Asset'leri değiştirdikten sonra: `python tools/verify_assets.py`.
