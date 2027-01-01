class_name PlayerStats
extends Resource
## The hunter's combat resource: soul level plus base and bonus pools for ATK,
## HP and DEF, CRIT Rate, CRIT DMG and Break Efficiency. The three totals are
## always base + bonus:
##   ATK = base_atk + bonus_atk + overworld_bonus_atk
##   HP  = base_hp  + bonus_hp   (the hunter's maximum vitality)
##   DEF = base_def + bonus_def
##   Break Efficiency = base_break_efficiency + bonus_break_efficiency
## Bonus pools are fed by the hunter's three D&D attributes: STR raises ATK,
## CON raises HP and DEF, and Erosion raises CRIT Rate and Break Efficiency.
## `overworld_bonus_atk` is a separate field-only ATK bonus (for example from
## memento passives or other overworld effects) and is shown as the Overworld
## Bonus ATK breakdown in the Character stat sheet.
## CRIT DMG is carried here as the multiplier applied to a critical strike.
##
## Break Efficiency starts at 10 and multiplies how fast hunter hits fill an
## enemy's break meter (see EnemyStats and the enemies' take_damage()).
##
## The five-hit sword chain scales its base damage values by ATK / REFERENCE_ATK,
## so at ATK 100 every strike deals exactly its tuned damage.
##
## The hunter's editable starting values live in resource/player.tres;
## HunterPlayer duplicates that resource per instance (load_base()) so edits to
## the .tres file immediately show up in the game without mutating the file.

## ATK the attack table's base damage numbers (14 / 17 / 21 / 26 / 34) are
## calibrated against.
const REFERENCE_ATK := 100.0
## Editable base-stats resource loaded for the hunter, the character menu and
## the Level Up previews.
const RESOURCE_PATH := "res://resource/player.tres"

const ATTR_BASELINE := 10
## Bonus granted per attribute point above ATTR_BASELINE.
## STR grants +1 ATK, CON grants +5 HP (and +1 DEF), Erosion grants +0.5%
## CRIT Rate and +1 Break Efficiency.
const ATK_PER_STR := 1.0
const HP_PER_CON := 5.0
const DEF_PER_CON := 1.0
const CRIT_RATE_PER_EROSION := 0.005
const BREAK_EFFICIENCY_PER_EROSION := 1.0
const BASE_CRIT_RATE := 0.05
const BASE_CRIT_DMG := 1.5
## Starting Break Efficiency; also the reference value for break gain.
const BASE_BREAK_EFFICIENCY := 10.0
## Base break meter gained per point of damage dealt at Break Efficiency 10.
## A hit adds `dealt × BREAK_GAIN_PER_DAMAGE × (break_efficiency / 10)`.
const BREAK_GAIN_PER_DAMAGE := 1.0
## Defense uses hyperbolic scaling:  incoming = atk × (C / (C + DEF)).
## The shared constant C lives in scripts/enemy_stats.gd (EnemyStats.DEFENSE_C,
## default 100) and applies to both the hunter and every enemy.

## Soul level (starts at 1 and rises with each Vigil Flame level-up).
@export var level := 1
@export var base_atk := REFERENCE_ATK
@export var bonus_atk := 0.0
## Field-only bonus ATK (memento passives / overworld effects), separate from
## the STR attribute pool and added to the ATK total only while on the field.
@export var overworld_bonus_atk := 0.0
@export var base_hp := 100.0
@export var bonus_hp := 0.0
## Resource base values saved before any equipped memento's bonus is folded into
## base_atk / base_hp, so switching or removing a memento never drifts.
var _resource_base_atk := -1.0
var _resource_base_hp := -1.0
@export var base_def := 0.0
@export var bonus_def := 0.0
@export var base_crit_rate := BASE_CRIT_RATE
@export var bonus_crit_rate := 0.0
@export var crit_dmg := BASE_CRIT_DMG
@export var base_break_efficiency := BASE_BREAK_EFFICIENCY
@export var bonus_break_efficiency := 0.0

