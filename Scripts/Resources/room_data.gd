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

## Room sizes read so far, by scene path
static var _sizes: Dictionary[String, int] = {}

## The size set on the room scene's root (BaseRoom.room_size) as a number: 0 small, 1 medium,
## 2 large, in BaseRoom.RoomSize's order. Read from the scene without making it, once per scene.
## A room that never set it is medium, the script's default. BaseRoom is not named here: it uses
## this script, and the loop of script references would stop them compiling
func get_room_size() -> int:
	if room_scene == null:
		return 1
	var path := room_scene.resource_path
	if not _sizes.has(path):
		var size := 1
		var state := room_scene.get_state()
		for i in state.get_node_property_count(0):
			if state.get_node_property_name(0, i) == &"room_size":
				size = int(state.get_node_property_value(0, i))
		_sizes[path] = size
	return _sizes[path]
