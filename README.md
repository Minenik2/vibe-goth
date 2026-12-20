# Crimson Vesper

*A gothic hunter's tale — blood moon over Chaythe.*

**Crimson Vesper** is a self-contained third-person action-exploration game built with **Godot 4.8**
(GLES3 / Compatibility renderer, Jolt Physics). It is a playable homage to the gothic
sci-fi wasteland mood of *Vampire Hunter D: Bloodlust* (1999): crimson blood moon, ragged
mountains, a fog-choked ravine, a ruined cathedral, a lone dhampir hunter in a wide-brimmed
hat with a greatsword, and a gaunt ghoul that bars the moon bridge. All characters,
environments, shaders, UI, combat effects and animations are generated procedurally at load
time. The only bundled media are the hand-made score and sword/impact/footstep/menu samples in
`assets/music/` and `assets/sfx/`, plus the OFL-licensed fonts in `assets/fonts/`.

## Running the game

1. Open Godot **4.8** (standard build; the project uses `gl_compatibility` and Jolt, no C# needed).
2. **Import** the project by selecting this folder's `project.godot`.
3. Press **F5**.
   From a terminal you can also run:
   `godot.exe --path "I:\Unreal Engine\myGames\vibe-goth"`

## Controls

| Input | Action |
| --- | --- |
| **W A S D** / Arrow keys | Move the hunter (relative to the camera) |
| **Left mouse** | Light attack — tap again to chain up to 5 hits |
| **Middle mouse** | Lock on to / release the targeted enemy |
| **Shift** (tap) | Dodge roll (i-frames); with no direction held, a backstep |
| **Shift** (hold) | Sprint (holding Shift after a dodge roll continues straight into a sprint) |
| **Space** | Jump |
| **Mouse** | Orbit the camera (ignored while locked on) |
| **Mouse wheel** | Zoom in / out |
| **Tab** (in game) | Open the pause menu (Resume / Options / Exit to Menu) |
| **Tab** / **Esc** (in menu) | Back out one step (close Options, then resume) |
| **Esc** or **F1** | Release / recapture the mouse cursor |
| **Left mouse** (cursor released) | Recapture the mouse |
| **H** | Show / hide the controls panel |
| **F2** | Toggle the PS2-style pixelation / posterization filter |
| **R** | Begin again (after the ending) |

## Title screen, pause menu and volume

The game opens on the **title screen** over the live outskirts: *Enter the Outskirts*,
*Options* and *Quit to Desktop*. *Enter the Outskirts* fades in the opening title card, the HUD
and the exploration score. Pressing **Tab** during play opens the pause menu with *Resume*,
*Options* and *Exit to Menu*; the world, enemies and combat HUD freeze while it is open. **Tab**
or **Esc** backs out one step (closing Options first, then resuming), and every button works
with the mouse or keyboard focus; hovering/focusing a button or slider plays the hover blip and
confirming plays the confirm blip.

Options holds three sliders — **Master**, **Sound** (every sound effect, including footsteps
and menu blips) and **Music** (the score). They drive the `Master`, `Sound` and `Music` audio
buses defined in `default_bus_layout.tres` (`Sound` and `Music` both feed `Master`), are applied
immediately and are saved to `user://audio_settings.cfg`, so they survive restarts. The slider
is linear: 50% ≈ −6 dB, 25% ≈ −12 dB.

Where to change volumes in dB:
- **Per sound** — the constants at the top of `scripts/audio_director.gd`: `ATTACK_DB`,
  `ENEMY_HIT_DB`, `HURT_DB`, `ENEMY_SWING_DB`, `GHOST_DEATH_DB`, `DODGE_DB`,
  `FOOTSTEP_WALK_DB`, `FOOTSTEP_SPRINT_DB`, `UI_HOVER_DB`, `UI_CONFIRM_DB` for sound effects,
  and `TITLE_DB`, `EXPLORE_DB`, `COMBAT_DB` for the music. Lower a value by N to make that
  sound N dB quieter, e.g. `FOOTSTEP_WALK_DB := -12.0` for footfalls 5 dB softer.
- **Whole buses** — open the **Audio** tab at the bottom of the Godot editor and drag the
  `Master` / `Sound` / `Music` faders in `default_bus_layout.tres`, or call
  `AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Sound"), -3.0)` in code. The
  in-game sliders write those same bus volumes from `user://audio_settings.cfg` on every
  launch, so a hand-set bus level is replaced at startup unless you also edit the per-sound
  constants or clear/change the saved settings file.

## The hunt

You wake at the gates of the Chaythe Outskirts under a blood moon. The road leads through the
graveyard — past a hearse-like carriage, a mausoleum, a ruined victory arch and a stone bridge
over a misty ravine — to the colossal cathedral doors.

A **Bridge Ghoul** bars the moon bridge. Cut it down (see *Combat on the moon bridge* below):
a couple of seconds after it falls, **the doors of Chaythe part** with a deep rumble and a
banner announces that the way is open. Walk through the opened doors and up the crimson runner
to the altar to trigger the ending. Press **R** to restart.

If you fall into the cursed water of the ravine — or fall to the ghoul — you are pulled back
to the last safe ground with a crimson flash (checkpoint-based respawn).

### Parked: the Crimson Relic hunt

The five **Crimson Relics** have been taken out of the active game — the gate now answers only
to the ghoul's defeat — but every piece of their code and art is still in the project, ready to
switch back on:

- `scripts/collectible.gd` (`CrimsonRelic`), `scripts/relic_pips.gd` (`RelicPips`) and
  `shaders/crystal.gdshader` are untouched: crystal meshes, rune ring, beacon column, motes
  and the pickup burst are all still there.
- `scripts/main.gd` keeps `RELIC_DATA`, `_spawn_relics()`, `_check_relics()` and `_claim_relic()`
  behind `const RELICS_ENABLED := false`. Set it to `true` to scatter the relics again.
- `scripts/hud.gd` still builds the "Relics of the Night" tracker and the claim toast; the
  tracker is hidden by default and shown through `set_relic_tracker_visible(true)`.

| Relic | Where to look |
| --- | --- |
| I — Tear of Dawn | West side path, beside the mausoleum |
| II — Ashen Reliquary | East side, near the ruined arch |
| III — Vesper Bell | West graveyard, beside the old carriage |
| IV — Shard of the Moon | On the cathedral bank, just past the bridge's east side |
| V — Heart of Chaythe | On the cathedral platform, west of the doors |

With `RELICS_ENABLED = true` the relics can be claimed and their toast and pips work again;
the gate still opens only when the ghoul is defeated.

## Combat on the moon bridge

A **Bridge Ghoul** — a hunched, ember-eyed corpse in rags — paces the middle of the bridge.
It notices you within about 12 m, lopes at you, and swipes or slams when it gets close.
It is a complete, self-contained duel: dodge its blows, chain five escalating sword strikes,
and cut it down before it wears you out. Its death is what parts the cathedral doors.

### Lock-on

Press **middle mouse** to lock on to the nearest enemy in front of the hunter (up to 28 m).
The camera swings over the right shoulder so the ghoul sits near the centre of the screen
with a slowly turning crimson reticle drawn on it; mouse look is suspended, the hunter
strafes while still facing the target, and every attack lunges straight at it.
The lock breaks if the target dies, drifts beyond 34 m or changes height by more than
4.5 m; press **middle mouse** again to release it manually.

### Camera

The third-person camera rides above the hunter's shoulders and looks gently down the road, so
the ground, the next step and the enemy's feet all stay in view. While locked on, the eye
lifts a little higher again and keeps a downward tilt onto the target — the same raised,
over-the-shoulder vantage rather than a flat, hip-level view. The spring arm pulls in when a
wall or lantern would clip it, and the mouse wheel sets the distance (3–7.6 m).

### Five-hit light chain

Each **left mouse** click begins the next link of the chain. You may buffer the next click at
any time during a swing — it starts the moment the current strike can be cancelled, and an
attack that simply finishes on its own keeps the chain open for a further 0.55 s. Every
strike has its own silhouette, blade trail, reach, step-in lunge, screen shake and damage,
building toward the finisher:

| # | Strike | Damage | Reach / arc | Feel |
| --- | --- | --- | --- | --- |
| 1 | **Opening Cut** | 14 | 2.55 m / 105° | Quick diagonal slash from the right hip |
| 2 | **Rising Riposte** | 17 | 2.60 m / 105° | Backhand return cutting upward to the left |
| 3 | **Heaven's Cleave** | 21 | 2.85 m / 72° | Two-handed overhead chop with a deep step-in |
| 4 | **Wheel of Vesper** | 26 | 3.05 m / 180° | Full spinning sweep that hits on both sides |
| 5 | **Vesper's Verdict** | 34 | 3.30 m / 98° | Committed lunging execution with a crimson crescent |

The full chain deals 112 damage — exactly the ghoul's health — so a clean, uninterrupted
five-hit string fells it from full. Hits 1–3 flinch the ghoul (brief stagger and knockback,
but they never cancel a blow it has already started); hit 4 staggers it longer; hit 5
flings it back and staggers it for almost a second. Every strike pops an escalating,
colour-coded damage number over the ghoul and drains the top-centre enemy bar; the hunter's
own vitality sits at the bottom left.

### Dodge

Tap **Shift** to roll in the direction you are moving (or backstep with no direction held).
The hunter is invulnerable from 0.03 s to 0.42 s of the 0.56 s roll. A dodge cancels any
swing, resets the attack chain and has a short 0.16 s cooldown. Rolling through a ghoul's
strike with perfect timing negates all damage and floats an **EVADED** callout over the
attacker.

Keep **Shift** held as the roll finishes and the hunter flows straight into a sprint with no
pause: the roll's stand-up tail is cancelled the moment the spin completes (0.84 of the roll,
after the i-frames have ended), full run speed is applied on the very first frame and the
sprint stride snaps in immediately. (Sprinting is disabled while locked on, where the hunter
strafes instead.)

