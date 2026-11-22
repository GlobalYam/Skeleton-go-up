class_name RewardCard
extends Control

signal focused(index: int)
signal unfocused(index: int)
signal selected(index: int)

const TARGET_MODEL_SIZE := 0.9

var card_index: int = -1
var item: InventoryItem

@onready var button: Button = %Button
@onready var hover_highlight: ColorRect = %HoverHighlight
@onready var sub_viewport: SubViewport = %SubViewport
@onready var pivot: Node3D = %Pivot
@onready var item_name: Label = %ItemName
@onready var item_effect: RichTextLabel = %ItemEffect
@onready var flavor_text: RichTextLabel = %FlavorText
@onready var equipped_name: Label = %EquippedName
@onready var equipped_effect: RichTextLabel = %EquippedEffect
@onready var rarity_stars: TextureRect = %RarityStars


func _ready() -> void:
	set_focused(false)
	clear()

func setup(new_item: InventoryItem, index: int) -> void:
	item = new_item
	card_index = index
	visible = true
	button.disabled = false
	hover_highlight.visible = false
	
	if item == null or item.data == null:
		clear()
		return
	
	item_name.text = item.data.item_name
	item_effect.text = _stats_text(item)
	flavor_text.text = item.data.description
	_set_equipped_box(item)
	if rarity_stars != null:
		rarity_stars.visible = false
	_set_model(item)

func clear():
	item = null
	visible = false
	button.disabled = true
	hover_highlight.visible = false
	item_name.text = ""
	item_effect.text = ""
	flavor_text.text = ""
	equipped_name.text = ""
	equipped_effect.text = ""
	_clear_pivot()

func set_focused(value: bool) -> void:
	hover_highlight.visible = value

func grab_focus_button() -> void:
	button.grab_focus()

func _on_button_pressed() -> void:
	selected.emit(card_index)

func _on_focused() -> void:
	focused.emit(card_index)

func _on_unfocused() -> void:
	unfocused.emit(card_index)

func _stats_text(source: InventoryItem) -> String:
	var lines: PackedStringArray = []
	var effective := source.get_effective_stats()
	for key: StringName in CharacterStats.stat_names():
		var amount := float(effective.get(key, 0.0))
		if is_zero_approx(amount):
			continue
		lines.append("%s %s" % [CharacterStats.get_stat_label(key), CharacterStats.format_key_value(key, amount)])
	
	return "\n".join(lines) if not lines.is_empty() else "No Stat Bonuses."

func _set_equipped_box(candidate: InventoryItem) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or player.inventory_manager == null:
		equipped_name.text = "Equipped: -"
		equipped_effect.text = "No player inventory"
		return
	
	var inventory := player.inventory_manager
	var slot := inventory.resolve_target_slot(candidate)
	if slot == EquipmentSlot.Type.NONE:
		equipped_name.text = "Equipped: -"
		equipped_effect.text = "This item cannot be equipped"
		return
	
	var equipped := inventory.get_equipped_item(slot)
	if equipped == null:
		equipped_name.text = "Equipped: Empty %s slot" % EquipmentSlot.SLOT_NAMES[int(slot)]
	else:
		equipped_name.text = "Equipped: %s" % equipped.data.item_name
	
	equipped_effect.text = _equipped_diff_text(candidate, equipped, slot, player)

func _equipped_diff_text(candidate: InventoryItem, equipped: InventoryItem, slot: EquipmentSlot.Type, player: Player) -> String:
	var candidate_stats := candidate.get_effective_stats()
	var equipped_stats := equipped.get_effective_stats() if equipped != null else {}
	var delta := player.inventory_manager.preview_delta(candidate, slot, player.stats)
	var lines: PackedStringArray = []
	for key: StringName in CharacterStats.stat_names():
		var candidate_value := float(candidate_stats.get(key, 0.0))
		var equipped_value := float(equipped_stats.get(key, 0.0))
		
		var change := candidate_value - equipped_value
		if not delta.is_empty():
			change = float(delta.get(key, 0.0))
		
		if is_zero_approx(candidate_value) and is_zero_approx(equipped_value) and is_zero_approx(change):
			continue
		
		lines.append("%s %s -> %s (%s)" % [
			CharacterStats.get_stat_label(key),
			_number(key, equipped_value),
			_number(key, candidate_value),
			_delta_text(key, change),
		])
	
	
	return "\n".join(lines) if not lines.is_empty() else "No stat changes."

func _number(key: StringName, value: float) -> String:
	if is_zero_approx(value):
		return "0"
	return CharacterStats.format_key_value(key, value)

func _delta_text(key: StringName, value: float) -> String:
	if is_zero_approx(value):
		return "0"
	var text := CharacterStats.format_key_value(key, value)
	if value > 0.0:
		return "[color=#00ff00]%s[/color]" % text
	return "[color=#ff0000]%s[/color]" % text


func _set_model(source: InventoryItem) -> void:
	_clear_pivot()
	var model := _make_model(source)
	if model == null:
		return
	pivot.add_child(model)
	model.position = Vector3.ZERO
	_fit_model(model)

func _make_model(source: InventoryItem) -> Node3D:
	if source.data.model != null:
		var model := source.data.model.instantiate() as Node3D
		if model != null:
			for node in model.find_children("*", "CollisionObject3D", true, false):
				if node.get_parent() != null:
					node.get_parent().remove_child(node)
				node.queue_free()
			return model
	if source.data.icon != null:
		var sprite := Sprite3D.new()
		sprite.texture = source.data.icon
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.pixel_size = 0.01
		return sprite
	
	return null

func _fit_model(model: Node3D) -> void:
	var bounds := _model_aabb(model)
	if bounds.size.length_squared() <= 0.0:
		return
	model.position -= bounds.get_center()
	var largest := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	if largest > 0.0:
		model.scale *= TARGET_MODEL_SIZE / largest

func _model_aabb(model: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	var to_model := model.global_transform.affine_inverse()
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var box: AABB = to_model * (mesh.global_transform * mesh.get_aabb())
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds

func _clear_pivot() -> void:
	for child in pivot.get_children():
		pivot.remove_child(child)
		child.queue_free()
