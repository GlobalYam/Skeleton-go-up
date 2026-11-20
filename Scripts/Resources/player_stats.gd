class_name PlayerStats
extends CharacterStats

## The player's base stats plus what the save keeps of the inventory. This is the save record
## (SaveGame.player_stats), so the property names here and in CharacterStats must not change

@export var cash: int = 0

@export var single_equipment_ids: Dictionary = {}
## Slot key ("CHEST", "HAND", ...) -> {"stats": {stat: value}, "seed": int}.
## Empty for items without rolls and for saves older than v8.
@export var item_rolls: Dictionary = {}
## Legacy hat collection from before Head became a normal single-item slot.
## New saves store the worn head item in single_equipment_ids["HEAD"].
@export var hat_ids: Array[String] = []
@export var equipped_hat_index: int = -1
## Legacy fields from the deleted inventory-ring experiment. Kept so old v7 saves
## still load; rings now use RingComponent and are saved in ring_levels/equipped_rings.
@export var ring_ids: Array[String] = []
@export var equipped_ring_indices: Array[int] = []
@export var recovery_pickup_ids: Array[String] = []

## Legacy v6 fields, read only by SaveMigration.
@export var inventory: Array[EquipmentData] = []
@export var equipped_ids: Array[String] = []
@export var storage_ids: Array[String] = []

## Ring id -> level for every ring owned, and the ring id (or "") in each of the five ring slots.
## Added 2026-11-16; older saves load with no rings. See docs/rings.md
@export var ring_levels: Dictionary[String, int] = {}
@export var equipped_rings: Array[String] = []

## Item ids of the weapons unlocked at the hub's weapon rack. Once unlocked a weapon can be taken
## from the rack at any time, like an owned ring. Added 2026-11-20; older saves load with none
## (a weapon already held then counts as unlocked). See docs/inventory.md
@export var unlocked_weapon_ids: Array[String] = []
