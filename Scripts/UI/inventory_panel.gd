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
@onready var item_tooltip: ItemTooltip = %ItemTooltip
@onready var capacity_label: Label = %CapacityLabel

const SORT_CYCLE: Array[int] = [
	InventoryManager.SortMode.TYPE,
	InventoryManager.SortMode.NAME,
]

var inventory: InventoryManager
var _bag_slots: Array[SlotWidget] = []
var _gear_slots: Array[SlotWidget] = []
var _stat_labels: Dictionary = {}
var _hovered: SlotWidget = null 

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
	if inventory == null:
		return
	for widget in _bag_slots:
		widget.refresh(_at(widget.slot_index))
	for widget in _gear_slots:
		widget.refresh(inventory.equipment.get(widget.equip_slot))
	_refresh_capacity()
	_refresh_sheet()
	print(item_tooltip, _hovered, " - inventory_panel.gd:46")
	if _hovered != null and is_instance_valid(_hovered):
		_refresh_tooltip()
	else:
		_hovered = null
		item_tooltip.hide()

func _at(index: int) -> InventoryItem:
	print(inventory.storage[index], " - inventory_panel.gd:49")
	return inventory.storage[index] if index >= 0 and index < inventory.storage.size() else null

func _item_of(widget: SlotWidget) -> InventoryItem:
	if widget == null:
		return null
	if widget.source == SlotWidget.Source.EQUIPMENT:
		return inventory.equipment.get(widget.equip_slot) as InventoryItem
	return _at(widget.slot_index)

func _context_for(widget: SlotWidget, item: InventoryItem) -> Dictionary:
	var context: Dictionary = {}
	var worn: bool = widget.source == SlotWidget.Source.EQUIPMENT
	context["from_equipment"] = worn
	if item.is_equippable() and not worn:
		var target := _target_slot_for(item)
		context["target_slot"] = target
		context["delta"] = preview_delta(item, target)
	return context

func _refresh_tooltip() -> void:
	var item := _item_of(_hovered)
	if item == null:
		item_tooltip.hide()
		return
	item_tooltip.show_for(item, _context_for(_hovered, item))

func _refresh_capacity():
	var used: int = 0
	for slot in inventory.storage:
		if slot != null:
			used += 1
	if capacity_label != null:
		capacity_label.text = "%d : %d" % [used, inventory.max_storage_slots]

func _refresh_sheet() -> void:
	if _stat_labels.is_empty():
		_collect_stat_labels()
	var stats: StatsComponent = player.stats
	for key: StringName in CharacterStats.stat_names():
		var label: Label = _stat_labels.get(key, null)
		if label == null:
			continue
		var total: float = stats.total.get(key)
		var bonus: float = stats.get_bonus(key)
		var suffix := CharacterStats.format_key_value(key, bonus) if not is_zero_approx(bonus) else ""
		label.text = "%s: %s %s" % [CharacterStats.get_stat_label(key),
			CharacterStats.format_key_value(key, total), suffix]
		label.add_theme_color_override("font_color", Color("7ef29d") if not is_zero_approx(bonus) else Color("e8eaf0"))

func preview_delta(candidate: InventoryItem, target: EquipmentSlot.Type) -> Dictionary:
	if candidate == null or not candidate.is_equippable():
		return {}
	if target == EquipmentSlot.Type.NONE:
		return {}
	var current: InventoryItem = inventory.equipment.get(target) as InventoryItem
	if current == candidate:
		return {}
	
	# Everything the player holds now, minus the item that would come off, plus the candidate
	# A sheet of its own, so the player's stats are not touched
	var preview := CharacterStats.new()
	var held: Array[StatStrategy] = player.stats.get_stat_strategies(current)
	if not player.stats.has_source(candidate):
		held.append_array(StatsComponent.stat_strategies_in(candidate.data.strategies))
	StatsComponent.apply_strategies(preview, player.stats.base, held)
	
	var out: Dictionary = {}
	for key: StringName in CharacterStats.stat_names():
		var change: float = float(preview.get(key)) - float(player.stats.total.get(key))
		if not is_zero_approx(change):
			out[key] = change
	return out

