class_name PlayerStats
extends CharacterStats

## The player's base stats plus what the save keeps of the inventory. This is the save record
## (SaveGame.player_stats), so the property names here and in CharacterStats must not change

@export var cash: int = 0

@export var single_equipment_ids: Dictionary = {}
@export var hat_ids: Array[String] = []
@export var equipped_hat_index: int = -1
@export var ring_ids: Array[String] = []
@export var equipped_ring_indices: Array[int] = []
@export var recovery_pickup_ids: Array[String] = []

@export var inventory: Array[EquipmentData] = []
@export var equipped_ids: Array[String] = []
@export var storage_ids: Array[String] = []
