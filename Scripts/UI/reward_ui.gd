class_name RewardUI
extends Control

signal close_requested

const CARD_SCENE := preload("res://Scenes/UI/reward_card.tscn")
const MAX_CARDS := 5

@onready var reward_row: HBoxContainer = %RewardRow
@onready var skip_button: Button = %SkipButton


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


func focus_first() -> void:
	if not _cards.is_empty():
		_cards[0].grab_focus_button()

## Debug: rolls a fresh set of offers from the chest and redraws the cards, so loot can be
## tested without closing the chest. Returns false when the chest has nothing to reroll
func reroll() -> bool:
	if chest == null or not chest.reroll():
		return false
	open(chest)
	return true

func _on_offer_focused(index: int) -> void:
	if chest == null or index < 0 or index >= chest.offers.size():
		return
	_focused_index = index
	for i in _cards.size():
		_cards[i].set_focused(i == index)


func _on_offer_unfocused(index: int) -> void:
	if index == _focused_index and index >= 0 and index < _cards.size():
		_cards[index].set_focused(false)

func _on_offer_pressed(index: int) -> void:
	if chest == null or index < 0 or index >= chest.offers.size():
		return
	if not chest.choose(index):
		return
	close_requested.emit()

func _on_close_pressed() -> void:
	close_requested.emit()

func _clear_offers() -> void:
	for card in _cards:
		card.clear()
	_focused_index = -1

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return

	if event.is_action_pressed("pause"):
		close_requested.emit()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		# Debug: R rerolls the chest's offers while the debug menu is open. The game is paused by
		# the modal, so this cannot also trigger the player's reset key
		if event.physical_keycode == KEY_R and DebugUI.visible:
			if reroll():
				DebugUI.print("Rerolled chest offers")
			get_viewport().set_input_as_handled()
			return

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
