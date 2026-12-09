class_name ItemTooltip
extends PanelContainer

const CURSOR_GAP := Vector2(20, 20)
## Width the effects and flavour text wrap at, so long effects read as lines, not a narrow column
const TEXT_WIDTH := 340.0
const COMPACT_TEXT_WIDTH := 260.0

@onready var title: Label = %Title
@onready var subtitle: Label = %Subtitle
@onready var icon: TextureRect = %Icon
@onready var description: RichTextLabel = %Description
@onready var stats: RichTextLabel = %Stats
@onready var actions: Label = %Actions

var _follow_cursor_enabled: bool = true

func _ready() -> void:
	hide()

func show_for(item: InventoryItem, context: Dictionary = {}) -> void:
	if item == null or not item.is_valid():
		hide()
		return

	var data: ItemData = item.data
	icon.texture = ItemRender.icon_for(data)
	title.text = data.item_name

	var meta: Array[String] = []
	if item.is_equippable():
		meta.append(EquipmentSlot.SLOT_NAMES[int(item.get_slot_type())])
	if item.quantity > 1:
		meta.append("x%d" % item.quantity)
	subtitle.text = " - ".join(meta)
	subtitle.visible = not meta.is_empty()

	# The effects first, then the flavour line. Compact tooltips leave the flavour out
	var compact := bool(context.get("compact", false))
	var parts: PackedStringArray = []
	if not data.effects.is_empty():
		parts.append(ConditionText.with_definitions(data.effects))
	if not compact and not data.description.is_empty():
		parts.append(data.description)
	description.text = "\n\n".join(parts)
	description.visible = not parts.is_empty()
	description.custom_minimum_size.x = COMPACT_TEXT_WIDTH if compact else TEXT_WIDTH

	# This is the actual context fix. The old code called _build_stats(item).
	stats.text = _build_stats(item, context)
	stats.visible = not stats.text.is_empty()

	actions.text = " _-_ ".join(_build_hints(item, context))
	actions.visible = not compact and not actions.text.is_empty()

	icon.custom_minimum_size = Vector2(64, 64) if compact \
		else Vector2(128, 128)

	_follow_cursor_enabled = bool(context.get("follow_cursor", true))
	show()
	# Shrinks back to the new text, which may be shorter than the last item's. Again a frame later,
	# once the text has measured its wrapped height
	reset_size()
	_shrink_next_frame()
	if _follow_cursor_enabled:
		_follow_cursor()

func _shrink_next_frame() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if is_inside_tree():
		reset_size()

func _process(_delta: float) -> void:
	if visible and _follow_cursor_enabled:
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

func _build_stats(item: InventoryItem, _context: Dictionary = {}) -> String:
	var lines: Array[String] = []
	var effective: Dictionary = item.get_effective_stats()
	for key: StringName in CharacterStats.stat_names():
		var amount: float = float(effective.get(key, 0.0))
		if is_zero_approx(amount):
			continue
		lines.append("%s : %s" % [CharacterStats.get_stat_label(key), CharacterStats.format_key_value(key, amount)])
	#var roll_line = _build_roll_line(item, _context)
	#if not roll_line.is_empty():
		#if not lines.is_empty():
			#lines.append("")
		#lines.append(roll_line)
	return "\n".join(lines)

# For a min and max showing line in the tooltip
func _build_roll_line(item: InventoryItem, context: Dictionary = {}) -> String:
	if not bool(context.get("show_rolls", true)):
		return ""
	if item == null or item.data == null:
		return ""
	var ranges := ItemFactory.get_ranges_for(item.data)
	if ranges.is_empty():
		return ""
	
	var parts: PackedStringArray = []
	for range_res in ranges:
		if range_res == null:
			continue
		var label := CharacterStats.get_stat_label(range_res.stat)
		if item.rolled_stats.has(range_res.stat):
			var value := float(item.rolled_stats[range_res.stat])
			parts.append("%s %s (%s)" % [label, _format_roll(value), range_res.describe()])
		else:
			parts.append(range_res.describe())
	return "Rolled: " + " · ".join(parts)

func _format_roll(value):
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value

func _build_hints(item: InventoryItem, context: Dictionary = {}) -> Array[String]:
	if not bool(context.get("show_hints", true)):
		return []

	var hints: Array[String] = []
	var worn := bool(context.get("from_equipment", false))
	var backpack := bool(context.get("backpack_enabled", true))

	if item.is_equippable():
		if worn:
			hints.append("LMB  Unequip" if backpack else "RMB  Drop")
		else:
			hints.append("LMB  Equip")

	if not worn:
		hints.append("Drag Move" if backpack else "RMB  Drop")

	return hints
