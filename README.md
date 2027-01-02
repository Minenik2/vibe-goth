# Crimson Vesper

*A gothic hunter's tale — blood moon over Chaythe.*

**Crimson Vesper** is a self-contained third-person action-exploration game built with **Godot 4.8**
(GLES3 / Compatibility renderer, Jolt Physics). It is a playable homage to the gothic
sci-fi wasteland mood of *Vampire Hunter D: Bloodlust* (1999): crimson blood moon, ragged
mountains, a fog-choked ravine, a ruined cathedral, a lone dhampir hunter in a wide-brimmed
hat with a greatsword, a gaunt ghoul that bars the moon bridge — and, beyond the sanctuary, a
pale desert shore where a beached ark lies under a blackened sky: a Vigil Flame shrine at the
crossroads, ruined gateway arches and looping routes, dune scorpions guarding the way to a
ruined sanctuary, and a Skyward Ruin whose landings and ramps climb into the sky. All
characters, environments, shaders, UI, combat effects and animations are generated
procedurally at load time. Dialogue is authored in **Dialogue Manager** (the bundled 4.3.0
addon). The only bundled media are the hand-made score and sword/impact/footstep/menu samples in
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
| **Q** (when the ultimate gauge is full) | Ultimate — **Vesper's Wrath** (rebindable `ultimate` action) |
| **E** (while locked on) | Handgun - fire one round at the locked enemy (rebindable `handgun` action); 5 rounds, refilled by Basic strikes on hit (1st/3rd +1, 5th +2) |
| **Shift** (tap) | Dodge roll (i-frames); with no direction held, a backstep |
| **Shift** (hold) | Sprint (holding Shift after a dodge roll continues straight into a sprint) |
| **Space** | Jump |
| **Mouse** | Orbit the camera (ignored while locked on) |
| **Mouse wheel** | Zoom in / out |
| **Enter** / **Space** / **Esc** (opening) | Continue the opening: the first press skips the Genesis 9:5 quote card into the arrival cinematic, the next hands control to the hunter |
| **Tab** (in game) | Open the pause menu (Resume / Save Game / Load Game / Options / Exit to Menu) |
| **Tab** / **Esc** (in menu) | Back out one step (close Save / Load or Options, then resume) |
| **C** (in game) | Open the character menu (Character / Weapon / Gear / Talents pages) |
| **A** / **D**, arrows, **1**–**4** (character menu) | Switch pages; **W** / **S** selects an attribute on the Character page or a talent on the Talents page |
| **C** / **Esc** / **Tab** (character menu) | Close the character menu and resume the hunt |
| **Esc** or **F1** | Release / recapture the mouse cursor |
| **Left mouse** (cursor released) | Recapture the mouse |
| **F** | Interact: touch a wayside cross rest site, speak with the stranger in the ruin, or advance dialogue |
| **Right mouse** (hold) | Aim / absorb stance: the hunter points his left hand forward, the camera eases in and slips right over his shoulder, and his walk slows; a gothic aim sight appears at centre screen. Rest it on a fallen husk's blood-suck point to drain its blood (~1.35 s) |
| **F2** | Toggle the PS2-style pixelation / posterization filter (world and character-menu stage) |
| **R** | Begin again (after the final ending) |

Touching a rest cross opens a right-side menu with **Level Up**, **Travel** and **Leave**
(**W / S** or the mouse to choose, **Enter** / **F** to select, **Esc** / **Tab** to step back or
leave). **Leave** closes the menu and returns control immediately.
**Level Up** opens the attribute ledger: **W / S**, arrow keys or the mouse select an
attribute; **D** / **Right** (or the **>** chevron beside the selected attribute) queues a point
and **A** / **Left** (or **<**) removes one, so several points can be spread across attributes
before committing. Queued gains and the **Base Stats** they raise highlight blue. **Enter**,
**F**, **Space** or the **Confirm** button spends the total blood for every queued point. The
left panel shows **Level**, **Blood Held** and **Blood Needed** over the three attributes
(Strength, Erosion, Constitution), while the right **Base Stats** panel previews the live
**HP**, **ATK**, **DEF** and **Break Efficiency** totals. Queueing a point previews the raised
level and raises **Blood Needed** to the next offering's price at that level (45 → 65 → 85 …)
even before **Confirm**; removing a point lowers it again, while **Confirm** still spends the
combined escalating total for every queued point. **Esc**, **Tab** or the **Finish**
button (beside **Confirm**) steps back to the rest-site menu. **Travel** lists only the crosses
already touched (the current cross is marked **CURRENT** and cannot be selected) and
teleports the hunter to the chosen cross's spawn point.

These are the default bindings. Every action except **Mouse** look, **Mouse wheel** zoom,
**Esc** back/cancel and the character menu's page keys can be rebound in **Options → Controls** —
movement, sprint, dodge, jump, attack, lock-on, ultimate, handgun, interact, harvest (absorb blood),
pause menu, character menu, the PSX filter toggle, release cursor and begin again. Attack, lock-on and
harvest can be moved off the mouse buttons onto keys (and vice versa).

## Title screen, pause menu and settings

The game opens on the **title screen** over the live outskirts: **Continue**, **New Game**,
**Load Game**, **Options** and **Quit to Desktop**. **Continue** loads the newest save slot and
is greyed out until a save exists; **Load Game** opens the scrollable save-slot list and is
also greyed out without saves. **New Game** opens a fresh journey with the **Genesis 9:5** scripture
card on black (“For your blood, in which is your life, I will surely require payment; …”) with the
exploration score already playing and the gameplay HUD / pause menu held back. The card fades in,
holds, and fades out over about 12 seconds, then dissolves into the **arrival cinematic**: one
continuous ~7 second take that opens high over the southern rim with the blood moon, the cathedral
spires and the graveyard spread out ahead, drifts down to the processional way and follows the
hunter as he walks north between the braziers into the outskirts of Chaythe, finally settling
exactly onto the over-the-shoulder gameplay camera at the spawn point before the HUD and control are
handed back. The opening is skippable in two stages — **Enter**, **Space**, **Esc**, **F** or any
press during the quote cuts the card short into the cinematic, and a press during the cinematic
ends it immediately at the spawn point. Restarting after the ending (*Begin again*) replays the
same quote and arrival; loading a save skips both straight into the saved world. Pressing **Tab**
during play opens the pause menu with **Resume**,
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

### Character menu

Press **C** (the rebindable `character_menu` action) during play to open the hunter's character
screen. The world freezes — enemies, physics and the combat HUD hold — the cursor is freed and
the hunter cannot move until it closes. **C**, **Esc**, **Tab** or the bound `character_menu`
key closes it again and hands control back. It is available in both chapters and is blocked
over the title screen, pause menu, startup opening and cinematic, during story cutscenes,
conversations, the final ending, the Vigil Flame offering screen and after the ending.

The screen uses a **Silver Palace–style layout**: a dedicated 3D stage fills the screen with the
hunter standing on the **right** on a ringed obsidian pedestal before a blood moon and ruined
apse (its own `SubViewport` + `World3D`, key / fill / crimson rim lights and a live copy of
`HunterModel`), while the **left** column carries the hunter's record over a dark gradient.
Across the top sit the brand, four tabs — **CHARACTER**, **MEMENTOS**, **GEAR**, **TALENTS** — and
**Lv.** / **BLOOD** chips.

Switching tabs (click a tab, press **A** / **D** or the arrow keys, or press **1**–**4**) works
like *Zenless Zone Zero*: the new page fades in with a brief gold flash, the stage camera
**eases** to a new orbit / height / distance / FOV framing, and the hunter **changes pose**
(`HunterModel.set_showcase`, separate from gameplay and cutscene animation):

- **CHARACTER** — relaxed three-quarter stance, greatsword sheathed on the back, the moon
  behind his shoulder. The page shows soul level, banked blood and a bar toward the next
  offering cost (`45 + (level − 1) × 20`), then a horizontal **stat strip** of five icons with
  live values: **HP**, **ATK**, **DEF**, **CRIT RATE** and **CRIT DMG**, followed by a `...`
  more button. Clicking the strip (or the button) opens the **stat sheet** overlay: a full-screen
  frosted-glass menu over a blurred, translucent backdrop (`shaders/ui_blur.gdshader`) with
  **Base Stats** rows (HP, ATK, DEF, CRIT Rate, CRIT DMG — icon, label,
  base value and bonus) inside a vertical scroll area whose scroll bar only appears once the
  stats/breakdowns outgrow the panel height, and an **Advanced Stats** section containing only
  **Break Efficiency**, with a circled **i** button that reveals (and hides on a second click) the
  explanation *"The higher the character's break efficiency, the faster you build up the enemy's stun bar."* Clicking anywhere on a Base Stats row (or its trailing **▼ / ▲** chevron) toggles its breakdown; inside the sheet **W** / **S**
  (or **Up** / **Down**) select a row and **Right** / **Left** (or **D** / **A**, or **Enter** /
  **Space**) expand or collapse its breakdown. The **ATK** breakdown follows the reference hierarchy:
  **Base ATK** is split into **Base Level ATK** (the editable `resource/player.tres` base) and
  **Base Memento ATK** (the ATK increase from the currently equipped memento at its level /
  ascension), while **Bonus ATK** shows the bonus on the field, with the indented
  **Overworld Bonus ATK** row reporting the live field bonus including attributes and any
  field-only / memento-passive ATK (`PlayerStats.overworld_bonus_atk`). **HP** likewise splits
  into Base Level HP / Base Memento HP / Bonus HP, and DEF / CRIT Rate / CRIT DMG show their
  base / bonus breakdowns. The sheet closes
  with Esc, its close button, or a click on the scrim (Esc closes the sheet first, leaving the
  character menu open). Below the strip, the **ATTRIBUTES** section lists the three attributes —
  **Strength**, **Erosion** and **Constitution** — each showing only its full name and score
  (no abbreviation, modifier or "D&D ability scores" subtitle). **W** / **S**, hovering or
  clicking a row selects an attribute (highlighted with a gold bar) and its panel shows a
  simple explanation: *Increases ATK*, *Increases CRIT Rate and Break Efficiency*, or
  *Increases HP and DEF*. The attributes feed the
  hunter's `PlayerStats` resource (`scripts/player_stats.gd`): **ATK = base + bonus + overworld
  bonus** (STR adds attribute bonus ATK; `set_overworld_bonus_atk` adds field-only bonus ATK such
  as memento passives, which raises live ATK, strike damage and the Overworld Bonus ATK row),
  **HP = base + bonus** (CON adds bonus HP, and HP is the hunter's
  maximum vitality), **DEF = base + bonus** (CON adds bonus DEF; defense uses hyperbolic
  scaling - atk × (C / (C + DEF)), with C = 100 editable as `EnemyStats.DEFENSE_C` in
  `scripts/enemy_stats.gd`: DEF 0 takes full damage, DEF 100 halves it, and mitigation never
  reaches 100%), **CRIT Rate** (Erosion adds 0.5% per point above 10), **CRIT DMG** (×1.5) and
  **Break Efficiency** (starts at 10; Erosion adds +1 per point above 10). The hunter's base
  values come from the editable **`resource/player.tres`** (`base_atk`, `base_hp`, `base_def`,
  `base_crit_rate`, `crit_dmg`, `base_break_efficiency`): edit the `.tres` and the next scene
  load (game, Character sheet, Level Up previews, Ink Stair and Testing Ground) picks up the
  change. With the script defaults the base is ATK 100 / HP 100 / DEF 0 / CRIT Rate 5% /
  CRIT DMG 150% / Break Efficiency 10, giving 14 / 17 / 21 / 26 / 34 base strike damage; for
  example, setting `base_atk = 60` / `base_hp = 80` in the resource starts the hunter with 80
  vitality and scales the chain to 8.4 / 10.2 / 12.6 / 15.6 / 20.4.
