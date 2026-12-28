class_name EnemyStats
extends Resource
## Editable combat tuning for one enemy type. Every enemy instance reads these
## values from a `.tres` file under `res://resource/enemies/`:
##   - `max_hp`       vitality pool
##   - `attack`       primary / light attack damage before the hunter's DEF
##   - `heavy_attack` secondary / heavy attack damage before the hunter's DEF
##   - `def`          defense rating applied to hunter damage
##   - `break_threshold` break meter needed to stun and make the enemy vulnerable
##
## Defense uses hyperbolic scaling:  atk × (C / (C + DEF))
## Change `DEFENSE_C` below to retune the curve for every enemy and the hunter.
##
## Break: every hit fills a white meter under the enemy's HP bar. When it
## reaches `break_threshold` the enemy is stunned for `BREAK_STUN_TIME` seconds
## and marked vulnerable for `VULNERABLE_TIME` seconds, taking
## `VULNERABLE_DAMAGE_MULT` times damage. Break gain scales with the hunter's
## Break Efficiency (see scripts/player_stats.gd).

## Hyperbolic defense constant C (default 100).
const DEFENSE_C := 100.0
## Break stun length in seconds once the meter fills.
const BREAK_STUN_TIME := 1.0
## Vulnerable window in seconds after a break (overlaps the stun).
const VULNERABLE_TIME := 5.0
## Damage multiplier applied while an enemy is vulnerable.
const VULNERABLE_DAMAGE_MULT := 1.5

@export_category("Identity")
## Name shown on the boss HUD bar / death text.
@export var display_name := "GHOUL"
## Felled / boss banner text.
@export var felled := "GHOUL SLAIN"
## Bosses keep the top-centre HUD bar and cannot be drained.
@export var boss := false

@export_category("Vitality and Defense")
## Maximum health.
@export_range(1.0, 100000.0, 1.0) var max_hp := 112.0
## Defense rating used in atk × (C / (C + DEF)).
@export_range(0.0, 100000.0, 1.0) var def := 0.0
## Break meter threshold: hits fill the white break bar until it reaches this
## value, stunning the enemy for 1 s and making it vulnerable for 5 s.
@export_range(1.0, 100000.0, 1.0) var break_threshold := 100.0

@export_category("Attacks")
## Primary attack damage.
@export_range(0.0, 100000.0, 0.5) var attack := 20.0
## Secondary / heavy attack damage.
@export_range(0.0, 100000.0, 0.5) var heavy_attack := 26.0

@export_category("Reward and Spawn")
## Blood granted when a non-boss corpse is drained (or a boss is slain).
@export_range(0, 1000000, 1) var blood_reward := 120
## Uniform model scale multiplier used by spawned / placed instances.
@export_range(0.1, 10.0, 0.01) var scale := 1.0


## Hyperbolic defense: incoming damage after the target's DEF.
##   mitigated = atk × (C / (C + DEF))
static func mitigate(attack_power: float, defense: float) -> float:
	var c := maxf(DEFENSE_C, 0.0)
	var atk := maxf(attack_power, 0.0)
	var def_value := maxf(defense, 0.0)
	if c <= 0.0:
		return atk
	return atk * (c / (c + def_value))
