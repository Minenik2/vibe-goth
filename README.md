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
| **Tab** (in game) | Open the pause menu (Resume / Save Game / Load Game / Options / Exit to Menu) |
| **Tab** / **Esc** (in menu) | Back out one step (close Save / Load or Options, then resume) |
| **Esc** or **F1** | Release / recapture the mouse cursor |
| **Left mouse** (cursor released) | Recapture the mouse |
| **F2** | Toggle the PS2-style pixelation / posterization filter |
| **R** | Begin again (after the ending) |

These are the default bindings. Every action except **Mouse** look, **Mouse wheel** zoom and
**Esc** back/cancel can be rebound in **Options → Controls** — movement, sprint, dodge, jump,
attack, lock-on, pause menu, the PSX filter toggle, release cursor and begin again.
Attack and lock-on can be moved off the mouse buttons onto keys (and vice versa).

## Title screen, pause menu and settings

The game opens on the **title screen** over the live outskirts: **Continue**, **New Game**,
**Load Game**, **Options** and **Quit to Desktop**. **Continue** loads the newest save slot and
is greyed out until a save exists; **Load Game** opens the scrollable save-slot list and is
also greyed out without saves. **New Game** fades in the opening title card, the HUD and the
exploration score. Pressing **Tab** during play opens the pause menu with **Resume**,
**Save Game**, **Load Game**, **Options** and **Exit to Menu**; the world, enemies and combat
HUD freeze while it is open. **Tab** or **Esc** backs out one step (closing the Save / Load
panel or Options first, then resuming), and every button works with the mouse or keyboard
focus; hovering/focusing a button or slider plays the hover blip and confirming plays the
confirm blip.

Options has three tabs:

- **Audio** — the three volume sliders: **Master**, **Sound** (every sound effect, including
  footsteps and menu blips) and **Music** (the score). They drive the `Master`, `Sound` and
  `Music` audio buses defined in `default_bus_layout.tres` (`Sound` and `Music` both feed
  `Master`), are applied immediately and are saved to `user://audio_settings.cfg`, so they
  survive restarts. The slider is linear: 50% ≈ −6 dB, 25% ≈ −12 dB.
- **Display** — a **PSX Filter** toggle (**ON** / **OFF**) for the low-resolution pixel grid,
  posterized colour and ordered dithering of the 2001-console presentation pass. Turning it
  off gives a crisp image; the choice is saved to `user://game_settings.cfg` and restored on
  launch. In play, **F2** (or whatever `toggle_filter` is bound to) toggles it too.
- **Controls** — the full control list. Every rebindable action is shown with its current
  binding; click a binding button, then press the key or mouse button you want. **Esc** cancels
  the prompt, assigning an input that another action already uses removes it from that action
  (which then reads **UNBOUND** until rebound), and **Reset Defaults** restores every built-in
  binding. Camera look, mouse-wheel zoom and the **Esc** back/cancel key are shown for
  reference but stay fixed. Bindings are applied immediately, update the in-game lock-on
  prompt, and persist in `user://game_settings.cfg`. The Controls list scrolls when needed.

### Save and Load

Save slots live in the main and pause menus (not in Options) and are stored together in
`user://savegame.cfg`:

- **Title screen** — **Continue** loads the newest slot in one click (newest = latest save
  time). **Load Game** opens the **Load Slots** panel: a scrollable list of every save slot,
  newest first, each row showing the slot number, save date/time and a one-line summary.
  Clicking a slot or pressing Enter on it loads that journey and starts play immediately.
- **Pause menu** — **Save Game** opens the same panel in save mode. At the top, **New Save
  Slot** creates a fresh slot (Slot 01, Slot 02, …); the scrollable list below shows existing
  slots as **Overwrite Slot NN** rows so a journey can be saved into an existing slot in place.
  Saving confirms the slot written under the list. **Load Game** opens the Load Slots panel
  right from the pause menu. Saving is blocked during the ending and up to 20 slots are
  supported; the list scrolls as soon as more slots exist than fit on screen.
- A save stores the hunter's position, facing, camera angles, safe ground and vitality, every
  living ghoul's health, post and facing, whether the ghoul was felled, the state of Chaythe's
  doors (open, sealed, or the pending unlock after the kill), parked relic flags, collected
  count and play time. Its summary looks like *The doors of Chaythe stand open · 04:12*.
