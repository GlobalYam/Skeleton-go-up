class_name WeaponRackPanel
extends Control

## The weapon rack's window: the rack's weapons as reward cards, a page at a time. A locked weapon
## is unlocked once with cash; an unlocked one is taken for free, as a fresh copy with no stat roll.
## "Put away" empties the hand. Unlocks are kept in the save (PlayerStats.unlocked_weapon_ids),
## like rings. The cards are the chest's RewardCard, with an action line added at the bottom. See
## docs/inventory.md

signal close_requested

const CARD_SCENE := preload("res://Scenes/UI/reward_card.tscn")
## Three chest cards fit side by side with the page arrows, so a growing rack still fits one screen
const CARDS_PER_PAGE := 3

const ACTION_COLOR := Color(0.95, 0.94, 0.9, 1)
const ACTION_EQUIPPED_COLOR := Color(0.55, 0.92, 0.55, 1)
const ACTION_UNAFFORDABLE_COLOR := Color(1, 0.42, 0.42, 1)

@onready var card_row: HBoxContainer = %CardRow
@onready var prev_button: Button = %PrevButton
@onready var next_button: Button = %NextButton
@onready var page_label: Label = %PageLabel
@onready var put_away_button: Button = %PutAwayButton
@onready var cash_label: Label = %CashLabel
@onready var status_label: Label = %StatusLabel
@onready var close_button: Button = %CloseButton

var player: Player
var rack: WeaponRack
var _cards: Array[RewardCard] = []
var _entries: Array[ShopStockEntry] = []
var _page := 0
var _page_count := 1

func _ready() -> void:
	hide()
	close_button.pressed.connect(func() -> void: close_requested.emit())
	prev_button.pressed.connect(_change_page.bind(-1))
	next_button.pressed.connect(_change_page.bind(1))
	put_away_button.pressed.connect(_on_put_away_pressed)
	_build_cards()
	player = get_tree().get_first_node_in_group("player") as Player
	if player != null and not player.is_node_ready():
		await player.ready
	if player != null and not player.cash_changed.is_connected(_on_cash_changed):
		player.cash_changed.connect(_on_cash_changed)

func _build_cards() -> void:
	for i in CARDS_PER_PAGE:
		var card := CARD_SCENE.instantiate() as RewardCard
		if card == null:
			push_error("WeaponRackPanel: reward_card.tscn does not instantiate as RewardCard")
			continue
		card.card_index = i
		# A fixed card width keeps a partly filled last page centred, instead of one card
		# stretching across the whole row
		card.custom_minimum_size = Vector2(300, 0)
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		card_row.add_child(card)
		card.set_light_text(true)
		card.selected.connect(_on_card_selected)
		# Lit while hovered or focused, like the chest's cards
		card.focused.connect(func(_index: int) -> void: card.set_focused(true))
		card.unfocused.connect(func(_index: int) -> void: card.set_focused(false))
		_cards.append(card)

## Shows the rack's weapons. False if the rack has none
func open(source: WeaponRack) -> bool:
	if source == null or source.stock == null or source.stock.entries.is_empty():
		return false
	rack = source
	_page = 0
	status_label.text = ""
	show()
	_refresh()
	return true

func _refresh() -> void:
	_collect_entries()
	_page_count = maxi(1, ceili(float(_entries.size()) / CARDS_PER_PAGE))
	_page = clampi(_page, 0, _page_count - 1)
	for i in _cards.size():
		var card := _cards[i]
		var index := _page * CARDS_PER_PAGE + i
		if index >= _entries.size():
			card.clear()
			continue
		_fill_card(card, index, _entries[index])
	_update_page()
	_update_cash()
	_update_put_away()

func _collect_entries() -> void:
	_entries.clear()
	if rack == null or rack.stock == null:
		return
	for entry in rack.stock.entries:
		if entry != null and entry.item is WeaponItemData:
			_entries.append(entry)

func _fill_card(card: RewardCard, index: int, entry: ShopStockEntry) -> void:
	var weapon := entry.item as WeaponItemData
	var held := player != null and player.get_held_weapon_id() == weapon.id
	var unlocked := player != null and player.is_weapon_unlocked(weapon.id)
	var action := ""
	var tint := ACTION_COLOR
	if held:
		action = "EQUIPPED"
		tint = ACTION_EQUIPPED_COLOR
	elif unlocked:
		action = "EQUIP"
	else:
		var cost := rack.price_of(entry, player)
		action = "UNLOCK: %d CASH" % cost
		if player == null or player.get_cash() < cost:
			tint = ACTION_UNAFFORDABLE_COLOR
	card.card_index = index
	card.setup(InventoryItem.new(weapon), index)
	card.set_action(action, tint)

func _update_page() -> void:
	page_label.text = "Page %d / %d" % [_page + 1, _page_count]
	prev_button.disabled = _page <= 0
	next_button.disabled = _page >= _page_count - 1

func _update_put_away() -> void:
	var unarmed := player == null or player.get_held_weapon_id() == ""
	put_away_button.disabled = unarmed
	put_away_button.text = "Bare hands" if unarmed else "Put away"

func _change_page(delta: int) -> void:
	if _page_count <= 1:
		return
	_page = clampi(_page + delta, 0, _page_count - 1)
	status_label.text = ""
	_refresh()

## Unlocks a locked weapon (spending the cash), then holds it
func _on_card_selected(index: int) -> void:
	if player == null or index < 0 or index >= _entries.size():
		return
	var entry := _entries[index]
	var weapon := entry.item as WeaponItemData
	if player.get_held_weapon_id() == weapon.id:
		status_label.text = "Already holding the %s." % weapon.item_name
		return
	if not player.is_weapon_unlocked(weapon.id):
		var cost := rack.price_of(entry, player)
		if not player.spend_cash(cost):
			status_label.text = "Not enough cash."
			return
		player.unlock_weapon(weapon.id)
	if not player.take_weapon(weapon):
		status_label.text = "Could not take the %s." % weapon.item_name
		_refresh()
		return
	SaveManager.save_game()
	_refresh()
	status_label.text = "Took the %s." % weapon.item_name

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
	for card in _cards:
		if is_instance_valid(card) and card.visible:
			card.grab_focus_button()
			return
	if put_away_button != null and not put_away_button.disabled:
		put_away_button.grab_focus()
		return
	if close_button != null:
		close_button.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	# The inventory's shoulder/bracket actions page the rack too, so a controller can browse it
	if event.is_action_pressed("inventory_part_prev"):
		_change_page(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory_part_next"):
		_change_page(1)
		get_viewport().set_input_as_handled()
