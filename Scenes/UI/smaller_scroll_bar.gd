extends HScrollBar

func _ready() -> void:
	var track := get_theme_stylebox("scroll") as StyleBoxTexture
	track.expand_margin_top = -20
	track.expand_margin_bottom = -20