## Total ATK = base + attribute bonus + overworld bonus.
var atk: float:
	get:
		return base_atk + bonus_atk + overworld_bonus_atk

## Total HP = base + bonus (maximum vitality).
var hp: float:
	get:
		return base_hp + bonus_hp

## Total DEF = base + bonus.
var def: float:
	get:
		return base_def + bonus_def

## CRIT Rate as a 0..1 chance (base + Erosion bonus).
var crit_rate: float:
	get:
		return clampf(base_crit_rate + bonus_crit_rate, 0.0, 1.0)

## Break Efficiency = base + Erosion bonus (starts at 10).
var break_efficiency: float:
	get:
		return maxf(base_break_efficiency + bonus_break_efficiency, 0.0)


## Loads a fresh, mutable copy of the editable base stats resource at
## RESOURCE_PATH. Falls back to the script defaults if the file is missing or
## invalid. Callers own the copy, so changing level / attributes never writes
## back into the shared cached resource.
static func load_base() -> PlayerStats:
	var res := ResourceLoader.load(RESOURCE_PATH) as PlayerStats
	if res == null:
		return PlayerStats.new()
	var copy := res.duplicate(true) as PlayerStats
	if copy == null:
		return PlayerStats.new()
	copy._capture_resource_base()
	return copy


func _capture_resource_base() -> void:
	if _resource_base_atk < 0.0:
		_resource_base_atk = base_atk
		_resource_base_hp = base_hp


## Applies an equipped memento's flat bonuses to the hunter's base ATK and base
## HP on top of the editable resource values, preserving any D&D attribute
## bonuses in the separate bonus pools.
func set_memento_bonus(atk_bonus: float, hp_bonus: float) -> void:
	_capture_resource_base()
	base_atk = _resource_base_atk + maxf(0.0, atk_bonus)
	base_hp = _resource_base_hp + maxf(0.0, hp_bonus)


## Sets the field-only Overworld Bonus ATK (e.g. memento passives / overworld
## effects). It stacks on top of base ATK and the STR attribute bonus without
## touching either permanent pool.
func set_overworld_bonus_atk(value: float) -> void:
	overworld_bonus_atk = maxf(0.0, value)


## Recomputes the bonus pools from the hunter's D&D attributes
## (`str`, `erosion`, `con`). Missing scores fall back to ATTR_BASELINE.
func apply_attributes(attrs: Dictionary) -> void:
	var str_score := int(attrs.get("str", ATTR_BASELINE))
	var erosion_score := int(attrs.get("erosion", ATTR_BASELINE))
	var con_score := int(attrs.get("con", ATTR_BASELINE))
	bonus_atk = float(str_score - ATTR_BASELINE) * ATK_PER_STR
	bonus_hp = float(con_score - ATTR_BASELINE) * HP_PER_CON
	bonus_def = float(con_score - ATTR_BASELINE) * DEF_PER_CON
	bonus_crit_rate = float(erosion_score - ATTR_BASELINE) * CRIT_RATE_PER_EROSION
	bonus_break_efficiency = float(erosion_score - ATTR_BASELINE) * BREAK_EFFICIENCY_PER_EROSION


## Scales a base strike damage number by the given ATK relative to REFERENCE_ATK.
static func scale_strike_damage(base_damage: float, atk_value: float) -> float:
	return base_damage * (atk_value / REFERENCE_ATK)


## Break meter added by a hit dealing `dealt` damage at `break_efficiency`.
static func break_gain(dealt: float, break_efficiency: float) -> float:
	var eff := maxf(break_efficiency, 0.0)
	return maxf(dealt, 0.0) * BREAK_GAIN_PER_DAMAGE * (eff / BASE_BREAK_EFFICIENCY)


## Incoming damage after hyperbolic DEF mitigation: atk × (C / (C + DEF)).
func mitigate(amount: float) -> float:
	return EnemyStats.mitigate(amount, def)
