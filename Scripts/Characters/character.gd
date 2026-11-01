class_name Character
extends CharacterBody3D

## The base of the player, every enemy and every prop: one way to reach a character's parts.
## Holds typed references to its components and nothing else. See docs/character-plan.md

@onready var stats: StatsComponent = StatsComponent.find_on(self)
@onready var health: HealthComponent = HealthComponent.find_on(self)
@onready var state_machine: StateMachine = StateMachine.find_on(self)
