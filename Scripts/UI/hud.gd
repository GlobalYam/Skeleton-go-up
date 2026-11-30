class_name HUD
extends Control

@onready var player: Player = get_tree().get_first_node_in_group("player")
@onready var interact_icon: MarginContainer = $InteractIcon
@onready var interaction_prompt: InteractionPrompt = $InteractionPrompt
@onready var cash_label: Label = $VBoxContainer/CashLabel
@onready var floor_label: Label = $VBoxContainer/FloorLabel
@onready var room_label: Label = $VBoxContainer/RoomLabel

@onready var health_bar_end: TextureRect = %HealthBarEnd
@onready var health_bar_segments: HBoxContainer = %HealthBarSegments
@export var health_bar_segment: PackedScene

var player_stats: StatsComponent
var player_health: HealthComponent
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
		# Snap the first value instead of animating from the scene placeholder.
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

## One segment per HP. The last HP is the rounded end piece. Every normal fill
## starts 6 px into its segment, so a filled HP reaches 6 px into the next one.
func update_health(current: float, maximum: float) -> void:
	_sync_segment_count(maximum)
	_update_health_fill(current)

## Rebuilds the frame row only when max health changes. The end piece is separate,
## so there is one normal segment for every HP except the last.
func _sync_segment_count(maximum: float) -> void:
	var wanted := maxi(ceili(maximum) - 1, 0)
	while health_bar_segments.get_child_count() < wanted:
		var segment: NinePatchRect = health_bar_segment.instantiate() as NinePatchRect
		health_bar_segments.add_child(segment)
	while health_bar_segments.get_child_count() > wanted:
		var last := health_bar_segments.get_child(health_bar_segments.get_child_count() - 1)
		health_bar_segments.remove_child(last)
		last.queue_free()

## The fill is one texture per HP, hidden while that HP is missing. A partial
## HP still keeps its segment lit, so the bar only empties at 0.
func _update_health_fill(current: float) -> void:
	var filled := ceili(maxf(current, 0.0))
	for i in health_bar_segments.get_child_count():
		var fill := health_bar_segments.get_child(i).get_node_or_null("Fill") as CanvasItem
		if fill:
			fill.visible = i < filled

	var end_fill := health_bar_end.get_node_or_null("Fill") as CanvasItem
	if end_fill:
		end_fill.visible = filled > health_bar_segments.get_child_count()