The ghoul alternates two telegraphed attacks — its ember eyes and eye-light flare brighter
as each wind-up builds: a quick two-claw **Rake** (20 damage) and a heavier overhead
**Slam** (26 damage).

### Getting hit, falling and dying

The hunter has 100 vitality (shown bottom left). A ghoul's blow costs 20 or 26, interrupts
the current attack, knocks the hunter back and flashes a crimson vignette. If vitality
reaches zero, the hunter collapses and is returned to the last safe ground with full health;
the ghoul resets to its post on the bridge. A slain ghoul stays dead — its body topples
backward, lies still for a beat and then dissolves into drifting ash, and two seconds after
it falls the banner **THE WAY IS OPEN — The Gate Stirs** announces the parting of Chaythe's
doors.

### Sound

The score and all combat audio are hand-made and live in `assets/music/` and `assets/sfx/`;
`scripts/audio_director.gd` (`GameAudio`) mixes them at runtime.

- **Score**: `castle3_song.ogg` is the title theme, `castle1_song.ogg` the exploration theme and
  `castle2_song.ogg` the combat theme. The two decks crossfade over 1.4 s whenever the screen
  changes, the ghoul starts or stops engaging the hunter or the game begins; the combat theme is
  held for 3.6 s through the ghoul's death animation before the exploration theme returns. All
  loops are seamless.
