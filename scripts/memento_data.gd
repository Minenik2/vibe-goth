class_name MementoData
extends Resource
## Editable tuning for one memento card shown on the MEMENTOS tab. Every memento
## lives as a `.tres` file under `res://resource/mementos/`; the character menu,
## save system and hunter stats all read these resources (instead of a hard-coded
## table) so values, copy and illustrations can be tuned without touching code.
##
## While a memento is in use, its flat `hp` / `atk` bonuses are folded into the
## hunter's BASE HP / BASE ATK on top of resource/player.tres. Ascending a
## memento spends banked blood to raise its level cap by `ascension_level_step`
## and adds `ascend_hp_gain` / `ascend_atk_gain` to those base bonuses.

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
## Current level and the level cap before any ascension.
@export var level := 1
@export var max_level := 1
## Level cap gained per ascension and the maximum number of ascensions.
@export var ascension_level_step := 10
@export_range(0, 10, 1) var max_ascensions := 3
## Banked blood spent on the first ascension (scales by ascension count).
@export_range(0, 1000000, 1) var ascend_cost := 300
## Flat base HP / ATK gained per ascension.
@export var ascend_hp_gain := 8.0
@export var ascend_atk_gain := 4.0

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


## Effective base HP bonus after `ascensions` ascensions.
func effective_hp(ascensions: int = 0) -> float:
	return hp + ascend_hp_gain * float(clampi(ascensions, 0, max_ascensions))


## Effective base ATK bonus after `ascensions` ascensions.
func effective_atk(ascensions: int = 0) -> float:
	return atk + ascend_atk_gain * float(clampi(ascensions, 0, max_ascensions))


## Effective level cap after `ascensions` ascensions.
func effective_max_level(ascensions: int = 0) -> int:
	return max_level + ascension_level_step * clampi(ascensions, 0, max_ascensions)


## Blood cost of the next ascension from `ascensions` ascensions.
func ascend_cost_at(ascensions: int = 0) -> int:
	return ascend_cost * (clampi(ascensions, 0, max_ascensions) + 1)


## True when the memento still has an ascension available.
func can_ascend(ascensions: int = 0) -> bool:
	return ascensions < max_ascensions
