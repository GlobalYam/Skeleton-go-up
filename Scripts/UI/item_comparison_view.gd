class_name ItemComparisonView
extends Control

@onready var new_header: Label = %NewHeader
@onready var new_tooltip: ItemTooltip = %NewTooltip
@onready var equipped_header: Label = %EquippedHeader
@onready var equipped_tooltip: ItemTooltip = %EquippedTooltip
@onready var equipped_empty: Label = %EquippedEmpty

@onready var columns: Control = $HBox

var player: Player
var inventory: InventoryManager


## The root is a plain Control with the columns anchored inside it, so a container holding this
## view (the pickup prompt) only made room for custom_minimum_size and the tooltips ran out of
## it. This reports the columns' real height instead
func _get_minimum_size() -> Vector2:
	if columns == null:
		return Vector2.ZERO
	return Vector2(0.0, columns.offset_top + columns.get_combined_minimum_size().y)


func _ready() -> void:
	columns.minimum_size_changed.connect(update_minimum_size)
	player = get_tree().get_first_node_in_group("player") as Player
	if player != null and not player.is_node_ready():
		await player.ready
	if player != null:
		inventory = player.inventory_manager
	clear()


func show_preview(
	candidate: InventoryItem,
	target_slot: EquipmentSlot.Type = EquipmentSlot.Type.NONE
) -> void:
	_ensure_refs()
	if candidate == null or player == null or inventory == null:
		clear()
		return

	if target_slot == EquipmentSlot.Type.NONE:
		target_slot = inventory.resolve_target_slot(candidate)
	if target_slot == EquipmentSlot.Type.NONE:
		clear()
		return

	# A hat is added on top of the worn ones, so there is nothing to compare it with
	var adds_hat := target_slot == EquipmentSlot.Type.HEAD
	var equipped := null if adds_hat else inventory.get_equipped_item(target_slot)
	var is_merge := equipped != null \
		and equipped.can_stack_with(candidate) \
		and equipped.quantity + candidate.quantity \
			<= equipped.data.max_stack_size

	new_header.text = "MERGE" if is_merge else "NEW"
	equipped_header.text = "EQUIPPED"

	new_tooltip.show_for(candidate, {
		"delta": inventory.preview_delta(candidate, target_slot, player.stats),
		"compact": true,
		"follow_cursor": false,
		"show_hints": false,
		"from_equipment": false,
	})

	if equipped != null:
		equipped_tooltip.show_for(equipped, {
			"compact": true,
			"follow_cursor": false,
			"show_hints": false,
			"from_equipment": true,
		})
		equipped_empty.hide()
	else:
		equipped_tooltip.hide()
		equipped_empty.text = _added_hat_text(inventory) if adds_hat else "Empty %s slot" \
			% EquipmentSlot.SLOT_NAMES[int(target_slot)]
		equipped_empty.show()


func clear() -> void:
	if new_tooltip != null:
		new_tooltip.hide()
	if equipped_tooltip != null:
		equipped_tooltip.hide()
	if equipped_empty != null:
		equipped_empty.show()


func _ensure_refs() -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Player
	if player != null and inventory == null:
		inventory = player.inventory_manager

## What the right side says for a hat: it goes on top of the hats worn
static func _added_hat_text(inventory: InventoryManager) -> String:
	var worn := inventory.hats.size()
	if worn == 0:
		return "No hat worn"
	return "Goes on top of %d hat%s" % [worn, "" if worn == 1 else "s"]
