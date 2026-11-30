class_name HUD
extends Control

# The health bar's authored height.
const BAR_HEIGHT := 52.0
# Width taken by the two bone ends at the scene's bone size and gaps.
const END_RESERVE := 48.0
# The bar grows one cell per HP until this value, then keeps its half-screen length.
const HP_AT_HALF_SCREEN := 15.0

@onready var player: Player = get_tree().get_first_node_in_group("player")
@onready var health_bar: SegmentedHealthBar = $HealthContainer/HealthHbox/HealthBar
@onready var interact_icon: MarginContainer = $InteractIcon
@onready var interaction_prompt: InteractionPrompt = $InteractionPrompt
@onready var cash_label: Label = $VBoxContainer/CashLabel
@onready var floor_label: Label = $VBoxContainer/FloorLabel
@onready var room_label: Label = $VBoxContainer/RoomLabel

var player_stats: StatsComponent
var player_health: HealthComponent
var inventory_manager: InventoryManager
# Last max health the bar was built for. Max HP changes are rare.
var _bar_max_health := -1.0


func _ready() -> void:
	get_viewport().size_changed.connect(_on_viewport_size_changed)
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
		var drain_time := health_bar.drain_time
		health_bar.drain_time = 0.0
		update_health(player_health.current_health, player_stats.total.max_health)
		health_bar.drain_time = drain_time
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

## One segment per HP. The bar grows with max health until 15 HP, then keeps its
## half-screen length and divides that length into more segments.
func update_health(current: float, maximum: float) -> void:
	if not is_equal_approx(maximum, _bar_max_health):
		_bar_max_health = maximum
		health_bar.max_hp = maximum
		health_bar.hp_per_segment = 1.0
		_refresh_bar_geometry(maximum)
	health_bar.hp = current

## Keeps the bar's length and cell margins in sync with max health and the viewport.
func _refresh_bar_geometry(maximum: float) -> void:
	var width := _bar_width(maximum)
	health_bar.custom_minimum_size = Vector2(width, BAR_HEIGHT)
	# A NinePatch cell cannot be narrower than its patch margins. Keep the left
	# bracket at its authored 20 px while there is room, then shrink it.
	# The first and last HP are the bone caps; the middle cells carry the rest.
	var middle_count := maxf(ceilf(maximum) - 2.0, 1.0)
	var cell_width := (width - END_RESERVE) / middle_count
	health_bar.cap_left = clampi(int(cell_width) - 6, 4, 20)

## Grows one cell width per HP until 15 HP, then stops at half the screen.
func _bar_width(maximum: float) -> float:
	var half_width := get_viewport_rect().size.x * 0.5
	var growth := clampf(maximum / HP_AT_HALF_SCREEN, 0.0, 1.0)
	return END_RESERVE + growth * (half_width - END_RESERVE)

func _on_viewport_size_changed() -> void:
	if _bar_max_health > 0.0:
		_refresh_bar_geometry(_bar_max_health)
