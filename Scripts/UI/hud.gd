class_name HUD
extends Control

const DIRTY_ASS_BONE = preload("uid://bfw2c6hvbvewk")

@onready var player: Player = get_tree().get_first_node_in_group("player")
@onready var health_hbox: HBoxContainer = $HealthContainer/HealthHbox
@onready var interact_icon: MarginContainer = $InteractIcon
@onready var cash_label: Label = $CashLabel

var health_count: float = 0
var player_stats: PlayerStats
var inventory_manager: InventoryManager


func _ready() -> void:
	if player:
		if not player.is_node_ready():
			await player.ready
		player_stats = player.stats
		player.cash_changed.connect(update_cash)
		update_cash(player.cash)
		inventory_manager = player.inventory_manager
		print(inventory_manager)
		if inventory_manager:
			inventory_manager.stats_changed.connect(spawn_health_icons)
			spawn_health_icons()

func toggle_hud() -> void:
	visible = !visible

func show_interact_icon() -> void:
	interact_icon.show()

func hide_interact_icon() -> void:
	interact_icon.hide()

func update_cash(amount: int) -> void:
	cash_label.text = "Cash: %d" % amount

func spawn_health_icons():
	while health_count < player_stats.total_max_health:
		var new_health_icon = TextureRect.new()
		new_health_icon.texture = DIRTY_ASS_BONE
		new_health_icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		health_hbox.add_child(new_health_icon)
		health_count += 1
	print("Health icons added, Health count and player max health:", health_count, player_stats.total_max_health)
