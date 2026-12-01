# Backlog

Yarım kalan, beklemeye alınan ve sıradaki işler. **Kısa ve güncel tut.**

- Bir iş bitince bu dosyadan **sil** ve özetini [backlog-log.md](backlog-log.md) dosyasının **sonuna ekle** (tarih/saat, karar, ajan notu).
- Yeni iş çıkarsa tek satır ekle: ne + neden/sonraki adım.
- Bir madde 2-3 satırı geçiyorsa ayrıntıyı `docs/`'a yaz, buraya link ver.
- AI: oturum başında bu dosyayı oku, kullanıcıya "nerede kaldık" özetini ver.

_Son güncelleme: 2026-12-01_

## Şimdi (sıradaki)

- [ ] **Otobüs dokuları (Blender):** park otobüsleri şimdilik prosedürel 3D kutu. `veh_parked_bus_41at/_ring` için `_side/_roof/_rear` ve `env_bus_ramp_top` render edilmeli. → Bu makinede Blender ve ffmpeg yok; kurulunca `tools/` altına betik yaz.
- [ ] **YTÜ arka planı (gerçek yapılar):** Taş Bina bölgesine Davutpaşa Kışlası çizildi (b200028). → Metro çıkışı, Orta Bahçe ve Merkez Kütüphane için kullanıcıdan referans foto bekleniyor (Commons'ta yok).
- [ ] **Commit edilmemiş dosyalar:** `AGENTS.md`, `CLAUDE.md`, `backlog.md`, `backlog-log.md`, `docs/ARCHITECTURE.md`, `docs/CONVENTIONS.md`. → Kullanıcı onaylayınca yalnızca bu dosyaları ekleyip yerelde commit et. Push için ayrıca izin iste.

## Karar bekliyor (kullanıcı seçecek)

- [ ] **Platform klasörleri:** `windows/` ve `web/` kalsın mı? Hedef yalnızca mobil mi?
- [ ] **Görseller:** `docs/screenshots/` ve `tools/preview/` git'i şişiriyor; Git LFS veya tek klasör mü?
- [ ] **Veri dosyaları:** `data/zone_defs.dart` ve `data/obstacle_defs.dart` JSON'a taşınsın mı? (Öneri: ihtiyaç doğana kadar taşıma.)
- [ ] **Proje bağlamı:** Oyunun kavramı belli (Subway Surfers'ın YTÜ uyarlaması). Hâlâ bilinmeyen: ders projesi mi, teslim tarihi var mı, hedef kitle? Öğrenilirse `AGENTS.md` "Status" bölümüne ekle.

## Ortam

- [ ] **Android toolchain:** `flutter doctor` cmdline-tools eksik ve lisanslar kabul edilmemiş gösteriyordu; `flutter devices` zaman aşımına uğradı. → `flutter doctor -v` ile güncel durumu doğrula, gerekiyorsa `flutter doctor --android-licenses`.

## Fikirler (acil değil)

- [ ] `WorldRenderer` için golden testler (şimdi sadece "hata vermeden çiziyor mu" kontrolü var).
- [ ] `pubspec.yaml` açıklaması hâlâ şablon: `A new Flutter project.` → oyunu anlatan tek cümle.
- [ ] Kayıt alanı eklerken save/load round-trip testini genişletme alışkanlığı (bkz. `docs/CONVENTIONS.md` §2).
