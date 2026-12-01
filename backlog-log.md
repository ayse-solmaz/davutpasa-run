# Backlog Log

[backlog.md](backlog.md) dosyasından kapatılan işlerin kaydı: ne yapıldı, hangi teknik karar alındı, sonraki oturum için not.

**Kurallar**
- **Sadece ekleme (append-only).** Yeni kayıt dosyanın **sonuna** eklenir. Eski kayıt silinmez, düzenlenmez.
  Yanlış bir kayıt varsa düzeltmeyi yeni bir kayıt olarak ekle ("Düzeltme: ...").
- **AI bu dosyanın tamamını okumaz.** Sadece geçmiş bir kararı veya önceki adımı kontrol etmesi gerekirse
  son kayıtlara bakar (ör. `tail -n 60 backlog-log.md`) ya da `grep` ile arar.
- Bir iş `backlog.md`'den silinirken buraya kayıt yazılır. Tarih/saat: `YYYY-MM-DD HH:MM` (yerel saat).
- Kayıt kısa olur: 3-8 satır. Ayrıntı gerekiyorsa `docs/`'a yaz, link ver. Commit hash'i yaz.

**Kayıt şablonu**
```
## YYYY-MM-DD HH:MM — Kısa başlık
- Özet: ne yapıldı (commit: abc1234)
- Karar: alınan teknik karar ve nedeni
- Ajan notu: sonraki oturumda bilinmesi gereken tuzak / doğrulanmayan şey
```

---

## 2026-12-01 21:15 — game.dart bölündü
- Özet: 1332 satırlık `core/game.dart` render, giriş, debug ve yol kenarı nesnelerine ayrıldı; 573 satıra indi (commit: d279b70).
- Karar: Çizim `WorldRenderer` sınıfına, giriş `GameInputHandler`'a, yol kenarı nesneleri `SidePropSystem`'e taşındı. Debug kodu `part` + extension ile kaldı, çünkü game'in private alanlarına erişmesi gerekiyor.
- Ajan notu: Kod taşındı, yeniden yazılmadı. Cihazda oynanarak görsel doğrulama o an yapılamadı.

## 2026-12-01 21:19 — HUD parçalandı
- Özet: `ui/hud.dart` (592 satır) → `ui/hud/hud_overlay.dart` + `hud_widgets.dart`; 220 satırlık `build` dört bölüme ayrıldı (commit: be82f55).
- Karar: Dış API (`HudOverlay(game: ...)`) aynı kaldı.
- Ajan notu: Widget testlerinde Ahem fontu her harfi kare çizdiği için güç-up sayacı taşıyor; yalnızca o testte taşma hatası yok sayıldı, gerçek arayüze dokunulmadı.

## 2026-12-01 21:22 — ProgressionService ve README
- Özet: Kayıt/yükleme/senkron mantığı `ProgressionService`'e taşındı (commit: 2c313d4). Şablon README gerçek proje rehberiyle değiştirildi (commit: bba0957).
- Karar: `GameState` (UI durumu, diske yazmaz) ↔ `SaveSystem` (sadece `SaveData`) arasındaki tek köprü `ProgressionService` oldu.
- Ajan notu: `AssetRegistry` elle yazılmış liste değil, `assets/manifest.json` okuyan yükleyici; "otomatik üretelim" önerisi yanlıştı ve plandan çıkarıldı.

## 2026-12-01 21:31 — shared katmanı ve ortak sıfırlama
- Özet: `constants.dart` ve `perspective_projector.dart` `lib/shared/` altına taşındı (commit: 61de8f8). `restartGame` ve `returnToMainMenu` ortak `_resetWorld()` kullanıyor (commit: 252d46e).
- Karar: `entities/systems/data` artık `core/`'u import etmiyor. `returnToMainMenu` daha önce spawner, yol kaydırması ve debug vitrin indeksini sıfırlamıyordu; ortak metot bu farkı kapattı.
- Ajan notu: Görünür davranış değişmedi, çünkü menüde döngü çalışmıyor ve "Oyna" zaten `restartGame` çağırıyor.

## 2026-12-01 21:40 — Tek yönlü katman kuralı ve test
- Özet: 5 dosya ait olduğu katmana taşındı; `test/architecture_test.dart` eklendi (commit: 7c8c2b6).
- Karar: Katman sırası `ui → core → systems → entities → services → data → shared`; bir dosya yalnızca kendi katmanını veya altını import edebilir. `save_system`, `audio_system` → `services/`; `progression_service` → `core/`; `powerup.dart` → `systems/power_up_manager.dart`; `lane_system` → `entities/`.
- Ajan notu: Test, `shared/`'a bilerek yasak import eklenerek doğrulandı (ihlali yakaladı), sonra geri alındı. Test kırılırsa testi gevşetme, kodu taşı.

