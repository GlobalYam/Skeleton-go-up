class_name InventoryPanel
extends Control

@onready var player: Player = get_tree().get_first_node_in_group("player")

var inventory: InventoryManager
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if player and not player.is_node_ready():
		await player.ready
	inventory = player.inventory_manager
	inventory.stats_changed.connect(refresh)
	inventory.inventory_rejected.connect(_on_rejected)

func refresh():
	pass

func _on_rejected(reason: String) -> void:
	DebugUI.print(reason)
