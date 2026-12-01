# AGENTS.md

Bu dosya projede çalışan tüm AI agent'ları için ortak rehberdir. Kurallar İngilizce, açıklamalar Türkçe.
Daha ayrıntılı bilgi: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), [docs/CONVENTIONS.md](docs/CONVENTIONS.md).

## What this game is

**Davutpaşa Run** ("YTÜ Kampüs Koşusu") is **Subway Surfers adapted to the Yıldız Technical University (YTÜ)
Davutpaşa campus**: a mobile 3-lane endless runner built with Flutter + Flame. The player is a YTÜ student running
through the campus on a pseudo-3D road, dodging obstacles for as long as possible. All text, places and objects are
campus-themed and in Turkish.

Davutpaşa Run, **Subway Surfers'ın YTÜ Davutpaşa kampüsüne uyarlanmış halidir**: 3 şeritli, bitmeyen bir koşu oyunu.
Oyuncu bir YTÜ öğrencisini yönetir; engellere çarpmadan olabildiğince uzağa koşmaya çalışır.

### Relation to Subway Surfers

The genre and feel come from Subway Surfers; the content is YTÜ. Use it as the reference when a design question comes up
("how would Subway Surfers do this?") unless the user says otherwise.

| Subway Surfers idea | Here |
|---|---|
| Subway tracks, trains | Campus road, M1A metro, 41AT bus and campus ring bus as oncoming vehicles |
| 3 lanes, swipe to switch / jump / roll | 3 lanes, swipe or keys to switch lane / jump / slide |
| Coins | Club logos (wallet) |
| Hoverboard-style protection | BinBin scooter (absorbs one hit, activated from an inventory) |
| Power-ups with timers | 21co coffee (2× score, speed boost) |
| Missions that raise the score multiplier | 3 active missions; completing all three raises a permanent multiplier |
| Different runners | 3 student characters |
| World changes between areas | 4 campus zones that loop |

Differences to respect: any direct hit ends the run (no stumble or chaser), and there is SFX but no background music.

