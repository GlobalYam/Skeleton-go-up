class_name Character
extends CharacterBody3D

## The base of the player and every enemy: one way to reach a character's parts.
## Holds typed references to its components and nothing else. Props do not use it, they
## carry the components they need. See docs/character-plan.md

@onready var stats: StatsComponent = StatsComponent.find_on(self)
@onready var health: HealthComponent = HealthComponent.find_on(self)
@onready var state_machine: StateMachine = StateMachine.find_on(self)
