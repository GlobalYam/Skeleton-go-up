@tool
class_name RTPopIn
extends RichTextEffect

## Letters that appear one by one, each with a small hop: [pop stagger=0.03 h=3 dur=0.2]text[/pop].
## stagger: seconds between letters; h: hop height in font pixels; dur: seconds of one hop. Used by
## FloatingText when its style has a letter_stagger. See docs/effects.md

var bbcode := "pop"

func _process_custom_fx(fx: CharFXTransform) -> bool:
	var stagger := float(fx.env.get("stagger", 0.03))
	var h := float(fx.env.get("h", 3.0))
	var dur := float(fx.env.get("dur", 0.2))
	var t := fx.elapsed_time - fx.relative_index * stagger
	if t <= 0.0:
		fx.color.a = 0.0
		return true
	var k := clampf(t / dur, 0.0, 1.0)
	# Up and back down, landing a little early; whole font pixels so the letter stays crisp
	fx.offset.y -= roundf(h * sin(PI * k) * (1.0 - 0.3 * k))
	# Quick fade in over the first quarter of the hop
	fx.color.a *= clampf(k * 4.0, 0.0, 1.0)
	return true