- **Sword**: each of the first four links of the chain has its own sample (`attack1`–`attack4`),
  played positionally from the hunter with a little random pitch. The finisher reuses the
  heaviest sample pitched down for extra weight.
- **Impacts**: `enemyHit.ogg` plays on every ghoul hit, pitched down into a body thud when the
  hunter is the one taking the blow, and pitched far down with a sword layer under the ghoul's
  death.
- **Ghoul claws**: the Rake reuses a light swing sample pitched down; the Slam uses the heavier
  sample pitched lower still, triggered exactly as each telegraphed wind-up releases.
- **Roll**: a quiet cloth-and-blade whoosh under each dodge.
- **Footsteps**: `footstep.ogg` fires on every foot plant of the hunter's stride (left/right
  alternate pitch slightly, and sprinting lands louder). `HunterModel.footstep` →
  `HunterPlayer.footstep` → `GameAudio.play_footstep`; rolls and attacks do not play steps.
- **Menu**: `ui_menu_hover.ogg` plays when hovering or focusing a menu button or slider (and
  when Tab opens the pause menu); `ui_menu_confirm.ogg` plays when a button is confirmed, Back
  returns from Options or Tab/Esc backs out of a menu.

All samples play through a pool of 12 positional voices with distance falloff, so fights pan
and fade naturally around the camera; menu blips use a dedicated non-positional voice. Sound
effects run on the `Sound` bus and music on the `Music` bus, both routed into `Master`, so the
Options sliders control each group independently. Volume levels, fade time and the voice count
are constants at the top of `scripts/audio_director.gd`.

