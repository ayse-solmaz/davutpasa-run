# Architecture

Davutpaşa Run, Flutter + [Flame](https://flame-engine.org/) ile yazılmış sahte-3B (pseudo-3D) bir koşu oyunudur.
Bu belge katmanları, oyun döngüsünün akışını ve her parçanın görevini anlatır. Kısa özet için [AGENTS.md](../AGENTS.md).

## 1. Layers

```
ui        Flutter overlays (menu, HUD, pause, game over)
core      DavutpasaRunGame, GameState, ProgressionService, render/, input/, debug/
systems   Gameplay rules (spawner, collisions, zones, missions, power-ups, particles, crowd, side props)
entities  Things on the road (player + lane movement, obstacle, collectible, environment prop)
services  Platform IO (AssetRegistry, SaveSystem, AudioSystem)
data      Pure definitions (zones, obstacles, characters, mission pool)
shared    GameConstants and PerspectiveProjector (imports nothing from the project)
```

**Rule:** a file may import its own layer or any layer *below* it. Same-layer imports are fine.
`lib/main.dart` is the entry point and may import anything. The rule is enforced by
[test/architecture_test.dart](../test/architecture_test.dart).

Katman kuralı tek yönlü bağımlılık sağlar: alttaki bir katman üsttekini bilmez, bu yüzden `shared` ve `data`
hiçbir oyun koduna bağlı olmadan test edilebilir.

| Layer | May depend on | Must not contain |
|---|---|---|
| `shared` | nothing in `lib/` | game logic |
| `data` | `shared` | behavior, mutable state |
| `services` | `shared`, `data` | gameplay rules |
| `entities` | `services`, `data`, `shared` | spawning/scoring decisions |
| `systems` | `entities`, `services`, `data`, `shared` | widgets, drawing the whole world |
| `core` | everything above | per-feature rules (put them in `systems`) |
| `ui` | everything above | game rules; it only reads state and calls game commands |

## 2. Coordinate system

The road is drawn in pseudo-3D from two numbers per object:

- `lane`: `-1`, `0`, `1` (left, center, right). It is a `double` for the player so lane changes can interpolate.
- `z`: depth. `0` is the player's position, larger is further away.
  `spawnZ = 140`, `despawnZ = -12`, `roadHorizonZ = 155` (all in `GameConstants`).

`PerspectiveProjector.project(lane:, z:)` turns `(lane, z)` into screen position and scale. Every object is
drawn through it, so changing the camera means changing only the projector and its constants.

## 3. Game phases

`GamePhase` in `core/game_state.dart`: `menu → playing ⇄ paused → gameOver → (menu | playing)`.
`update()` returns early in `menu` and `paused`; in `gameOver` only the player's hit animation runs.

## 4. Frame flow

`DavutpasaRunGame.update(dt)` (lib/core/game.dart), while playing, in this order:

1. `PowerUpManager.update`; sync the BinBin shield to the player.
2. Compute speed: `DifficultyCurve.speedForDistance(distance)` × the power-up speed multiplier;
   `deltaDistance = speed × dt`.
3. `ZoneManager.update`. On a zone change: add the transition gate, play the zone sound,
   `MissionSystem.recordZoneReached`.
4. `GameState.advance(...)` then `ProgressionService.syncToState()` (the HUD listens to `GameState`).
5. `WorldRenderer.advanceScroll`; update the player and foot-dust particles.
6. `SidePropSystem.update`, `AmbientCrowdSystem.update`.
7. Move obstacles and collectibles; remove those past `despawnZ` (or collected).
8. `FairSpawner.updateBatch` adds new obstacles/collectibles for the current zone.
9. `CollisionHandler.checkCollectibles` then `checkCollisions`. Results come back through callbacks on the game
   (`_handleCollectiblePickup`, `_handleObstacleJumpOver`, `_handleShieldAbsorb`, `_handleFatalCollision`).

`DavutpasaRunGame.render(canvas)` calls `WorldRenderer.render`, which draws, back to front:
sky → skyline → ground/sidewalks/curbs/road → lane lines → horizon fog → **depth-sorted entities**
(side props, collectibles, obstacles, player, ambient crowd; sorted by `z`, far first) → particles → zone color grade.

Çizim sırası `z`'ye göre uzaktan yakına doğrudur; böylece yakın nesneler uzaktakilerin üstüne çizilir.

## 5. Key components

| Component | File | Responsibility |
|---|---|---|
| `DavutpasaRunGame` | `core/game.dart` | Loop, menu/run commands (`restartGame`, `pauseGame`...), overlay show/hide. Coordinates only. |
| `GameState` | `core/game_state.dart` | Observable run/menu state for the UI. Never touches disk. |
| `ProgressionService` | `core/progression_service.dart` | The only bridge between missions/power-ups/audio setting, `GameState` and `SaveSystem`. |
| `WorldRenderer` | `core/render/world_renderer.dart` | Draws the world; owns only road scroll offsets. |
| `GameInputHandler` | `core/input/game_input.dart` | Keyboard and swipe → public game commands. |
| `FairSpawner` | `systems/spawner.dart` | Generates obstacle rows that always leave a passable, reachable lane. |
| `CollisionHandler` | `systems/collision_handler.dart` | Hit/graze/jump-over/shield/pickup decisions via callbacks. |
| `ZoneManager` | `systems/zone_manager.dart` | Current zone, 400 m zone cycle, palette cross-fade, loop speed boost. |
| `DifficultyCurve` | `systems/difficulty_curve.dart` | Speed as a function of distance. |
| `MissionSystem` | `systems/mission_system.dart` | Active missions, permanent multiplier, serialization. |
| `PowerUpManager` | `systems/power_up_manager.dart` | BinBin shield and 21co coffee timers and inventory. |
| `AssetRegistry` | `services/asset_registry.dart` | Reads `assets/manifest.json`, caches sprites/animations, returns `null` for missing keys. |
| `SaveSystem` | `services/save_system.dart` | `SharedPreferences` read/write of `SaveData`. |
| `AudioSystem` | `services/audio_system.dart` | SFX playback (`SfxType`), mute, background pause. No music. |

## 6. Zones and obstacles

Four zones (`ZoneId`): `campusRoadMetro`, `ortaBahce`, `tasBina`, `library`. Each is 400 m and the cycle loops
with a speed boost. A `ZoneDef` carries palette, asset keys (sky, skyline, ground, sidewalk), roadside props and a
transition gate.

Obstacles have a `ObstacleHeightType`, which decides how the player can pass (see the contracts in
`data/obstacle_defs.dart`; `tools/verify_assets.py` checks the matching sprite sizes):

| Type | How to pass |
|---|---|
| `highBlock` | change lane (cannot jump or duck); height ≥ 1.5 × player height |
| `lowJump` | jump over, or change lane |
| `highDuck` | slide under, or change lane |

## 7. UI overlays

`DavutpasaRunGame` exposes overlay ID constants (`mainMenuOverlayId`, `hudOverlayId`, ...). `main.dart` registers a
builder for each in `GameWidget.overlayBuilderMap`. Widgets in `ui/` receive the game, listen to `game.gameState`
and call public game methods; they never reach into private systems.

## 8. Data flow for progress

```
gameplay events ─▶ MissionSystem / PowerUpManager
                         │
                         ▼
                ProgressionService ──syncToState()──▶ GameState ──▶ HUD / overlays
                         │
                         └──persist()──▶ SaveSystem ──▶ SharedPreferences
```

Oyuncu ilerlemesi (cüzdan, en yüksek skor, çarpan, BinBin envanteri, görevler, karakter, ses) açılışta
`ProgressionService.load()` ile geri yüklenir.

## 9. Tests

| File | Covers |
|---|---|
| `architecture_test.dart` | Layer import rule |
| `game_loop_smoke_test.dart` | Headless game: load, ~10 s of play, render, restart, debug skip, menu round trip |
| `hud_overlay_test.dart` | HUD widgets and pause button |
| `progression_service_test.dart` | Save/load round trip, multiplier sync |
| `side_prop_system_test.dart` | Roadside prop spawning |
| `spawner_fairness_test.dart` | ≥ 10,000 rows, always a passable lane |
| `phase3_systems_test.dart`, `phase4_audio_character_test.dart` | Missions, power-ups, saving, audio, characters |
| `vehicle_perspective_test.dart`, `stage1_visual_contract_test.dart` | Vehicle sprites/label slots, visual contracts |
| `balance_report_test.dart`, `widget_test.dart` | Balance numbers and core unit checks |

Rendering has no golden tests yet: visual correctness is checked by running the game and comparing against
`docs/screenshots/`.
