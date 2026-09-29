class_name InventoryManager
extends Node

signal stats_changed

@export var max_inventory_slots: int = 20
var inventory: Array[ItemData] = []
