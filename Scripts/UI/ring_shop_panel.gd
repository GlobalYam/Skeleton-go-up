class_name RingShopPanel
extends Control

## The hub's ring shop: buy and upgrade every ring in the catalog, and choose which are worn.
## A plain first version of the ring shop screen planned in docs/rings.md.
## Clicking a worn ring in the slot row takes it off

signal close_requested

const ICON_SIZE := Vector2(64, 64)

@onready var slots_row: RingSlotsRow = %RingSlotsRow
@onready var ring_list: VBoxContainer = %RingList
@onready var cash_label: Label = %CashLabel
@onready var status_label: Label = %StatusLabel
@onready var close_button: Button = %CloseButton

var player: Player
var catalog: RingCatalog

func _ready() -> void:
	hide()
	close_button.pressed.connect(func() -> void: close_requested.emit())
	slots_row.slot_pressed.connect(_on_slot_pressed)
	catalog = RingCatalog.get_default()
	player = get_tree().get_first_node_in_group("player") as Player
	if player != null and not player.is_node_ready():
		await player.ready
	if player != null and not player.cash_changed.is_connected(_update_cash):
		player.cash_changed.connect(_update_cash)

## Called by GameUI when the ring shop is interacted with
func open() -> bool:
	if player == null or player.rings == null or catalog == null:
		return false
	status_label.text = ""
	_refresh()
	return true

func _refresh() -> void:
	slots_row.refresh(player.rings)
	for child in ring_list.get_children():
		ring_list.remove_child(child)
		child.queue_free()
	for ring in catalog.rings:
		if ring != null:
			ring_list.add_child(_make_row(ring))
	_update_cash()

## One line of the list: icon, name, level and effect, then the buy and equip buttons
func _make_row(ring: RingData) -> Control:
	var rings := player.rings
	var level := rings.get_level(ring)
	var price := ring.get_price(level)
	var owned := level > 0
	var worn := rings.get_slot(ring) != -1

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)

	var icon := TextureRect.new()
	icon.texture = ring.get_icon(level)
	icon.custom_minimum_size = ICON_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)

	var text := Label.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var level_text := "Lv %d → %d" % [level, level + 1] if owned else "Not owned"
	var effect := ring.describe_levels(level) if owned else ring.description
	text.text = "%s   %s\n%s\nNext level: %s" % [ring.ring_name, level_text, effect,
		ring.describe_levels(1).replace("\n", ", ")]
	row.add_child(text)

	var buy := Button.new()
	buy.custom_minimum_size = Vector2(130, 0)
	buy.text = "%s\n%d cash" % ["Upgrade" if owned else "Buy", price]
	buy.disabled = player.get_cash() < price
	buy.pressed.connect(_on_buy_pressed.bind(ring))
	row.add_child(buy)

	var equip := Button.new()
	equip.custom_minimum_size = Vector2(110, 0)
	equip.text = "Unequip" if worn else "Equip"
	equip.disabled = not owned or (not worn and not rings.slots.has(""))
	equip.pressed.connect(_on_equip_pressed.bind(ring))
	row.add_child(equip)
	return row

func _on_buy_pressed(ring: RingData) -> void:
	var price := ring.get_price(player.rings.get_level(ring))
	if not player.spend_cash(price):
		status_label.text = "Not enough cash."
		return
	player.rings.upgrade(ring)
	SaveManager.save_game()
	_refresh()
	status_label.text = "%s is now level %d." % [ring.ring_name, player.rings.get_level(ring)]

func _on_equip_pressed(ring: RingData) -> void:
	var slot := player.rings.get_slot(ring)
	if slot != -1:
		player.rings.unequip(slot)
	elif not player.rings.equip_to_free_slot(ring):
		status_label.text = "Every ring slot is full."
		return
	SaveManager.save_game()
	_refresh()
	status_label.text = ""

func _on_slot_pressed(slot: int) -> void:
	if player.rings.unequip(slot):
		SaveManager.save_game()
		_refresh()

func _update_cash(_amount: int = 0) -> void:
	cash_label.text = "Cash: %d" % (player.get_cash() if player != null else 0)
