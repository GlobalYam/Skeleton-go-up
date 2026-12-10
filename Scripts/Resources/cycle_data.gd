class_name CycleData
extends ConditionData

## One of a boss's attack cycles (BossComponent): an ordinary condition the boss runs on itself, one
## after another, such as "Long-range targeted" (on_expire shoots) or "Sweep-attack" (on_tick
## swings). While it runs, the boss's ring timer shows its time left in ring_color. See
## docs/enemies.md

## The colour of the ring timer under the boss while this cycle runs
@export var ring_color := Color(1, 1, 1, 0.85)
## Whether the attacks this cycle makes (with match_cycle_color on) take ring_color's alpha too.
## Off, they are fully opaque in its colour
@export var attacks_use_ring_alpha := false

## The colour a cycle's attacks take: the cycle's ring_color when condition runs a CycleData,
## otherwise fallback. For effects with match_cycle_color, such as SweepAttackEffect
static func color_for(condition: Condition, fallback: Color) -> Color:
	var cycle := condition.data as CycleData if condition != null else null
	if cycle == null:
		return fallback
	return cycle.ring_color if cycle.attacks_use_ring_alpha else Color(cycle.ring_color, 1.0)