- **MEMENTOS** — a full-screen illustrated card gallery with **no left-hand record column**
  (the column, brand block and readability shade hide; the top tab bar stays). Every memento is
  an editable **`MementoData`** resource in **`resource/mementos/*.tres`** (`scripts/memento_data.gd`:
  id, display name, rarity stars, order, current / max level, current ascension / max ascension /
  level step, Amplify cost / HP / ATK gains, Ascend cost / HP / ATK gains, material name / cost,
  HP / ATK base bonuses, Motive Skill copy, flavor line and
  illustration path); the menu loads and caches them from that directory, so retuning stats or
  swapping the `moss_*.png` art in `assets/mementos/` needs no code change. Mementos level from
  **1 to their current cap** via **Amplify**, then ascend from **0 to 6** via **Ascend**: every
  shipped resource starts at **Lv. 1**, **current ascension 0** and **max ascension 6**, with
  **max level 20 at ascension 0** rising by **10 levels per ascension** (30, 40, 50, 60, 70, 80
  at ascension 6).

  Mementos have three rarity tiers: **3-star (blue)**, **4-star (purple)** and **5-star
  (yellow)**. The number of stars is shown in the rarity colour in a star row left-aligned
  directly above the illustration in the detail, Switch and Ascend views, and the framed card's
  outline, ornament tint and glow follow the memento's rarity colour; switch-grid tiles use
  the same rarity outline, and the currently equipped memento's tile carries a small gold check
  badge in its top-right corner.

  The default view always shows the **currently equipped memento** (also on tab re-entry and
  after closing the Switch or Full Art views). When nothing is equipped it instead shows the
  reference **empty slot**: a silver-framed dark card centre-left with a central cross emblem
  and the script signature **Silver palette**, a faded emblem and **Inactive** caption on the
  right, and an ornate **Use** button at the **bottom right**; **Use**, **Enter**, **Space** or
  clicking the empty card opens the Switch Motive picker. With a memento equipped the default
  view shows an ornate rarity-tinted picture card centre-left beneath its star row (no top
  prev / next arrows and no bottom thumbnail list), and a dark details panel on the right:
  title, an **ascension diamond row** directly below the title (one diamond per ascension point,
  6 by default: greyed out when unearned, each ascension lights one diamond in gold from left to
  right), `Lv. x / Lv. x` (max level 20 at ascension 0, +10 per ascension), **Attributes**
  HP / ATK bonuses with a preview of the resulting base values from `resource/player.tres`,
  **Motive Skill** description and flavor quote, and an **In Use / Not in Use** indicator (no
  rarity text label and no skill-name heading). The Switch and Ascend details panels show the
  same ascension diamond row below their titles. At the **bottom right** sit a circular **Full Art** button with a magnifying-glass
  icon (left of Switch), **Switch** and the progression action: **Amplify** while the memento is
  below its current level cap, flipping to **Ascend** once it reaches the cap. **Enter** / **Space** equips or unequips
  it; unequipping returns to the empty slot. **Left-clicking** the card opens the Switch
  Motive view. The circular **Full Art** button opens a full-overlay **full-art lightbox**
  showing the complete, uncropped illustration (inside a rarity-tinted frame); clicking
  anywhere or **Esc** closes it back to the detail view. The detail view does not
  cycle mementos with **W** / **S**; changing mementos happens only through the **Switch**
  button's Switch Motive view, and leaving Switch without choosing a new memento returns to
  the currently equipped card.

  **Switch** opens the Switch Motive view: a scrollable 3-column grid of memento tiles (rarity
  stars above the art, rarity-coloured outline, level) on the left, the framed card with its
  star row in the centre and the details panel on the right, with the dynamic **Equip / Switch /
  Unequip** action and **Amplify / Ascend** at the bottom right; clicking a tile or **W** / **S** selects,
  **Enter** or the action button applies Equip / Switch / Unequip and takes the player back to
  the Mementos detail view (showing the newly equipped memento, or the empty slot after
  unequipping), while **Esc** returns without changing the equipped memento.

  **Amplify** (below the current level cap) and **Ascend** (at the cap) open the same progression
  view: **Amplify** (active) / **Attune** nav on the left, framed card with its star row, and a
  panel whose header and confirm button read **Amplify** below the cap and **Ascend** at the cap.
  Below the cap the level preview steps `Lv. x/20 → Lv. x+1/20` with HP / ATK rows showing the
  next level (gold `▲`), the **Cost** is banked blood only
  (`level_cost_base + (level − 1) × level_cost_step`, editable per resource), the **Material
  Cost** panel is hidden and no materials are required; the red lock reads **Insufficient
  blood.** when short. Confirming spends that blood (`_on_memento_amplify_requested`), raises the
  memento's level by one (its HP / ATK bonus scales up automatically with level) and leaves
  ascension untouched. At the level cap the view flips to **Ascend**: the level preview
  becomes `Lv. cap/cap → Lv. cap/cap+10`, the HP / ATK rows preview the next ascension, the
  **Material Cost** panel appears with the resource's `ascend_material_name` (Vesper Essence,
  `ascend_material_cost` per ascension, plus owned count) and the **Cost** becomes the ascension
  blood cost (`ascend_cost × (ascension + 1)`). The button is locked red reading **Insufficient
  materials.** when Vesper Essence is short, **Insufficient blood.** when blood is short, locked
  as **Ascension Complete** at max ascensions (6), or active blue when both are affordable.
  At the level cap with an ascension still available, the next unearned diamond in the row
  blinks gold (even while Ascend is locked red for insufficient blood or materials); it stops
  blinking for Amplify and at Ascension Complete.
  Confirming spends both blood and Vesper Essence, raises that memento's ascension count by one
  (up to `max_ascensions` = 6), grows its level cap by `ascension_level_step` (10, so max level
  20 → 80), lights the next ascension diamond, adds an immediate `ASCENSION_BONUS_STEP` spike to
  its HP / ATK scaling ramp, and leaves the memento below the new cap again so the
  view returns to **Amplify** without requiring materials until the next cap. Vesper Essence is banked by
  absorbing non-boss husks (`HARVEST_ESSENCE_REWARD`, 1 per husk) alongside their blood.

  An equipped memento folds its level-scaled bonuses (`max_hp` / `max_atk` scaled down to its
  current level) into the hunter's **BASE ATK and BASE HP**
  (`PlayerStats.set_memento_bonus`, on top of the editable resource values and separate from
  the STR / CON attribute bonus pools), immediately refreshing the Character stat strip,
  stat-sheet **Base Memento ATK / Base Memento HP** breakdown and rest-shrine Base Stats;
  switching replaces the bonus and unequipping restores the exact resource base. Field-only
  ATK from passives or overworld effects is carried by `PlayerStats.overworld_bonus_atk`
  (`player.set_overworld_bonus_atk`, `main.set_overworld_bonus_atk`), cleared on chapter
  transitions / loads and shown as **Overworld Bonus ATK** in the Character stat sheet. The equipped id, per-memento Amplify levels / ascension counts and banked
  Vesper Essence are stored in save slots (`equipped_memento`, `memento_levels`,
  `memento_ascensions`, `vesper_essence`) and reapplied on load, and clear on a fresh chapter
  transition; with no save override each memento uses the resource's current `level` / `ascension`
  fields (1 / 0 by default). Starting a new journey with no memento equipped leaves the base stats untouched.
- **GEAR** — turns to a three-quarter attire pose, left hand at the hat brim, the greatcoat
  billowing while the sword stays sheathed. The page lists the **panoply** he wears (hat,
  crimson-lined greatcoat, scarf, gauntlets, boots) — no enchantments or relics.
- **TALENTS** – a clean, full-screen constellation with **no left-hand panels or text** (the
  record column, brand block and readability shade are hidden and the footer hint goes away).
  The stage camera **zooms out, centres on the hunter and rises above him**, framing him at the
  top-centre of the screen in his grounded greatsword stance. Beneath him, **four circular
  talent medallions ride an ornate gothic crescent arc** linked by chains of small star-nodes
  (left to right):
  1. **HUNTER'S STRIKE** - badge **LEFT CLICK**, detail kind **BASIC ATTACK** - *"Press Basic
     Attack to unleash an attack of up to 5 strikes, dealing DMG. The 1st and 3rd strikes
     grant 1 Ammunition on hit. The 5th strike grants 2 Ammunition on hit."* with the flavor
     line *"One cut is a warning. Five is the verdict."* (`1 / 10`). Its **ABOUT** tab carries
     only that explanation plus the flavor quote, and its **DETAILS** tab lists only the five
     damage percentages (1st-5th strike DMG, computed from `HunterPlayer.ATTACKS`).
  2. **TELL-TALE SHOT** - detail kind **SKILL** - *"Press skill to expend 1 Ammunition and fire
     the gun at a locked target, dealing DMG. Max Ammunition: 5"* with the flavor line *"Five
     rounds, and one last word."* (`1 / 10`).
  3. **WALPURGISNACHT** - detail kind **ULTIMATE** - *"Launch an attack that deals DMG"*
     (`1 / 10`).
  4. **LAST SHOT** - detail kind **SKILL PASSIVE** - *"Hitting an enemy with the last round
     deals extra damage."* (`1 / 10`).

  The arc is drawn as a pair of **black-ink wings**: layered rows of tapered feather blades
  (long trailing primaries, secondaries and short coverts) sweep along each half of the
  crescent, with long feather blades fanning past both wing tips. The wings meet at the bottom
  centre around a ragged **ink splatter** (dripping spikes, droplets and streaks) pierced by a
  small ornate gothic **sword** (swept quillons, diamond pommel, dark blade) pointing down
  between them. Each medallion is an ivory-and-silver disc set in a dark ring of alternating
  spikes with a procedural ink emblem (blade, revolver, wrath burst, last round), name and
  rank caption on a dark plaque; hovering lights it up, and **W** / **S** moves the highlight
  without opening anything. **Clicking a medallion is the only thing that expands the
  UI**: the arc slides left (and the camera eases the hunter left with it) while a gothic
  **detail panel slides in on the right** with the talent name, category, **Lv.** readout,
  **ABOUT** / **DETAILS** tabs, lore text, rank-effect lines, blood cost, level requirement and
  an upgrade status button. Clicking the selected medallion again, clicking empty stage space or
  switching tabs collapses it. The arc is drawn in `scripts/talent_arc.gd`; the overlay layout,
  detail panel and interactions live in `scripts/character_menu.gd`.

All values are pulled live from the run when the screen opens (`_level`, `_blood`, `_stats`,
`_level_up_cost()`, `player.hp`), so it matches the HUD and the Vigil Flame screen. The menu is
built in `scripts/character_menu.gd` in the same gothic gold / ivory / crimson style as the rest
of the UI, with hover / confirm blips from `audio_director.gd`.

The **PSX filter** follows the world setting onto the 3D stage: when it is on, the character
menu's own `SubViewport` runs the same `shaders/ps2.gdshader` pass (same `PS2Post` tuning
constants) over the hunter, pedestal and blood moon, while the menu's text, tabs and panels sit
above it and stay crisp — exactly like the HUD over the filtered world. **F2** (or the bound
`toggle_filter` key) still flips it live while the menu is open, updating both the frozen world
and the stage, and the choice persists as usual.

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
  right from the pause menu. Saving is blocked during the story cutscene, conversations, the
  final ending and while resting at the Vigil Flame, and up to 20 slots are supported; the list
  scrolls as soon as more slots exist than fit on screen.
- **Deleting a slot** — in either the Load Slots or Save Slots panel, focus a slot row
  (arrow keys / Tab) or hover it with the mouse and **hold X** for one second. A crimson bar
  fills along the bottom of the row and the status line counts up (“Keep holding X to delete
  Slot 02 · 45%”); releasing X early cancels. After a full hold the slot is removed from
  `user://savegame.cfg`, the list rebuilds with focus on the next row, and deleting the last
  slot disables **Continue** / **Load Game** again. The hint under the list always reads
  *Hold X on a slot to delete it.* on its own line below the status message, so save
  confirmations, delete messages and errors never replace it.
- A save stores the hunter's position, facing, camera angles, safe ground and vitality, the
  active chapter (Chaythe or the Pale Shore), every living ghoul's and dune scorpion's health,
  post, facing and buried/emerged state, whether the ghoul was felled, whether the ruin was
  found and the stranger spoken to, the state of Chaythe's doors (open, sealed, or the pending
  unlock after the kill), the touched rest crosses (`rest_sites_discovered`, `last_rest_site`)
  plus the legacy `checkpoint_rested` flag for the shore respawn point, the
  hunter's blood, level and D&D attributes (STR / ERO / CON), parked relic flags, collected count and play time.
  Its summary looks like *The doors of Chaythe stand open · 04:12* or *The Pale Shore · the
  ruin lies beyond the dunes · 06:30*.
- Loading closes the menu, restores the saved world exactly (reopening or re-sealing the
  doors, respawning or clearing the ghouls, returning to the saved chapter with its
  environment, scorpions, quest state, touched crosses / lit states / last respawn cross and
  level/blood/attributes), puts
  the hunter back at the saved spot with the saved health and camera, cancels any opening quote /
  arrival cinematic that is still playing, and resumes play with the exploration / combat score.
- Loading never touches your volume, display or control settings. Old single-slot saves from the earlier format
  are read as **Slot 01** and upgraded to the multi-slot layout on the next save. The test
  modes and screenshot director back up and restore the existing save file before they run.

Where to change volumes in dB:
- **Per sound** — the constants at the top of `scripts/audio_director.gd`: `ATTACK_DB`,
  `ENEMY_HIT_DB`, `HURT_DB`, `ENEMY_SWING_DB`, `GHOST_DEATH_DB`, `DODGE_DB`,
  `FOOTSTEP_WALK_DB`, `FOOTSTEP_SPRINT_DB`, `UI_HOVER_DB`, `UI_CONFIRM_DB`, `TALENT_HOVER_DB`,
  `TALENT_HIT_DB`, `BREAK_DB` for sound effects, and `TITLE_DB`, `EXPLORE_DB`, `COMBAT_DB`,
  `CHARACTER_DB` for the music. Lower a value by N to make that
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
to the altar to trigger the story.

If you fall into the cursed water of the ravine — or fall to the ghoul — you are pulled back
to the last safe ground with a crimson flash (checkpoint-based respawn).

### The parasite, the Pale Shore and the stranger

Stepping up to the altar of Chaythe begins a short in-engine cutscene told purely through
poses and camera fades — there are no dialogue lines. A gooey black parasite latches onto the
hunter's left hand; he inspects it, panics as it burrows under the gauntlet, draws his
greatsword to cut the arm away — and collapses as the camera fades to black.

The hunter wakes with full health in **Chapter II — The Pale Shore**: a pale, dune-covered
wasteland under a dark teal-to-black sky, laid out like a compact, vertical Dark Souls
location. A colossal beached ark lies canted in the sand with its torn white sails hanging
loose; thin poles topped with crow ornaments line the pilgrim road; small boat hulls, rocks, a
dark horse and its cloaked rider dot the dunes. The chapter card fades in and the quest tracker
reads **FIND THE RUIN**. Once control returns, the **Tab** pause menu (Resume / Save Game /
Load Game / Options / Exit to Menu) is available again just as in Chapter I.

