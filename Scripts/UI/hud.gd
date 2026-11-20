class_name HUD
extends Control

const FULL_BONE = preload("res://Assets/2D/UI/Healt_points_full_bone.png")
const BROKEN_BONE = preload("res://Assets/2D/UI/Healt_points_half_bone.png")
# How see-through a lost bone is, so lost health reads at a glance
const LOST_BONE_ALPHA := 0.35
# The bones only fill the middle of their 64x64 images, the empty sides are cut off so the icons sit close together
const HEALTH_BONE_REGION := Rect2(16, 3, 30, 57)

@onready var player: Player = get_tree().get_first_node_in_group("player")
@onready var health_hbox: HBoxContainer = $HealthContainer/HealthHbox
@onready var interact_icon: MarginContainer = $InteractIcon
@onready var interaction_prompt: InteractionPrompt = $InteractionPrompt
@onready var cash_label: Label = $VBoxContainer/CashLabel
@onready var floor_label: Label = $VBoxContainer/FloorLabel
@onready var room_label: Label = $VBoxContainer/RoomLabel

var player_stats: StatsComponent
var player_health: HealthComponent
@onready var full_bone := _bone_texture(FULL_BONE)
@onready var broken_bone := _bone_texture(BROKEN_BONE)
var inventory_manager: InventoryManager


func _ready() -> void:
	if player:
		if not player.is_node_ready():
			await player.ready
		player_stats = player.stats
		player_health = player.health
		player.cash_changed.connect(update_cash)
		update_cash()
		inventory_manager = player.inventory_manager
		# Fires when the player's health or max health changes
		player_health.health_changed.connect(update_health)
		update_health(player_health.current_health, player_stats.total.max_health)
		RunManager.floor_changed.connect(update_floor)
		update_floor()
		RunManager.room_change_requested.connect(update_room)
		update_room(null)

func toggle_hud() -> void:
	visible = !visible

func show_interact_icon() -> void:
	interact_icon.show()

func hide_interact_icon() -> void:
	interact_icon.hide()

func show_interaction_prompt(text: String, data: Dictionary = {}) -> void:
	interaction_prompt.show_for(text, data)

func hide_interaction_prompt() -> void:
	interaction_prompt.hide_prompt()

func update_cash(_amount: int = 0) -> void:
	cash_label.text = "Cash: %d" % (player.get_cash() if player != null else 0)

func update_floor(_amount: int = 0) -> void:
	floor_label.text = "Floor: %d" % (RunManager.current_floor if player != null else 0)

## The room's depth out of the boss depth, such as "Room: 4/10". Depth, not rooms entered: an
## elite door skips ahead (RunManager.advance_depth), so room 4 can be the second room of a floor.
## The treasure room after the boss is past the last depth, so it shows by name
func update_room(_data = null) -> void:
	var room := RunManager.current_room
	if room == null:
		room_label.text = "Room: Skelly's Grave"
	elif room.room_type == RoomData.RoomType.TREASURE:
		room_label.text = "Room: Treasure"
	else:
		room_label.text = "Room: %d/%d" % [RunManager.current_depth, RunManager.generation.rooms_per_floor]

## One bone per point of max health: whole while the player has it, broken and faded once it is lost
func update_health(current: float, maximum: float) -> void:
	var max_health := ceili(maximum)
	while health_hbox.get_child_count() < max_health:
		var new_health_icon = TextureRect.new()
		# Pixel art: shown at its own size and unfiltered so it stays sharp
		new_health_icon.stretch_mode = TextureRect.STRETCH_KEEP
		new_health_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		new_health_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		health_hbox.add_child(new_health_icon)
	while health_hbox.get_child_count() > max_health:
		var extra_icon := health_hbox.get_child(-1)
		health_hbox.remove_child(extra_icon)
		extra_icon.queue_free()
	
	for i in health_hbox.get_child_count():
		var icon := health_hbox.get_child(i) as TextureRect
		var health_left := current - i
		var is_lost := health_left < 0.5
		icon.texture = broken_bone if is_lost else full_bone
		icon.modulate.a = LOST_BONE_ALPHA if is_lost else 1.0

func _bone_texture(image: Texture2D) -> AtlasTexture:
	var bone := AtlasTexture.new()
	bone.atlas = image
	bone.region = HEALTH_BONE_REGION
	return bone
