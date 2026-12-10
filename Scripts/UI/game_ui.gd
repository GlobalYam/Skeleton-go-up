class_name GameUI
extends Control

signal modal_closed

@onready var dialogue_box: VBoxContainer = $DialogueBox
@onready var dialogue_label: RichTextLabel = $DialogueBox/HBoxContainer/DialogueLabel
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var hud: HUD = $HUD
@onready var dialogue_timer: Timer = %DialogueTimer
@onready var inventory: InventoryPanel = $Inventory
@onready var shop_panel: ShopPanel = $ShopPanel
@onready var ring_shop_panel: RingShopPanel = $RingShopPanel
@onready var reward_panel: RewardUI = $RewardPanel
@onready var weapon_rack_panel: WeaponRackPanel = $WeaponRackPanel

var _active_modal: Control

@export var duration_per_character: float = 0.03

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	hide_all()
	if not reward_panel.close_requested.is_connected(_on_reward_close_requested):
		reward_panel.close_requested.connect(_on_reward_close_requested)
	if not shop_panel.close_requested.is_connected(_on_shop_close_requested):
		shop_panel.close_requested.connect(_on_shop_close_requested)
	if not ring_shop_panel.close_requested.is_connected(close_ring_shop):
		ring_shop_panel.close_requested.connect(close_ring_shop)
	if not weapon_rack_panel.close_requested.is_connected(close_weapon_rack):
		weapon_rack_panel.close_requested.connect(close_weapon_rack)
	if not pause_menu.resume_requested.is_connected(close_pause):
		pause_menu.resume_requested.connect(close_pause)

func _input(event: InputEvent) -> void:
	# Record the device before any UI branch can mark the event handled.
	InputManager.observe_event(event)
	var cancel := event.is_action_pressed("ui_cancel")
	var pause := event.is_action_pressed("pause")
	var inventory_key := event.is_action_pressed("toggle_inventory")
	if not (cancel or pause or inventory_key):
		return
	# No UI over the loading screen or a room fade: pausing there unpaused the load (2026-12-10)
	if _ui_blocked():
		get_viewport().set_input_as_handled()
		return

	# Esc is both ui_cancel and pause, so it is handled once here: back one screen, or open pause
	if cancel or pause:
		if back():
			get_viewport().set_input_as_handled()
			return
		if pause:
			open_pause()
			get_viewport().set_input_as_handled()
		return

	if inventory_key:
		if inventory.visible:
			hide_inventory()
			get_viewport().set_input_as_handled()
			return
		if is_modal_open() or (pause_menu != null and pause_menu.visible):
			return
		show_inventory()
		get_viewport().set_input_as_handled()

func is_modal_open() -> bool:
	return _active_modal != null

## The UI's back stack is at most three screens deep: gameplay, then one panel or the pause menu,
## then a pause sub-screen (settings or the quit warning). back() closes the top one and returns
## true, or returns false at gameplay. Every Esc, B and Start press goes through it (docs/ui.md)
func back() -> bool:
	if pause_menu.visible:
		if not pause_menu.back():
			close_pause()
		return true
	if inventory.visible:
		hide_inventory()
		return true
	if _active_modal != null:
		close_modal(_active_modal)
		return true
	return false

func _ui_blocked() -> bool:
	return LoadingScreen.is_loading() or TransitionScreen.is_fading()

func open_pause() -> void:
	if is_modal_open() or pause_menu.visible:
		return
	pause_menu.open()
	_apply()

func close_pause() -> void:
	pause_menu.close()
	_apply()

## Sets the tree's pause and the HUD from what is open, never by flipping them, so they can't
## drift. The loading screen owns the pause while it loads
func _apply() -> void:
	hud.visible = not pause_menu.visible
	if not LoadingScreen.is_loading():
		get_tree().paused = _active_modal != null or pause_menu.visible

