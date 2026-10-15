class_name ItemTooltip
extends PanelContainer

const CURSOR_GAP := Vector2(20, 20)

@onready var title: Label = %Title
@onready var subtitle: Label = %Subtitle
@onready var icon: TextureRect = %Icon
@onready var description: RichTextLabel = %Description
@onready var stats: RichTextLabel = %Stats
@onready var actions: Label = %Actions

func _ready() -> void:
	hide()

func show_for(item: InventoryItem, context: Dictionary = {}) -> void:
	if item == null or not item.is_valid():
		hide()
		print("Invalid item - item_tooltip.gd:22")
		return
	
	var data: ItemData = item.data
	
	icon.texture = data.icon
	title.text = data.item_name
	
	var meta: Array[String] = []
	if item.is_equippable():
		meta.append(EquipmentSlot.SLOT_NAMES[int(item.get_slot_type())])
	if item.quantity > 1:
		meta.append("x%d" % item.quantity)
	subtitle.text = " - ".join(meta)
	subtitle.visible = not meta.is_empty()
	
	description.text = data.description
	description.visible = not data.description.is_empty()
	
	print(_build_stats(item), " - item_tooltip.gd:39")
	stats.text = _build_stats(item)
	stats.visible = stats.text != ""
	
	actions.text = " _-_ ".join(_build_hints(item, context))
	
	show()
	_follow_cursor()

func build_hints(item: InventoryItem, context: Dictionary) -> Array[String]:
	var hints: Array[String] = []
	var worn: bool = bool(context.get("from_equipment", false))
	if item.is_equippable():
		hints.append("LMB Unequip" if worn else "LMB Equip")
	if item.is_equippable() or not worn:
		hints.append("Drag Move")
	return hints

func _process(_delta: float) -> void:
	if visible:
		_follow_cursor()

func _follow_cursor() -> void:
	_place_near(get_global_mouse_position() + CURSOR_GAP)

func _place_near(target: Vector2) -> void:
	reset_size()
	var extent := size
	var screen := get_viewport_rect().size
	
	if target.x + extent.x > screen.x:
		target.x = get_global_mouse_position().x - extent.x - CURSOR_GAP.x
	if target.y + extent.y > screen.y:
		target.y = get_global_mouse_position().y - extent.y - CURSOR_GAP.y

	global_position = Vector2(
		clampf(target.x, 0.0, maxf(0.0, screen.x - extent.x)),
		clampf(target.y, 0.0, maxf(0.0, screen.y - extent.y)))

func _build_stats(item: InventoryItem, context: Dictionary = {}) -> String:
	var lines: Array[String] = []
	var effective: Dictionary = item.get_effective_stats()
	for key: StringName in PlayerStats.STAT_ORDER:
		var amount: float = float(effective.get(key, 0.0))
		if is_zero_approx(amount):
			continue
		lines.append("%s : %s" % [PlayerStats.get_stat_label(key), PlayerStats.format_key_value(key, amount)])
	
	var delta: Dictionary = context.get("delta", {}) as Dictionary
	var change_lines: Array[String] = []
	for key: StringName in PlayerStats.STAT_ORDER:
		if not delta.has(key):
			continue
		var change: float = float(delta[key])
		if is_zero_approx(change):
			continue
		change_lines.append("%s : %s" % [PlayerStats.get_stat_label(key),
				PlayerStats.format_key_value(key, change)])
	
	if not change_lines.is_empty():
		if not lines.is_empty():
			lines.append("")
		lines.append("if equipped: ")
		lines.append_array(change_lines)
	
	
	return "\n".join(lines)

func _build_hints(item: InventoryItem, context: Dictionary) -> Array[String]:
	var hints: Array[String] = []
	var worn: bool = bool(context.get("from_equipment", false))
	if item.is_equippable():
		hints.append("LMB  Unequip" if worn else "LMB  Equip")
	if not worn:
		hints.append("Drag Move")
	return hints