### Tuning it

Combat constants live at the top of their scripts:

- `scripts/player.gd` — `ATTACKS` (per-hit damage, duration, hit/cancel frames, lunge, reach,
  arc, slash effect, shake, blade glow), `MAX_HP`, dodge distance / duration / i-frame window,
  `DODGE_SPRINT_CANCEL`, `LOCK_RANGE`, `LOCK_BREAK_RANGE`, camera lock rate and shoulder
  offset, `CAM_HEIGHT` / `CAM_PITCH` and the lock-on lift (`LOCK_CAM_HEIGHT`,
  `LOCK_PITCH_BIAS`), `COMBO_GRACE`.
- `scripts/main.gd` — `RELICS_ENABLED` (parked relic hunt) and `GATE_UNLOCK_DELAY` (pause
  between the ghoul's death and the gate opening).
- `scripts/audio_director.gd` — `TITLE_DB`, `EXPLORE_DB`, `COMBAT_DB`, `MUSIC_FADE`,
  `SFX_VOICES`, the per-sound dB offsets (`ATTACK_DB`, `FOOTSTEP_WALK_DB`,
  `FOOTSTEP_SPRINT_DB`, `UI_HOVER_DB`, `UI_CONFIRM_DB`, …) and the pitch ranges.
- `scripts/game_menu.gd` — title, pause and options layout, fonts, colours and the slider range
  (0–100%); saved volume levels live in `user://audio_settings.cfg`.
- `scripts/ghoul.gd` — `MAX_HP`, `ATTACKS` (wind-up, strike, recovery, hit frame, damage,
  lunge per attack), chase speed, aggro / leash / attack-trigger radii, hit reach and arc,
  stagger durations and the death / dissolve timings.
- `scripts/hunter_model.gd` — `_attack_cfgs` and `_apply_dodge_pose` procedural pose
  keyframes for every link of the chain, the roll and the backstep, plus `snap_to_sprint()`
  (instant sprint stride when a roll flows straight into a sprint).
- `scripts/combat_fx.gd` / `shaders/slash.gdshader` — crescent slash trails, impact rings,
  hit bursts and ash puffs.

## What is in the project

```
project.godot          Godot 4.8 project configuration (GL Compatibility, Jolt)
main.tscn              Main scene: a single Node3D running scripts/main.gd
default_bus_layout.tres  Audio buses: Master ← Sound (SFX) and Music (score)
icon.svg               Hand-drawn project icon
scripts/
  main.gd              Entry point: input map, title-screen / pause-menu wiring and
                       audio event handlers, ghoul spawning and combat HUD wiring,
                       gate unlock on the ghoul's death, ending logic, restart, the
                       parked relic hunt (behind RELICS_ENABLED) and the automated
                       QA modes described below
  game_menu.gd         GameMenu: title screen, Tab pause menu, shared Options panel
                       with Master / Sound / Music sliders and UI blip sounds
  world_builder.gd     Procedural world: sky, terrain, ravine, bridge, cathedral,
                       graveyard, forest, carriage, mausoleum, arch, props, lights,
                       particles, lights flicker, gate unlock
  mesh_kit.gd          Geometry helpers: primitives, colliders, pointed arches,
                       lancet outlines, extruded polygons, lathe, tubes
  player.gd            CharacterBody3D controller: raised orbit camera above the hunter
                       + spring arm, movement, sprint, coyote time, jump buffering, respawn
                       — plus the combat controller: raised lock-on camera, 5-hit light
                       chain, dodge roll with i-frames, vitality, hurt stun and knockback
  hunter_model.gd      Procedural dhampir hunter (wide-brim hat, split coat with
                       crimson lining, scarf ribbons, pauldron, greatsword) and
                       procedural walk / run / jump / idle / attack / roll animation;
                       emits `footstep` on every foot plant
  ghoul.gd             BridgeGhoul enemy: procedural hunched rig (rags, ribcage, cowl,
                       clawed arms, ember eyes + light), AI states, telegraphed Rake and
                       Slam attacks, stagger, death topple and ash dissolve
  combat_fx.gd         CombatFX: sword crescents for every strike, hit bursts, impact
                       rings and ash puffs
  combat_overlay.gd    CombatOverlay: floating damage numbers, EVADED callout and the
                       rotating lock-on reticle
  audio_director.gd    GameAudio: title/exploration/combat score crossfade, a pool of
                       positional sword, claw, impact and footstep one-shots, UI
                       blips, Master/Sound/Music bus volumes saved to user://
  collectible.gd       CrimsonRelic (parked relic hunt, kept for future use): crystals,
                       rune ring, beacon, motes, pickup FX
  hud.gd               Title block, controls panel, gate banner, intro fade (deferred
                       while the title screen is up), ending overlay, respawn flash,
                       hunter vitality bar, enemy bar, felled note, hurt flash; relic
                       tracker and relic-claim toast are still built but the tracker
                       stays hidden while the hunt is parked
  relic_pips.gd        Custom-drawn diamond progress widget (parked with the relic hunt)
  ps2_post.gd          PS2 presentation pass: virtual pixel grid + posterization
                       with ordered dithering (layer below the HUD)
shaders/
  ps2.gdshader         Screen-space pixelization, colour posterization, 4x4 Bayer dither
  sky.gdshader         Blood moon, halo, clouds, stars, crimson horizon
  stone.gdshader       Procedural gothic masonry with moss and rim light
  ground.gdshader      Soil, heather and wet patches
  water.gdshader       Animated cursed water with foam lines
  mist.gdshader        Soft drifting mist sheets
  rose.gdshader        Procedural rose window tracery (brightens at unlock)
  lancet.gdshader      Procedural stained-glass lancet windows
  crystal.gdshader     Relic crystal with energy pulse and collect animation (parked hunt)
  slash.gdshader       Additive crescent slash / impact ring shader for combat FX
  vignette.gdshader    Screen vignette + respawn / damage flash
assets/music/          Hand-made score: castle3_song (title), castle1_song (exploration),
                       castle2_song (combat)
assets/sfx/            Hand-made swings (attack1-4), enemyHit impact, footstep and the
                       ui_menu_hover / ui_menu_confirm menu blips
assets/fonts/          Cinzel, Cinzel Decorative, Cormorant Garamond (SIL OFL 1.1)
```

### PS2 presentation pass

On top of the 3D scene (but beneath the HUD, so text stays sharp) sits a full-screen
`ps2.gdshader` pass that samples the rendered frame on a low-resolution grid and posterizes
each colour channel against a fine 4x4 Bayer dither:

- **Default look**: 480×270 virtual framebuffer, 18 colour levels per channel, 0.55 dither,
  a touch of contrast and saturation.
- **Toggle**: press **F2** to turn the filter off/on at any time for comparison.
- **Tune it**: edit the constants at the top of `scripts/ps2_post.gd`
  (`VIRTUAL_HEIGHT` 224 = very chunky, 360 = subtler; `COLOR_LEVELS` 12 = heavy banding,
  28 = mild; `DITHER_STRENGTH` 0–1.5), or the uniforms in `shaders/ps2.gdshader`.
- **Capture mode**: the filter is on by default in screenshots; press F2 in normal play
  to see the crisp post-processed look.

### Visual approach (GL Compatibility friendly)

The Compatibility renderer has no SSAO, SSR or volumetric fog, so the atmosphere is built from:
- a custom sky shader for the oversized blood moon, halo, drifting clouds and star field;
- an exponential depth fog + glow/bloom in the `Environment`;
- additive mist sheets and CPU particle motes over the ravine;
- emissive procedural shaders for the rose window, lancets, crystals, lanterns and lava-like brazier flames;
- warm flickering point lights at doors, braziers, the carriage and the sanctuary, plus a soft cool key light following the camera so the hunter always reads against the dark.

## Automated QA modes

`main.gd` includes hidden command-line modes (pass arguments after `--`):

```powershell
# Gameplay logic test: confirms the relic hunt is parked (no relics spawn), that
# the gate stays sealed until the bridge ghoul is felled, that it opens after the
# delay, and checks ravine respawn and ending trigger. Quits 0 on success.
godot.exe --headless --path . -- --selftest

# Traversal test: holds forward + sprint from spawn; verifies the closed gate
# blocks the hunter, then unlocks it and walks all the way into the sanctuary,
# checking that footstep samples fire along the way.
godot.exe --headless --path . -- --walktest

# Combat test: locks onto the bridge ghoul and checks the raised camera
# convergence, a ghoul hit on the hunter, dodge i-frames negating a blow, Shift
# held through a roll snapping straight into a full sprint, the 5-hit chain
# damage table and damage numbers, that every swing and impact played its
# sample with the combat score engaged, and the ghoul's death pose.
godot.exe --headless --path . -- --combattest

# Menu + audio-routing test: walks title -> options -> begin with button presses
# and real Tab/Esc key events through the pause menu, checks the Master / Sound /
# Music sliders set the buses in dB and persist, that hover/confirm blips and
# footsteps play, and that pause freezes the hunter and Exit/Quit emit cleanly.
godot.exe --headless --path . -- --menutest

# Screenshot director: renders a set of curated camera angles into <dir>.
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots --only=spawn,cathedral_front,gate_open,ending

# Combat showcase shots (lock-on framing, the 5th-hit finisher, the fallen ghoul).
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots --only=combat_ghoul,combat_finisher,combat_slain

# Animation contact sheet: every link of the 5-hit chain, both ghoul attack
# wind-ups and strikes, and the roll -> sprint transition (shots 40_anim_light_1..5,
# 41_anim_ghoul_*_windup, 42_anim_ghoul_*_strike, 43_anim_roll_sprint_a/b/c).
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots --only=anim

# Menu screenshots: title screen, title options, Tab pause menu and pause options
# (50_menu_title, 51_menu_title_options, 52_menu_pause, 53_menu_pause_options).
godot.exe --path . --resolution 1280x720 -- --menushots=C:\temp\cv_menu
```

Available shot names: `intro`, `spawn`, `graveyard_carriage`, `mausoleum`, `ruined_arch`,
`bridge`, `cathedral_wide`, `cathedral_front`, `hero_closeup`, `hero_front`, `graveyard_wide`,
`gate_open`, `sanctuary`, `ending`, `gate_note`, `combat_ghoul`, `combat_finisher`,
`combat_slain`, plus the opt-in `anim` contact sheet (only runs when named in `--only=`).
Menu shots come from the separate `--menushots=<dir>` director.

QA notes: all automated modes and the screenshot directors skip the title screen and start
straight in the world (the menu is disabled in them except for `--menutest` / `--menushots`,
which enable and drive it). The ghoul's AI is left untouched during normal play. The combat
test and the combat/animation capture blocks drive it through a few small hooks instead —
`ghoul.passive` keeps the ghoul aware of the hunter without starting a chase, and
`player.force_attack(step)`, `player.request_dodge(dir)` and `ghoul.reset_enemy()` let the
tests fire individual attacks and reset the encounter deterministically. `--walktest` removes
the ghoul so the traversal path stays clear. `--menutest` detaches the exit-to-menu and quit
handlers while it exercises those buttons, restores the player's saved volume levels and
settings file at the end, and checks focus remains on Resume after Tab opens the pause menu.

## Credits & license notes

- Design, code, shaders and procedural art: created for this project.
- Inspiration: *Vampire Hunter D: Bloodlust* (1999) — an original fan homage; no characters,
  names, music or assets from the film are included.
- Fonts: **Cinzel**, **Cinzel Decorative** and **Cormorant Garamond** by their respective
  authors (The Cinzel Project Authors; Christian Thalmann / Catharsis Fonts), used under the
  SIL Open Font License 1.1. License texts are in `assets/fonts/OFL-*.txt`.
