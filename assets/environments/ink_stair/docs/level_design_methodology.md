# The Black Spiral — Souls-like Level Design Methodology

This document records how **The Black Spiral** (`assets/environments/ink_stair/`) applies the
methodology of Bramasole's *The Ultimate Methodology of creating Souls-like Level*
(Medium, 16 Oct 2025): two core concepts — **vertical structure** and **looping paths** —
deconstructed through **Shape — Space — Environment**, and built with the article's workflow
artifacts (moodboard → flowchart → beat sheet → metrics → 3D model → whitebox → enemy
distribution → art pass → playtest).

Everything described here exists in the shipped Blender/Godot scene and is verified by the
scene's own automated QA (`--inkstairtest`), its screenshot director (`--inkstairshots=DIR`),
the 16 Blender preview renders and the external `walkprobe9.gd` / `walkprobe10.gd` physical
walk probes.

Coordinates are quoted in **Godot space** (metres; `+X` east, `+Y` up, `-Z` north) unless marked
"Blender". The Blender source is built in `X` east, `Y` north, `Z` up and exported as
`(x, z, −y)`; all dimensions live in `blender/ink_layout.py`.

---

## 1. The methodology in brief

| Pillar | What the article says | How it is used here |
| --- | --- | --- |
| **Vertical structure** | Layers of space stacked in one place so "what you see is what you get"; the whole level reads like a ball of yarn compressed into high walls. | Ground court `0.0`, gallery / landing / maze `14.5`, summit `27.0` — a three-tier stack climbing 27 m, anchored by a 21 m open atrium well with the hub below and the loft balcony above it. |
| **Looping paths** | "A path that could be reached in a straight line is forcibly made into a circle"; loops exist at macro and micro scale and repay exploration with shortcuts that balance death. | Hub ↔ wings ↔ atrium macro loops; maze cell loops, annex loop, landing-chamber bypasses and the new gated postern micro-loops. |
| **Shape** | Points (vantage points, crossroads), lines (paths, bridges, walls), surfaces (rooms, plazas), volumes (multi-layered nested structures). | Every marker, path, room and multi-floor volume in the layout; see §6.1. |
| **Space** | Narrow / intimate / prospect; depressed vs elevated; dense/sparse, dark/light, dangerous/friendly. | Postern tunnels (narrow) → dais, alcoves, balcony (intimate) → atrium, hub, nave (prospect); hub floor looking up at the loft (depressed) vs balcony over the hub (elevated). §6.3. |
| **Environment** | Town, dungeon, plain, cathedral; a cathedral is a metroidvania of interior vertical floors woven by exterior loops; directionality (up/down) gives a mental map. | Cloister / Scriptorium / Atrium / Gallery form a cathedral metroidvania (interior floors + exterior rings). The maze is the dungeon layer. §6.4. |
| **Density** | Complexity is high early, compresses, and resolves into a linear approach before the boss. | Hub branches + wings + maze loops → **Margin Seal convergence** → single grand stair → summit arena. §6.5. |
| **Artifacts** | Moodboard, flowchart, beat sheet (Hero's Journey), metrics, 3D sketch, blockout, enemy distribution, art reference, playtest. | §9 maps each artifact to files in this repository. |
| **Case study (Minas Tirith)** | Ascend through tiers to a checkpoint chapel; a mini-boss dispels the fog over the lower city; the route then descends, simplifies and ends at the boss. | The Gallery Ghoul and the **Margin Seal** are the fog: a visible veil gate at the convergence point that parts when its gatekeeper falls, revealing the streamlined stair. |

---

## 2. The level at a glance

| Property | Value |
| --- | --- |
| Scene | `res://assets/environments/ink_stair/ink_stair.tscn` (standalone; not part of `main.gd`) |
| Engine | Godot 4.8, GL Compatibility, Jolt Physics |
| Authoring | Blender 5.3 headless Python (`blender/build_ink_stair.py`) → `ink_stair.blend` + `ink_stair.glb` |
| GLB root nodes | **404** = 186 `ENV_*` visual meshes + 6 `SPIN_*` spinner parts + 80 `COL_*` collision trimeshes + 132 `MARKER_*` empties |
| Collision | 80 `StaticBody3D` bodies (layer 1, mask 0), each one trimesh `CollisionShape3D` |
| Lights | 121 markers: 42 Ember, 58 Lantern, 19 Moon, 2 Relic (nearest 14 active at runtime) |
| Enemies | 4 Bridge Ghouls: Cloister, Scriptorium, Maze (Gallery Ghoul), Summit (Thorn Warden boss) |
| Gates | 3 (PosternW, PosternE, MarginSeal) + boss crown seal (ending logic untouched) |
| Artifacts | 16 Blender previews (`previews/`), 37 in-engine gameplay shots (`previews/gameplay/`) |
| Automated QA | 247 checks (`ink_stair_qa.gd --inkstairtest`), 111 floor probes, 18 doorway probes, 22/22 (`walkprobe9.gd`) + 4/4 (`walkprobe10.gd`) physical walk probes |

---

## 3. Pillars: vertical structure and looping paths

### 3.1 Vertical structure

- **`0.0` — ground:** Narthex → Scribe's Crossroads (hub) → Cloister / Scriptorium (wings) →
  Rosewheel Atrium floor and checkpoint dais. The new **posterns** are a second, lower-feeling
  route between the hub and each wing (clear height 3.8 m, arch apex 4.1 m vs the 10.6 m hub).
- **`14.5` — gallery level:** the twin spiral stairs land at two different rims of the atrium.
  The white **inner stair** climbs the east half from the south rim to the north landing; the
  black **outer stair** starts at the north-east ground and circles the south rim up to the
  west gallery landing. From there the half-ring gallery runs north → west → south around the
  atrium's west rim, reaching the landing corridor, the maze and — at its south tip — the new
  **Scribe's Loft** skybridge and balcony hanging over the hub.
- **`27.0` — summit:** the Crown of Thorns arena above the Grand Stair.

The atrium is a 21 m open well; the hub is 10.6 m tall and open to the sky at its north rim,
so the loft balcony (14.5 m deck) literally looks down on the hub wheel floor — "what you see
is what you get" is enforced in both directions (from the hub floor you can see the balcony
above; from the balcony you can read the hub's doors, both postern mouths and the tile pattern).

### 3.2 Looping paths (macro and micro)

| Scale | Loop | Links | Role |
| --- | --- | --- | --- |
| Macro | **West ring** | hub W door ↔ Cloister ↔ west loop corridor ↔ atrium W gate ↔ atrium S threshold ↔ hub | Lets the player circle the whole west half of the level and re-enter the hub/atrium from the other side. |
| Macro (east branch) | **East wing & loop branch** | hub E door ↔ Scriptorium ↔ north doorway platform ↔ east loop corridor ↔ east vestry; ends at the walled-shut atrium E gateway | The east side mirrors the west wing's rooms, but the 2026-12-27 hand-placed wall seals the east gateway, so the east loop is entered from the Scriptorium's north door and dead-ends at the gate. |
| Macro | **Atrium circular route** | ground floor → inner stair (east) → north landing corridor ↔ gallery (west) → outer stair → ground floor | Two staircases plus the gallery make the atrium a closed vertical circle. |
| Macro | **Upper ring** | landing corridor ↔ maze ↔ landing chambers (two bypass doors into the maze south row) | Gallery level circulation around the maze. |
| Micro | **Maze cell graph** | 5×4 cells, seeded DFS spanning tree + extra loops | Dungeon-style local orientation; the north exit is the only way to the stair. |
| Micro | **East annex loop** | maze ↔ south annex door ↔ annex hall ↔ north annex door ↔ maze | The annex is itself a loop with two doors, not a dead end. |
| Micro | **Landing chamber bypass** | corridor ↔ west/east chamber ↔ maze south row | Lets the player skip the corridor or the maze mouth from either side. |
| Micro | **West court doorway / vestries / alcove** | cloister ↔ inner court; loop corridor ↔ vestry (both wings); scriptorium ↔ reading alcove | Optional side rooms as pressure valves off the loops. |
| Micro (new) | **West Postern loop** | hub SW mouth ↔ West Postern ↔ Cloister (gate at the Cloister end) | A second hub↔Cloister connection nested inside the west ring; opens when the Cloister Ghoul falls. |
| Micro (new) | **East Postern loop** | hub SE mouth ↔ East Postern ↔ Scriptorium (gate at the Scriptorium end) | A second hub↔Scriptorium connection; opens when the Scriptorium Ghoul falls. |
| Micro (new) | **Scribe's Loft vantage loop** | gallery south tip ↔ skybridge ↔ balcony over the hub north rim | An elevated path that closes a visual loop: you can see the hub (and the posterns) you came from, then return to the gallery or continue to the corridor/maze. |
| Convergence | **Hub** | 4 doors (N/S/W/E) + 2 posterns + Narthex | Radial branch point; the first "which way?" choice. |
| Convergence | **Checkpoint dais** | atrium floor bridges + stair bases + west wing via the atrium W gate (the east wing connects via the hub and east postern) | Rest/heal/level-up; the safe intimate island inside the prospect atrium. |
| Convergence | **Margin Seal landing** | maze north exit + grand stair + landing corridor (via corridor) | The single choke point where every route merges before the boss stair. Closed until the Gallery Ghoul falls. |

---

## 4. Beat sheet

Framework: Hero's Journey beats expressed as player emotion, skill demanded, enemy/gate, and
the loop function of each space (adapted from the article's Minas Tirith beat sheet).

| # | Beat | Place (Godot coords) | Shape · Space · Environment | Evoked emotion | Skill / test | Enemies & gates | Loop function |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | **Threshold** | `MARKER_Start_Gate` `(0, 0.12, 55.4)` → Narthex `z 48..57.6` | Line (processional), narrow space, cathedral narthex | Resolve, faint unease | Movement, camera | None | Entry tail; the only backtrack route is the straight narthex. |
| 2 | **Crossroads** | Hub centre `(0, 0, 37.6)`, R 10.4, H 10.6 | Volume (round hub), prospect around a focused wheel floor; point-crossroads | Curiosity, first real choice | Navigation, reading locks | — | Radial convergence: W/E wing doors, N threshold, S narthex, SW/SE posterns (gated). |
| 3 | **Thorn Cloister** | Wing centre `(-31, 0, 37.6)`, ring R 5.2..11; postern `x -24.2..-6.4, z 43.3..45.9` | Volume (ring colonnade + inner court); intimate → narrow court | Enclosure, exposure on the ring | Spacing in a ring; ghoul fight | **Cloister Ghoul** (112 HP, 120 blood) | Felling it raises the **West Postern**: second route back to the hub, closing the west ring as a true loop. |
| 4 | **Scriptorium** | Wing `x 22..40, z 28.6..46.6`; alcove `x 40..44.8, z 29.2..33.6`; postern `x 6.4..22.4, z 43.3..45.9`; north doorway `x 28.4..33.6, z 28.1` → platform `x 28.30..33.68, z 26.62..28.62` | Volume (long nave + side alcove); narrow → prospect nave | Linear solemnity | Corners, line-of-sight, ghoul fight | **Scriptorium Ghoul** (112 HP, 120 blood) | Felling it raises the **East Postern**: mirror shortcut loop to the hub. The north doorway and hand-placed platform open onto the east loop corridor and east vestry (which ends at the walled east gateway). |
| 5 | **Rosewheel Atrium** | Centre `(0, 0, 8)`, R 18, H 21; dais `MARKER_Checkpoint_Dais (0, 0.06, 7.4)`; east gateway wall `x 17.93..18.90, z 5.00..11.06, y −0.44..20.94` | Volume (circular open well); prospect + elevated ring above + depressed floor | Awe; relief at the dais | Route reading, stamina, healing economy | — | Central convergence node: W gate from the west loop corridor, S threshold from the hub, two stairs up; the E gateway is sealed full-height by the hand-placed wall. |
| 6 | **Twin stairs & gallery** | Inner stair `r 10.2..14.0, −90°..90°`; outer stair `r 14.7..17.5, 15°..−170°`; gallery `r 10.2..14.7, 90°..270°` | Lines (helical ramps) + surface (gallery ring); elevated | Mastery, orientation | Stamina management, rail awareness | — | Vertical loop closes at the north landing and at the west gallery landing. |
| 7 | **Scribe's Loft (new)** | Bridge `x -2.35..0, z 22.1..27.2`; balcony `x ±3.6, z 27.2..30.2`, deck y 14.5; `MARKER_Vantage_Loft (0, 14.56, 28.75)` | Line (skybridge) → surface (balcony) as an elevated **point** over the hub | Calm, overview, "I know this place" | Optional exploration | — | Vantage loop off the gallery south tip; lets the player read the hub plan and both postern mouths from above. |
| 8 | **Landing corridor & chambers** | Corridor `x ±1.9, z −6..−18.3`; chambers `|x| 2.7..9.0, z −12..−18.3` | Line (narrow corridor) with side surfaces | Compression, alertness | Observation, bypass choice | — | Two chamber doors into the maze south row form a bypass micro-loop. |
| 9 | **Hall of the Long Margin** | Maze `x ±10.6, z −18.3..−32.3`, 5×4 cells; west annex `x −16.65..−10.15, z −18.525..−22.8`; east annex `x 10.6..18, z −19..−32` | Volume (hedged grid); narrow/forest space, dungeon layer | Disorientation, tension | Spatial memory, patience, ghoul fight | **Gallery Ghoul** (`Enemy_Maze`, 112 HP, 140 blood) | Its death raises the **Margin Seal**. Cell loops + east annex loop keep the maze navigable; the north exit is the only stair approach. |
| 10 | **Margin Seal** | Gate at `z −32.6`, span `x ±3.14`, H 3.8; landing `z −32.3..−34.2`, `x ±3.7`; `MARKER_Gate_MarginSeal (0, 14.6, −32.6)` | Surface (landing) + point/convergence; elevated; **veil** | Relief, threshold triumph ("the fog lifts") | Reward beat (no new skill) | Opened by the Gallery Ghoul | Final convergence gate before the stair; every route funnels here. |
| 11 | **Grand stair** | Landing `y 14.5`, ramp `z −34.2..−56.65`, `y 14.5 → 27.0`, `x ±3.7` | Line (straight ramp); narrow → prospect at the top | Anticipation | Movement only | — | Streamlined linear approach: complexity is gone before the boss. |
| 12 | **Summit: Crown of Thorns** | Arena centre `(0, 27, −68.25)`, R 11.6; `MARKER_End_Crown (0, 27.06, −74.4)` | Surface (circular arena); prospect/elevated | Climax | Full combat kit (chain, roll, handgun, ultimate) | **Thorn Warden** (`Enemy_Summit`, 330 HP, 1.34×, 420 blood) | The Warden's fall seals the ending card and `R` restart; the crown stays sealed while he lives. |

---

## 5. Route flow

```
                                  [MARKER_End_Crown] (0, 27.06, -74.4)
                                             ▲
                          SUMMIT  ·  Crown of Thorns  y = 27.0
                          R 11.6 arena · THORN WARDEN (boss)
                                             ▲
                          GRAND STAIR  z -34.2 → -56.65 · y 14.5 → 27.0
                                             ▲
                     ══════════  MARGIN SEAL  z = -32.6  ══════════
                     closed until GALLERY GHOUL (Enemy_Maze) falls
                                             ▲
                    GRAND-STAIR LANDING  z -32.3 .. -34.2  (y 14.5)
                                             ▲
                 HALL OF THE LONG MARGIN  5×4 maze  z -18.3 .. -32.3
                 ├── west annex (dead-end side room, x -16.7..-10.2)
                 ├── east annex LOOP (two doors, x 10.6..18)
                 └── Gallery Ghoul post (x -8.3)
                     ▲                       ▲
        landing chambers W/E  ◄── landing corridor (x ±1.9, z -6..-18.3)
              ▲                       ▲
              │                       │
        ATRIUM  centre (0, 0, 8) · R 18 · y 0 (floor) → y 14.5 (rings)
        ├─ checkpoint dais  [MARKER_Checkpoint_Dais]  (intimate island)
        ├─ inner stair (white, east half)  ──►  north landing corridor
        ├─ outer stair (black, south rim)  ──►  west gallery landing
        └─ GALLERY half-ring (90°..270°) ── south tip ──► SCRIBE'S LOFT
                 │                          bridge x -2.35..0, z 22.1..27.2
                 │                          balcony x ±3.6, z 27.2..30.2
                 │                          [MARKER_Vantage_Loft] over the hub
                 ▼  (S threshold gate)
        SCRIBE'S CROSSROADS (HUB)   centre (0, 0, 37.6)  R 10.4
        ├── W door ──► CLOISTER ring (x -31, z 37.6) ──► W loop corridor ──► atrium W gate
        │                 ▲   (SE side, x -24.2..-6.4, z 44.6)
        │                 └─── WEST POSTERN  ══ closed until CLOISTER GHOUL falls
        ├── E door ──► SCRIPTORIUM (x 22..40) ─(N door + platform)─► E loop corridor ──► E vestry
        │                                                              └──╳ walled-shut atrium E gate
        │                 ▲   (SE side, x 6.4..22.4, z 44.6)
        │                 └─── EAST POSTERN  ══ closed until SCRIPTORIUM GHOUL falls
        ├── SW mouth ──► WEST POSTERN ──► Cloister        (gate plane x = -20.9)
        ├── SE mouth ──► EAST POSTERN ──► Scriptorium     (gate plane x = +20.7)
        └── S ──► NARTHEX  z 48..57.6 ──► [MARKER_Start_Gate] (0, 0.12, 55.4)
```

Note: Godot `-Z` is north, so the route runs from `z = +55.4` (south, start, `y = 0`) to
`z = −74.4` (north, crown, `y = 27`). The camera faces north, and the level climbs continuously
from the narthex to the summit.

---

## 6. Shape — Space — Environment deconstruction

### 6.1 Shape

| Shape | Definition (article) | In The Black Spiral |
| --- | --- | --- |
| **Point** | Vantage points, crossroads, the highest point of a city | `MARKER_Vantage_Loft` on the cantilevered balcony; hub wheel floor centre as crossroads; checkpoint dais; `MARKER_Gate_*` as threshold points; summit crown as the highest point. |
| **Line** | Paths, passages, bridges; walls that block | Narthex, postern corridors (2.6 m clear), spiral ramp stairs, loft skybridge (2.35 m wide), landing corridor, grand stair (7.4 m wide), gallery ring, hedged maze walls. |
| **Surface** | Rooms, plains, small plazas | Atrium ground floor, gallery floor, balcony deck (7.2 × 3.0 m), landing chambers, maze cells, vestries, cloister court, summit disc. |
| **Volume** | Multi-layered structures nesting points, lines, surfaces | **Atrium** (ground + dais + 2 stairs + gallery + loft), **hub** (floor + walls + rim + balcony above), **cloister ring** (outer ring + inner court), **scriptorium** (nave + alcove), **maze** (grid + annex), **summit** (arena + crown). |

### 6.2 Path grammar

| Path type | In-level example |
| --- | --- |
| Straight | Narthex axis; grand stair ramp. |
| Offset / curved | Spiral inner stair (east half) and outer stair (south rim); cloister ring; gallery arc. |
| Turn | Landing corridor → maze north exit; cloister → west loop corridor → atrium W gate. |
| U-turn | The west loop corridor returns the player toward the atrium after leaving the cloister; the east loop corridor doubles back from the Scriptorium north platform to the sealed gateway and vestry; east annex returns to the maze through the second door. |
| Dead end | Narthex start; west maze annex; the east loop corridor at the walled east gateway; optional rooms (vestries, reading alcove, cloister court). The grand-stair landing before the seal is not a dead end — it funnels into the stair. |
| Branch | Hub (4 doors + 2 posterns + narthex); corridor (chambers vs maze straight on); maze cells. |
| Plain | Atrium floor ring around the dais; summit arena. |
| Forest | The 5×4 hedge maze (lost direction, landmarks are lanterns and moon shafts). |
| Convergence | **Margin Seal landing** (maze + stair + corridor merge), hub, checkpoint dais. |

### 6.3 Space

| Space category | Definition | In The Black Spiral |
| --- | --- | --- |
| **Narrow** | Restricted view, nowhere to hide — or a cosy nook | Posterns (2.6 m wide, 3.8 m tall, wall lanterns), landing corridor (3.8 m wide), maze corridors (3.7 m cell pitch), vestry doors. |
| **Intimate** | Secure functional space between narrow and prospect | Checkpoint dais (R 4.6 disc inside the abyss ring), landing chambers, reading alcove, cloister inner court, **loft balcony** (7.2 × 3.0 m with full rails and two lanterns). |
| **Prospect** | Vast open space, freedom and exposure | Atrium well (R 18, H 21), hub (R 10.4, H 10.6), scriptorium nave (18 × 18 m, H 8.4), summit terrace. |
| **Depressed** | Surrounded by higher things you can see but not reach; helplessness | Atrium ground floor inside the twin spiral walls; hub floor under the loft balcony. |
| **Elevated** | Everything below is under control | Gallery ring, twin stairs, **Scribe's Loft balcony** (clear read of the hub, its doors, both postern mouths and the corridor), grand stair, summit. |
| **Density axis** | Dense/sparse, light/dark, dangerous/friendly | Ember/lantern rooms are friendly (dais, chambers, vestries, loft); moon-lit maze and corridors are uncertain; the dark veil of the Margin Seal is pure threshold/unknown. |

### 6.4 Environment type

- **Cathedral (primary):** one connected monumental building explored as a metroidvania. Interior
  vertical segmentation is literal — three floors (`0.0`, `14.5`, `27.0`) plus the elevated
  gallery/landing/maze level — and exterior/annular loops (cloister ring, loop corridors,
  gallery half-ring, maze annexes) weave through those interior floors: hub → wing ring +
  court → loop corridor → atrium gate → atrium floor + stairs → gallery → maze → seal → stair.
- **Dungeon (secondary):** the Hall of the Long Margin is the enclosed, directionless dungeon
  layer; level directionality is supplied by the single north exit and the visible seal beyond
  it (the player always knows "north = toward the stair").
- **Fog / veil motif (Mont-Saint-Michel & Minas Tirith):** the article describes a level split by
  fog that a mini-boss dispels to reveal the lower city. Here the **Margin Seal** is a physical
  thorn-and-veil cloth gate across the only route to the Grand Stair; the Gallery Ghoul is its
  gatekeeper. Killing it parts the veil (visual group hidden, collider off) and the banner
  announces the stair — the density collapse from complex maze to linear stair happens at that
  exact beat.
- **Shortcut posterns:** the cathedral-metroidvania idiom of locked passages that open from the
  far side; each wing's ghoul is the "key", converting a long hub→corridor→wing detour into a
  nested micro-loop.

### 6.5 Density curve

```
Gameplay density (branches / loops / optional rooms)
high │   ██          ██
     │   ██  ██      ██  ██          ██
     │   ██  ██  ██  ██  ██  ██  ██  ██
     │   ██  ██  ██  ██  ██  ██  ██  ██            ██  ← summit boss (intensity, not branches)
low  │───██──██──██──██──██──██──██──██──▁▁──▁▁──██──────────────▶
        1   2   3   4   5   6   7   8   9  10  11  12   beat
      Narthex Hub Wings  Atrium Gallery Loft Landing Maze Seal Stair Summit
                                             ▲
                              complexity collapses to a single
                              gate → ramp → arena before the boss
```

- **Complex:** hub radial choice, both wing rings + loop corridors, atrium multi-level circle,
  maze grid + annexes (beats 2–9).
- **Streamlined:** corridor, then maze → landing → seal (only one forward door).
- **Linear:** Margin Seal → grand stair → summit threshold (beats 10–11) → boss arena.

---

## 7. The methodology layer added in this pass

The redesign kept the original route and all 132 markers/light numbers intact; it adds three
interlocking features at points where the methodology called for a missing beat: **nested
shortcut micro-loops**, an **elevated vantage point** over a decision hub, and a **mini-boss-gated
fog/veil convergence** before the final stair.

### 7.1 Shortcut posterns (West & East)

- **Methodology link:** micro loops nested inside the macro rings; shortcut as reward for
  defeating the area's gatekeeper; "a path that could be reached in a straight line is forcibly
  made into a circle" — each postern is a second connection between hub and wing.
- **Blender geometry (`parts_method.py::_postern` / `build_posterns`, hub/wing cuts in
  `parts_start.py` / `parts_wings.py`):**
  - Shared axis `y = −44.6` (Blender), clear corridor `z` (Godot) `43.3..45.9` → **2.6 m clear
    width**, walls 0.8 m thick up to 4.4 m, roof slab top ≈ 4.74 m, arch apex/underside of the
    hub wall above the mouth **4.1 m** (`POSTER_LINTEL_Z`).
  - **West Postern:** floor `x −24.2..−6.4` (17.8 m), hub mouth arc `213.2°..232.9°`, cloister
    cut `311.0°..328.8°`, portcullis plane **`x = −20.9`**, 2 wall lanterns at `x −11.9, −17.4`,
    transverse ribs at `x −10.9, −13.6, −16.3, −19.0` under the roof, floor inlay runner with two
    gold strips, gold thorn-seal medallion on both faces of the bars.
  - **East Postern:** floor `x 6.4..22.4` (16.0 m), hub mouth arc `307.1°..326.8°`, scriptorium
    west-wall cut, portcullis plane **`x = +20.7`**, 2 wall lanterns at `x 11.9, 17.4`, ribs at
    `x 10.9, 13.6, 16.3, 19.0`.
- **Colliders:** `COL_PosternWFloor`, `COL_PosternWWalls`, `COL_PosternWGate`;
  `COL_PosternEFloor`, `COL_PosternEWalls`, `COL_PosternEGate`.
- **Visual groups:** persistent frame/arches in `ENV_PosternW` / `ENV_PosternE`; the gate leaves
  alone live in `ENV_PosternWGate` (`__InkBlack`, `__PaleGold`) and `ENV_PosternEGate`.
- **Runtime:** `Gate::PosternW` is raised when `Enemy_Cloister` dies; `PosternE` when
  `Enemy_Scriptorium` dies (`ink_stair_data.gd` `GATE_BY_ENEMY`, `ink_stair.gd::open_gate`).
  Opening hides the gate group, parks it 8 m below the floor, sets the body's layer/mask to 0
  and disables its `CollisionShape3D` (immediate + deferred), awards the ghoul's blood and
  shows the banner (`SHORTCUT OPENED · WEST/EAST POSTERN`).
- **Markers/lights added:** `MARKER_Gate_PosternW (-20.9, 1.9, 44.6)`,
  `MARKER_Gate_PosternE (20.7, 1.9, 44.6)`; lanterns `MARKER_Light_Lantern_Postern_51..54`.

### 7.2 Scribe's Loft (vantage point)

- **Methodology link:** "Point = vantage point at the highest location"; elevated space gives the
  player an overview and the confidence of "everything is under control"; a loop off the gallery
  that re-reads the hub plan.
- **Geometry (`build_loft`):**
  - **Skybridge:** deck `x −2.35..0` (2.35 m wide), `z 22.1..27.2` (5.1 m long), top at
    `y = 14.5`, with a small apron sealing the corner against the gallery's round rim. Centre
    runner with gold edges. Rails both sides (`LOFT_RAIL_H = 1.15`), open mouth at the gallery
    rim: the outer gallery rim rail now spans `190.9°..260.2°` (`LOFT_RAIL_GAP_DEG`), and the
    closing spoke at `270°` doubles as the bridge's east rail approach.
  - **Cantilevered balcony:** `x ±3.6` (7.2 m wide) × `z 27.2..30.2` (3.0 m deep), top at
    `y = 14.5`, hanging over the hub's north interior (hub north rim at `z 27.2`, floor 11.6 m
    below). Compass-rose floor inlay; rails on west, far (hub-side) and east edges plus the two
    atrium-side segments flanking the bridge mouth (the mouth `x −2.35..0` stays open).
  - **Support:** stone piers standing on the hub wall top carry the bridge nose; four diagonal
    corbels springing from the hub wall top carry the balcony; three pendant keystones under
    the far rim.
- **Colliders:** `COL_LoftBridge` (deck + apron), `COL_LoftBalcony`, `COL_LoftRails`,
  `COL_LoftProps` (two lantern posts at `x ±3.22`, `z 29.7`).
- **Groups / markers / lights:** `ENV_Loft`, `ENV_LoftRail`; `MARKER_Vantage_Loft (0, 14.56, 28.75)`;
  lanterns `MARKER_Light_Lantern_Loft_55/56`; moon shaft `MARKER_Light_Moon_Loft_18`.
- **Design payoff:** from the balcony the player looks down on the wheel medallion, the W/E
  doors, both postern mouths on the hub rim and the N threshold — a safe read of a space they
  have already crossed; the return route (south gallery tip → west gallery → north landing) is
  the same loop closed.

### 7.3 Margin Seal (convergence / gatekeeper veil)

- **Methodology link:** convergence point before the boss + mini-boss dispels the fog (Minas
  Tirith) + density collapses to a straight line; also a readable landmark from the maze's
  north exit.
- **Geometry (`build_margin_seal`):**
  - **Plane `z = −32.6`,** 0.3 m beyond the maze north boundary (`z −32.325`) and 1.6 m before
    the stair ramp starts (`z −34.2`), spanning the landing width `x ±3.45` (`SEAL_HALF`)
    between the two stair rails (`GS_X = 3.7`).
  - **Persistent frame (`ENV_MarginSealFrame`):** two stone piers at `x ±3.28` (collider
    `COL_MarginSealFrame`, 0.42 × 0.6 × 3.6), a thorn arch spanning `x ±3.52` with 7 thorns,
    and a gold crown emblem at the apex.
  - **Gate leaves + veil (`ENV_MarginSeal`):** 9 ink-iron bars with thorn tips, three rails
    (middle one gold-trimmed), a dark `InkCloth` veil hanging behind the bars with fold ribs and
    torn points, and a central gold thorn-crown medallion on the south face; the gate is 6.28 m
    wide (collider `COL_MarginSeal`, 6.28 × 0.42 × 3.8 at `y 14.5..18.3`), overlapping the piers
    so no side gap exists.
  - **Landing dressing:** two lantern posts at `x ±2.95, z −33.55` (`COL_MarginSealFrame`),
    candle clusters, a moon shaft above the landing.
- **Markers/lights:** `MARKER_Gate_MarginSeal (0, 14.6, −32.6)`; lanterns
  `MARKER_Light_Lantern_Seal_57/58`; `MARKER_Light_Moon_Seal_19`.
- **Runtime:** `Gate::MarginSeal` is raised when `Enemy_Maze` (the Gallery Ghoul at
  `MARKER_Enemy_Maze_ghoul`, 112 HP, 140 blood) dies. Banner:
  `SEAL BROKEN · THE GRAND STAIR / THE MARGIN SEAL PARTS / "The thorn-and-veil gate opens onto
  the stair of the Warden."` The frame stays; only `ENV_MarginSeal` disappears and
  `COL_MarginSeal` is switched off.

### 7.4 Runtime contract (all three gates)

| Gate id | Enemy key (`Enemy_<Name>`) | Gate visual group | Collider body | Open condition |
| --- | --- | --- | --- | --- |
| `PosternW` | `Cloister` | `ENV_PosternWGate` | `COL_PosternWGate` | `Enemy_Cloister` dies |
| `PosternE` | `Scriptorium` | `ENV_PosternEGate` | `COL_PosternEGate` | `Enemy_Scriptorium` dies |
| `MarginSeal` | `Maze` | `ENV_MarginSeal` | `COL_MarginSeal` | `Enemy_Maze` dies |

- `ink_stair.gd::_load_level` collects every `ENV_*` node whose name begins with the gate's
  group + `__` into `gate_visuals[gid]` (2 / 2 / 3 meshes; the three groups are disjoint and
  never include persistent frames).
- `open_gate(gid)` is idempotent, runs inside `_on_ghoul_died` via
  `open_gate_for_enemy(ghoul.name.trim_prefix("Enemy_"))`, sets `gate_open[gid] = true`, hides
  and lowers the gate's group, switches the body's layer/mask to 0 and disables its shape
  (immediately and deferred), then shows the banner and plays the confirm sting.
- Gates start closed at boot and stay open through death/respawn/rest; dead ghouls stay dead
  and are eventually freed from `level.ghouls` and `player.targets` by the existing dissolve
  path. Boss/crown/ending/restart logic is unchanged.

### 7.5 Hand-placed additions (2026-12-27)

The 2026-12-27 Blender edit added one untitled mesh (`Cube`, two disconnected boxes) to
`ink_stair.blend`. It is promoted into the generator as `parts_additions.py`
(`build_manual_additions`) with the level palette (`StonePale`), two `ENV_*` visual groups
and two dedicated `COL_*` colliders (no markers or lights, so numbering is unchanged):

- **East gateway wall** (`ENV_AtriumEastGateWall__StonePale` / `COL_AtriumEastGateWall`):
  a full-height box across the Rosewheel Atrium's east gateway, where the east loop
  corridor's horizontal leg meets the atrium. Blender bbox `x 17.934..18.895`,
  `y −11.059..−4.997`, `z −0.440..20.939` → Godot `x 17.93..18.90`, `z 5.00..11.06`,
  `y −0.44..20.94` (0.96 × 6.06 × 21.38 m); the collider matches the visible box exactly.
  It closes the atrium ↔ east loop route at ground and gallery height; the gate arch, east
  rose and the rest of the atrium wall stay in place.
- **Scriptorium north platform** (`ENV_ScriptoriumNorthPlatform__StonePale` /
  `COL_ScriptoriumNorthPlatform`): a floor slab bridging the Scriptorium's north doorway
  (wall gap `x 28.4..33.6` at Blender `y = −28.1`, floor ending at `y = −28.35`) to the
  east loop corridor (floor starting at `y = −27.3`). Blender bbox `x 28.301..33.680`,
  `y −28.621..−26.621`, `z −0.278..−0.027` → Godot `x 28.30..33.68`, `z 26.62..28.62`,
  `y −0.278..−0.027` (5.38 × 2.00 × 0.25 m, matching the corridor's 5.4 m clear width). The
  visual keeps the hand-placed top `y = −0.027` (the level's usual visual floor offset); its
  collider box spans `y −0.278..0.0` so the walking surface is flush with both floors.

Route effect: the east wing now connects to the east loop corridor and east vestry through
the Scriptorium's north platform, and the loop ends at the walled east gateway; the atrium
itself connects to the east side through the hub and the East Postern.

---

## 8. Metrics

All dimensions are metres in Blender authoring space (Godot imports them unchanged; Godot
`z` = `−Blender y`). Source of truth: `blender/ink_layout.py`.

| Element | Metric |
| --- | --- |
| Narthex | `x ±3.2`, `y −57.6..−48.0` (Godot `z 48.0..57.6`), height 7.6 |
| Start Gate | Godot `(0, 0.12, 55.4)` |
| Hub (Scribe's Crossroads) | centre `(0, −37.6)`, radius 10.4, wall 1.0, height 10.6; walls S `±3.2`, W/E `±2.7`, N `±2.8` |
| Cloister | centre `(−31, −37.6)`, ring `5.2..11.0`, wall 1.0, height 7.2; court opening `122°..158°` |
| Scriptorium | `x 22.0..40.0`, `y −46.6..−28.6` (18 × 18 m), height 8.4; alcove `x 40..44.8, y −33.6..−29.2`, height 4.6 |
| Loop corridors | `x = ±31.0`, width `±2.7` around centre, `y −10.7..−5.3` |
| Atrium | centre `(0, −8.0)`, radius 18.0, height 21.0, wall 1.4; ground gateways `±2.8` half-width, height 6.8; abyss ring radii 4.6 / 6.4; bridges half-width 1.25 |
| Inner stair | radii `10.2..14.0`, angles `−90°..+90°` (east half, south → north), rise `0.0 → 14.5` |
| Outer stair | radii `14.7..17.5`, angles `15°..−170°` + flat landing `180°..190°`, rise `0.0 → 14.5` |
| Gallery | radii `10.2..14.7`, angles `90°..270°` (north → west → south), floor 14.5; outer rim rail gap `260.2°..270°` into the loft |
| Landing corridor | `x ±1.9` (walls to `±2.2`), `y 6.0..18.3`, height 5.2 |
| Landing chambers | `|x| 2.7..9.0`, `y 12.0..18.3`, height 4.0; corridor doors `y 13.7..16.1`; maze doors W `y −8.2..−6.7`, E `y 4.2..5.7` |
| Maze (Hall of the Long Margin) | `x ±10.6`, `y 18.3..32.325`, floor 14.5; 5×4 cells, cell pitch 4.15 m, wall thickness 0.45, wall height 4.0, mouths half-width 1.9 (`MZ_MOUTH`), door gap `±1.6` |
| Maze west annex | `x −16.65..−10.15` (6.5 m), `y 18.525..22.8` (4.275 m), height 3.5; door `y 19.7..21.3` |
| Maze east annex loop | `x 10.6..18.0`, `y ≈19..32`, height 4.0; doors `y 22.9..24.4` and `y 29.2..30.7` |
| Vestries (both) | `|x| 34.4..40.0`, `y −24.0..−15.0` (9 m deep), height 6.2; door `y −20.5..−17.5` |
| West Postern | `x −24.2..−6.4` (17.8 m), interior `y −45.9..−43.3` (2.6 m clear), wall 0.8 to height 4.4, arch/lintel 4.1, roof top ≈4.74; gate plane `x = −20.9`; gate collider `0.42 × 2.6 × 3.8` |
| East Postern | `x 6.4..22.4` (16.0 m), same interior cross-section; gate plane `x = +20.7` |
| Scribe's Loft bridge | `x −2.35..0` (2.35 m), `y −27.2..−22.1` (5.1 m, Godot `z 22.1..27.2`), deck 14.5, rail height 1.15 |
| Scribe's Loft balcony | `x ±3.6` (7.2 m), `y −30.2..−27.2` (3.0 m deep, Godot `z 27.2..30.2`), deck 14.5, 11.6 m above hub floor; lantern posts `x ±3.22, y −29.7` |
| Margin Seal | plane `y = 32.6` (Godot `z = −32.6`); span `x ±3.45`; gate collider `6.28 × 0.42 × 3.8`, top `y 18.3`; arch apex ≈19.55, crown ≈20.6; piers `x ±3.28`; lanterns `x ±2.95`, `y 33.55` |
| East gateway wall | Godot `x 17.93..18.90`, `y −0.44..20.94`, `z 5.00..11.06` (0.96 thick × 6.06 wide × 21.38 high); full-height, seals the atrium's east gateway |
| Scriptorium north platform | Godot `x 28.30..33.68` (5.38 m wide), `z 26.62..28.62` (2.0 m deep); visual top `y −0.027`, collider box `y −0.278..0.0` |
| Grand stair | landing `y 32.325..34.2, x ±3.7` at 14.5; ramp `y 34.2..56.65` (22.45 m run, 12.5 m rise, ≈29°), `x ±3.7` |
| Summit (Crown of Thorns) | centre `(0, 68.25)`, radius 11.6, floor 27.0, opening half-angle 18.6°, parapet height 1.15 |
| Enemy post stats | Cloister 112 HP / 120 blood; Scriptorium 112 HP / 120 blood; Gallery Ghoul 112 HP / 140 blood; Thorn Warden 330 HP / 420 blood, 1.34× scale |
| Runtime light budget | 121 markers (42 Ember / 58 Lantern / 19 Moon / 2 Relic), nearest 14 kept active |

---

## 9. Workflow artifacts

| Article stage (Minas Tirith workflow) | Artifact in The Black Spiral |
| --- | --- |
| Moodboard / references | The original monochrome pen-and-ink cathedral prompts (interlocking fan staircases, wheel medallions, thorned crescents, floral filigree) realised in `ornaments.py` and `build_ink_stair.py`. |
| Flowchart | §5 in this document; the route graph derives directly from `ink_layout.py` constants and `GATES`/`GATE_BY_ENEMY` tables. |
| Beat sheet | §4 in this document. |
| Metrics & scale diagrams | §8 in this document; authoritative values in `blender/ink_layout.py`. |
| 3D model / blockout | `blender/parts_start.py` (narthex, hub), `parts_wings.py` (cloister, scriptorium, loops, vestries), `parts_atrium.py` (atrium, stairs, gallery, chambers), `parts_maze.py` (maze + annexes), `parts_summit.py` (grand stair, summit), `parts_method.py` (posterns, loft, margin seal), `parts_additions.py` (east gateway wall, Scriptorium north platform). |
| Enemy distribution | `ink_stair_data.gd::ENEMIES` + the `MARKER_Enemy_<Name>_<kind>` posts spawned in `ink_stair.gd::_spawn_enemies`: Cloister / Scriptorium / Maze / Summit; `GATES` / `GATE_BY_ENEMY`. |
| Art style reference / lighting | `ink_deco.py`, `ornaments.py`, `ink_stair_data.gd::LIGHTS` + `SPINNERS`; Blender preview renders `previews/01..16_*.png`. |
| Playtest | `ink_stair_qa.gd` (`--inkstairtest`, `--inkstairshots=DIR`), `previews/gameplay/01..37_*.png`, external `walkprobe9.gd` / `walkprobe10.gd`. |

---

## 10. Verification

All commands assume the project root and a throwaway Windows `APPDATA` (the runners create
one), so the player's real `user://` settings/saves are never touched. The QA script also
backs up and restores `user://game_settings.cfg` around its PSX/rebind checks.

| Design claim | Proof |
| --- | --- |
| GLB contract counts match the build | `_test_structure`: 132 markers, 80 collision bodies (79 Blender `COL_*` objects + `COL_ONLY__StoneAsh`), one trimesh shape per body, no leftover `COL_*` nodes, layer 1 / mask 0, 6 spinner parts turning in the right directions, 4 linked ghouls, boss name/HP/scale. |
| All new colliders and light markers exist | `_test_layout`: `COL_PosternWFloor/WWalls/WGate`, `COL_PosternEFloor/EWalls/EGate`, `COL_LoftBridge/Balcony/Rails/Props`, `COL_MarginSeal/Frame`, `COL_AtriumEastGateWall`, `COL_ScriptoriumNorthPlatform`; `MARKER_Light_Lantern_Postern_51..54`, `_Loft_55/56`, `_Seal_57/58`, `MARKER_Light_Moon_Loft_18`, `_Seal_19`; `MARKER_Gate_PosternW/E`, `_MarginSeal`, `MARKER_Vantage_Loft`. |
| Doorways and the loft mouth are physically clear | `_test_layout`: 18 sphere probes (including both postern hub mouths, the loft bridge mouth at the gallery rim, the balcony interior, the Scriptorium north doorway). |
| Floors and rails hold the player | `_test_floors`: 111 floor probes including both postern floors, the loft bridge and balcony, and the Scriptorium north platform (worst \|dy\| 0.060 m). |
| The hand-placed wall blocks and the north platform bridges | `_test_layout`: 4 sphere probes hit `COL_AtriumEastGateWall` (low/mid height, both edges of the gateway); `walkprobe10.gd`: 4/4 physical walks — sprinting from the east corridor at both lanes stops at the wall (x ≈ 19.26), and the platform is walked both ways at floor height (Scriptorium → east loop, z 33 → 19.9; east loop → Scriptorium, z 20 → 35.2). |
| Gates start closed, block, open immediately, hide visuals, switch off collision, stay open through respawn | `_test_methodology_and_gates`: visual groups collected/disjoint/visible at boot, probe blocked at each gate plane, kill sequence Cloister → Scriptorium → Maze checks blood, banner text, felled note, layer/mask 0, shape disabled, visuals hidden, other gates untouched, probe clear after 2 frames, idempotent `open_gate`, persist through `_on_player_respawned()`, then ghouls dissolve and leave roster/targets. |
| Shortcut, loft and seal routes are walkable and blocked correctly | `walkprobe9.gd`: 22/22 physical walks — closed posterns from both ends + side walls (8), loft bridge/balcony/rails/open mouth/gallery rim (9), Margin Seal closed from both sides (2), then after felling each ghoul: through the open postern into the wing and through the open seal onto the rising stair (3). |
| No regression to existing game systems | 247/247 QA checks, plus `selftest`, `combattest`, `charactertest` via the isolated regression runner. |

Measured build/QA snapshot for this pass:

- Blender: `visual objects: 187  collision objects: 79  spinners: 2  markers: 132  tris: 712850`;
  lights `121 {'Ember': 42, 'Moon': 19, 'Lantern': 58, 'Relic': 2}`;
  `ink_stair.blend` 9,565,357 bytes; `ink_stair.glb` 38,201,944 bytes.
- GLB node census: 186 `ENV_*`, 6 `SPIN_*`, 80 `COL_*`, 132 `MARKER_*` (total 404).
- Previews: 16 Blender EEVEE renders (`01_atrium_spiral` … `16_scriptorium_north_platform`);
  37 gameplay shots (`previews/gameplay/01_start_narthex.png` …
  `37_scriptorium_north_platform.png`).
- QA: `=== INKSTAIR QA: 247 passed, 0 failed ===` / `ALL CHECKS PASSED`;
  111 floor probes (worst |dy| 0.060 m); 37/37 shots `-> OK`; walkprobe9 22/22 OK;
  walkprobe10 4/4 OK.

---

## 11. Files and rebuild

| Path | Purpose |
| --- | --- |
| `assets/environments/ink_stair/blender/ink_layout.py` | All coordinates/metrics; `POSTER_*`, `LOFT_*`, `SEAL_*`, `EGW_*`, `SCRN_*` constants. |
| `.../blender/parts_method.py` | Methodology layer: posterns, Scribe's Loft, Margin Seal, loft rails. |
| `.../blender/parts_additions.py` | Hand-placed additions: east gateway wall and Scriptorium north platform with dedicated colliders. |
| `.../blender/parts_start.py`, `parts_wings.py`, `parts_atrium.py` | Hub/wing cuts and lintels, moved decor, gallery outer-rail gap. |
| `.../blender/build_ink_stair.py` | Scene assembly; calls `parts_method.build_*` and `parts_additions.build_manual_additions` after `build_summit` and before spinners so existing light numbering is untouched; `PREVIEW_VIEWS` (16). |
| `assets/environments/ink_stair/ink_stair_data.gd` | `EXPECTED` (132/121/6/4/80), `ENEMIES`, `GATES`, `GATE_BY_ENEMY`, light/spinner tables. |
| `assets/environments/ink_stair/ink_stair.gd` | Runtime gate collection/opening (`gate_visuals`, `gate_open`, `open_gate`, `open_gate_for_enemy`), ghoul death hook. |
| `assets/environments/ink_stair/ink_stair_qa.gd` | 247-check QA + 37-shot director. |
| `assets/environments/ink_stair/ink_stair.tscn` | Standalone scene (loads the GLB, attaches data/QA scripts). |

Rebuild and re-verify:

```powershell
# 1. Rebuild .blend + .glb and all 16 EEVEE previews (geometry takes ~4 s, previews ~10 s)
& "J:\SteamLibrary\steamapps\common\Blender\blender.exe" --background `
  --python assets\environments\ink_stair\blender\build_ink_stair.py -- --render

# 2. Reimport the GLB into Godot
godot.exe --headless --path . --import

# 3. Automated QA and gameplay captures (throwaway APPDATA; see test helpers)
godot.exe --headless --path . res://assets/environments/ink_stair/ink_stair.tscn -- --inkstairtest
godot.exe --path . res://assets/environments/ink_stair/ink_stair.tscn -- --inkstairshots=C:\temp\ink_shots
```

`previews/gameplay/` holds the 37 captures produced by the shot director. The QA run writes and
restores `user://game_settings.cfg` only; it never reads or modifies the main game's saves.
