class_name PlayerStats
extends Resource
## The hunter's combat resource: soul level plus base and bonus pools for ATK,
## HP and DEF, CRIT Rate and CRIT DMG. The three totals are always base + bonus:
##   ATK = base_atk + bonus_atk
##   HP  = base_hp  + bonus_hp   (the hunter's maximum vitality)
##   DEF = base_def + bonus_def
## Bonus pools are fed by the hunter's three D&D attributes: STR raises ATK,
## CON raises HP and DEF, and DEX raises CRIT Rate. CRIT DMG is carried here
## as the multiplier applied to a critical strike.
##
## The five-hit sword chain scales its base damage values by ATK / REFERENCE_ATK,
## so at the starting ATK (100) every strike deals exactly its tuned damage.

## ATK the attack table's base damage numbers (14 / 17 / 21 / 26 / 34) are
## calibrated against.
const REFERENCE_ATK := 100.0

const ATTR_BASELINE := 10
## Bonus granted per attribute point above ATTR_BASELINE.
## STR grants +1 ATK, CON grants +5 HP (and +1 DEF), DEX grants +0.5% CRIT Rate.
const ATK_PER_STR := 1.0
const HP_PER_CON := 5.0
const DEF_PER_CON := 1.0
const CRIT_RATE_PER_DEX := 0.005
const BASE_CRIT_RATE := 0.05
const BASE_CRIT_DMG := 1.5
## Defense uses hyperbolic scaling:  incoming = atk × (C / (C + DEF)).
## The shared constant C lives in scripts/enemy_stats.gd (EnemyStats.DEFENSE_C,
## default 100) and applies to both the hunter and every enemy.

## Soul level (starts at 1 and rises with each Vigil Flame level-up).
@export var level := 1
@export var base_atk := REFERENCE_ATK
@export var bonus_atk := 0.0
@export var base_hp := 100.0
@export var bonus_hp := 0.0
@export var base_def := 0.0
@export var bonus_def := 0.0
@export var base_crit_rate := BASE_CRIT_RATE
@export var bonus_crit_rate := 0.0
@export var crit_dmg := BASE_CRIT_DMG

## Total ATK = base + bonus.
var atk: float:
	get:
		return base_atk + bonus_atk

## Total HP = base + bonus (maximum vitality).
var hp: float:
	get:
		return base_hp + bonus_hp

## Total DEF = base + bonus.
var def: float:
	get:
		return base_def + bonus_def

## CRIT Rate as a 0..1 chance (base + DEX bonus).
var crit_rate: float:
	get:
		return clampf(base_crit_rate + bonus_crit_rate, 0.0, 1.0)


## Recomputes the bonus pools from the hunter's D&D attributes
## (`str`, `dex`, `con`). Missing scores fall back to ATTR_BASELINE.
func apply_attributes(attrs: Dictionary) -> void:
	var str_score := int(attrs.get("str", ATTR_BASELINE))
	var dex_score := int(attrs.get("dex", ATTR_BASELINE))
	var con_score := int(attrs.get("con", ATTR_BASELINE))
	bonus_atk = float(str_score - ATTR_BASELINE) * ATK_PER_STR
	bonus_hp = float(con_score - ATTR_BASELINE) * HP_PER_CON
	bonus_def = float(con_score - ATTR_BASELINE) * DEF_PER_CON
	bonus_crit_rate = float(dex_score - ATTR_BASELINE) * CRIT_RATE_PER_DEX


## Scales a base strike damage number by the given ATK relative to REFERENCE_ATK.
static func scale_strike_damage(base_damage: float, atk_value: float) -> float:
	return base_damage * (atk_value / REFERENCE_ATK)


## Incoming damage after hyperbolic DEF mitigation: atk × (C / (C + DEF)).
func mitigate(amount: float) -> float:
	return EnemyStats.mitigate(amount, def)