- **Wayside Orthodox crosses** (`assets/restSite/rest_site.tscn`, an editable individual scene)
  stand at the pilgrim crossroads and on the Skyward Ruin summit.
  Each is a three-bar Orthodox cross (upper titulus, broad main crossbar, slanted footrest) on
  a stepped stone plinth with a hovering crimson heart crystal, cool red ember/mote particles, a
  flickering crimson light and a red burst when touched. Walk up and press **F** (**TOUCH THE
  CROSS**): vitality is restored, the cross lights up and becomes your respawn point, every
  scorpion on the shore returns fresh and buried to its ambush post, and the right-side
  **Level Up / Travel / Leave** menu opens. Touched crosses stay remembered in the save;
  **Travel** moves only between those already touched, and **Leave** closes the menu.
- **D&D-style leveling**: the HUD shows *LEVEL n · BLOOD n*. Every slain non-boss enemy -
  ghouls and dune scorpions - leaves a drainable husk behind and drops no “slain” note. Hold
  the absorb action (**Right mouse** by default, rebindable) near a corpse to enter the aim
  stance: the hunter points his left hand forward, the camera draws in a little and slips right over his shoulder, his walk slows
  and a gothic reticle with a crimson hitmarker appears. The blood only flows when that reticle
  rests on the husk's blood-suck point; keep it there for about 1.35 s and crimson blood streams
  into the hunter's hand, the husk dissolves and the blood is banked (+45 per scorpion, +120 per
  ghoul; bosses award blood on death and cannot be drained). Landed sword and handgun blows also
  flash the gothic hitmarker at centre screen. At the
  Vigil Flame, spend banked blood to raise attributes by +1 each — **STR** (adds 1 ATK),
  **Erosion** (adds 0.5% CRIT Rate and 1 Break Efficiency) or **CON** (adds 5 HP and 1 DEF) (all
  start at 10, with the bonuses of `PlayerStats`). Queue points before committing with **D** / **Right** (or the **>**
  chevron) to add and **A** / **Left** (or **<**) to remove, spreading them across attributes if
  you like; every queued point raises the level by 1. The Level Up screen shows
  Level / Blood Held / Blood Needed and the three attributes on the left with a Base Stats
  (HP / ATK / DEF / Break Efficiency) panel on the right, previewing the combined gains before **Confirm** and
  highlighting the queued attributes and any increased base stats in blue. Queueing a point
  previews the higher level and updates **Blood Needed** to the price of the next offering at
  that level (45, then 65, 85, …), returning it as points are removed. The first point
  costs 45 blood and each subsequent level costs 20 more, so queued points cost the escalating
  total (`45 + (level - 1) × 20` for each point) spent when **Confirm** commits them; **Confirm**
  is greyed out when nothing is queued or the banked blood cannot cover the whole total. Queueing, removing and spending
  points each tick with `clock_tick.ogg`. **Esc**, **Tab** or the **Finish** button beside
  **Confirm** leaves the menu.
- **Dune Scorpions** lie buried at ambush spots along the pilgrim road, the hub and the two
  looping routes, and burst out as you approach. They fight like the ghoul — telegraphed pincer
  and tail-lash strikes, a stagger, the same lock-on, dodge and 5-hit chain. A floating hp bar sits
  above its model, with the white break meter underneath, and its HP / attack / DEF / break
  threshold live in `resource/enemies/dune_scorpion.tres`.
- **Ruined routes & the Skyward Ruin**: broken gateway arches and flanking waystones mark the
  eastern and western loop routes that leave the Vigil Flame hub, skirt the sanctuary and
  rejoin the pilgrim road. From the sanctuary's front-east corner a stone bridge reaches the
  base of the **Skyward Ruin**: eight stone landings linked by ramps that zigzag up through
  the sky, ending at an open-air summit crowned by the **Skyward Cross** rest site with a wide
  view over the whole shore. (Falling or dying on the shore returns you to the last touched
  cross's spawn point — or the shore spawn — with the scorpions reset.)
- Follow the pilgrim road to the ruined stone sanctuary at the foot of the ark. Stepping inside
  marks the ruin as found and updates the quest to **SPEAK TO THE STRANGER**.
- Beside the lantern in the ruin stands a cloaked stranger. Press **F** (or your bound
  `interact` key) when the prompt appears to talk. His conversation is authored in
  **Dialogue Manager** (`dialogue/pale_shore.dialogue`, cue `pale_shore`): `main.gd` fetches
  each `DialogueLine` from the addon, the prompt switches from **CONTINUE** to **END** on the
  last line, and the bound interact key advances it. He tells of a **vampire** that fled the
  shore and waits beneath the beached ark; saying goodbye closes Chapter II with the final
  ending card and *Press R to begin again*.

The world layout is built in `scripts/desert_builder.gd` (the Pale Shore sits far from Chaythe
at `DESERT_ORIGIN` with its own environment, sky, lights and colliders); the ambushes, blood
absorption, Vigil Flame rest/leveling, ruin discovery, Dialogue Manager conversation and final
ending are driven from `scripts/main.gd`.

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
The first time you approach a living enemy, a prompt appears at the bottom centre of the screen
— by default *"middle mouse button to lock onto target"* — naming whatever input is currently
bound to lock-on. It stays up for a few seconds (or until you lock on / back away), then it is
gone for good: **the lock-on tooltip only appears once per run**, never again on later enemy
encounters.
The camera swings over the right shoulder so the ghoul sits near the centre of the screen
with a slowly turning crimson reticle drawn on it; mouse look is suspended, the hunter
strafes while still facing the target, and every attack lunges straight at it.
The lock breaks if the target dies, drifts beyond 34 m or changes height by more than
4.5 m; press **middle mouse** again to release it manually.

### Break meter

Every enemy carries a **break meter** drawn as a **white bar directly under its HP bar** —
under the floating world-space bar above non-boss ghouls and scorpions, and under the top-centre
boss bar for the Thorn Warden. Each landed hit fills it: at the starting Break Efficiency of 10,
a hit adds one point of break per point of damage dealt, and the gain scales linearly with
Break Efficiency (`dealt × BREAK_GAIN_PER_DAMAGE × (break_efficiency / 10)`, with the base rate
`BREAK_GAIN_PER_DAMAGE = 1.0`). When the meter reaches the enemy's
**break threshold** (editable `break_threshold` on each `resource/enemies/*.tres` resource,
default **100**), the meter resets and the enemy is **stunned for 1 second** and left
**vulnerable for 5 seconds**, taking **1.5×** damage for the whole window (the 1-second stun
overlaps the 5-second vulnerability). The break meter stays empty and does not build while the
enemy is stunned or vulnerable. Break Efficiency starts at **10** and rises by **+1 per Erosion
point above 10**; the break stun length, vulnerability length, damage multiplier and base gain
rate live in `EnemyStats` (`BREAK_STUN_TIME`, `VULNERABLE_TIME`, `VULNERABLE_DAMAGE_MULT`) and
`PlayerStats` (`BREAK_GAIN_PER_DAMAGE`).

Filling the meter lands as a **break detonation**: a world-space `BreakBurstFX`
(twin gold/crimson ground shockwaves, a white-gold core flash with an eight-blade
shard star, an ember spray and a brief warm light), a white-hot flash and eye flare
on the broken ghoul or scorpion, a golden slash with sparks across its floating
break bar, a gold screen-edge surge (`break_flash` on `vignette.gdshader`), a
`BREAK!` callout with expanding shock rings and ragged shard rays drawn in
`CombatOverlay`, a flare across the HUD break bar, a camera kick (`0.86` shake /
`1.8` FOV punch via `HunterPlayer.add_shake`) and a layered break stinger
(`GameAudio.play_break`: low-pitched `enemyHit.ogg`, two pitched blade samples and
a flat confirm-bell voice). These are purely cosmetic - the meter still resets to
zero the instant the enemy breaks and the stun / vulnerability timings are
unchanged.

### Ultimate — Vesper's Wrath

A circular ultimate gauge sits in the bottom-right corner of the HUD: an ornate brass dial with
studs, ticks and a crimson-to-gold charge arc, a key-cap badge showing the current `ultimate`
binding (**Q** by default), and a readout under the title **VESPER'S WRATH**. Its centre shows
the charge percentage while filling (**CHARGE**), a glowing four-point Vesper star and **READY**
when full, and the remaining whole seconds during the cooldown (**COOLDOWN**).

- **Charge** — every sword hit that lands on an enemy adds 14 energy (a kill adds 16 more), up
  to 100. Missed swings add nothing.
- **Trigger** — at full charge, press **Q**. The key is ignored when the gauge is empty,
  partially charged, cooling down, or the hunter's control is locked (opening, dialogue, rest
  screen, cutscenes, endings).
- **The sequence** — the hunter drops into a coiled guard, lifts the greatsword overhead as the
  blade burns crimson-gold and his coat flares, then slams it down in a wide massive strike. A
  dedicated cinematic camera sweeps around **in front of the hunter** (three-quarter front
  framing, a low push-in on the wind-up, then a wide jittering impact shot) and returns to the
  normal follow camera when it ends. For the whole ~2.75 s sequence the world holds its breath:
  every ghoul and scorpion is frozen, ambushes are held back, and the hunter is invulnerable, so
  the camera work can never get him hurt.
- **The strike** — at the impact beat (1.55 s in) the blade discharges an area strike 8 m around
  the hunter, dealing 90 damage to every enemy caught in it (a ghoul takes 90 of its 112, and the
  burst is enough to finish wounded enemies of either chapter).
- **Cooldown** — once the sequence finishes the ultimate goes on an 18 second cooldown (frozen
  during the cinematic, so it starts counting when control returns) while the gauge counts down
  in seconds; the gauge charges again only after the cooldown expires. The gauge and cooldown
  reset when a new chapter starts, on respawn and when loading a save.

### Victorian handgun

A second indicator sits in the bottom-right corner just left of the ultimate gauge: a gothic
thorn-crown arc of silver rails, thorns and hanging fleur-de-lis filigree. **Every long silver
spike radiating from the crown is one loaded round** — five tall needles when the cylinder is
full. Firing a round replaces its needle with a short dark crimson stub; landing a hit feeds a
fresh needle back in. A small key-cap badge in the hollow of the crown shows the current
`handgun` binding (**E** by default). There is no icon or caption text: the crown flashes on
each shot, the refilled spike flares warm, and when the cylinder is empty the whole arc and
badge pulse a warning crimson around the five stubs (drawn in `scripts/handgun_gauge.gd`).

- **Lock-on required** — the handgun only fires at the currently locked enemy; pressing **E**
  with no lock (or while control is locked, during dialogue/cutscenes, while rolling or mid
  sword swing, or during Vesper's Wrath) does nothing.
- **One round per press** — each press of **E** fires a single hitscan round at the locked
  target for 20 damage, with a 0.45 s trigger cooldown. The cylinder holds 5 rounds and does
  not reload on its own.
- **Hit regeneration** - Ammunition comes from Basic strikes that land on an enemy:
  the **1st** and **3rd** strikes grant **1** round, the **2nd** and **4th** grant none, and
  the **5th** strike grants **2** rounds (once per strike on hit). An ultimate strike feeds
  1 round per enemy caught. All capped at 5. Gun hits do not charge the ultimate or
  regenerate rounds themselves.
- **Shot presentation** — the hunter snaps his right arm up and levels a small engraved
  Victorian revolver (rosewood grip, gold bands, lanyard ring), with a short recoil kick,
  muzzle burst, additive tracer, impact burst/ring on the locked foe and a short camera/fov
  punch. The shot plays the dedicated `bullet_impact.ogg` sample; an empty trigger pull plays
  a dry click instead.
- **Reset** — the cylinder refills to 5 when a new chapter starts, on respawn and when
  loading a save.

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

Damage in the table is the base value at **ATK 100**; every strike scales with the hunter's
current **ATK** (`damage x ATK / 100`).

| # | Strike | Base damage | Ammo on hit | Reach / arc | Feel |
| --- | --- | --- | --- | --- | --- |
| 1 | **Opening Cut** | 14 | +1 | 2.55 m / 105° | Quick diagonal slash from the right hip |
| 2 | **Rising Riposte** | 17 | +0 | 2.60 m / 105° | Backhand return cutting upward to the left |
| 3 | **Heaven's Cleave** | 21 | +1 | 2.85 m / 72° | Two-handed overhead chop with a deep step-in |
| 4 | **Wheel of Vesper** | 26 | +0 | 3.05 m / 180° | Full spinning sweep that hits on both sides |
| 5 | **Vesper's Verdict** | 34 | +2 | 3.30 m / 98° | Committed lunging execution with a crimson crescent |

At ATK 100 the full chain deals 112 damage - exactly the ghoul's health - so a clean,
uninterrupted five-hit string fells it from full, and the 1st / 3rd / 5th strikes feed
1 / 1 / 2 Ammunition into the handgun on hit. At other ATK values the chain total scales as
`112 x ATK / 100` (for example, at base ATK 60 it deals 67.2). Hits 1-3 flinch the ghoul (brief stagger and knockback,
but they never cancel a blow it has already started); hit 4 staggers it longer; hit 5
flings it back and staggers it for almost a second. Every strike pops an escalating,
colour-coded damage number over the ghoul and drains the floating hp bar above its 3D model
(non-boss enemies use that world-space bar; only bosses use the top-centre bar); the hunter's
own vitality sits in the top-left corner inside an ornate silver reliquary frame — a round
blood-orb medallion with the current vitality number, joined to a long filigree-framed crimson
bar with engraved bead rails, feather fronds and scrollwork (drawn procedurally in
`scripts/vitality_frame.gd`).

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

The hunter's maximum vitality is the **HP** total on `PlayerStats` - `base_hp` from
`resource/player.tres` plus 5 per CON point above 10 (script default base 100; edit the
resource to change it) - shown top left. A ghoul's blow costs its resource
attack value (20 Rake / 26 Slam by default) before hyperbolic DEF mitigation -
atk × (C / (C + DEF)) with C = 100 editable in `scripts/enemy_stats.gd` - and the same
formula reduces the hunter's blows against an enemy's resource DEF. A ghoul's HP, attack
damage and DEF all live in `resource/enemies/ghoul.tres`. Each blow interrupts the current
attack, knocks the hunter back and flashes a crimson vignette. If vitality reaches zero, the
hunter collapses and is returned to the last safe ground with full health; the ghoul resets
to its post on the bridge. A slain non-boss ghoul stays dead — its body topples backward and
lies still as a drainable husk; hold the absorb binding beside it to draw its blood (+120 per
ghoul) and crumble the husk into drifting ash. Two seconds after it falls the banner
**THE WAY IS OPEN — The Gate Stirs** announces the parting of Chaythe's doors.

### Sound

The score and all combat audio are hand-made and live in `assets/music/` and `assets/sfx/`;
`scripts/audio_director.gd` (`GameAudio`) mixes them at runtime.

- **Score**: `castle3_song.ogg` is the title theme, `castle2_song.ogg` the combat theme and
  `character_menu.ogg` the character menu theme. Exploration is a shuffled playlist of
  `castle1_song.ogg`, `gothic_gritty1.mp3` and `gothic_gritty2.mp3`: each visit to the
  exploration score draws a track from a shuffled bag so all three play in random order with no
  back-to-back repeats, and the next track crossfades in just before the current one ends. The
  two decks crossfade over 1.4 s whenever the screen changes, the character menu opens or
  closes, the ghoul starts or stops engaging the hunter or the game begins; closing the
  character menu restores whatever score was playing before it opened. The combat theme is held
  for 3.6 s through a boss's fall and 2.4 s after an ordinary enemy dies before the exploration
  playlist returns. All loops are seamless.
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
- **Ultimate**: the wind-up layers two pitched sword samples (`attack4` and `attack2`), and the
  impact layers the heaviest swing (`attack4`, pitched low) with `enemyHit.ogg` — no extra audio
  files, everything reuses the bundled SFX.
- **Handgun**: a shot plays the dedicated `bullet_impact.ogg` sample; an empty cylinder plays
  `ui_menu_hover.ogg` pitched down as a dry click.
- **Footsteps**: `footstep.ogg` fires on every foot plant of the hunter's stride (left/right
  alternate pitch slightly, and sprinting lands louder). `HunterModel.footstep` →
  `HunterPlayer.footstep` → `GameAudio.play_footstep`; rolls and attacks do not play steps.
