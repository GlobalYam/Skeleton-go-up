class_name WeaponRackPanel
extends Control

## The weapon rack's window: every weapon on the rack with its state. A locked weapon is unlocked
## once with cash; an unlocked one is taken for free, as a fresh copy with no stat roll. "Put away"
## empties the hand. Unlocks are kept in the save (PlayerStats.unlocked_weapon_ids), like rings.
## The layout is the shop panel's. See docs/inventory.md

signal close_requested

@onready var offer_list: VBoxContainer = %OfferList
@onready var comparison: ItemComparisonView = %Comparison
@onready var effects_label: RichTextLabel = %EffectsLabel
@onready var vanity_label: RichTextLabel = %VanityLabel
@onready var cash_label: Label = %CashLabel
@onready var status_label: Label = %StatusLabel
@onready var close_button: Button = %CloseButton

var player: Player
var rack: WeaponRack
var _buttons: Array[Button] = []

func _ready() -> void:
	hide()
	close_button.pressed.connect(close_requested.emit)
	player = get_tree().get_first_node_in_group("player") as Player
	if player != null and not player.is_node_ready():
		await player.ready
	if player != null and not player.cash_changed.is_connected(_on_cash_changed):
		player.cash_changed.connect(_on_cash_changed)

## Shows the rack's weapons. False if the rack has none
func open(source: WeaponRack) -> bool:
	if source == null or source.stock == null or source.stock.entries.is_empty():
		return false
	rack = source
	_refresh()
	status_label.text = ""
	show()
	return true

func _refresh() -> void:
	_buttons.clear()
	for child in offer_list.get_children():
		offer_list.remove_child(child)
		child.queue_free()
	for entry in rack.stock.entries:
		if entry != null and entry.item is WeaponItemData:
			_add_weapon_button(entry)
	_add_put_away_button()
	_update_cash()
	comparison.clear()
	_clear_writing()

func _add_weapon_button(entry: ShopStockEntry) -> void:
	var weapon := entry.item as WeaponItemData
	var state: String
	var held := player != null and player.get_held_weapon_id() == weapon.id
	if held:
		state = "Equipped"
	elif player != null and player.is_weapon_unlocked(weapon.id):
		state = "Equip"
	else:
		state = "Unlock: %d cash" % rack.price_of(entry, player)
	var button := _make_button("%s\n%s" % [weapon.item_name, state])
	button.disabled = held
	button.pressed.connect(_on_weapon_pressed.bind(entry))
	button.mouse_entered.connect(_on_weapon_focused.bind(weapon))
	button.focus_entered.connect(_on_weapon_focused.bind(weapon))
	_add_row(weapon, button)

func _add_put_away_button() -> void:
	var unarmed := player == null or player.get_held_weapon_id() == ""
	var button := _make_button("Put away\n%s" % ("Bare hands" if unarmed else "Back to bare hands"))
	button.disabled = unarmed
	button.pressed.connect(_on_put_away_pressed)
	button.mouse_entered.connect(_clear_writing)
	button.focus_entered.connect(_clear_writing)
	_add_row(null, button)

func _make_button(text: String) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(280, 64)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.text = text
	_buttons.append(button)
	return button

## A row of the weapon's turning model and its button. Put away has an empty view, so the
## buttons line up
func _add_row(weapon: WeaponItemData, button: Button) -> void:
	var row := HBoxContainer.new()
	var view := ItemSpinView.new()
	view.custom_minimum_size = Vector2(64, 64)
	view.show_item(weapon)
	row.add_child(view)
	row.add_child(button)
	offer_list.add_child(row)

func _on_weapon_focused(weapon: WeaponItemData) -> void:
	comparison.show_preview(InventoryItem.new(weapon))
	# The comparison tooltip already lists the effects; it leaves out only the flavour line
	effects_label.text = ""
	vanity_label.text = weapon.description

func _clear_writing() -> void:
	comparison.clear()
	effects_label.text = ""
	vanity_label.text = ""

## Unlocks a locked weapon (spending the cash), then holds it
func _on_weapon_pressed(entry: ShopStockEntry) -> void:
	if player == null:
		return
	var weapon := entry.item as WeaponItemData
	if not player.is_weapon_unlocked(weapon.id):
		var cost := rack.price_of(entry, player)
		if not player.spend_cash(cost):
			status_label.text = "Not enough cash."
			return
		player.unlock_weapon(weapon.id)
	if not player.take_weapon(weapon):
		status_label.text = "Could not take the %s." % weapon.item_name
		_refresh()
		focus_first.call_deferred()
		return
	SaveManager.save_game()
	_refresh()
	status_label.text = "Took the %s." % weapon.item_name
	focus_first.call_deferred()

func _on_put_away_pressed() -> void:
	if player == null:
		return
	player.put_away_weapon()
	SaveManager.save_game()
	_refresh()
	status_label.text = "Put the weapon away."
	focus_first.call_deferred()

func _on_cash_changed(_amount: int) -> void:
	_update_cash()

func _update_cash() -> void:
	cash_label.text = "Cash: %d" % (player.get_cash() if player != null else 0)

## Called by GameUI after the panel is shown, so the controller has somewhere to start
func focus_first() -> void:
	for button in _buttons:
		if is_instance_valid(button) and not button.disabled and button.is_visible_in_tree():
			button.grab_focus()
			return
	if close_button != null:
		close_button.grab_focus()
