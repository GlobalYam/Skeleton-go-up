class_name RoomData
extends Resource

enum RoomType { 
	COMBAT, 
	TREASURE, 
	ELITE, 
	SHOP, 
	BOSS, 
	HUB,
	## Test rooms, such as the enemy gallery. Never picked for a run: only the debug room loader
	## (L in the debug menu) goes there
	DEBUG,
}

enum LootMode {
	PICKUPS,
	CHEST,
}



@export var room_name: String
@export var room_type: RoomType
@export var room_scene: PackedScene
@export var reward_icon: Texture2D
@export_group("Loot")
@export var loot_mode: LootMode = LootMode.PICKUPS
@export_range(1, 5, 1) var loot_choice_count: int = 3
@export var loot_table: Array[ItemData] = []
@export var loot_count: int = 1
@export_subgroup("Automatic Pool")
@export var loot_tags: Array[StringName] = []
@export var loot_tags_match_all: bool = true
@export var loot_exclude_ids: Array[String] = []