- **Menu**: `ui_menu_hover.ogg` plays when hovering or focusing a menu button or slider (and
  when Tab opens the pause menu); `ui_menu_confirm.ogg` plays when a button is confirmed, Back
  returns from Options or the slot list, or Tab/Esc backs out of a menu. Hover and confirm each
  have their own non-positional voice, so hovering another button never cuts off a confirm
  chime.
- **Talents**: `talent_hover.ogg` plays when the pointer or keyboard highlight moves onto a
  talent medallion on the Talents page, and `talent_hit.ogg` plays when a medallion is clicked
  (including clicking the selected medallion to collapse its detail panel). Each has its own
  flat non-positional voice so a click is never cut by the hover sample.
- **Level Up**: `clock_tick.ogg` plays on its own flat non-positional voice whenever a point is
  queued or removed in the Vigil Flame offering screen (chevrons, **A** / **D** or the arrow
  keys) and once when **Confirm** spends the queued points; a refused allocation (not enough
  blood) stays silent.

Sword, claw, impact and footstep samples play through a pool of 12 positional voices with
distance falloff, so fights pan and fade naturally around the camera. Each positional voice is
capped at its authored dB (`max_db = volume_db`), so pulling the camera close to the hunter or an
enemy never makes a sound louder; distance only fades and pans it. The dash and the menu
blips use dedicated flat non-positional voices on the `Sound` bus. Music runs on the `Music`
bus; both buses route into `Master`, so the Options sliders control each group independently.
Volume levels, fade time and the voice count are constants at the top of
`scripts/audio_director.gd`.

### Tuning it

Combat constants live at the top of their scripts:

- `scripts/player.gd` - `ATTACKS` (per-hit base damage at ATK 100, ammo grant, duration,
  hit/cancel frames, lunge, reach, arc, slash effect, shake, blade glow), dodge distance /
  duration / i-frame window,
  `DODGE_SPRINT_CANCEL`, `LOCK_RANGE`, `LOCK_BREAK_RANGE`, camera lock rate and shoulder
  offset, `CAM_HEIGHT` / `CAM_PITCH` and the lock-on lift (`LOCK_CAM_HEIGHT`,
  `LOCK_PITCH_BIAS`), `COMBO_GRACE`, and the ultimate's `ULT_MAX`, `ULT_ENERGY_PER_HIT`,
  `ULT_ENERGY_ON_KILL`, `ULT_COOLDOWN`, `ULT_DURATION`, `ULT_IMPACT_TIME`, `ULT_CAM_IN`,
  `ULT_DAMAGE` and `ULT_RADIUS`, plus the handgun's `GUN_MAX_AMMO`, `GUN_DAMAGE`,
  `GUN_COOLDOWN`, `GUN_REGEN_PER_HIT` (ultimate only) and `GUN_EMPTY_CLICK_CD`.