func equipment_item(slot: EquipmentSlot.Type) -> InventoryItem:
	if inventory == null or inventory.equipment == null:
		return null
	return inventory.equipment.get(slot, null) as InventoryItem


func _on_rejected(reason: String) -> void:
	DebugUI.print(reason)

func _collect_slots():
	_bag_slots.clear()
	_gear_slots.clear()
	for widget in _slots_in(bag_grid):
		widget.container = inventory.storage
		widget.primary_pressed.connect(_on_slot_primary)
		widget.secondary_pressed.connect(_on_slot_secondary)
		widget.hovered.connect(_on_slot_hovered)
		widget.unhovered.connect(_on_slot_unhovered)
		widget.dropped_on.connect(_on_slot_dropped)
		_bag_slots.append(widget)
	for grid in [gear_grid_left, gear_grid_center, gear_grid_right]:
		for widget in _slots_in(grid):
			widget.container = inventory.equipment
			widget.primary_pressed.connect(_on_slot_primary)
			widget.hovered.connect(_on_slot_hovered)
			widget.unhovered.connect(_on_slot_unhovered)
			_gear_slots.append(widget)

func _slots_in(node: Node) -> Array[SlotWidget]:
	var result: Array[SlotWidget] = []
	for child in node.get_children():
		var widget := child as SlotWidget
		if widget != null:
			result.append(widget)
	return result

static func _stat_entry_name(key: StringName) -> String:
	var camel := ""
	for part in String(key).split("_"):
		camel += part.capitalize()
	return camel

func _collect_stat_labels() -> void:
	_stat_labels.clear()
	for key: StringName in CharacterStats.stat_names():
		var entry := stat_grid.get_node_or_null(_stat_entry_name(key))
		if entry == null:
			continue
		var caption := entry.get_node_or_null("Caption") as Label
		if caption != null:
			_stat_labels[key] = caption



func _on_slot_primary(widget: SlotWidget) -> void:
	if widget == null:
		return
	if widget.source == SlotWidget.Source.EQUIPMENT:
		inventory.unequip_slot(widget.equip_slot)
		refresh()
		return
	
	var item := _at(widget.slot_index)
	if item == null or not item.is_equippable():
		return
	inventory.equip_item(item, _target_slot_for(item))
	refresh()

func _on_slot_secondary(widget: SlotWidget) -> void:
	var item := _item_of(widget)
	if item == null:
		return
	if player.has_method("drop_item"):
		player.drop_item(item)
	refresh()

func _on_slot_hovered(widget: SlotWidget) -> void:
	if widget == null:
		return
	_hovered = widget
	_refresh_tooltip()

func _on_slot_unhovered(widget: SlotWidget) -> void:
	if widget == null or widget != _hovered:
		return
	_hovered = null
	item_tooltip.hide()

func _on_slot_dropped(widget: SlotWidget, payload: Variant) -> void:
	if widget == null or not (payload is Dictionary) or not payload.has("source"):
		return
	var source: SlotWidget = payload["source"]
	var item: InventoryItem = payload.get("item", null)
	if source == null or source == widget or item == null:
		return
	if widget.source == SlotWidget.Source.EQUIPMENT:
		inventory.equip_item(item, widget.equip_slot)
	elif widget.source == SlotWidget.Source.STORAGE and source.source == SlotWidget.Source.STORAGE:
		inventory.exchange(inventory.storage, source.slot_index, widget.slot_index)
	refresh()


func _target_slot_for(item: InventoryItem) -> EquipmentSlot.Type:
	var slot: EquipmentSlot.Type = item.get_slot_type()
	if slot != EquipmentSlot.Type.RING_1:
		return slot
	if inventory.equipment.get(EquipmentSlot.Type.RING_1) == null:
		return EquipmentSlot.Type.RING_1
	if inventory.equipment.get(EquipmentSlot.Type.RING_2) == null:
		return EquipmentSlot.Type.RING_2
	return EquipmentSlot.Type.RING_1
