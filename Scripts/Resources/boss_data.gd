class_name BossData
extends Resource

## What makes an enemy a boss when its room spawns it as one (Enemy.boss_variant, BaseRoom): it
## grows, wears a dark aura and runs its attack cycles one after another, shown on a ring timer
## under it. Used by BossComponent. See docs/enemies.md

## Multiplies the enemy's body_size
@export var size_multiplier := 1.5
## The cycles run in this order, then from the first again, until the boss dies
@export var cycles: Array[CycleData] = []
## Seconds after spawning before the first cycle starts
@export var start_delay := 1.5

@export_group("Aura")
## A ParticleEmitter scene that follows the boss for as long as it lives. Empty: no aura
@export var aura: PackedScene = preload("res://Scenes/Dynamics/dark_smoke.tscn")
## The aura's colour (its particles are tinted with it)
@export var aura_tint := Color(0.08, 0.02, 0.12, 1.0)
## Radius the aura emits from, before size_multiplier
@export var aura_radius := 1.5

@export_group("Ring")
## Radius of the ring timer on the floor, in metres before size_multiplier
@export var ring_radius := 2.0
## Inner and outer edge of the ring's band, as shares of its radius
@export_range(0.0, 1.0) var ring_inner := 0.86
@export_range(0.0, 1.0) var ring_outer := 0.96