- Loading closes the menu, restores the saved world exactly (reopening or re-sealing the
  doors, respawning or clearing the ghouls), puts the hunter back at the saved spot with the
  saved health and camera, skips the opening title card, and resumes play with the exploration
  / combat score.
- Loading never touches your volume, display or control settings. Old single-slot saves from the earlier format
  are read as **Slot 01** and upgraded to the multi-slot layout on the next save. The test
  modes and screenshot director back up and restore the existing save file before they run.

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
It notices you within about 12 m, lopes at you, and swipes or slams when it gets close. It is
not tied to the bridge: lure it and it will follow you back along the processional way or up
the cathedral stair (though it gives up and shambles home if you draw it too far away). It is
a complete, self-contained duel: dodge its blows, chain five escalating sword strikes, and cut
it down before it wears you out. Its death is what parts the cathedral doors.

### Lock-on

Press **middle mouse** to lock on to the nearest enemy in front of the hunter (up to 28 m).
As you approach a living ghoul, a prompt appears at the bottom centre of the screen — by
default *"middle mouse button to lock onto target"* — naming whatever input is currently bound
to lock-on. It fades away once you lock on (or when the ghoul is dead or out of range).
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
own vitality sits in the top-left corner.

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

The hunter has 100 vitality (shown top left). A ghoul's blow costs 20 or 26, interrupts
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
- **Dash**: `dash.ogg` plays under each dodge roll, on its own non-positional voice at the flat
  `DODGE_DB` level (no 3D distance falloff or panning), exactly as authored.
- **Footsteps**: `footstep.ogg` fires on every foot plant of the hunter's stride (left/right
  alternate pitch slightly, and sprinting lands louder). `HunterModel.footstep` →
  `HunterPlayer.footstep` → `GameAudio.play_footstep`; rolls and attacks do not play steps.
- **Menu**: `ui_menu_hover.ogg` plays when hovering or focusing a menu button or slider (and
  when Tab opens the pause menu); `ui_menu_confirm.ogg` plays when a button is confirmed, Back
  returns from Options or the slot list, or Tab/Esc backs out of a menu. Hover and confirm each
  have their own non-positional voice, so hovering another button never cuts off a confirm
  chime.

Sword, claw, impact and footstep samples play through a pool of 12 positional voices with
distance falloff, so fights pan and fade naturally around the camera. The dash and the menu
blips use dedicated flat non-positional voices on the `Sound` bus. Music runs on the `Music`
bus; both buses route into `Master`, so the Options sliders control each group independently.
Volume levels, fade time and the voice count are constants at the top of
`scripts/audio_director.gd`.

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
- `scripts/game_menu.gd` — title screen (Continue / New Game / Load Game / Options / Quit),
  pause menu (Resume / Save Game / Load Game / Options / Exit), the shared scrollable
  Save / Load Slots panel, Options with **Audio** / **Display** / **Controls** tabs, the
  scrollable rebinding list, fonts, colours and button layout; saved volume levels live in
  `user://audio_settings.cfg`, the journey slots in `user://savegame.cfg`.
- `scripts/game_settings.gd` — `GameSettings`: default bindings for every action, InputMap
  setup, rebinding (`set_binding`, `reset_bindings`, `binding_text`, `get_binding_events`),
  cross-action conflict removal, the `psx_filter` preference and persistence in
  `user://game_settings.cfg`.
- `scripts/save_system.gd` — `SaveSystem`: `SAVE_PATH`, `SAVE_VERSION`, `MAX_SLOTS` and the
  multi-slot helpers (`list_slots`, `latest_slot_id`, `get_slot_info`, `load_slot`,
  `create_slot`, `save_slot`, `delete_slot`, `delete_all`, `has_save`); `main.gd` builds and
  applies the snapshot (`_build_save_snapshot`, `_apply_save_snapshot`). Version-1 single-slot
  saves are read as Slot 01.
