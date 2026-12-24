extends RefCounted
## Static content tables for "The Black Spiral" (ink_stair.gd).
##
## Every gameplay hook in the Blender-authored GLB is a `MARKER_*` empty.
## This file maps those marker names onto player-facing text, light looks and
## enemy tuning so the layout can be re-authored in Blender without touching
## the GDScript orchestrator.

## Look of each `MARKER_Light_<Kind>[_tag]_NN` point light. `flicker` is the
## fractional energy wobble applied per frame; shadows stay off to respect the
## GL Compatibility light budget.
const LIGHTS := {
	"Ember": {
		"color": Color(1.0, 0.55, 0.24),
		"energy": 2.6,
		"range": 8.6,
		"attenuation": 1.3,
		"flicker": 0.09,
	},
	"Lantern": {
		"color": Color(1.0, 0.80, 0.56),
		"energy": 2.0,
		"range": 10.8,
		"attenuation": 1.05,
		"flicker": 0.035,
	},
	"Moon": {
		"color": Color(0.55, 0.66, 1.0),
		"energy": 3.4,
		"range": 26.0,
		"attenuation": 0.78,
		"flicker": 0.0,
	},
	"Relic": {
		"color": Color(0.62, 0.68, 1.0),
		"energy": 2.2,
		"range": 8.0,
		"attenuation": 1.15,
		"flicker": 0.05,
	},
}

## Enemy posts, keyed by the `<Name>` in `MARKER_Enemy_<Name>_<kind>`.
## Every post is a BridgeGhoul; `hp`, `scale`, `display_name` and `boss` are
## applied by ink_stair.gd (BridgeGhoul keeps MAX_HP / "BRIDGE GHOUL" defaults).
const ENEMIES := {
	"Cloister": {
		"display_name": "CLOISTER GHOUL",
		"felled": "CLOISTER GHOUL SLAIN",
		"hp": 112.0,
		"scale": 1.0,
		"blood": 120,
		"boss": false,
		"home_yaw": 2.51,
	},
	"Scriptorium": {
		"display_name": "SCRIPTORIUM GHOUL",
		"felled": "SCRIPTORIUM GHOUL SLAIN",
		"hp": 112.0,
		"scale": 1.0,
		"blood": 120,
		"boss": false,
		"home_yaw": -2.48,
	},
	"Maze": {
		"display_name": "GALLERY GHOUL",
		"felled": "GALLERY GHOUL SLAIN",
		"hp": 112.0,
		"scale": 1.0,
		"blood": 140,
		"boss": false,
		"home_yaw": 0.0,
	},
	"Summit": {
		"display_name": "THE THORN WARDEN",
		"felled": "THE THORN WARDEN FALLS",
		"hp": 330.0,
		"scale": 1.34,
		"blood": 420,
		"boss": true,
		"home_yaw": 0.0,
	},
}

## Expected content counts (also asserted by ink_stair_qa.gd so a partial
## Blender export can never silently ship).
const EXPECTED := {
	"markers": 118,
	"lights": 111,
	"spinners": 6,
	"enemies": 4,
	"collision": 66,
	"light_kinds": {"Ember": 42, "Lantern": 50, "Moon": 17, "Relic": 2},
}

## Ending card shown at `MARKER_End_Crown` once the Thorn Warden has fallen.
const ENDING := {
	"tag": "THE BLACK SPIRAL  ·  END OF THE DESCENT",
	"title": "THE THORN CROWN",
	"sub": "The Spiral turns no further.\nAbove the ink and the thorn, the crown waits for its keeper.",
}

const ENDING_HINT := "PRESS  %s  TO  BEGIN  AGAIN"

## Text shown (throttled) when the crown is reached while the Warden lives.
const BOSS_BLOCKS_CROWN := "THE THORN WARDEN STILL GUARDS THE CROWN"

## Banner shown when the Thorn Warden falls.
const BOSS_FALLEN_TAG := "THE WAY TO THE CROWN IS OPEN"
const BOSS_FALLEN_TITLE := "THE THORN WARDEN IS SLAIN"
const BOSS_FALLEN_FLAVOR := "The stair of thorns parts. Claim the crown above."

const RESTED_NOTE := "THE VIGIL CANDLE  ·  RESTED"

const STAT_IDS := ["str", "dex", "con"]
const STAT_LABELS := {
	"str": "STRENGTH",
	"dex": "DEXTERITY",
	"con": "CONSTITUTION",
}
