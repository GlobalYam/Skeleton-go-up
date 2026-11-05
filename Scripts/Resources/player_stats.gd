class_name PlayerStats
extends CharacterStats

## The player's base stats plus what the save keeps of the inventory. This is the save record
## (SaveGame.player_stats), so the property names here and in CharacterStats must not change

@export var cash: int = 0

@export var inventory: Array[EquipmentData] = []
@export var equipped_ids: Array[String] = []
@export var storage_ids: Array[String] = []