- `scripts/ghoul.gd` — `MAX_HP`, `ATTACKS` (wind-up, strike, recovery, hit frame, damage,
  lunge per attack), chase speed, aggro / leash / attack-trigger radii, hit reach and arc,
  `FALL_RECLAIM_Y` (ravine fall recovery back to the bridge post), stagger durations and the
  death / dissolve timings. The ghoul is not clamped to the bridge deck.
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
  main.gd              Entry point: settings/input setup, title-screen / pause-menu
                       wiring and audio event handlers, ghoul spawning and combat HUD wiring,
                       gate unlock on the ghoul's death, ending logic, restart, the
                       parked relic hunt (behind RELICS_ENABLED) and the automated
                       QA modes described below
  game_menu.gd         GameMenu: title screen (Continue / New Game / Load Game /
                       Options / Quit), Tab pause menu (Resume / Save Game / Load
                       Game / Options / Exit), shared scrollable Save / Load Slots
                       panel, tabbed Options (Audio sliders, Display PSX filter
                       toggle, scrollable Controls rebinding list), and UI blip
                       sounds
  game_settings.gd     GameSettings: rebindable action table, InputMap setup and
                       conflict handling, PSX filter preference, persistence in
                       user://game_settings.cfg
  save_system.gd       SaveSystem: multi-slot journey save/load in
                       user://savegame.cfg (up to 20 slots, newest-first listing,
                       legacy single-slot migration, validation and file helpers)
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
                       positional sword, claw, impact and footstep one-shots, a flat
                       non-positional dash voice (dash.ogg), separate hover/confirm UI voices,
                       Master/Sound/Music bus volumes saved to user://audio_settings.cfg
  collectible.gd       CrimsonRelic (parked relic hunt, kept for future use): crystals,
                       rune ring, beacon, motes, pickup FX
  hud.gd               Top-left hunter vitality bar, bottom-centre lock-on prompt (reflects
                       the lock_on binding), gate banner, intro fade (deferred while the
                       title screen is up), ending overlay, respawn flash, enemy bar, felled
                       note, hurt flash; relic tracker and relic-claim toast are still built
                       but the tracker stays hidden while the hunt is parked
  relic_pips.gd        Custom-drawn diamond progress widget (parked with the relic hunt)
  ps2_post.gd          PS2 presentation pass: virtual pixel grid + posterization
                       with ordered dithering (layer below the HUD); enabled state
                       driven by GameSettings.psx_filter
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
assets/sfx/            Hand-made swings (attack1-4), dash, enemyHit impact, footstep and the
                       ui_menu_hover / ui_menu_confirm menu blips
assets/fonts/          Cinzel, Cinzel Decorative, Cormorant Garamond (SIL OFL 1.1)
```

### PS2 presentation pass

On top of the 3D scene (but beneath the HUD, so text stays sharp) sits a full-screen
`ps2.gdshader` pass that samples the rendered frame on a low-resolution grid and posterizes
each colour channel against a fine 4x4 Bayer dither:

- **Default look**: 480×270 virtual framebuffer, 18 colour levels per channel, 0.55 dither,
  a touch of contrast and saturation.
- **Toggle**: press **F2** in play, or use **Options → Display → PSX Filter**; the choice is
  saved to `user://game_settings.cfg` and restored on the next launch.
- **Tune it**: edit the constants at the top of `scripts/ps2_post.gd`
  (`VIRTUAL_HEIGHT` 224 = very chunky, 360 = subtler; `COLOR_LEVELS` 12 = heavy banding,
  28 = mild; `DITHER_STRENGTH` 0–1.5), or the uniforms in `shaders/ps2.gdshader`.
- **Capture mode**: the filter is on by default in screenshots; press F2 in normal play
  to see the crisp un-filtered look.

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

# Combat test: checks the HUD layout (no title block or hint panel, vitality
# top-left, lock-on prompt shown near the ghoul and hidden while locked on),
# locks onto the bridge ghoul and checks the raised camera convergence, a ghoul
# hit on the hunter, that the ghoul can follow the hunter off the bridge, dodge
# i-frames negating a blow, Shift held through a roll snapping straight into a
# full sprint, the 5-hit chain damage table and damage numbers, that every
# swing and impact played its sample with the combat score engaged, and the
# ghoul's death pose.
godot.exe --headless --path . -- --combattest

# Menu + audio-routing test: walks title -> options -> NEW GAME with button
# presses and real Tab/Esc key events through the pause menu, checks the
# title has Continue / NEW GAME / Load Game, that Options has no Save / Load
# controls, that its Audio / Display / Controls tabs work (PSX filter toggle
# updates and persists the post-process, Controls lists every action in a
# scrollable list without the removed Hide Hints action, rebinding Jump to J
# updates the InputMap, Esc cancels a rebind, Reset Defaults restores), that
# the Master / Sound / Music sliders set the buses in dB and persist, that a
# hover blip never cuts off the confirm chime, that dash.ogg plays on a flat
# non-positional voice at DODGE_DB, that hover/confirm blips and footsteps
# play, and that pause freezes the hunter and Exit/Quit emit cleanly.
godot.exe --headless --path . -- --menutest

