class_name ItemData
extends Resource

@export var id: String = "" #Unique ID for saving
@export var item_name: String = ""
## Vanity/flavor text shown below the item's effects
@export_multiline var description: String = ""
## What the item does, written separately from its vanity text
@export_multiline var effects: String = ""
@export var model: PackedScene
@export var icon: Texture2D
# Placeholder: stacking stands in until items carry effects, see docs/stats-plan.md
@export var is_stackable: bool = false
@export var max_stack_size: int = 1
## What the item does while worn, see Strategy and docs/stats-plan.md
@export var strategies: Array[Strategy] = []

@export_group("Loot Pool")
@export var loot_tags: Array[StringName] = []
@export_range(0.0, 100.0, 0.1) var loot_weight: float  = 1.0

@export_group("Enemies")
## Wild-card lil guys may wear or hold this. Off for items that break on an enemy (the Fedora turns
## its attacks around) or that would make it look like another enemy (wizard hats, knight helmets)
@export var enemy_allowed := true

@export_group("Random Stats")
@export var stat_rolls: Array[StatRollRange] = []
@export var quality_names: Array[String] = []

func get_loot_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if id.is_empty():
		warnings.append("id is empty")
	if loot_weight < 0.0:
		warnings.append("loot_weight is negative")
	var seen: Dictionary = {}
	for range_res in stat_rolls:
		if range_res == null:
			warnings.append("stat_rolls contains null")
			continue
		if String(range_res.stat).is_empty():
			warnings.append("stat_rolls has an empty stat name")
		elif not CharacterStats.stat_names().has(range_res.stat):
			warnings.append("stat_rolls uses unknown stat '%s'" % range_res.stat)
		if seen.has(range_res.stat):
			warnings.append("stat_rolls has more than one range for %s" % range_res.stat)
		seen[range_res.stat] = true
		if range_res.step <= 0.0:
			warnings.append("step for %s is <= 0" % range_res.stat)
	return warnings