**Do not copy Subway Surfers' own assets or branding** (characters, logos, names, art, sounds). Reuse mechanics and
genre conventions only; every sprite and sound here must stay original or properly licensed (`assets/LICENSES.md`).
(Mekanik ve tür referansı alınır; Subway Surfers'ın görsel, ses ve isimleri kullanılmaz.)

### Goal and core loop

- **Goal of a run:** survive as far as possible and get a high score. A run ends on the first unshielded hit.
- **Controls:** switch lane (left/right), jump, slide. Swipes on mobile, keys on desktop (see README).
- **Collect** club logos (`clubLogo`). Logos go into a persistent wallet and count toward missions.
- **Power-ups:** *BinBin* scooter (a one-hit shield, stored in an inventory and activated on demand) and
  *21co coffee* (temporary 2× score and a speed boost).
- **Missions:** three active missions at a time (e.g. "collect 50 logos in one run", "use BinBin 3 times",
  "reach the Taş Bina zone", "jump over 10 obstacles"). Completing all three raises a **permanent score multiplier**
  and assigns new missions. This is the long-term progression.
- **Characters:** three playable students (`char_01` Yazılımcı, `char_02` Kampüs Gezgini, `char_03` Kütüphane Kurdu), selectable from the menu.
- **Persistence:** wallet, high score, multiplier, BinBin inventory, missions, chosen character and sound setting
  are saved locally (`SharedPreferences`).

### World

Four campus zones of 400 m each, then the cycle loops faster:
`Kampüs Yolu & Metro` (M1A metro exit) → `Orta Bahçe` → `Taş Bina` → `Kütüphane`.
Each zone has its own sky, skyline, ground, props and a transition gate.

Obstacles come in three kinds that decide how to pass them: `highBlock` (change lane), `lowJump` (jump over),
`highDuck` (slide under). They include campus vehicles (41AT bus, campus ring bus, M1A metro), barriers, cones,
vending machines, benches, bookshelves and student crowds. The spawner always leaves at least one passable lane.

### Why the project exists

It brings the familiar Subway Surfers experience to YTÜ campus life and student-club branding (club logos, BinBin, 21co),
so players recognize their own campus, vehicles and places in a runner they already know how to play.
Quality bar: the pseudo-3D look and the original art (Blender-rendered sprites in `assets/`) matter as much as the code,
so do not degrade visuals or replace art with placeholders.
Görseller ve sanat işi de kod kadar önemlidir; görselleri bozma, yerlerine geçici (placeholder) görsel koyma.

### Status

Playable end to end: menu, character select, HUD, pause, game over, 4 zones, missions, power-ups, saving and SFX
(no background music). Target platform is mobile (Android package `com.ytu.davutpasa_run`); Windows and web folders exist
but their toolchains are not required for development.

## Session start and backlog

At the start of every session, **read [backlog.md](backlog.md) first** and give the user a short "where we left off"
summary (what is next, what is waiting for their decision). Do not start work from it without being asked.
(Oturum başında önce backlog.md'yi oku, "nerede kalmıştık" özetini ver.)

- When you finish an item, **delete its line** from `backlog.md` and **append** a short entry (date/time, summary,
  decision, agent note) to the end of [backlog-log.md](backlog-log.md). That log is append-only: never edit or delete old entries.
- Do **not** read `backlog-log.md` in full. Look at the last entries (`tail -n 60`) or `grep` it only when you need to
  check a past decision or an earlier step. (Log'un tamamını okuma; yalnızca geçmiş bir kararı kontrol etmek için son kayıtlara bak.)
- When work is left half-done, paused, or newly discovered, add **one short line**: what + the next step.
- Keep the file short and current. If an item needs more than 2-3 lines, put the details in `docs/` and link to it.
- Never mark something as done in the backlog unless it was verified (`flutter analyze` + `flutter test`).

## Commands

```powershell
flutter pub get
flutter analyze          # must report "No issues found"
flutter test             # all tests must pass
flutter run              # needs a device/emulator (see README)
python tools/verify_assets.py   # run after touching anything under assets/
```

Run `flutter analyze` and `flutter test` before telling the user a change is done.
(Değişiklik bitti demeden önce ikisini de çalıştır.)

## Hard rules

1. **Never `git push`** (or open a PR) without the user's explicit permission, every time.
   Local commits are fine. (Kullanıcı izni olmadan push yok; bir kerelik izin sonrakiler için geçerli değil.)
2. **Respect the layer rule.** A file may import only its own layer or a lower one:
   `ui → core → systems → entities → services → data → shared`.
   `test/architecture_test.dart` enforces this. Never "fix" a failure by weakening the test; move the code instead.
3. **Do not commit unrelated files.** Stage only what you changed. Files such as `pubspec.lock` and
   `windows/flutter/*` change on their own when running `flutter pub get`; ask before including them.
4. **Refactors must not change behavior.** Move code, do not rewrite it, and keep each step in its own commit.
5. **Never hand-edit `assets/manifest.json` or generated images.** They are produced by `tools/`
   (see `tools/README.md`). Bu dosyalar araçlarla üretilir, elle değiştirilmez.
6. **Do not guess about the running app.** If you could not launch it on a device, say so; passing tests
   do not prove the visuals are unchanged.

## Where things go

| You want to add... | Put it in | Notes |
|---|---|---|
| A tunable number or UI string | `lib/shared/constants.dart` | `GameConstants` |
| A zone, obstacle, character or mission definition | `lib/data/` | Pure data, no logic |
| A gameplay rule (spawning, scoring, collision) | `lib/systems/` | No Flutter widgets |
| Something drawn or moved on the road | `lib/entities/` | |
| Disk, audio, asset loading | `lib/services/` | Platform IO only |
| A screen or overlay | `lib/ui/` | Reads `game.gameState`, calls public `DavutpasaRunGame` methods |
| Drawing the world | `lib/core/render/world_renderer.dart` | Holds no gameplay state |
| Keyboard / swipe mapping | `lib/core/input/game_input.dart` | |
| A debug-only shortcut | `lib/core/debug/game_debug.dart` | Guard with `kDebugMode` |

## Gotchas

- `DavutpasaRunGame` (lib/core/game.dart) is a coordinator. Do not add rendering, input mapping or save logic to it.
- UI overlays are registered in `lib/main.dart`; a new overlay needs an ID constant on the game class **and** a builder there.
- Progress data flows `systems → ProgressionService → GameState` (HUD) and `→ SaveSystem` (disk).
  Only `ProgressionService` copies between them.
- Sprites missing from the manifest do not crash the game; `AssetRegistry` returns `null` and callers draw a fallback.
  A silently missing sprite is easy to overlook, so check the key spelling.
- Tests using fonts render with the Ahem font (every glyph is a full square), so text can overflow in tests
  while looking fine on a device.
- Files use LF in the repo but Windows may warn about CRLF on commit; the warning is harmless.
