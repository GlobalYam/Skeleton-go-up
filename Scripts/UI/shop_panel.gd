class_name ShopPanel
extends Control

signal close_requested

@onready var offer_list: VBoxContainer = %OfferList
@onready var comparison: ItemComparisonView = %Comparison
@onready var cash_label: Label = %CashLabel
@onready var status_label: Label = %StatusLabel
@onready var close_button: Button = %CloseButton

var player: Player
var inventory: InventoryManager
var stock: ShopStock
var shopkeeper: Shopkeeper
var _buttons: Array[Button] = []


func _ready() -> void:
	hide()
	close_button.pressed.connect(_on_close_pressed)
	player = get_tree().get_first_node_in_group("player") as Player
	if player != null and not player.is_node_ready():
		await player.ready
	if player != null:
		inventory = player.inventory_manager
		if not player.cash_changed.is_connected(_on_cash_changed):
			player.cash_changed.connect(_on_cash_changed)


func open(source: Shopkeeper) -> bool:
	if source == null or source.stock == null \
			or source.stock.entries.is_empty():
		return false

	shopkeeper = source
	stock = source.stock
	_refresh()
	show()
	return true


func _refresh() -> void:
	_clear_offers()
	if stock != null:
		for entry in stock.entries:
			if entry != null and entry.item != null:
				_add_entry_button(entry)

	_update_cash()
	status_label.text = ""
	comparison.clear()


func _add_entry_button(entry: ShopStockEntry) -> void:
	var candidate := InventoryItem.new(entry.item)
	var can_carry := candidate.is_equippable() \
		or (inventory != null and inventory.backpack_enabled)

	var button := Button.new()
	button.custom_minimum_size = Vector2(280, 64)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.text = "%s\n%s   |   %s" % [
		entry.item.item_name,
		_price_text(entry.price),
		_stock_text(entry.stock),
	]
	button.icon = ItemRender.icon_for(entry.item)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 40)
	button.disabled = entry.stock == 0 or not can_carry
	button.pressed.connect(_on_buy_pressed.bind(entry))
	button.mouse_entered.connect(_on_entry_focused.bind(entry))
	button.focus_entered.connect(_on_entry_focused.bind(entry))
	offer_list.add_child(button)
	_buttons.append(button)


func _on_entry_focused(entry: ShopStockEntry) -> void:
	if entry == null or entry.item == null:
		comparison.clear()
		return
	comparison.show_preview(InventoryItem.new(entry.item))


func _on_buy_pressed(entry: ShopStockEntry) -> void:
	if player == null or entry == null or entry.item == null:
		return
	if entry.stock == 0:
		status_label.text = "Sold out."
		return

	var cost := maxi(1, entry.price)
	if player.get_cash() < cost:
		status_label.text = "Not enough cash."
		return
	if not player.spend_cash(cost):
		status_label.text = "Purchase failed."
		return

	var result := player.acquire_item(InventoryItem.new(entry.item))
	if not result.get("ok", false):
		# Refund the player because the item was never acquired.
		player.add_cash(cost)
		status_label.text = str(result.get("reason", "Cannot carry that item."))
		return

	if entry.stock > 0:
		entry.stock -= 1

	SaveManager.save_game()
	_refresh()
	status_label.text = "Bought %s." % entry.item.item_name
	focus_first.call_deferred()


func _on_close_pressed() -> void:
	close_requested.emit()


func _on_cash_changed(_amount: int) -> void:
	_update_cash()


func _update_cash() -> void:
	cash_label.text = "Cash: %d" % (player.get_cash() if player != null else 0)


func _clear_offers() -> void:
	_buttons.clear()
	for child in offer_list.get_children():
		offer_list.remove_child(child)
		child.queue_free()

## Called by GameUI after the panel is shown, so the controller has somewhere to start
func focus_first() -> void:
	for button in _buttons:
		if is_instance_valid(button) and not button.disabled and button.is_visible_in_tree():
			button.grab_focus()
			return
	if close_button != null:
		close_button.grab_focus()


func _price_text(price: int) -> String:
	return "Price: %d" % maxi(1, price)


func _stock_text(count: int) -> String:
	if count < 0:
		return "Unlimited"
	if count == 0:
		return "Sold out"
	return "In stock: %d" % count
