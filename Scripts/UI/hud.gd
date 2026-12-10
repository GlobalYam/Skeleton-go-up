class_name HUD
extends Control

@onready var player: Player = get_tree().get_first_node_in_group("player")
@onready var interact_icon: MarginContainer = $InteractIcon
@onready var interaction_prompt: InteractionPrompt = $InteractionPrompt
@onready var crosshair: TextureRect = $Crosshair
# In the collapsing panel (Scenes/UI/colapsing_hud.tscn, Lappu's): cash on top, floor and room
# fold away under the banner. The leading spaces leave room for the panel's coin picture
@onready var cash_label: Label = $CollapsingHUD/Container/Header/CashLabel
@onready var floor_label: Label = $CollapsingHUD/Container/Header/ExtraRows/FloorLabel
@onready var room_label: Label = $CollapsingHUD/Container/Header/ExtraRows/RoomLabel

@onready var health_bar_end: TextureRect = %HealthBarEnd
@onready var health_bar_segments: HBoxContainer = %HealthBarSegments
@onready var health_bar_row: HBoxContainer = $HealthContainer/HealthHbox
@export var health_bar_segment: PackedScene
## Seconds the fill takes to slide to a new health value. 0 snaps instantly.
@export var fill_animation_time := 0.35
## Metres in front of the player the controller crosshair sits. The right stick picks
## the direction; this caps how far away the reticle is drawn.
@export var controller_crosshair_distance := 4.0

var player_stats: StatsComponent
var player_health: HealthComponent
var inventory_manager: InventoryManager
# What the bar currently draws. Tweened toward the real health after a change.
var _shown_health := -1.0
var _fill_tween: Tween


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
	InputManager.device_changed.connect(_on_device_changed)
	resized.connect(_fit_health_bar)
	# A long bar's box grows to the right, past the screen, not off both sides (its layout preset
	# grows both ways). _fit_health_bar squeezes what is drawn back on screen
	(health_bar_row.get_parent() as Control).grow_horizontal = Control.GROW_DIRECTION_END
	_update_crosshair()

func _process(_delta: float) -> void:
	_update_crosshair()

func _on_device_changed(_device: int) -> void:
	_update_crosshair()

## The controller has no pointer, so the reticle marks where the right stick aims.
## It is capped at controller_crosshair_distance metres in front of the player.
func _update_crosshair() -> void:
	if crosshair == null:
		return
	if not InputManager.using_controller or player == null or not is_instance_valid(player) \
			or not player.is_node_ready() or get_tree().paused or not is_visible_in_tree():
		crosshair.hide()
		return

	var camera := get_viewport().get_camera_3d()
	if camera == null:
		crosshair.hide()
		return

	var aim_direction := player.get_aim_direction()
	var aim_strength := player.get_aim_strength()
	# The crosshair only belongs on screen while the right stick is actually aiming.
	if aim_strength <= player.aim_stick_deadzone:
		crosshair.hide()
		return
	var aim_distance := controller_crosshair_distance * aim_strength
	var aim_point := player.global_position + Vector3.UP * player.aim_height \
			+ aim_direction * aim_distance
	var half := crosshair.size * 0.5
	var screen_pos := camera.unproject_position(aim_point)
	# Keep the reticle visible when an otherwise valid aim point sits past the edge
	screen_pos = screen_pos.clamp(half, get_viewport_rect().size - half)
	crosshair.position = screen_pos - half
	crosshair.show()

func show_interact_icon() -> void:
	interact_icon.show()

func hide_interact_icon() -> void:
	interact_icon.hide()

func show_interaction_prompt(text: String, data: Dictionary = {}) -> void:
	interaction_prompt.show_for(text, data)

func hide_interaction_prompt() -> void:
	interaction_prompt.hide_prompt()

func update_cash(_amount: int = 0) -> void:
	cash_label.text = "    %d" % (player.get_cash() if player != null else 0)

func update_floor(_amount: int = 0) -> void:
	floor_label.text = " Floor: %d" % (RunManager.current_floor if player != null else 0)

## The room's depth out of the boss depth, such as "Room: 4/10". Depth, not rooms entered: an
## elite door skips ahead (RunManager.advance_depth), so room 4 can be the second room of a floor.
## The treasure room after the boss is past the last depth, so it shows by name
func update_room(_data = null) -> void:
	var room := RunManager.current_room
	if room == null:
		room_label.text = " Room: Skelly's Grave"
	elif room.room_type == RoomData.RoomType.TREASURE:
		room_label.text = " Room: Treasure"
	else:
		room_label.text = " Room: %d/%d" % [RunManager.current_depth, RunManager.generation.rooms_per_floor]

## One segment per HP. The last HP is the rounded end piece. Every normal fill
## starts 6 px into its segment, so a filled HP reaches 6 px into the next one.
func update_health(current: float, maximum: float) -> void:
	_sync_segment_count(maximum)
	var target := clampf(current, 0.0, maxf(maximum, 0.0))

	# The first value snaps, so loading a save does not animate up from empty.
	if _shown_health < 0.0 or fill_animation_time <= 0.0:
		_set_shown_health(target)
		return
	if is_equal_approx(_shown_health, target):
		_apply_health_fill()
		return

	if _fill_tween and _fill_tween.is_valid():
		_fill_tween.kill()
	_fill_tween = create_tween()
	_fill_tween.tween_method(_set_shown_health, _shown_health, target, fill_animation_time)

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
	_fit_health_bar.call_deferred()

## A bar wider than the screen is squeezed sideways to fit, from its left end; one that fits is
## drawn at its own size. Through the offset transform: the container resets a child's scale
func _fit_health_bar() -> void:
	var container := health_bar_row.get_parent() as MarginContainer
	var room := size.x - container.get_theme_constant("margin_left") \
			- container.get_theme_constant("margin_right")
	var wide := health_bar_row.get_combined_minimum_size().x
	health_bar_row.offset_transform_enabled = true
	health_bar_row.offset_transform_pivot_ratio = Vector2.ZERO
	health_bar_row.offset_transform_pivot = Vector2.ZERO
	health_bar_row.offset_transform_scale = Vector2(minf(1.0, room / wide) if wide > 0.0 else 1.0, 1.0)

func _set_shown_health(value: float) -> void:
	_shown_health = value
	_apply_health_fill()

## Each fill covers one HP, so the shown health maps directly to its scale. A
## fill starts at the segment's 6 px offset and drains toward that left edge.
func _apply_health_fill() -> void:
	var segment_count := health_bar_segments.get_child_count()
	for i in segment_count:
		var fill := health_bar_segments.get_child(i).get_node_or_null("Fill") as CanvasItem
		if fill:
			_set_fill_amount(fill, clampf(_shown_health - float(i), 0.0, 1.0))

	var end_fill := health_bar_end.get_node_or_null("Fill") as CanvasItem
	if end_fill:
		_set_fill_amount(end_fill, clampf(_shown_health - float(segment_count), 0.0, 1.0))

func _set_fill_amount(fill: CanvasItem, amount: float) -> void:
	fill.visible = amount > 0.0
	fill.scale.x = amount
