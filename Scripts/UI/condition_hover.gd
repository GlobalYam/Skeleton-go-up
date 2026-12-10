class_name ConditionHover
extends CanvasLayer

## Shows what a condition does while the mouse is over its name in a RichTextLabel whose text came
## from ConditionText.with_links(): a small panel next to the mouse with the condition's definition
## ("Rush: +10 move-speed and +10 attack-velocity. (Does not stack)"), conditions in it coloured
## too. One per label: ConditionHover.attach(label). Used by the inventory and the chest cards

## Width the definition wraps at, in pixels
const WIDTH := 320.0
## Gap between the mouse and the panel
const OFFSET := Vector2(18, 18)

var _label: RichTextLabel
var _panel: PanelContainer
var _text: RichTextLabel

## Makes the label's condition names show their definitions on hover. The label lets the mouse
## through to what is under it (PASS), so a card can still be clicked on its text
static func attach(label: RichTextLabel) -> ConditionHover:
	if label == null:
		return null
	var hover := ConditionHover.new()
	hover._label = label
	label.add_child(hover)
	return hover

func _ready() -> void:
	# Above the panels the labels sit in
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_label.meta_underlined = false
	_label.meta_hover_started.connect(_on_hover_started)
	_label.meta_hover_ended.connect(_on_hover_ended)
	_label.visibility_changed.connect(_hide)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.06, 0.07, 0.95)
	style.border_color = Color(0.8, 0.76, 0.62, 0.6)
	style.set_border_width_all(2)
	style.set_content_margin_all(10)
	_panel.add_theme_stylebox_override(&"panel", style)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = WIDTH
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_color_override(&"default_color", Color(0.92, 0.9, 0.85))
	_panel.add_child(_text)
	add_child(_panel)
	_panel.hide()

func _on_hover_started(meta: Variant) -> void:
	var key := str(meta)
	if not key.begins_with("condition:"):
		return
	var data := ConditionText.find(key.trim_prefix("condition:"))
	if data == null:
		return
	_text.text = ConditionText.with_links(data.get_definition())
	_panel.reset_size()
	_panel.show()
	_place.call_deferred()

func _on_hover_ended(_meta: Variant) -> void:
	_hide()

func _hide() -> void:
	if _panel:
		_panel.hide()

## Next to the mouse, kept inside the screen
func _place() -> void:
	if not _panel.visible:
		return
	_panel.reset_size()
	var screen := get_viewport().get_visible_rect().size
	var at := get_viewport().get_mouse_position() + OFFSET
	at.x = minf(at.x, screen.x - _panel.size.x)
	at.y = minf(at.y, screen.y - _panel.size.y)
	_panel.position = at.max(Vector2.ZERO)
