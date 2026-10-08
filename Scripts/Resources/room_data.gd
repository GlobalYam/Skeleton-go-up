class_name RoomData
extends Resource

enum RoomType { COMBAT, TREASURE, ELITE, SHOP, BOSS, HUB}

@export var room_name: String
@export var room_type: RoomType
@export var room_scene: PackedScene
@export var reward_icon: Texture2D
@export var loot_table: Array[ItemData] = []
@export var loot_count: int = 1
