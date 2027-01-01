class_name MementoData
extends Resource
## Editable tuning for one memento card shown on the MEMENTOS tab. Every memento
## lives as a `.tres` file under `res://resource/mementos/`; the character menu,
## save system and hunter stats all read these resources (instead of a hard-coded
## table) so values, copy and illustrations can be tuned without touching code.
##
## While a memento is in use, its flat HP / ATK bonus is folded into the hunter's
## BASE HP / BASE ATK on top of resource/player.tres. Each resource stores only
## the maximum bonus (`max_hp` / `max_atk`, reached at the maximum level) and
## the effective bonus scales down automatically with the current level: level
## 1 grants `MIN_BONUS_SCALE` (5%) of the max, ramping linearly up to 100% at
## total_max_level (max_level + ascension_level_step * max_ascensions, 80 by
## default). Every ascension also adds an immediate spike of
## `ASCENSION_BONUS_STEP` (5% of max) to the ramp, with the level ramp filling
## the remaining share so Lv. 80 at max ascension still grants 100%. Below its current
## level cap a memento is Amplified with banked blood only; every level raises
## its scaled bonus. Once it reaches the cap it is Ascended with banked blood
## plus `ascend_material_cost` of `ascend_material_name`: ascension runs from 0
## up to `max_ascensions` (6) and raises the level cap by `ascension_level_step`
## (max level 20 at ascension 0, +10 per ascension, 80 at ascension 6).

## Minimum share of the max HP / ATK bonus granted at level 1 (5%).
const MIN_BONUS_SCALE := 0.05
## Immediate share of the max HP / ATK bonus granted by each ascension (5% of
## max per ascension, 30% at max ascension 6); the level ramp covers the rest.
const ASCENSION_BONUS_STEP := 0.05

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
## Banked blood spent on the first Amplify level (scales with each level).
@export_range(0, 1000000, 1) var level_cost_base := 20
@export_range(0, 1000000, 1) var level_cost_step := 10
## Material required for each Ascension (only spent at the level cap).
@export var ascend_material_name := "Vesper Essence"
@export_range(0, 1000000, 1) var ascend_material_cost := 1

@export_category("Bonuses (scale with level)")
## Maximum flat bonus added to the hunter's BASE HP / BASE ATK while in use,
## reached at the maximum level (`max_level + ascension_level_step *
## max_ascensions`, Lv. 80 by default). The bonus applied at any lower level is
## scaled down automatically from 5% at level 1 up to 100% at max level.
@export var max_hp := 0.0
@export var max_atk := 0.0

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


## Highest level reachable at max ascensions (max_level + step * max_ascensions,
## Lv. 80 by default); the level at which `max_hp` / `max_atk` are granted in full.
func total_max_level() -> int:
	return maxi(1, max_level + ascension_level_step * maxi(0, max_ascensions))


## Share of the full `max_hp` / `max_atk` bonus granted at an ascension /
## level: 5% at level 1, ramping linearly with the remaining share up to 100%
## at total_max_level(), plus an immediate `ASCENSION_BONUS_STEP` spike for
## every ascension.
func bonus_scale(ascensions: int = -1, level_override: int = -1) -> float:
	var asc := resolve_ascension(ascensions)
	var lvl := resolve_level(level_override, ascensions)
	var max_lvl := total_max_level()
	var max_asc := maxi(0, max_ascensions)
	var asc_total := minf(ASCENSION_BONUS_STEP * float(max_asc), 1.0 - MIN_BONUS_SCALE)
	var asc_share := 0.0
	if max_asc > 0:
		asc_share = asc_total * float(asc) / float(max_asc)
	var level_span := maxf(0.0, 1.0 - MIN_BONUS_SCALE - asc_total)
	var progress := 0.0
	if max_lvl > 1:
		progress = float(lvl - 1) / float(max_lvl - 1)
	return clampf(MIN_BONUS_SCALE + level_span * progress + asc_share, MIN_BONUS_SCALE, 1.0)


## Effective base HP bonus at `ascensions` ascensions and `level_override` level:
## `max_hp` scaled down automatically to the current level.
func effective_hp(ascensions: int = -1, level_override: int = -1) -> float:
	return max_hp * bonus_scale(ascensions, level_override)


## Effective base ATK bonus at `ascensions` ascensions and `level_override` level:
## `max_atk` scaled down automatically to the current level.
func effective_atk(ascensions: int = -1, level_override: int = -1) -> float:
	return max_atk * bonus_scale(ascensions, level_override)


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