## 2026-12-01 21:45 — Branch push edildi
- Özet: `efcnn/update` kullanıcı tarafından `origin`'e push edildi; yerel ve uzak aynı commit'te (cbc70a2). `main` dokunulmadı (97c5625).
- Karar: Push/PR yalnızca kullanıcının açık izniyle yapılır; her seferinde yeniden sorulur.
- Ajan notu: `origin` = `github.com/mustafaemreyavuz1/davutpasa-run` (başka bir hesap). Sonraki push'ta yetki hatası (403) çıkabilir. cbc70a2'nin mesajı belirsiz ("Project file architecture has been updated.") ve push edildi, yeniden yazılmamalı.

## 2026-12-01 21:55 — Agent dokümanları oluşturuldu
- Özet: `AGENTS.md` (ana), `CLAUDE.md` (`@AGENTS.md` içe aktarır), `docs/ARCHITECTURE.md`, `docs/CONVENTIONS.md`, `backlog.md`, `backlog-log.md` yazıldı. Henüz commit edilmedi.
- Karar: Kurallar İngilizce, açıklamalar Türkçe. Kurallar tek yerde (AGENTS.md); CLAUDE.md sadece Claude'a özel notlar içerir.
- Ajan notu: AGENTS.md'deki "Why the project exists" bölümü koddan çıkarım; gerçek amaç kullanıcıdan teyit edilmedi (backlog'da açık madde).

## 2026-12-01 21:56 — Düzeltme: oyunun kavramı kullanıcıdan teyit edildi
- Özet: Kullanıcı oyunun **Subway Surfers'ın YTÜ Davutpaşa kampüsüne uyarlanmış hali** olduğunu söyledi. `AGENTS.md` "What this game is" bölümüne eşleme tablosu ve "Relation to Subway Surfers" eklendi; "Why the project exists" yeniden yazıldı.
- Karar: Tasarım sorularında referans Subway Surfers'tır (kullanıcı aksini söylemedikçe). Mekanik ve tür alınır; Subway Surfers'ın karakter, logo, isim, görsel ve sesleri **kullanılmaz** (özgün/lisanslı varlık kuralı).
- Ajan notu: Önceki 21:55 kaydındaki "amaç teyit edilmedi" notu artık geçersiz (kavram teyit edildi). Ders projesi / teslim tarihi / hedef kitle hâlâ bilinmiyor; backlog'da açık madde olarak duruyor. Fark: bu oyunda doğrudan çarpma koşuyu bitirir (takılma/kovalayan yok), arka plan müziği yok.

## 2026-12-01 — Oyun düzeltmeleri (oturum claude/selam-a1cb36)
- Özet: Kampüs Yolu asfaltındaki gömülü sarı şerit/derz/çatlak kaldırıldı (c072f7e). Araçlar satırlarına yetişip 3 şeridi kapatıyordu; araçlar artık sabit hız oranıyla, satırlarıyla aynı anda gelecek şekilde geriden doğuyor (8c6e679). Bölge 1'e rampalı, üstünde koşulabilen park otobüs zincirleri eklendi (fb10309).
- Karar: Çatı zıplamayla ulaşılamaz (zıplama yüksekliği değişmedi); yalnızca rampa veya başka çatıdan geçiş. Yolda her zaman serbest bir şerit kalır. HIGH_BLOCK artık oyuncu üstündeyse çarpmaz.
- Ajan notu: Worktree başta `main` üzerindeydi, `efcnn/update`'e fast-forward edildi. `flutter test --no-pub` gerekiyor (worktree'de symlink izni yok). verify_assets ffmpeg olmadan koruma adımı atlanarak çalıştırıldı (0 hata). Görsel kontrol web build + başsız PNG render ile yapıldı; cihazda denenmedi.

## 2026-12-01 — Taş Bina ufkunda gerçek Davutpaşa Kışlası
- Özet: `skyline_zone3` artık Commons fotoğraflarına göre çizilmiş Kışla cephesini gösteriyor (b200028). Ufuk katmanı en-boy oranını koruyor.
- Karar: Kullanıcı "gerçek YTÜ yapıları" seçti. Resmi YTÜ logosu kullanılmadı (lisans/özgünlük kuralı).
- Ajan notu: Diğer üç bölge için güvenilir açık referans bulunamadı; kullanıcıdan foto istendi.

## 2026-12-01 — claude/selam-a1cb36 → efcnn/update
- Özet: Kullanıcı onayıyla `efcnn/update` yerelde fast-forward edildi (cbc70a2 → b200028). Ana klasörde `flutter analyze` temiz, `flutter test` 54/54.
- Karar: Push yapılmadı; push için ayrıca izin istenecek.
