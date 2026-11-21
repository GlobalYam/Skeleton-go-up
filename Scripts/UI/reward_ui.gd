class_name RewardUI
extends Control

signal close_requested

const CARD_SCENE := preload("res://Scenes/UI/reward_card.tscn")
const MAX_CARDS := 5

@onready var reward_row: HBoxContainer = %RewardRow
@onready var skip_button: Button = %SkipButton
@onready var equipped_tooltip: ItemTooltip = %EquippedTooltip


var chest: LootChest
var _cards: Array[RewardCard] = []
var _focused_index: int = -1

func _ready() -> void:
	hide()
	_build_cards()
	_clear_offers()

func _build_cards() -> void:
	for i in MAX_CARDS:
		var card := CARD_SCENE.instantiate() as RewardCard
		if card == null:
			push_error("RewardUI: reward_card.tscn does not instantiate as RewardCard")
			continue
		card.card_index = i
		reward_row.add_child(card)
		card.focused.connect(_on_offer_focused)
		card.unfocused.connect(_on_offer_unfocused)
		card.selected.connect(_on_offer_pressed)
		_cards.append(card)

func open(source: LootChest) -> bool:
	_clear_offers()
	chest = source
	if chest == null or chest.offers.is_empty():
		push_warning("RewardUI: chest offers empty")
		return false
	
	if chest.offers.size() > _cards.size():
		push_warning("RewardUI: %d offers, only %d cards; add more cards" % [chest.offers.size(), _cards.size()])
	
	show()
	for i in _cards.size():
		if i >= chest.offers.size():
			_cards[i].clear()
			continue
		_cards[i].setup(chest.offers[i], i)
	
	_on_offer_focused(0)
	if not _cards.is_empty():
		_cards[0].grab_focus_button()
	return true


func _on_offer_focused(index: int) -> void:
	if chest == null or index < 0 or index >= chest.offers.size():
		return
	_focused_index = index
	for i in _cards.size():
		_cards[i].set_focused(i == index)
	_show_equipped_tooltip(index)

func _on_offer_unfocused(index: int) -> void:
	if index == _focused_index:
		_hide_equipped_tooltip()

func _show_equipped_tooltip(index: int) -> void:
	_hide_equipped_tooltip()
	if chest == null or index < 0 or index >= chest.offers.size():
		return
	
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or player.inventory_manager == null:
		return
	
	var candidate := chest.offers[index]
	var slot := player.inventory_manager.resolve_target_slot(candidate)
	if slot == EquipmentSlot.Type.NONE:
		return
	
	var equipped := player.inventory_manager.get_equipped_item(slot)
	if equipped == null:
		return
	
	equipped_tooltip.show_for(equipped, {
		"compact": false,
		"follow_cursor": true,
		"show_hints": false,
		"from_equipment": true,
		"show_rolls": true,
	})
	equipped_tooltip.title.text = "Equipped: %s" % equipped.data.item_name

func _hide_equipped_tooltip():
	equipped_tooltip.hide()

func _on_offer_pressed(index: int) -> void:
	if chest == null or index < 0 or index >= chest.offers.size():
		return
	_hide_equipped_tooltip()
	if not chest.choose(index):
		return
	close_requested.emit()

func _on_close_pressed() -> void:
	_hide_equipped_tooltip()
	close_requested.emit()

func _clear_offers() -> void:
	for card in _cards:
		card.clear()
	_focused_index = -1
	_hide_equipped_tooltip()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return

	if event.is_action_pressed("pause"):
		_hide_equipped_tooltip()
		close_requested.emit()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var index := -1
		match event.keycode:
			KEY_1:
				index = 0
			KEY_2:
				index = 1
			KEY_3:
				index = 2
			KEY_4:
				index = 3
			KEY_5:
				index = 4
		if chest != null and index >= 0 and index < chest.offers.size() \
				and index < _cards.size():
			_on_offer_pressed(index)
			get_viewport().set_input_as_handled()
