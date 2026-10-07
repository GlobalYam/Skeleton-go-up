class_name InventoryPanel
extends Control

@onready var player: Player = get_tree().get_first_node_in_group("player")
@onready var gear_grid_left: GridContainer = %GearGridLeft
@onready var gear_grid_center: GridContainer = %GearGridCenter
@onready var gear_grid_right: GridContainer = %GearGridRight
@onready var panel: PanelContainer = %Panel
@onready var bag_grid: GridContainer = %BagGrid
@onready var stat_grid: GridContainer = %StatGrid
@onready var loadout: Label = %Loadout
@onready var tooltip: Control = %Tooltip


var inventory: InventoryManager
var _bag_slots: Array[SlotWidget] = []
var _gear_slots: Array[SlotWidget] = []



# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if player and not player.is_node_ready():
		await player.ready
	inventory = player.inventory_manager
	inventory.stats_changed.connect(refresh)
	inventory.inventory_rejected.connect(_on_rejected)
	_collect_slots()
	refresh()

func refresh():
	pass

func _on_rejected(reason: String) -> void:
	DebugUI.print(reason)

func _collect_slots():
	_bag_slots.clear()
	_gear_slots.clear()
	for child: Node in bag_grid.get_children():
		var widget := child as SlotWidget
		if widget == null:
			continue
		widget.container = inventory.storage
		widget.primary_pressed.connect(_on_slot_primary)
		widget.secondary_pressed.connect(_on_slot_secondary)
		widget.hovered.connect(_on_slot_hovered)
		widget.unhovered.connect(_on_slot_unhovered)
		widget.dropped_on.connect(_on_slot_dropped)
		_bag_slots.append(widget)
	for child: Node in gear_grid_left.get_children():
		var widget := child as SlotWidget
		if widget == null:
			continue
		#Error at (55, 28): Value of type "Dictionary[EquipmentSlot.Type, InventoryItem]" cannot be assigned to a variable of type "Array".
		#widget.container = inventory.equipment
		widget.primary_pressed.connect(_on_slot_primary)
		widget.hovered.connect(_on_slot_hovered)
		widget.unhovered.connect(_on_slot_unhovered)
		_gear_slots.append(widget)
	
	
	
func _on_slot_primary():
	pass

func _on_slot_secondary():
	pass

func _on_slot_hovered():
	pass

func _on_slot_unhovered():
	pass

func _on_slot_dropped():
	pass