# Save / load test: drives the title and pause menus with real button presses;
# checks Continue / Load are disabled with no save, saves a wounded-ghoul
# snapshot with pause > Save Game > NEW SAVE SLOT (Slot 01) and loads it back
# over a mutated world, then fells the ghoul, saves with the doors open as
# Slot 02, loads Slot 02 from title > Load Game, verifies Continue loads the
# newest slot, creates Slots 03..08 and checks the slot list scrolls and
# overwrites in place, then checks corrupt save handling and legacy Slot 01
# migration. Backs up and restores any existing user://savegame.cfg.
godot.exe --headless --path . -- --savetest

# Screenshot director: renders a set of curated camera angles into <dir>.
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots --only=spawn,cathedral_front,gate_open,ending

# Combat showcase shots (lock-on framing, the 5th-hit finisher, the fallen ghoul).
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots --only=combat_ghoul,combat_finisher,combat_slain

# Lock-on prompt shot (bottom-centre tooltip near the ghoul, not yet locked on).
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots --only=lock_hint

# Animation contact sheet: every link of the 5-hit chain, both ghoul attack
# wind-ups and strikes, and the roll -> sprint transition (shots 40_anim_light_1..5,
# 41_anim_ghoul_*_windup, 42_anim_ghoul_*_strike, 43_anim_roll_sprint_a/b/c).
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots --only=anim

# Menu screenshots: title screen (empty and with saves), Options Audio / Display
# (on and toggled) / Controls tabs, Tab pause menu, pause options, Save Slots
# (empty, populated, scrolled) and Load Slots (50_menu_title ..
# 51d_menu_title_controls, 52_menu_pause .. 58_menu_load_slots). Backs up and
# restores the save file and game settings file.
godot.exe --path . --resolution 1280x720 -- --menushots=C:\temp\cv_menu
```

Available shot names: `intro`, `spawn`, `graveyard_carriage`, `mausoleum`, `ruined_arch`,
`bridge`, `cathedral_wide`, `cathedral_front`, `hero_closeup`, `hero_front`, `graveyard_wide`,
`gate_open`, `sanctuary`, `ending`, `gate_note`, `combat_ghoul`, `combat_finisher`,
`combat_slain`, plus the opt-in `lock_hint` shot and `anim` contact sheet (only run when
named in `--only=`).
Menu shots come from the separate `--menushots=<dir>` director.

QA notes: all automated modes and the screenshot directors skip the title screen and start
straight in the world (the menu is disabled in them except for `--menutest`, `--savetest` and
`--menushots`, which enable and drive it). The ghoul's AI is left untouched during normal play.
The combat test and the combat/animation capture blocks drive it through a few small hooks
instead — `ghoul.passive` keeps the ghoul aware of the hunter without starting a chase, and
`player.force_attack(step)`, `player.request_dodge(dir)` and `ghoul.reset_enemy()` let the
tests fire individual attacks and reset the encounter deterministically. `--walktest` removes
the ghoul so the traversal path stays clear. `--menutest` detaches the exit-to-menu and quit
handlers while it exercises those buttons, restores the player's saved volume levels and
settings file at the end, and checks focus remains on Resume after Tab opens the pause menu.
It also checks the Display toggle and Controls rebinding, temporarily rebinding Jump to J and
then restoring defaults before putting the player's own `user://game_settings.cfg` back. It
also confirms the new HUD layout (no title block or hint panel, vitality bar top-left, lock-on
prompt phrase naming the bound lock_on input) and that `dash.ogg` plays for the dodge roll.
`--savetest` and `--menushots` back up any existing `user://savegame.cfg`, run against their
own save slots and restore (or remove) the original file at the end; `--menushots` does the
same for `user://game_settings.cfg`.

## Credits & license notes

- Design, code, shaders and procedural art: created for this project.
- Inspiration: *Vampire Hunter D: Bloodlust* (1999) — an original fan homage; no characters,
  names, music or assets from the film are included.
- Fonts: **Cinzel**, **Cinzel Decorative** and **Cormorant Garamond** by their respective
  authors (The Cinzel Project Authors; Christian Thalmann / Catharsis Fonts), used under the
  SIL Open Font License 1.1. License texts are in `assets/fonts/OFL-*.txt`.