func open_modal(panel: Control) -> void:
	if panel == null or _active_modal == panel:
		return
	# The pause menu is a separate pause owner; never stack a modal on top of it.
	if pause_menu != null and pause_menu.visible:
		return
	if _active_modal != null:
		_active_modal.hide()
	_active_modal = panel
	panel.show()
	hide_interact_icon()
	hide_interaction_prompt()
	_apply()
	# Deferred so InputManager has processed the controller press that opened
	# this panel before deciding whether the controller should own the focus.
	_focus_panel.call_deferred(panel)

func close_modal(panel: Control) -> void:
	if panel == null or _active_modal != panel:
		return
	panel.hide()
	_active_modal = null
	_apply()
	get_viewport().gui_release_focus()
	modal_closed.emit()

## Gives a controller the first useful control in a panel. Panels can expose
## focus_first() when their first control is more specific than tree order.
func _focus_panel(panel: Control) -> void:
	if panel == null or not InputManager.using_controller:
		return
	if panel.has_method("focus_first"):
		panel.call_deferred("focus_first")
	else:
		var first := panel.find_next_valid_focus()
		if first != null:
			first.grab_focus.call_deferred()

func hide_all() -> void:
	hide_dialogue_box()
	hide_interact_icon()
	hide_interaction_prompt()
	if _active_modal != null:
		close_modal(_active_modal)
	inventory.hide()
	reward_panel.hide()
	shop_panel.hide()
	ring_shop_panel.hide()
	weapon_rack_panel.hide()

func show_interact_icon() -> void:
	hud.show_interact_icon()

func hide_interact_icon() -> void:
	hud.hide_interact_icon()

func show_interaction_prompt(text: String, data: Dictionary = {}) -> void:
	hud.show_interaction_prompt(text, data)

func hide_interaction_prompt() -> void:
	hud.hide_interaction_prompt()

func show_dialogue_box() -> void:
	dialogue_box.show()
	dialogue_timer.start()

func hide_dialogue_box() -> void:
	dialogue_box.hide()

func show_inventory() -> void:
	if is_modal_open() or (pause_menu != null and pause_menu.visible):
		return
	open_modal(inventory)

func hide_inventory() -> void:
	if _active_modal == inventory:
		close_modal(inventory)
	else:
		inventory.hide()
		get_viewport().gui_release_focus()

func show_chest(chest: LootChest) -> void:
	if is_modal_open() or (pause_menu != null and pause_menu.visible):
		return
	if reward_panel.open(chest):
		open_modal(reward_panel)

func close_chest() -> void:
	close_modal(reward_panel)

func _on_reward_close_requested() -> void:
	close_chest()

func show_shop(shopkeeper: Shopkeeper) -> void:
	if is_modal_open() or (pause_menu != null and pause_menu.visible):
		return
	if shop_panel.open(shopkeeper):
		open_modal(shop_panel)

func close_shop() -> void:
	close_modal(shop_panel)

func _on_shop_close_requested() -> void:
	close_shop()

func show_ring_shop() -> void:
	if is_modal_open() or (pause_menu != null and pause_menu.visible):
		return
	if ring_shop_panel.open():
		open_modal(ring_shop_panel)

func close_ring_shop() -> void:
	close_modal(ring_shop_panel)

func show_weapon_rack(rack: WeaponRack) -> void:
	if is_modal_open() or (pause_menu != null and pause_menu.visible):
		return
	if weapon_rack_panel.open(rack):
		open_modal(weapon_rack_panel)

func close_weapon_rack() -> void:
	close_modal(weapon_rack_panel)

func inventory_full():
	DebugUI.print("Backpack full")


func dialogue_label_text(text: String) -> void:
	dialogue_label.text = text
	dialogue_label.visible_ratio = 0.0
	
	var total_duration: float = text.length() * duration_per_character
	
	var tween: Tween = create_tween()
	tween.tween_property(dialogue_label, "visible_ratio", 1.0, total_duration)


func _on_dialogue_timer_timeout() -> void:
	hide_dialogue_box()
