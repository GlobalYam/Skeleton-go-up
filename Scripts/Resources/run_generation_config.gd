class_name RunGenerationConfig
extends Resource

@export_category("Floor Layout")
## The boss is room N. Also the number of room slots in a floor.
## Minimum 2: room 1 is always the run's first room.
@export_range(2, 100, 1) var rooms_per_floor: int = 10

## How many depths an elite room skips ahead: from depth 2, the elite door leads to depth 5.
## A combat room is always +1. If the skip would reach the boss, the boss is offered instead
@export_range(1, 10, 1) var elite_skip: int = 3

## Unused since 2026-11-20: treasure only comes after the boss now. Kept so old values stay in the .tres
## 0 disables periodic treasure rooms. 5 means depths 5, 10, 15, ...
@export_range(0, 100, 1) var treasure_every_n_rooms: int = 5

## Optional exact room numbers. If non-empty, overrides the modulo interval.
@export var treasure_depths: Array[int] = []

## How many treasure rooms to place back-to-back at each treasure trigger.
@export_range(1, 10, 1) var treasure_rooms_per_trigger: int = 1

## How many treasure rooms to place back-to-back after the boss.
@export_range(1, 10, 1) var post_boss_treasure_rooms: int = 1

## Chance for an extra random treasure room in a normal slot.
## Set to 0.0 if the cadence must be exact.
@export var random_treasure_chance: int = 0

@export_category("Room Sizes")
## A combat or elite door picks its room by size only, from every combat and elite room: the
## enemy count the room will get (RunManager.enemy_count_for) chooses the size. Up to this many
## enemies: a small room
@export_range(0, 100, 1) var small_room_max_enemies: int = 12
## Up to this many: a medium room. More: a large room
@export_range(0, 100, 1) var medium_room_max_enemies: int = 26

@export_category("Enemy Count")
## Enemy counts stop growing after this floor: later floors count as this one for how many enemies
## a room gets (RunManager.regular_enemy_count, elite_enemy_count). Enemy scaling keeps growing. 0: no cap
@export_range(0, 1000, 1) var enemy_count_max_floor: int = 20

@export_category("Room Overrides")
## Optional: force a specific boss resource instead of a random BOSS room.
@export var boss_room_override: RoomData

## Optional: a special treasure room for the post-boss slot.
@export var post_boss_treasure_override: RoomData

@export_category("Room Chances")
## Unused since 2026-11-20: every room offers one combat and one elite door now

@export var combat_room_chance: int = 75

@export var elite_room_chance: int = 25
