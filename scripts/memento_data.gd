class_name MementoData
extends Resource
## Editable tuning for one memento card shown on the MEMENTOS tab. Every memento
## lives as a `.tres` file under `res://resource/mementos/`; the character menu,
## save system and hunter stats all read these resources (instead of a hard-coded
## table) so values, copy and illustrations can be tuned without touching code.
##
## While a memento is in use, its flat `hp` / `atk` bonuses are folded into the
## hunter's BASE HP / BASE ATK on top of resource/player.tres. Below its current
## level cap a memento is Amplified with banked blood only; every level adds
## `level_hp_gain` / `level_atk_gain`. Once it reaches the cap it is Ascended
## with banked blood plus `ascend_material_cost` of `ascend_material_name`:
## ascension runs from 0 up to `max_ascensions` (6), raises the level cap by
## `ascension_level_step` (max level 20 at ascension 0, +10 per ascension, 80 at
## ascension 6) and adds `ascend_hp_gain` / `ascend_atk_gain` to those bonuses.

## Rarity tiers by star count: 3 = blue, 4 = purple, 5 = yellow.
const RARITY_3_COLOR := Color(0.30, 0.58, 0.98)
const RARITY_4_COLOR := Color(0.68, 0.40, 0.96)
const RARITY_5_COLOR := Color(0.98, 0.82, 0.32)

@export_category("Identity")
## Stable id used by saves, signals and the resource filename.
@export var id := ""
## Display title shown on the card / details panel.
@export var display_name := ""
## Star rarity: 3 (blue), 4 (purple) or 5 (yellow). Drives the star row above the
## illustration and the colour of the card outline / tile borders.
@export_range(3, 5, 1) var rarity := 3
## Sort order across the gallery / switch grid (lowest first).
@export_range(0, 999, 1) var order := 0

@export_category("Progression")
## Current level and the level cap at ascension 0 (20, +10 per ascension).
@export var level := 1
@export var max_level := 20
## Current ascension (0-6) and the maximum ascension count (6 by default).
@export_range(0, 6, 1) var ascension := 0
@export_range(0, 6, 1) var max_ascensions := 6
## Level cap gained per ascension (max level 20 + 10 per ascension).
@export var ascension_level_step := 10
## Banked blood spent on the first ascension (scales by ascension count).
@export_range(0, 1000000, 1) var ascend_cost := 300
## Flat base HP / ATK gained per ascension.
@export var ascend_hp_gain := 8.0
@export var ascend_atk_gain := 4.0
## Banked blood spent on the first Amplify level (scales with each level).
@export_range(0, 1000000, 1) var level_cost_base := 20
@export_range(0, 1000000, 1) var level_cost_step := 10
## Flat base HP / ATK gained per Amplify level above level 1.
@export var level_hp_gain := 2.0
@export var level_atk_gain := 1.0
## Material required for each Ascension (only spent at the level cap).
@export var ascend_material_name := "Vesper Essence"
@export_range(0, 1000000, 1) var ascend_material_cost := 1

@export_category("Base Bonuses")
## Flat bonus added to the hunter's BASE HP / BASE ATK while in use.
@export var hp := 0.0
@export var atk := 0.0

@export_category("Motive Skill and Art")
@export var skill_name := ""
@export_multiline var skill_desc := ""
@export_multiline var flavor := ""
## Illustration loaded directly from disk (avoids an import/uid dependency).
@export_file("*.png") var image := ""


## Rarity colour for a star count (3 = blue, 4 = purple, 5 = yellow).
static func color_for_rarity(stars: int) -> Color:
	if stars <= 3:
		return RARITY_3_COLOR
	if stars == 4:
		return RARITY_4_COLOR
	return RARITY_5_COLOR


## Rarity colour of this memento (3 = blue, 4 = purple, 5 = yellow).
func rarity_color() -> Color:
	return color_for_rarity(clampi(rarity, 3, 5))


## Short rarity label, e.g. "3-Star".
func rarity_label() -> String:
	return "%d-Star" % clampi(rarity, 3, 5)


## Resolves an explicit ascension count, or the resource's current `ascension`
## when called without one (negative value), clamped to 0..max_ascensions.
func resolve_ascension(ascensions: int = -1) -> int:
	var count := ascension if ascensions < 0 else ascensions
	return clampi(count, 0, max_ascensions)


## Resolves an explicit level, or the resource's current `level` when called
## without one (negative value), clamped to 1..effective_max_level(ascensions).
func resolve_level(level_override: int = -1, ascensions: int = -1) -> int:
	var lvl := level if level_override < 0 else level_override
	return clampi(lvl, 1, effective_max_level(ascensions))


## Effective base HP bonus at `ascensions` ascensions and `level_override` level.
func effective_hp(ascensions: int = -1, level_override: int = -1) -> float:
	var asc := resolve_ascension(ascensions)
	var lvl := resolve_level(level_override, ascensions)
	return hp + ascend_hp_gain * float(asc) + level_hp_gain * float(lvl - 1)


## Effective base ATK bonus at `ascensions` ascensions and `level_override` level.
func effective_atk(ascensions: int = -1, level_override: int = -1) -> float:
	var asc := resolve_ascension(ascensions)
	var lvl := resolve_level(level_override, ascensions)
	return atk + ascend_atk_gain * float(asc) + level_atk_gain * float(lvl - 1)


## Effective level cap after `ascensions` ascensions (20 at 0, +10 per ascension).
func effective_max_level(ascensions: int = -1) -> int:
	return max_level + ascension_level_step * resolve_ascension(ascensions)


## True when the memento has reached its current level cap.
func is_max_level(level_override: int = -1, ascensions: int = -1) -> bool:
	return resolve_level(level_override, ascensions) >= effective_max_level(ascensions)


## Blood cost of the next Amplify level from `level_override` / `ascensions`.
func amplify_cost_at(level_override: int = -1, ascensions: int = -1) -> int:
	var lvl := resolve_level(level_override, ascensions)
	return level_cost_base + (lvl - 1) * level_cost_step


## Blood cost of the next ascension from `ascensions` ascensions.
func ascend_cost_at(ascensions: int = -1) -> int:
	return ascend_cost * (resolve_ascension(ascensions) + 1)


## Material units required for the next ascension at `ascensions` ascensions.
func ascend_material_cost_at(_ascensions: int = -1) -> int:
	return maxi(0, ascend_material_cost)


## True when the memento is at its level cap and still has an ascension left.
func can_ascend(ascensions: int = -1, level_override: int = -1) -> bool:
	return resolve_ascension(ascensions) < max_ascensions \
		and is_max_level(level_override, ascensions)
