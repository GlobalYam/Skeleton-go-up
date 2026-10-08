class_name ItemTooltip
extends PanelContainer

const CURSOR_GAP := Vector2(20, 20)

@onready var title: Label = %Title
@onready var subtitle: Label = %Subtitle
@onready var icon: TextureRect = %Icon
@onready var description: RichTextLabel = %Description
@onready var stats: RichTextLabel = %Stats
@onready var actions: Label = %Actions


func show_for(item: InventoryItem) -> void:
	##Off switch
	if item:
		return
	##
	
	if item == null or not item.is_valid():
		hide_tooltip()
		return
	
	var data: ItemData = item.data
	
	icon.texture = data.icon
	title.text = data.item_name
	
	var meta: Array[String] = []
	if item.is_equippable():
		meta.append(EquipmentSlot.SLOT_NAMES[int(item.get_slot_type())])
	if item.quantity > 1:
		meta.append("x%d" % item.quantity)
	subtitle.text = " . ".join(meta)
	subtitle.visible = not meta.is_empty()
	
	description.text = data.description
	description.visible = data.description != ""
	
	stats.text = _build_stats(item)
	stats.visible = stats.text != ""
	
	var hints: Array[String] = []
	if item.is_equippable():
		hints.append("LMB  Equip")
	hints.append("Drag  Move")
	actions.text = " _-_ ".join(hints)
	
	visible = true
	_follow_cursor()

func hide_tooltip():
	hide()

func _process(delta: float) -> void:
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
	pass

func _build_stats(item: InventoryItem) -> String:
	var lines: Array[String] = []
	var effective: Dictionary = item.get_effective_stats()
	for key: StringName in PlayerStats.STAT_ORDER:
		var amount: float = float(effective.get(key, 0.0))
		if is_zero_approx(amount):
			continue
		lines.append("%s : %s" % [PlayerStats.get_stat_label(key), PlayerStats.format_key_value(key, amount)])
	return "\n".join(lines)
