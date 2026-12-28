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
## Every post is a BridgeGhoul. All non-boss posts share the one ghoul stats
## resource; the Summit post is the Thorn Warden boss resource. Edit HP, attack
## and DEF in res://resource/enemies/ghoul.tres or thorn_warden.tres.
const GHOUL_STATS_PATH := "res://resource/enemies/ghoul.tres"
const THORN_WARDEN_STATS_PATH := "res://resource/enemies/thorn_warden.tres"
const ENEMIES := {
	"Cloister": {
		"stats_path": GHOUL_STATS_PATH,
		"home_yaw": 2.51,
	},
	"Scriptorium": {
		"stats_path": GHOUL_STATS_PATH,
		"home_yaw": -2.48,
	},
	"Maze": {
		"stats_path": GHOUL_STATS_PATH,
		"home_yaw": 0.0,
	},
	"Summit": {
		"stats_path": THORN_WARDEN_STATS_PATH,
		"home_yaw": 0.0,
	},
}

## Expected content counts (also asserted by ink_stair_qa.gd so a partial
## Blender export can never silently ship).
const EXPECTED := {
	"markers": 132,
	"lights": 121,
	"spinners": 6,
	"enemies": 4,
	"collision": 80,
	"light_kinds": {"Ember": 42, "Lantern": 58, "Moon": 19, "Relic": 2},
}

## Enemy post -> the shortcut / seal gate it raises when felled.  The keys are
## the `<Name>` in `MARKER_Enemy_<Name>_<kind>` / the `Enemy_<Name>` node.
const GATE_BY_ENEMY := {
	"Cloister": "PosternW",
	"Scriptorium": "PosternE",
	"Maze": "MarginSeal",
}

## Each gate's visual group (all `ENV_<Group>__<Mat>` nodes vanish when it
## opens), collider body to switch off, and the banner shown on opening.
const GATES := {
	"PosternW": {
		"group": "ENV_PosternWGate",
		"collider": "COL_PosternWGate",
		"tag": "SHORTCUT OPENED  ·  WEST POSTERN",
		"title": "THE CLOISTER PORTCULLIS RISES",
		"flavor": "The hub and the Thorn Cloister now meet by the south passage.",
	},
	"PosternE": {
		"group": "ENV_PosternEGate",
		"collider": "COL_PosternEGate",
		"tag": "SHORTCUT OPENED  ·  EAST POSTERN",
		"title": "THE SCRIPTORIUM PORTCULLIS RISES",
		"flavor": "The hub and the Scriptorium now meet by the south passage.",
	},
	"MarginSeal": {
		"group": "ENV_MarginSeal",
		"collider": "COL_MarginSeal",
		"tag": "SEAL BROKEN  ·  THE GRAND STAIR",
		"title": "THE MARGIN SEAL PARTS",
		"flavor": "The thorn-and-veil gate opens onto the stair of the Warden.",
	},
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

const STAT_IDS := ["str", "erosion", "con"]
const STAT_LABELS := {
	"str": "STRENGTH",
	"erosion": "EROSION",
	"con": "CONSTITUTION",
}