- `scripts/player_stats.gd` — `PlayerStats` resource: soul `level` (starts at 1 and stays in
  sync with the hunter's level) plus base / bonus pools for `base_atk`, `bonus_atk`, `base_hp`,
  `bonus_hp`, `base_def`, `bonus_def`, `base_crit_rate`, `bonus_crit_rate`, `crit_dmg`,
  `base_break_efficiency`, `bonus_break_efficiency`, computed totals `atk`, `hp`, `def`,
  `crit_rate`, `break_efficiency`, and the attribute scaling constants (`ATK_PER_STR = 1`,
  `HP_PER_CON = 5`, `DEF_PER_CON = 1`, `CRIT_RATE_PER_EROSION = 0.005`,
  `BREAK_EFFICIENCY_PER_EROSION = 1`, `BASE_BREAK_EFFICIENCY = 10`, `BREAK_GAIN_PER_DAMAGE = 1`,
  `REFERENCE_ATK = 100`, `RESOURCE_PATH = "res://resource/player.tres"`).
  `PlayerStats.load_base()` loads and duplicates the editable `resource/player.tres` so the
  hunter, Character sheet and Level Up previews share its base values without mutating the
  cached resource. `PlayerStats.break_gain(dealt, break_efficiency)` returns the break meter
  added by a hit. Erosion is stored under the `erosion` attribute id in saves, stats
  dictionaries and UI constants.
- `scripts/enemy_stats.gd` — `EnemyStats` resource shared by every enemy: editable `display_name`,
  `felled`, `boss`, `max_hp`, `def`, `break_threshold` (default 100), `attack`, `heavy_attack`,
  `blood_reward` and `scale`, plus `DEFENSE_C := 100.0` (the hyperbolic defense constant C),
  the break constants (`BREAK_STUN_TIME = 1`, `VULNERABLE_TIME = 5`,
  `VULNERABLE_DAMAGE_MULT = 1.5`) and the shared
  `EnemyStats.mitigate(atk, def) -> atk × (C / (C + DEF))` helper. The editable `.tres` files
  live under `resource/enemies/`: `ghoul.tres` (the one standard ghoul), `thorn_warden.tres`
  (the boss) and `dune_scorpion.tres`.
- `scripts/main.gd` — `RELICS_ENABLED` (parked relic hunt), `GATE_UNLOCK_DELAY` (pause
  between the ghoul's death and the gate opening), `HARVEST_DURATION` / `HARVEST_RANGE`
  (holding absorb beside a husk), `CHECKPOINT_RANGE` / `CHECKPOINT_HEIGHT` (Vigil Flame
  interaction), `STAT_IDS` / `STAT_LABELS` (the three D&D attributes STR / ERO / CON) and
  `_level_up_cost()` (`45 + (level - 1) × 20`).
- `scripts/scorpion.gd` — `DesertScorpion`; fallback `BLOOD_REWARD` / `MAX_HP` constants and
  attack wind-ups/timings. Live HP, attack damage, DEF and blood reward come from
  `resource/enemies/dune_scorpion.tres`.
- `scripts/desert_builder.gd` — `CHECKPOINT_LOCAL`, `SCORPION_SPOTS`, the `BRANCH_*` loop
  polylines and `SKY_TIERS` / `SUMMIT_LOCAL` / `SUMMIT_TOP_Y` (Skyward Ruin layout).
- `scripts/audio_director.gd` — `TITLE_DB`, `EXPLORE_DB`, `COMBAT_DB`, `CHARACTER_DB`, `MUSIC_FADE`,
  `EXPLORE_TRACKS` (the shuffled exploration playlist), `SFX_VOICES`, the per-sound dB offsets (`ATTACK_DB`, `FOOTSTEP_WALK_DB`,
  `FOOTSTEP_SPRINT_DB`, `UI_HOVER_DB`, `UI_CONFIRM_DB`, `TALENT_HOVER_DB`, `TALENT_HIT_DB`, …)
  and the pitch ranges.
- `scripts/game_menu.gd` — title screen (Continue / New Game / Load Game / Options / Quit),
  pause menu (Resume / Save Game / Load Game / Options / Exit), the shared scrollable
  Save / Load Slots panel (including hold-X slot deletion with its progress bar and
  prompt), Options with **Audio** / **Display** / **Controls** tabs, the
  scrollable rebinding list, fonts, colours and button layout; saved volume levels live in
  `user://audio_settings.cfg`, the journey slots in `user://savegame.cfg`.
- `scripts/game_settings.gd` — `GameSettings`: default bindings for every action, InputMap
  setup, rebinding (`set_binding`, `reset_bindings`, `binding_text`, `get_binding_events`),
  cross-action conflict removal, the `psx_filter` preference and persistence in
  `user://game_settings.cfg`.
- `scripts/character_menu.gd` – `TAB_RIGS` (per-tab showcase `pose`, camera `yaw` / `height` /
  `dist` / `fov` / `shift` / `focus_y` / `model_yaw`), `TABS`, `STATS` (attribute names and
  descriptions), `STAT_SUMMARY` (stat strip / Base Stats rows), `BREAK_EFFICIENCY_HELP` (the
  Break Efficiency click-to-reveal explanation), expandable stat-sheet breakdown rows
  (`_stat_sheet_details` / `_stat_sheet_expanded`, chevron buttons and arrow-key selection
  with Base Level ATK / Base Memento ATK / Overworld Bonus ATK), `ATTACK_NOTES`, `MEMENTO_DIR` /
  `load_mementos` / `find_memento` (loads `MementoData` resources from `resource/mementos/*.tres`
  sorted by `order`), `GEAR_ITEMS` and `TALENTS` (the four medallions in
  left-to-right arc order: Hunter's Strike, E Tell-Tale Shot, Q Walpurgisnacht, last-shot
  passive, each with badge / emblem / rank / cost / requirement / ABOUT and DETAILS copy;
  Hunter's Strike's DETAILS lines are rebuilt live from `HunterPlayer.ATTACKS` as 1st–5th
  strike DMG percentages). The Talents
  overlay (`_talent_arc`, `_detail_holder`, `_detail_panel`, `_open_talent_detail` click
  handlers, `about` / `details` tabs and the slide/collapse animation) is built in the same
  script. Showcase poses live in `scripts/hunter_model.gd` (`set_showcase`, `_showcase_target`,
  `_apply_showcase`: `character`, `weapon` (the drawn-guard pose behind the Mementos overlay),
  `gear`, `talents`; `""` returns to normal play
  animation). The Mementos overlay (`_mementos_overlay`, `_memento_detail_root`,
  `_memento_switch_root`, `_memento_ascend_root`, `_memento_art_root` with `_memento_art_card` /
  `_memento_art_picture` full-art lightbox, `_memento_card`, `RarityStars`
  (`_memento_stars`, `_memento_switch_stars`, `_memento_ascend_stars`, `_memento_grid_stars`),
  `MagnifierIcon`, `MementoCardOrnament` with its rarity `frame_color` / `signature_text`,
  `EmptyMementoArt` / `InactiveEmblem` / `NotificationDot` (empty slot drawing), the empty-slot
  controls `_memento_empty_root`, `_memento_empty_card`, `_memento_empty_picture`,
  `_memento_empty_card_ornament`, `_memento_empty_inactive`, `_memento_empty_inactive_label`,
  `_memento_use_btn` (shown when `_equipped_memento == ""`, hiding `_memento_detail_stage`,
  `_memento_detail_panel` and `_memento_detail_footer`), `_sync_memento_selection_to_equipped`,
  `AscensionDiamonds` (`_memento_diamonds`, `_memento_switch_diamonds`,
  `_memento_ascend_diamonds` with `count` / `current_ascension` / `blink_next` /
  `set_blink_next` / `set_ascension`; the next unearned diamond blinks at the level cap while
  ascension remains, even with insufficient materials),
  `_memento_art_btn`, `_memento_switch_btn`, `_memento_ascend_btn`, `_memento_ascend_header_title`,
  `_memento_ascend_header_sub`, `_memento_ascend_material_bar`, `_memento_ascend_material_panel`,
  `_memento_switch_action_btn`, `_memento_ascend_confirm_btn`, `set_equipped_memento`,
  `set_memento_ascensions`, `set_memento_levels`, `set_vesper_essence`, `get_memento_level`,
  `memento_equip_requested`, `memento_amplify_requested`, `memento_ascend_requested`) is built in the
  same script; its illustrations live in `assets/mementos/`.
- `scripts/memento_data.gd` — `MementoData` resource (`class_name`): exported identity (`id`,
  `MIN_BONUS_SCALE` 0.05 (level-1 minimum share of max HP / ATK), `ASCENSION_BONUS_STEP`
  (immediate share of max HP / ATK granted per ascension),
  `display_name`, `rarity` as 3 / 4 / 5 stars, `order`), progression (`level` default 1,
  `max_level` default 20, current `ascension` default 0, `max_ascensions` default 6,
  `ascension_level_step` 10, `ascend_cost`, `level_cost_base` 20, `level_cost_step` 10,
  `ascend_material_name` Vesper Essence, `ascend_material_cost` 1), max bonuses (`max_hp`,
  `max_atk` — the full HP / ATK bonus granted at maximum level, Lv. 80 by default), copy
  (`skill_name`, `skill_desc`, `flavor`) and `image`, plus
  `color_for_rarity(stars)` / `rarity_color()` (3 = blue, 4 = purple, 5 = yellow),
  `rarity_label()`, `resolve_ascension(asc)` (clamps to 0..max_ascensions, defaults to the
  resource's current `ascension`), `resolve_level(level, asc)` (clamps to
  1..effective_max_level, defaults to the resource's current `level`), `total_max_level()`
  (`max_level + ascension_level_step * max_ascensions`, 80 by default), `bonus_scale(asc, level)`
  (5% `MIN_BONUS_SCALE` at level 1 plus `ASCENSION_BONUS_STEP` × ascension spike, with the level
  ramp filling the remaining span to 100% at `total_max_level`),
  `effective_hp(asc, level)` (`max_hp * bonus_scale`),
  `effective_atk(asc, level)` (`max_atk * bonus_scale`), `effective_max_level(asc)`
  (`max_level + ascension_level_step * asc`, 20 at 0, 80 at 6), `is_max_level(level, asc)`,
  `amplify_cost_at(level, asc)`, `ascend_cost_at(asc)`, `ascend_material_cost_at(asc)` and
  `can_ascend(asc, level)` (requires the current level cap). The five editable instances live in
  `resource/mementos/*.tres` and all set `level = 1`, `max_level = 20`, `ascension = 0`,
  `max_ascensions = 6`, `ascension_level_step = 10`, `max_hp` / `max_atk` and the Amplify /
  material costs above.
- `scripts/talent_arc.gd` – `TalentArc` full-screen procedural constellation for the Talents
  page: four circular medallions in spiked rings on a crescent fan (`MAIN_ANGLES_DEG`, ivory
  faces, silver rims, ink blade / revolver / wrath-burst / last-round emblems), drawn as a pair
  of layered ink wings (`_draw_wing_feathers`, `_draw_wing_tip_blades`) meeting at an ink
  splatter (`_draw_ink_splatter`) around a central gothic sword (`_draw_center_sword`), rank
  captions on dark plaques that swap to enlarged rank pills when expanded (the clicked /
  selected talent's pill grows bigger still), hover glow, click/hover
  hit-testing (`get_node_center`, `node_at`) and `set_expand` to slide left for the detail
  panel.
- `scripts/save_system.gd` — `SaveSystem`: `SAVE_PATH`, `SAVE_VERSION`, `MAX_SLOTS` and the
  multi-slot helpers (`list_slots`, `latest_slot_id`, `get_slot_info`, `load_slot`,
  `create_slot`, `save_slot`, `delete_slot`, `delete_all`, `has_save`); `main.gd` builds and
  applies the snapshot (`_build_save_snapshot`, `_apply_save_snapshot`). Version-1 single-slot
  saves are read as Slot 01.
- `scripts/ghoul.gd` — `BridgeGhoul`; fallback `MAX_HP`/`ATTACKS` and attack timings
  (wind-up, strike, recovery, hit frame, lunge), chase speed, aggro / leash / attack-trigger
  radii, hit reach and arc, harvest interface (`can_harvest` / `get_harvest_point` /
  `mark_harvested`), the `EnemyWorldBar` floating hp bar with its white break meter, break
  meter / 1 s stun / 5 s vulnerability constants, `FALL_RECLAIM_Y` (ravine fall
  recovery back to the bridge post), stagger durations and the death / dissolve timings. Live
  HP, attack damage, DEF, blood reward, name and scale come from
  `resource/enemies/ghoul.tres`. The ghoul is not clamped to the bridge deck.
- `scripts/hunter_model.gd` — `_attack_cfgs`, `_apply_dodge_pose` and
  `_apply_ultimate_pose` procedural pose keyframes for every link of the chain, the roll, the
  backstep and Vesper's Wrath, `_build_wielded_gun` / `_apply_gun_pose` for the revolver draw,
  aim and recoil, plus `snap_to_sprint()` (instant sprint stride when a roll flows
  straight into a sprint).
- `scripts/ultimate_gauge.gd` — `UltimateGauge` custom-drawn bottom-right dial (ring radii,
  tick count, colours, key badge, embers and the ready/active/cooldown captions);
  `hud.set_ultimate(...)` mirrors the player state onto it every frame.
- `scripts/handgun_gauge.gd` — `HandgunGauge` custom-drawn sidearm indicator beside the ultimate
  dial (gothic thorn-crown arc with one long spike per loaded round, crimson stubs for spent
  chambers, hanging fleur filigree, key badge and fire/regen/empty feedback);
  `hud.set_handgun(...)` mirrors the player's cylinder onto it.
- `scripts/combat_fx.gd` / `shaders/slash.gdshader` — crescent slash trails, impact rings,
  hit bursts, handgun tracers, ash puffs and the enemy break detonation (twin
  shockwaves, flash star, ember shards and light).

## The Black Spiral (standalone Blender environment)

`assets/environments/ink_stair/` holds **The Black Spiral** — a monochrome, ink-illustrated
gothic cathedral-maze inspired by a pen-and-ink drawing of two interlocking fan staircases,
wheel medallions, thorned crescents and floral filigree. It is authored and generated in
**Blender** (headless Python), exported as a single GLB and wrapped in a self-contained
playable Godot scene. It is **not** wired into the `main.gd` campaign; launch it directly:

```powershell
godot.exe --path . res://assets/environments/ink_stair/ink_stair.tscn
```

The scene reuses the game's real `HunterPlayer`, `BridgeGhoul`, `Hud`, `CheckpointMenu`,
`CharacterMenu`, `GameSettings`, `GameAudio`, `PS2Post` and `CombatFX`, so the controls,
five-hit chain, handgun, ultimate, lock-on, PSX filter (F2), character menu (C), rest /
level-up screen, blood absorption, respawn, banners and ending card all behave as in the
main game.

### The route

The level is one connected, looping climb toward the crown (north is −Z in Godot; the
Blender source is built in X = east, Y = north, Z = up and exported as `(x, z, −y)`):

- **Narthex → Threshold hub** — you start at `MARKER_Start_Gate` (`0, 0.12, 55.4`) before the
  southern stair and climb into a round hub floored with a great wheel medallion; doors
  open west into the **Cloister** ring and east into the **Scriptorium** nave, and north
  through the threshold gate into the atrium. Two narrow service **posterns** also leave the
  hub's south-west and south-east walls (flanked by the old hub/ wing wall cuts) toward the
  wings, each sealed at the wing end by an iron portcullis until that wing's ghoul falls.
- **Atrium** — a vast open well framed by the two interlocking spiral staircases, the
  slowly turning **Atrium Halo** of hanging lanterns, the checkpoint **dais** with its
  rest flame (`MARKER_Checkpoint_Dais`, `0, 0.06, 7.4`) and a lily medallion on the floor.
  The **inner stair** climbs east to the **gallery**, the **outer stair** climbs back west
  to the **north landing**; both are walkable, as is the surrounding gallery ring. The
  atrium's north wall opens above the landing onto the landing corridor, clear of the
  stair rails. The **east gateway** of the atrium is sealed by a full-height wall
  (`ENV_AtriumEastGateWall`, added by hand and rebuilt with its own collider), so the atrium
  connects to the east side of the level through the hub and the east wing instead of the
  east loop corridor. Falling into the atrium abyss returns you to the last safe ground.
  At the gallery's south tip a gap in the outer rim rail opens onto **Scribe's Loft**: an
  open-air skybridge to a railed, lantern-lit balcony cantilevered over the hub's north rim
  (`MARKER_Vantage_Loft`, `0, 14.56, 28.75`), a safe vantage over the wheel floor and both
  postern mouths.
- **Gallery and landing** — the upper gallery circles the atrium and feeds the landing
  corridor north. Doorways in the corridor's side walls open into the **west / east landing
  chambers**, which in turn have doors into the maze's south row (so the gallery can be
  bypassed through either chamber). The corridor opens into the **Hall of the Long
  Margin**, a looping sunken maze of stone hedges: its west wall opens into a candle-lit
  side room, and its east wall has two doors into a long **east annex hall** that loops
  around the maze's east column. The ghoul posted at `MARKER_Enemy_Maze_ghoul` holds the
  maze, and the maze's north exit reaches the **Margin Seal** (`MARKER_Gate_MarginSeal`,
  `0, 14.6, −32.6`): a thorn-and-veil gate spanning the grand-stair landing, closed until the
  ghoul posted in the maze falls.
- **Cloister and Scriptorium (west / east wings)** — two looping side wings opening off
  the hub, each with its own ghoul post and lantern-lit colonnade. The cloister's inner
  court is open through the inner-wall doorway (with a devotional bench behind the
  spire), and the scriptorium's north-east reading alcove is a normal furnished room
  (desk, bench, candles). The upper loop corridors each have a doorway in their outer wall
  into a ground-level **vestry** (west and east) with a credence table, bench and candles.
  The west loop corridor returns to the atrium's west gate; the east loop corridor is
  entered from the scriptorium's north doorway across a floor platform
  (`ENV_ScriptoriumNorthPlatform`, added by hand) and ends at the walled-shut east gateway.
  All non-boss posts are the same ghoul type (`resource/enemies/ghoul.tres`) with a floating
  hp bar and a drainable husk. Felling the ghoul posted in the Cloister raises the
  west postern (a second route back to the hub across the cloister's south-east side);
  felling the Scriptorium's ghoul likewise raises the east postern.
- **Grand stair → Summit** — the Margin Seal's landing opens onto the grand stair rising to
  the crown terrace. The summit floor meets the ramp top flush across the apron, with
  short closure rails beside the mouth, so the way forward to the **Thorn Warden** boss
  (`MARKER_Enemy_Summit_boss`, scaled from `resource/enemies/thorn_warden.tres`, keeps the
  top-centre boss bar and cannot be drained) and the **Summit Crown** turning rose wheel behind
  the throne is unobstructed.
  `MARKER_End_Crown` sits at (`0, 27.06, −74.4`); while the Warden lives the crown stays
  sealed behind a felled note, and once it falls the ending card plays, **R** restarts.

The full design rationale — beat sheet, route flowchart, metrics, the Shape–Space–Environment
deconstruction and how each loop/gate maps to the reference methodology — is in
[`assets/environments/ink_stair/docs/level_design_methodology.md`](assets/environments/ink_stair/docs/level_design_methodology.md).

### Hooks and markers

The GLB carries 132 `MARKER_*` empties, 186 `ENV_*` visual meshes, 80 `COL_*` static
collision shapes (layer 1) and 6 `SPIN_*` spinner parts (404 flat root nodes), all parsed at
load time by `ink_stair.gd` (`ink_stair_data.gd` holds the checklists and content tables).
The level has no secret or lore-reading systems: the former lecterns, reliquaries and
their markers, triggers, banners and dialogue overlay code have been removed.

- **Start / end / checkpoint** — `MARKER_Start_Gate`, `MARKER_End_Crown`,
  `MARKER_Checkpoint_Dais`, the gate posts `MARKER_Gate_PosternW`, `MARKER_Gate_PosternE`,
  `MARKER_Gate_MarginSeal` and the vantage point `MARKER_Vantage_Loft`.
- **Enemies** — `MARKER_Enemy_<Area>_<kind>`: `Cloister_ghoul`, `Maze_ghoul` and
  `Scriptorium_ghoul` are all the one standard ghoul from `resource/enemies/ghoul.tres`
  (112 HP, 120 blood, DEF 0, break threshold 100, floating world-space hp + white break bar,
  drainable husk) and `Summit_boss`
  is the Thorn Warden boss from `resource/enemies/thorn_warden.tres` (330 HP, 1.34× scale,
  DEF 25, 420 blood on death, top-centre boss bar only, never harvestable). The boss marker
  also carries the arena and crown seal. `ink_stair_data.gd::GATES` / `GATE_BY_ENEMY` bind
  `Enemy_Cloister → PosternW`, `Enemy_Scriptorium → PosternE` and `Enemy_Maze → MarginSeal`:
  each linked ghoul raises its gate when it dies (banner, visuals hidden, collider layer/mask
  0 + shape disabled); gates start closed and stay open through respawn.
- **Lights** — `MARKER_Light_<Kind>[_tag]_NN` (121 markers: 42 Ember, 58 Lantern,
  19 Moon, 2 Relic, including the postern, loft and seal lanterns/moon shafts).
  `ink_stair.gd` builds one unshadowed `OmniLight3D` per marker and keeps only the nearest
  14 active to stay inside the Compatibility renderer's light budget; specs and flicker live
  in `Data.LIGHTS`.
- **Spinners** — `SPIN_AtriumHalo__*` and `SPIN_SummitCrown__*` rotate around their own
  local Y axis at the speeds in `Data.SPINNERS`.

### Rebuilding and QA

The Blender source is layered under `assets/environments/ink_stair/blender/`:
`builder.py` (mesh kit + material/export wrapper), `ink_layout.py` (all dimensions and
coordinates), `ornaments.py` (wheel roses, thorn crescents, filigree), `ink_deco.py`,
`parts_start.py` (narthex, hub), `parts_atrium.py` (atrium, stairs, gallery, chambers),
`parts_wings.py` (cloister, scriptorium, loop corridors, vestries), `parts_maze.py`,
`parts_summit.py`, `parts_method.py` (methodology layer: shortcut posterns, Scribe's Loft
skybridge/balcony over the hub, Margin Seal gate), `parts_additions.py` (hand-placed east
gateway wall and Scriptorium north doorway platform, with their colliders) and
`build_ink_stair.py` (scene assembly, markers, colliders, preview renders, `.blend` + `.glb`
export). With Blender 5.x on disk:

```powershell
& "J:\SteamLibrary\steamapps\common\Blender\blender.exe" --background --python `
  "assets\environments\ink_stair\blender\build_ink_stair.py" -- --render
```

The build rewrites `ink_stair.blend` and `ink_stair.glb`; the trailing `-- --render`
also refreshes the 16 EEVEE presentation renders in `previews/` (10–14 cover the new
posterns, Margin Seal, Scribe's Loft skybridge and loft vantage, 15–16 the hand-placed
east-gateway wall and Scriptorium north platform; omit the flag for a fast geometry-only
rebuild). Reimport the project afterwards
(`godot.exe --headless --path . --import`). `previews/gameplay/` holds 37 in-engine
captures taken by the scene's own screenshot director (29–35 show the gates closed/open,
the loft bridge and the vantage over the hub; 36–37 show the east-gateway wall and the
Scriptorium north doorway platform).

The scene ships its own automated test and shot director (run through `ink_stair.tscn`
with user arguments after `--`):

```powershell
# 287-check QA: node/marker/light/collision counts, expanded-layout collider/light
# checks, 18 clear-doorway probes (landing chambers, east annex, vestries, court, alcove,
# summit mouth, both postern mouths, loft balcony, Scriptorium north doorway),
# east-gateway wall blocking probes, nearest-light budget, player start, 111 floor
# colliders (incl. postern passages, loft bridge/balcony, Margin Seal landing, Scriptorium
# north platform), atrium abyss reclaim, checkpoint heal + level-up, character menu pause,
# PSX toggle, respawn resetting living ghouls, boss seal / kill / banner / ending /
# dissolve cleanup, restart binding, and the methodology gates (gate groups
# disjoint/visible at boot, blocked at each gate plane, each linked ghoul kill raising its
# gate, visuals hidden, collider layer/mask 0 + shape disabled, banner/blood,
# persistence through respawn, idempotent re-open, freed gates).
godot.exe --headless --path . res://assets/environments/ink_stair/ink_stair.tscn -- --inkstairtest

# 37 gameplay screenshots (world, landing chambers, maze annexes, vestries, checkpoint,
# menus, ending, wings, gated posterns and Margin Seal, loft bridge + vantage, east-gateway
# wall, Scriptorium north doorway platform).
godot.exe --path . res://assets/environments/ink_stair/ink_stair.tscn -- --inkstairshots=C:\temp\ink_shots
```

The QA run backs up and restores `user://game_settings.cfg` around its PSX/rebind checks.
`scripts/ghoul.gd` gained only additive tuning hooks for this scene (`max_hp`,
`display_name`, `set_frozen`, `reset_enemy` returning to its spawn post, `died` /
`freed` signals, and `frozen` halting AI and dissolve); its defaults and the main game's
behaviour are unchanged.

## The Testing Ground (`res://test.tscn`)

A standalone enemy sandbox for trying every enemy in the game without touching the campaign.
Run it from the editor or with `godot.exe --path . res://test.tscn`. It builds a walled,
moonlit arena and wires the real hunter, HUD, audio, combat FX, lock-on, ultimate freeze,
death/respawn and scorpion blood absorption systems around an on-screen **Enemy Spawner**
(`scripts/enemy_spawner.gd`, UI in canvas layer 20) and a left-hand **Hunter Resources**
panel (`scripts/test_arena.gd`, canvas layer 21) with the full **Character Menu**.

| Input | Action |
| --- | --- |
| **1** | Spawn Ghoul (112 HP, the one standard ghoul; slay it, hold absorb and aim at its blood-suck point to drain its husk) |
| **2** | Spawn The Thorn Warden (330 HP, 1.34x scale boss; top-centre bar, cannot be drained) |
| **3** | Spawn Dune Scorpion (82 HP, bursts from the sand; hold absorb and aim at its blood-suck point to drain its husk) |
| **B** / **0** / **R** | Spawn one of every enemy / clear enemies / reset arena (tallies, banked blood + Vesper Essence, hunter) |
| **C** | Open / close the Character Menu (memento Equip, Amplify with blood, Ascend at the cap with blood + Vesper Essence, stats/talents) |
| **Esc** or **F1** | Release or recapture the cursor; click the panels' buttons while released |
| **F2** | Toggle the PS2 filter |

The same controls are clickable in the panels (buttons never take keyboard focus, and
the hunter ignores raw combat input while the cursor is released so clicking a button never
swings the sword or recaptures the mouse). The **Hunter Resources** panel shows the banked
**Blood** and **Vesper Essence**, has an **Amount** field that accepts any whole number
(1-999,999,999) with **+ ADD BLOOD**, **+ ADD VESPER ESSENCE** (Enter in the field adds
blood), and a **CHARACTER MENU [C]** button. Typed digits stay in the field and never fire
the spawner hotkeys. Blood and Vesper Essence earned in the arena (drained non-boss husks
grant blood + 1 Vesper Essence; the Thorn Warden grants blood only) go into the same bank.
Opening the Character Menu pauses the arena and frees the cursor; closing it with **C**,
**Esc**, **Tab** or its close button resumes play. Amplifying spends banked blood only and
raises a memento's level and hunter bonus; at the level cap the action becomes **Ascend**
and spends banked blood plus Vesper Essence to raise ascension and the level cap. Memento
levels/ascensions and stats live only in the testing-ground session (not saved).

Each spawn reads its stats straight from
`resource/enemies/*.tres` - the same ghoul, Thorn Warden boss and Dune Scorpion resources
the campaign and Black Spiral use. Non-boss enemies show a floating hp bar above the model
and leave a harvestable husk on death (blood is banked only when absorbed); the Thorn Warden
keeps the top-centre boss bar, awards its blood and banner on death and cannot be drained.
On the hunter's death the living enemies return to their posts at full health, and dead
ones stay dead. Enemy bar, lock hint, hit numbers, status readout, music combat switch and
cleanup on `freed` all mirror the campaign scenes.

## What is in the project

```
project.godot          Godot 4.8 project configuration (GL Compatibility, Jolt)
main.tscn              Main scene: a single Node3D running scripts/main.gd
test.tscn              The Testing Ground: enemy spawner sandbox (scripts/test_arena.gd)
default_bus_layout.tres  Audio buses: Master ← Sound (SFX) and Music (score)
icon.svg               Hand-drawn project icon
dialogue/
  pale_shore.dialogue  Dialogue Manager source for the stranger's five-line conversation
                       (start cue `pale_shore`, ends `=> END`)
addons/
  dialogue_manager/    Dialogue Manager 4.3.0 addon, registered as the `DialogueManager`
                       autoload and enabled as an editor plugin; it compiles the
                       .dialogue file into a DialogueResource on import
scripts/
  main.gd              Entry point: settings/input setup, title-screen / pause-menu
                       wiring and audio event handlers, ghoul spawning and combat HUD wiring,
                       gate unlock on the ghoul's death, chapter switching (Chaythe / Pale
                       Shore), the silent parasite cutscene, dune scorpions, hold-to-absorb
                       blood harvesting, the Orthodox cross rest sites + travel + attribute leveling, the
                       character menu (C) wiring and pause / input gating, ruin
                       discovery, the stranger's Dialogue Manager conversation, the final
                       ending, restart, save/load, the parked relic hunt (behind
                       RELICS_ENABLED) and the automated QA modes below
  game_menu.gd         GameMenu: title screen (Continue / New Game / Load Game /
                       Options / Quit), Tab pause menu (Resume / Save Game / Load
                       Game / Options / Exit), shared scrollable Save / Load Slots
                       panel (hold X on a row to delete that slot), tabbed Options
                       (Audio sliders, Display PSX filter toggle, scrollable
                       Controls rebinding list), and UI blip sounds
  game_settings.gd     GameSettings: rebindable action table (including the Right-mouse
                       `harvest` absorb action), InputMap setup and conflict handling,
                       PSX filter preference, persistence in user://game_settings.cfg
  save_system.gd       SaveSystem: multi-slot journey save/load in
                       user://savegame.cfg (up to 20 slots, newest-first listing,
                       legacy single-slot migration, validation and file helpers)
  world_builder.gd     Procedural world: sky, terrain, ravine, bridge, cathedral,
                       graveyard, forest, carriage, mausoleum, arch, props, lights,
                       particles, lights flicker, gate unlock
  desert_builder.gd    DesertBuilder: Chapter II's Pale Shore at DESERT_ORIGIN — pale
                       dune terrain and colliders, teal-to-black sky, beached ark with
                       torn white sails, crow-ornament poles, boat hulls, rocks, the dark
                       horse and cloaked rider, two instanced Orthodox cross rest sites
                       (pilgrim hub and skyward summit), ruined gateway arches and
                       waystones marking the looping east/west routes, the ruined sanctuary and
                       lantern-lit stranger, the multi-tier Skyward Ruin (eight landings + ramps,
                       bridge, summit cross), its own environment/lights, spawn and scorpion spots
  checkpoint_menu.gd   CheckpointMenu: right-side rest-site menu (Level Up / Travel / Leave), the
                       discovered-cross travel list, and the Level / Blood Held / Blood Needed
                       ledger with the three attribute rows (Strength / Erosion / Constitution)
                       on the left, live Base Stats (HP / ATK / DEF / Break Efficiency) derived
                       from resource/player.tres on the right, preview arrows, A / D / arrow-key
                       and clickable chevron point allocation, multi-point blue highlighting,
                       Confirm and Finish buttons, keyboard / mouse selection, offer/refuse
                       state and close handling (legacy ledger-only mode remains the default
                       for Ink Stair)
  character_menu.gd    CharacterMenu: the C-key character screen - a 3D showcase stage
                       (SubViewport / World3D, pedestal, apse, blood moon, lights, live
                       HunterModel) on the right, the hunter's record on the left, and the
                       CHARACTER / MEMENTOS / GEAR / TALENTS tabs with per-tab camera rigs,
                       showcase poses, the clickable HP / ATK / DEF / CRIT RATE / CRIT DMG
                       stat strip opening the Base Stats / Advanced Stats sheet overlay,
                       D&D attribute stats fed by resource/player.tres, the Mementos overlay
                       loaded from resource/mementos/*.tres (detail: single illustrated rarity-tinted
                       card + star row above the image, no arrows or thumbnail strip, right details panel with
                       HP / ATK base bonuses, Motive Skill description, In Use status and
                       bottom-right Switch / Amplify (flips to Ascend at the level cap);
                       Switch: 3-column star-rated grid + card + details + Equip / Switch /
                       Unequip + Amplify / Ascend; Amplify / Ascend: Amplify/Attune nav, card,
                       star row, level-cap and HP / ATK next previews, Material Cost only at
                       the cap, blood cost and blood-gated Amplify / Ascend button), attire and
                       the Talents overlay (full-screen arc + on-click slide-in detail panel)
  player_stats.gd      PlayerStats: hunter combat resource - soul level, base / bonus /
                       overworld-bonus ATK, HP, DEF, CRIT Rate, CRIT DMG and Break Efficiency,
                       fed by STR / Erosion / CON (set_overworld_bonus_atk adds field-only ATK
                       such as memento passives); load_base() duplicates editable resource/player.tres for the hunter
                       and menus; supplies the maximum vitality, five-hit ATK scaling and break
                       meter gain
  talent_arc.gd        TalentArc: procedural ink-wing crescent of four spiked-ring skill
                       medallions, layered feathers, central gothic sword and ink splatter
  blood_harvest_fx.gd  BloodHarvestFX: crimson droplets and glow streaming from a fallen
                       husk into the hunter's left hand during absorption
  scorpion.gd          DesertScorpion: procedural chitin armoured ambusher (pincers, legs,
                       segmented tail, stinger, glowing eyes), emerges from / buries in the
                       sand, AI states, telegraphed pincer and tail-lash attacks, stagger,
                       persistent harvestable husk that dissolves into ash once its blood
                       is absorbed
  parasite.gd          HandParasite: glossy tar-black blob with lumps, tendrils, drips and
                       a pale eye; latches onto the hunter's hand for the cutscene
  mesh_kit.gd          Geometry helpers: primitives, colliders, pointed arches,
                       lancet outlines, extruded polygons, lathe, tubes
  test_arena.gd        The Testing Ground (res://test.tscn): procedural moonlit arena,
                       player / HUD / audio / combat-FX wiring, cursor capture gating,
                       hotkeys, Hunter Resources panel (add any amount of Blood / Vesper
                       Essence), the Character Menu wiring + memento Equip/Amplify/Ascend
                       progression and clean quit
  enemy_spawner.gd     EnemySpawner: every enemy in the game (the one Ghoul, Thorn
                       Warden boss, Dune Scorpion), spawn buttons + hotkeys 1-3 / B / 0 / R,
                       stats loaded from res://resource/enemies/*.tres, live lock targets,
                       floating world hp bars for non-bosses, boss top-centre bar + lock
                       hint, non-boss husk blood absorption (blood + Vesper Essence reward
                       signals to the arena bank), SLAIN / BLOOD / ESSENCE tallies, CLEAR
                       and RESET ARENA, panel UI
  player.gd            CharacterBody3D controller: raised orbit camera above the hunter
                       + spring arm, movement, sprint, coyote time, jump buffering, respawn
                       — plus the combat controller: raised lock-on camera, 5-hit light
                       chain scaled by PlayerStats ATK, dodge roll with i-frames, vitality
                       from PlayerStats HP with DEF mitigation, hurt stun and knockback,
                       and Vesper's Wrath (ultimate charge / cooldown, dedicated cinematic
                       front camera, 8 m / 90-damage AoE strike, invulnerability while active),
                       plus the Victorian handgun skill (E, locked-target hitscan shot, 5-round
                       cylinder, Ammunition restored by Basic strikes on hit)
  hunter_model.gd      Procedural dhampir hunter (wide-brim hat, split coat with
                       crimson lining, scarf ribbons, pauldron, greatsword) and
                       procedural walk / run / jump / idle / attack / roll / ultimate
                       animation, cutscene poses (inspect, panic, raise, strike, collapse),
                       character-menu showcase poses (character, weapon, gear, talents),
                       model fade; emits `footstep` on every foot plant
  ghoul.gd             BridgeGhoul enemy: procedural hunched rig (rags, ribcage, cowl,
                       clawed arms, ember eyes + light), AI states, telegraphed Rake and
                       Slam attacks, stagger, break meter -> 1 s stun + 5 s vulnerability,
                       death topple and ash dissolve
  combat_fx.gd         CombatFX: sword crescents for every strike, hit bursts, impact
                       rings, handgun tracers and ash puffs
  combat_overlay.gd    CombatOverlay: floating damage numbers, EVADED callout and the
                       rotating lock-on reticle
  audio_director.gd    GameAudio: title/exploration/combat score crossfade, a pool of
                       positional sword, claw, impact and footstep one-shots, a flat
                       non-positional dash voice (dash.ogg), separate hover/confirm UI voices,
                       Master/Sound/Music bus volumes saved to user://audio_settings.cfg
  collectible.gd       CrimsonRelic (parked relic hunt, kept for future use): crystals,
                       rune ring, beacon, motes, pickup FX
  hud.gd               Top-left hunter vitality reliquary and LEVEL/BLOOD progress label,
                       bottom-right ultimate gauge (UltimateGauge) and Victorian handgun dial
                       (HandgunGauge) beside it, bottom-centre lock-on
                       prompt (reflects the lock_on binding), gate
                       banner, intro fade and Genesis 9:5 quote card (deferred while the title
                       screen is up), gameplay-chrome hide/show for the opening, story
                       overlay (cutscene dim, chapter cards and the final ending with restart
                       hint), quest tracker, interact prompt, dialogue box, harvest prompt +
                       progress bar, respawn flash, enemy bar, felled note, hurt flash;
                       relic tracker and relic-claim toast are still built
                       but the tracker stays hidden while the hunt is parked
  relic_pips.gd        Custom-drawn diamond progress widget (parked with the relic hunt)
  vitality_frame.gd    VitalityFrame: custom-drawn ornate gothic top-left vitality display —
                       silver medallion blood orb holding the vitality number, framed crimson
                       bar, bead rails, feather fronds, scrolls and gems
  ultimate_gauge.gd    UltimateGauge: custom-drawn circular bottom-right ultimate dial with
                       charge arc, ornate rings, Vesper star, cooldown seconds and key badge
  handgun_gauge.gd     HandgunGauge: custom-drawn bottom-right thorn-crown sidearm indicator
                       next to the ultimate gauge - one long silver spike per loaded round,
                       crimson stubs for spent chambers, filigree arc and handgun key badge
  ps2_post.gd          PS2 presentation pass: virtual pixel grid + posterization
                       with ordered dithering (layer below the HUD); enabled state
                       driven by GameSettings.psx_filter
shaders/
  ps2.gdshader         Screen-space pixelization, colour posterization, 4x4 Bayer dither
  ui_blur.gdshader     Frosted-glass menu backdrop: gaussian-blurred screen sample + tint/dim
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
  desert_sky.gdshader  Pale Shore sky: dark teal-to-black gradient, low pale sun glow, haze
  desert_sand.gdshader Wind-rippled pale sand with dune shading
assets/music/          Hand-made score: castle3_song (title), castle1_song + gothic_gritty1/2
                       (shuffled exploration playlist), castle2_song (combat), character_menu
                       (character menu)
assets/sfx/            Hand-made swings (attack1-4), dash, bullet_impact handgun shot,
                       enemyHit impact, footstep, the ui_menu_hover / ui_menu_confirm menu blips
                       and the talent_hover / talent_hit talent-page samples
assets/fonts/          Cinzel, Cinzel Decorative, Cormorant Garamond (SIL OFL 1.1)
assets/environments/ink_stair/
                       The Black Spiral: standalone Blender-built ink-cathedral maze
                       (ink_stair.blend, ink_stair.glb, blender/ generator scripts,
                       ink_stair.gd orchestrator, ink_stair_data.gd tables,
                       ink_stair_qa.gd test + shot director, previews/ + previews/gameplay/,
                       docs/level_design_methodology.md design beat sheet + metrics)
```

### PS2 presentation pass

On top of the 3D scene (but beneath the HUD, so text stays sharp) sits a full-screen
`ps2.gdshader` pass that samples the rendered frame on a low-resolution grid and posterizes
each colour channel against a fine 4x4 Bayer dither:

- **Default look**: 480×270 virtual framebuffer, 18 colour levels per channel, 0.55 dither,
  a touch of contrast and saturation.
- **Toggle**: press **F2** in play (or while the character menu is open), or use
  **Options → Display → PSX Filter**; the choice is saved to `user://game_settings.cfg` and
  restored on the next launch.
- **Character menu**: the same pass is applied inside the character screen's stage
  `SubViewport` only, so the 3D hunter and diorama are filtered while the menu UI stays crisp.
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
# top-left, lock-on prompt shown near the ghoul, hidden while locked on and
# never returning on the next encounter),
# locks onto the bridge ghoul and checks the raised camera convergence, a ghoul
# hit on the hunter, that the ghoul can follow the hunter off the bridge, dodge
# i-frames negating a blow, Shift held through a roll snapping straight into a
# full sprint, the white break meter filling under the HP bar and triggering a
# break detonation (world burst FX, world/HUD/overlay break-bar flare + BREAK!
# callout, camera kick and layered break stinger), a
# 1 s stun + 5 s 1.5x vulnerability that pauses/refills on reset, the 5-hit
# chain damage table and damage numbers (staged from the live ATK and enemy
# break threshold so it works with any resource/player.tres), that every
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
# overwrites in place, deletes focused and hovered slots by holding X (a short
# hold / release cancels, holding X outside the rows does nothing, deleting
# the last slot disables Continue / Load), then checks corrupt save handling
# and legacy Slot 01 migration. Backs up and restores any existing
# user://savegame.cfg.
godot.exe --headless --path . -- --savetest

# Fresh-journey opening test: drives title > NEW GAME and checks the Genesis 9:5
# quote card (exact text and GENESIS 9:5 attribution, HUD chrome and pause menu
# held back, hunter frozen, exploration score playing), that Tab skips the quote
# into the arrival cinematic without opening the pause menu, that the hunter
# walks into the valley while the cinematic camera runs, and that the sequence
# settles at the spawn point on the gameplay camera with HUD, pause input and
# control restored; then reopens title > NEW GAME and checks Enter advances the
# quote and Space ends the cinematic cleanly. Backs up and restores any existing
# user://audio_settings.cfg, user://savegame.cfg and user://game_settings.cfg.
godot.exe --headless --path . -- --startuptest

# Character menu test: blocks C over the title screen and pause menu, opens the
# menu with C in play (paused tree, locked hunter, freed cursor, pause menu
# locked) and checks the live record on the Character page (level 3 / 95 blood
# / 85 cost, hunter base stats mirror resource/player.tres, stat strip (HP/ATK
# from the resource plus attribute bonuses, with default CRIT RATE 5.5% /
# CRIT DMG 150.0%), clicking it opens the full-screen stat sheet with its blurred
# frosted-glass backdrop (ui_blur shader), scrollable stats body (auto scrollbar that
# appears only when a tall filler row overflows and hides again when removed), Base
# Stats rows and Advanced Stats Break Efficiency 11 plus the click-toggled info
# explanation, expandable ▼/▲ breakdowns (Base Level ATK / Base Memento ATK /
# Overworld Bonus ATK via whole-row click, chevron and arrow keys, with overworld
# field ATK feeding live ATK, strikes and the breakdown),
# closed by Esc / the close button, three attribute rows Strength 12 / Erosion 11 / Constitution 10 with
# only full names + scores and simple hover explanations,
# PlayerStats level 3 and ATK/HP/DEF/CRIT/Break Efficiency totals, ATK-scaled strike damage,
# Basic Attack ABOUT copy / header, Mementos resource-driven full-screen gallery loaded from
# resource/mementos/*.tres MementoData files: with nothing equipped it shows the reference
# empty slot (silver-framed dark card with central cross and Silver palette script, faded
# Inactive emblem / caption on the right, bottom-right Use button that opens the Switch picker,
# Enter / Space / card click opens it too) and hides the equipped card / details / footer; the
# detail view always shows the currently equipped memento on return and tab re-entry, and
# unequipping returns to the empty slot (when equipped: 3 blue / 4 purple / 5 yellow rarity
# stars above a rarity-tinted framed picture card, right-side details panel with title / Lv.
# line / Attributes HP+ATK base bonuses / Motive Skill description / In Use status /
# bottom-right Full Art + Switch + Amplify (flips to Ascend at the level cap), no rarity label or skill-name heading,
# top arrows or bottom thumbnail list, and W/S do not cycle the detail view so memento switching
# happens only through the Switch button; rarity stars sit left-aligned directly above each
# framed picture; left-clicking the detail card opens the Switch Motive view; the circular
# magnifying-glass Full Art button left of Switch opens the uncropped full-art lightbox
# (click / Esc closes it); Esc from Switch browsing another card returns to the equipped one;
# Equip / Switch / Unequip from Switch returns to the detail view showing the newly equipped
# memento or the empty slot after unequipping); every resource starts at Lv. 1, current
# ascension 0, max ascension 6 with max level 20 at ascension 0 (+10 per ascension, 80 at 6);
# the detail, Switch and Ascend panels show a 6-diamond ascension row below the memento title
# (greyed at ascension 0, one gold diamond lit per ascension point, all 6 at max),
# ENTER equip / unequip
# folding level-scaled
# bonuses (max_hp / max_atk, 5% of max at Lv. 1 ramping linearly to 100% at Lv. 80) into
# BASE ATK and BASE HP dynamically from resource/player.tres and refreshing the
# Character stat strip, Switch view (3-column card grid + centre card + details, Equip / Switch /
# Unequip, Esc back), Amplify / Ascend view (Amplify + Attune nav, level cap and HP / ATK next
# previews: below the cap Material Cost is hidden and ENTER Amplifies with banked blood only to
# raise the level (and its level-scaled bonus); at the cap the view flips to Ascend with
# Material Cost (Vesper Essence owned count), Insufficient materials. / Insufficient blood.
# locks, ENTER spends blood + Essence to raise ascension count / level cap (and the bonus that
# higher levels can reach) and returns to Amplify below the new cap, Ascension Complete lock at
# max ascension + level; save round-trip of memento_levels
# and vesper_essence; rarity stars above the card and rarity-tinted card outlines in every view),
# unlocked
# Cleaver's Might, locked Quickened Step 11 / 12), that the stage PSX pass uses shaders/ps2.gdshader
# with the PS2Post tuning, mirrors the filter setting, follows an F2 toggle live
# without closing the menu and restores on the second F2;
# switches tabs with D, the Gear tab button, 4, A, Left
# and 1, checking the active page visibility, hunter pose, drawn / sheathed
# greatsword and that the stage camera eases to a different framing per tab;
# moves the attribute selection with S; closes with Esc and C and confirms
# control, pause lock and the cursor state are restored; updates level / blood /
# cost and unlocks Quickened Step on reopen. Backs up and restores any existing
# user://audio_settings.cfg, user://savegame.cfg and user://game_settings.cfg.
godot.exe --headless --path . -- --charactertest

# Ultimate test: checks the default Q binding and the bottom-right circular gauge
# layout (hidden with the rest of the gameplay chrome), that it starts empty and
# reads CHARGE / 0, ignores Q while empty, locked or during cooldown, and fills
# from landed sword hits; at full charge (READY) Q starts Vesper's Wrath and
# checks the hunter model pose, dedicated camera sweeping in front of the hunter
# and becoming current, enemy freeze (ghoul stays put and does not thaw early),
# hunter invulnerability (take_damage refused, hp unchanged), the 8 m / 90-damage
# AoE strike at the impact beat, the layered ultimate SFX, return of control,
# normal camera and enemy AI, and the 18 s cooldown counting down in whole
# seconds on the gauge. Backs up and restores any existing
# user://audio_settings.cfg, user://savegame.cfg and user://game_settings.cfg.
godot.exe --headless --path . -- --ulttest

# Handgun test: checks the default E binding (with interact on F), the
# bottom-right sidearm dial layout (tucked left of the ultimate dial without
# overlapping, hidden with the gameplay chrome, starts 5 / 5 READY with E),
# ignores E without a locked target / while control is locked / during the
# ultimate, fires one round per E press at the locked ghoul for 20 damage with
# recoil pose, tracer/muzzle FX and bullet_impact.ogg shot audio, enforces the trigger
# cooldown, spends exactly 5 rounds then refuses to fire and plays a dry click
# with the gauge reading 0 / 5 EMPTY, then runs the full 5-hit Basic chain and
# checks Ammunition on hit (1st +1, 2nd +0, 3rd +1, 4th +0, 5th +2 for 4 / 5
# READY, capped at 5) and refills the cylinder on respawn. Backs up
# and restores any existing user://audio_settings.cfg, user://savegame.cfg and
# user://game_settings.cfg.
godot.exe --headless --path . -- --guntest

# Story / desert test: checks that the cutscene has no dialogue lines and that the
# Pale Shore starts hidden behind Chapter I; entering the sanctuary starts the
# parasite cutscene synchronously (parasite on the hand, inspect / panic / raise /
# strike / collapse poses, camera fade, chapter card) and ends awake in the Pale
# Shore with full health, quest FIND THE RUIN, the LEVEL/BLOOD HUD and scorpion lock
# targets, with the Tab pause menu opening and closing again; triggers the ambush,
# locks on, checks the DUNE SCORPION bar, wounds and
# slays one, verifies no felled/slain note was written and that the husk persists;
# holds the absorb binding beside the husk (crimson drain FX into the left hand,
# husk dissolve, +45 blood); touches the Orthodox cross rest_site.tscn (three-bar geometry,
# crimson particles/light, TOUCH THE CROSS prompt; heal, checkpoint, all scorpions reset buried;
# right-side Level Up/Travel menu), opens the Ledger via Level Up, buys Erosion +1 / level 2
# (raising CRIT Rate and Break Efficiency to 11), checks Esc steps back from ledger to actions
# and closes, touches the skyward cross, travels between touched crosses, verifies untouched
# crosses are not listed, and verifies death returns to the last touched cross with enemies reset;
# checks the ruin threshold, the stranger's interact prompt, the Dialogue Manager
# conversation (5 DialogueLines, CONTINUE then END hint, bound interact key, final
# ending) and save guards (including save blocked while resting/talking/ending);
# round-trips a cathedral save and a desert save (chapter, environment, scorpions,
# ruin state, blood, level, stats and checkpoint restored). Backs up and restores
# any existing user://savegame.cfg.
godot.exe --headless --path . -- --deserttest

# Screenshot director: renders a set of curated camera angles into <dir>.
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots --only=spawn,cathedral_front,gate_open,ending

# Story + Pale Shore shots: the silent parasite cutscene (22_cutscene_parasite ..
# 27_desert_chapter) and the desert chapter (28_desert_vista, 29_desert_ark,
# 30_desert_poles, 31_desert_rider, 32/33_desert_scorpion(_strike),
# 34_desert_ruin, 35_desert_dialogue, 36_desert_ending), plus the checkpoint/menu/
# harvest/skyward shots (37_desert_checkpoint, 38_desert_rest, 39_desert_harvest,
# 44_desert_sky_ruin, 45_desert_sky_summit).
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots --only=ending,desert,desert_ark,desert_poles,desert_rider,desert_checkpoint,desert_rest,desert_harvest,desert_scorpion,desert_ruin,desert_sky,desert_summit,desert_dialogue,desert_ending

# Combat showcase shots (lock-on framing, the 5th-hit finisher, the fallen ghoul).
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots --only=combat_ghoul,combat_finisher,combat_slain

# Lock-on prompt shot (bottom-centre tooltip near the ghoul, not yet locked on).
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots --only=lock_hint

# Opening shots: the Genesis 9:5 quote card (46_start_quote) and the arrival
# cinematic (47_start_arrival_wide, 48_start_arrival_walk, 49_start_arrival_ready).
# `--only=start_quote` captures just the card, `--only=start_cine` just the
# cinematic, and `--only=startup` (or no `--only=`) both; they are included in
# the default full run as well.
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots --only=startup

# Character menu shots: each page after its camera rig and stance settle –
# 60_character, 61a_mementos_empty (reference empty slot before equipping), 61_mementos,
# 61b_mementos_switch (Switch Motive grid/card/details),
# 61c_mementos_ascend (Amplify level-up preview, Material Cost hidden),
# 61e_mementos_ascend_max (max-level Ascend preview with Material Cost), 62_gear and 63_talents, plus 64_talents_detail
# (passive medallion clicked, detail panel expanded on ABOUT) and
# 65_talents_details (panel switched to DETAILS), then 66_talents_strike_about
# and 67_talents_strike_details (Basic Attack ABOUT / DMG percentages), and
# 68_character_stat_sheet / 69_character_stat_sheet_tip (the full-screen frosted-glass
# Character stat sheet overlay open, then with the Break Efficiency explanation clicked open) –
# at showcase level 4 / 118 blood / mixed attributes (STR 13, ERO 12, CON 11,
# with HP / ATK / DEF from resource/player.tres plus their attribute bonuses and
# CRIT Rate 6.0% / CRIT DMG 150.0% / Break Efficiency 12).
# Included at the end of the default full run too.
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots --only=character_menu

# Handgun shots: 74_handgun_ready (locked on, five long bullet spikes on the
# crown beside the ultimate dial), 75_handgun_shot (recoil pose, muzzle
# burst and tracer), 76_handgun_empty (only crimson stubs remain),
# 77_handgun_regen (one spike refilled by a landed sword hit) and
# 78_handgun_closeup (front close-up of the hunter aiming the drawn revolver at camera).
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots --only=handgun

# Ultimate shots: 70_ult_ready (full bottom-right gauge over the bridge ghoul),
# 71_ult_camera_front (dedicated camera in front during the wind-up),
# 72_ult_strike (the AoE slam at the impact beat) and 73_ult_cooldown (gauge
# counting down in seconds with the normal camera restored).
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots --only=ultimate

# Animation contact sheet: every link of the 5-hit chain, both ghoul attack
# wind-ups and strikes, and the roll -> sprint transition (shots 40_anim_light_1..5,
# 41_anim_ghoul_*_windup, 42_anim_ghoul_*_strike, 43_anim_roll_sprint_a/b/c).
godot.exe --path . --resolution 1280x720 -- --shots=C:\temp\cv_shots --only=anim

# Menu screenshots: title screen (empty and with saves), Options Audio / Display
# (on and toggled) / Controls tabs, Tab pause menu, pause options, Save Slots
# (empty, populated, scrolled) and Load Slots (50_menu_title ..
# 51d_menu_title_controls, 52_menu_pause .. 59_menu_delete_hold, the last
# showing the mid-hold delete bar and prompt). Backs up and restores the save
# file and game settings file.
godot.exe --path . --resolution 1280x720 -- --menushots=C:\temp\cv_menu
```

Available shot names: `intro`, `spawn`, `graveyard_carriage`, `mausoleum`, `ruined_arch`,
`bridge`, `cathedral_wide`, `cathedral_front`, `hero_closeup`, `hero_front`, `graveyard_wide`,
`gate_open`, `sanctuary`, `gate_note`, `combat_ghoul`, `combat_finisher`, `combat_slain`,
plus the story / desert set (`ending`, `cutscene`, `desert`, `desert_ark`, `desert_poles`,
`desert_rider`, `desert_checkpoint`, `desert_rest`, `desert_harvest`, `desert_scorpion`,
`desert_ruin`, `desert_sky`, `desert_summit`, `desert_dialogue`, `desert_ending`), the
character menu set (`character_menu`), the handgun set (`handgun`), the ultimate set
(`ultimate`) and the opt-in `lock_hint` shot and `anim` contact sheet (only run when named in
`--only=`).
The `handgun` set captures 74_handgun_ready (locked on with five long bullet spikes on the
thorn-crown indicator beside the ultimate dial), 75_handgun_shot (the revolver at full recoil
with muzzle burst and tracer), 76_handgun_empty (five spent stubs and a crimson EMPTY-state
crown), 77_handgun_regen (one refilled spike after a landed sword hit) and 78_handgun_closeup
(front view of the hunter leveling the engraved revolver with the muzzle flash and tracer
toward camera); it runs before the ultimate and ending sets.
The `ultimate` set captures 70_ult_ready (full gauge, READY star), 71_ult_camera_front (the
dedicated camera in front of the coiled hunter), 72_ult_strike (the crimson-gold overhead slam
at impact) and 73_ult_cooldown (cooldown seconds on the gauge in the normal follow camera); it
runs before the ending chapter switch and before the character-menu set.
The `character_menu` set captures 60_character (relaxed stance, HP / ATK / DEF / CRIT RATE /
CRIT DMG stat strip and three-attribute panel Strength / Erosion / Constitution), 61a_mementos_empty (the reference empty memento slot with nothing equipped: silver-framed dark card with central cross emblem and Silver palette script, faded Inactive emblem and caption on the right, bottom-right Use button), 61_mementos (resource-backed full-screen memento gallery with
The Hollow Moon (5 yellow stars left-aligned above the card, yellow card outline, Lv. 1 / Lv. 20 and a 6-diamond ascension row below the title with all diamonds greyed out at ascension 0) equipped on the right-side Attributes / Motive Skill panel with the circular magnifying-glass Full Art button, Switch and Amplify buttons), 61d_mementos_fullart (full-art lightbox opened by the Full Art button: complete uncropped illustration in a yellow rarity frame above the dimmed backdrop), 61b_mementos_switch (Switch Motive view: 3-column rarity-starred card grid with blue / purple / yellow outlines, centre card, details panel), 61c_mementos_ascend (Amplify view with star row, ascension diamond row below the title, Lv. 1/20 → Lv. 2/20 preview, HP / ATK next-level previews, no Material Cost panel and an Amplify button locked on Insufficient blood.), 61e_mementos_ascend_max (same view at Lv. 20/20 flipping to Ascend with Lv. 20/20 → Lv. 20/30, Material Cost Vesper Essence owned count, blood cost and an active Ascend button), 62_gear (attire turn, panoply list), 63_talents (clean full-screen
view with the hunter top-centre above the ornate curved four-medallion constellation),
64_talents_detail (Last Shot medallion clicked: arc slid left, detail panel expanded on ABOUT),
65_talents_details (the same panel on its DETAILS rank-effects tab), 66_talents_strike_about
(Basic Attack expanded on its five-strike Ammunition rules), 67_talents_strike_details (Basic
Attack DETAILS listing the five strike DMG percentages), 68_character_stat_sheet (the full-screen
frosted-glass stat sheet overlay over the blurred menu with ATK breakdown expanded: Base Level
ATK / Base Memento ATK / Overworld Bonus
ATK, a memento equipped and sample field bonus applied, plus Advanced Stats Break Efficiency)
and 69_character_stat_sheet_tip (the same sheet with the Break Efficiency info-circle
explanation clicked open); in the default
full run it is captured last because it pauses the tree while posing.
The opening set (`startup`, or the split names `start_quote` / `start_cine`) captures
46_start_quote (the full-screen Genesis 9:5 card), 47_start_arrival_wide (the high establishing
view over the cathedral and graveyard), 48_start_arrival_walk (the hunter striding up the
processional way) and 49_start_arrival_ready (the camera settled at the spawn framing); in the
default full run the opening shots are taken right after `00_intro` and before the overview set.
The Pale Shore set captures 37_desert_checkpoint (the Vigil Flame with its interact prompt),
38_desert_rest (the Level Up menu), 39_desert_harvest (draining a husk into the left hand),
44_desert_sky_ruin (the tiers rising overhead) and 45_desert_sky_summit (the summit beacon
and vista).
`ending` plays the full cutscene and captures 22_cutscene_parasite, 23_cutscene_panic,
24_cutscene_raise, 25_cutscene_strike, 26_cutscene_fade and 27_desert_chapter along the way.
Menu shots come from the separate `--menushots=<dir>` director.

QA notes: all automated modes and the screenshot directors skip the title screen and start
straight in the world (the menu is disabled in them except for `--menutest`, `--savetest`,
`--startuptest`, `--charactertest` and `--menushots`, which enable and drive it; `--startuptest`
and `--charactertest` reopen the title). The legacy `00_intro` title card still plays in QA startup modes (`hud.play_intro()`),
while a fresh journey from NEW GAME runs the Genesis 9:5 quote card and arrival cinematic
(`hud.defer_intro = show_title or not is_qa`); calling `hud.skip_intro()` while the opening
is live aborts it synchronously via the `intro_skipped` signal and hands control back at the
spawn. The ghoul's AI is left untouched during normal play.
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
same for `user://game_settings.cfg`. `--startuptest`, `--charactertest` and `--ulttest` back up
and restore `user://audio_settings.cfg`, `user://savegame.cfg` and `user://game_settings.cfg`.
`--charactertest` and the `character_menu` capture pose the menu directly without altering any
saved values; the showcase hunter lives in its own `SubViewport` / `World3D`, so the gameplay
hunter, camera and animation are never touched by the character screen.

## Credits & license notes

- Design, code, shaders and procedural art: created for this project.
- Inspiration: *Vampire Hunter D: Bloodlust* (1999) — an original fan homage; no characters,
  names, music or assets from the film are included.
- Fonts: **Cinzel**, **Cinzel Decorative** and **Cormorant Garamond** by their respective
  authors (The Cinzel Project Authors; Christian Thalmann / Catharsis Fonts), used under the
  SIL Open Font License 1.1. License texts are in `assets/fonts/OFL-*.txt`.
