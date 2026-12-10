class_name RewardCard
extends Control

signal focused(index: int)
signal unfocused(index: int)
signal selected(index: int)

## How fast the item model turns
const SPIN_SPEED_DEGREES := 45.0

var card_index: int = -1
var item: InventoryItem

@onready var button: Button = %Button
@onready var hover_highlight: ColorRect = %HoverHighlight
@onready var border: NinePatchRect = $Border
@onready var description_background: ColorRect = $VBoxContainer/DescriptionBox/ColorRect
@onready var sub_viewport: SubViewport = %SubViewport
@onready var pivot: Node3D = %Pivot
@onready var large_pivot: Node3D = %LargePivot
@onready var item_name: Label = %ItemName
@onready var item_effect: RichTextLabel = %ItemEffect
@onready var flavor_text: RichTextLabel = %FlavorText
@onready var equipped_name: Label = %EquippedName
@onready var equipped_effect: RichTextLabel = %EquippedEffect
@onready var action_row: Control = %ActionRow
@onready var action_label: Label = %ActionLabel
@onready var rarity_stars: TextureRect = %RarityStars


func _ready() -> void:
	set_focused(false)
	clear()
	# Condition names in the effects show their definitions on hover
	ConditionHover.attach(item_effect)
	_route_mouse()

## The full-card Button sits on top, so it would take the mouse from the effects text and its
## condition hover. The Button keeps keyboard and controller focus but ignores the mouse; the card
## itself takes hover and clicks instead, and the effects label passes the mouse up to it
func _route_mouse() -> void:
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_filter = Control.MOUSE_FILTER_STOP
	for node in find_children("*", "Control", true, false):
		if node == item_effect:
			continue
		# The label's parents pass the mouse on up to the card; everything else ignores it
		(node as Control).mouse_filter = Control.MOUSE_FILTER_PASS \
				if node.is_ancestor_of(item_effect) else Control.MOUSE_FILTER_IGNORE
	mouse_entered.connect(_on_focused)
	mouse_exited.connect(_on_unfocused)

func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed \
			and not button.disabled:
		accept_event()
		_on_button_pressed()

func setup(new_item: InventoryItem, index: int) -> void:
	item = new_item
	card_index = index
	visible = true
	button.disabled = false
	hover_highlight.visible = false
	set_action("")
	
	if item == null or item.data == null:
		clear()
		return
	
	item_name.text = item.data.item_name
	item_effect.text = _effects_text(item)
	flavor_text.text = item.data.description
	_set_equipped_box(item)
	if rarity_stars != null:
		rarity_stars.visible = false
	_set_model(item)

## The extra line at the bottom of a card for the caller's action, such as "EQUIP" or
## "UNLOCK: 25 CASH". Chest cards leave it empty and it stays hidden. tint colors the text, so a
## weapon the player cannot afford can be drawn in red
func set_action(text: String, tint: Color = Color(0.12, 0.12, 0.12, 1)) -> void:
	action_label.text = text
	action_label.add_theme_color_override("font_color", tint)
	action_row.visible = not text.is_empty()

## The chest cards are light with dark text. The weapon rack sits on a dark panel, so its cards
## use a dark border and panel with light text instead.
func set_light_text(enabled: bool) -> void:
	var text := Color(0.95, 0.94, 0.9, 1) if enabled else Color(0.1584723, 0.15847233, 0.1584723, 1)
	if enabled:
		item_name.add_theme_color_override("font_color", text)
	else:
		item_name.remove_theme_color_override("font_color")
	item_name.modulate = Color.WHITE if enabled else Color(0.12225223, 0.12225223, 0.12225223, 1)
	for label in [item_effect, equipped_effect, flavor_text]:
		(label as RichTextLabel).add_theme_color_override("default_color", text)
	equipped_name.add_theme_color_override("font_color", text)
	border.modulate = Color(0.38, 0.38, 0.38, 1) if enabled else Color.WHITE
	description_background.color = Color(0.11, 0.12, 0.15, 1) if enabled \
		else Color(0.6156863, 0.6156863, 0.6156863, 1)
	action_row.color = Color(0.2, 0.21, 0.24, 1) if enabled \
		else Color(0.6156863, 0.6156863, 0.6156863, 1)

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
	set_action("")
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

## The item's written effects, followed by its stat bonuses
func _effects_text(source: InventoryItem) -> String:
	var parts: PackedStringArray = []
	if not source.data.effects.is_empty():
		parts.append(ConditionText.with_links(source.data.effects))
	var stats := _stats_text(source)
	if stats != "No Stat Bonuses.":
		parts.append(stats)
	return "\n".join(parts) if not parts.is_empty() else "No Stat Bonuses."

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
	
	# A hat goes on top of the worn ones and replaces nothing
	var adds_hat := slot == EquipmentSlot.Type.HEAD
	var equipped := null if adds_hat else inventory.get_equipped_item(slot)
	if adds_hat:
		equipped_name.text = ItemComparisonView._added_hat_text(inventory)
	elif equipped == null:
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


## The item's model, centred on the pivot and turning slowly, framed like the UI icons
## (ItemRender's 3/4 camera). Items without a model show their icon as a sprite
func _set_model(source: InventoryItem) -> void:
	_clear_pivot()
	var camera := sub_viewport.get_camera_3d()
	var radius := 0.0
	if source.data.model != null:
		radius = ItemRender.add_display_model(source.data.model, pivot)
	elif source.data.icon != null:
		var sprite := Sprite3D.new()
		sprite.texture = source.data.icon
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.pixel_size = 0.01
		pivot.add_child(sprite)
		radius = sprite.get_aabb().size.length() * 0.5
	if camera != null and radius > 0.0:
		ItemRender.frame(camera, radius, pivot.position)

func _process(delta: float) -> void:
	if is_visible_in_tree():
		pivot.rotate_y(deg_to_rad(SPIN_SPEED_DEGREES) * delta)

func _clear_pivot() -> void:
	for child in pivot.get_children():
		pivot.remove_child(child)
		child.queue_free()
	for child in large_pivot.get_children():
		large_pivot.remove_child(child)
		child.queue_free()
