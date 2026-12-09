class_name FloatingTextStyle
extends Resource

## How one kind of floating text looks and moves: damage, crit, hurt, heal, bark. One .tres per style
## in Resources/FloatingText/. Sizes and speeds are in UI canvas units (the 1152x648 canvas), so they
## look the same at any window size. Tune them in the inspector, also while the game runs (remote
## inspector). See docs/effects.md

## Fill colour once the flash is over
@export var color := Color.WHITE
## Colour on the hit frame, fading to color over flash_time
@export var flash_color := Color.WHITE
@export var flash_time := 0.06
@export var outline_color := Color.BLACK
## Canvas units per pixel of the font (editundo, drawn at 16). Snapped so a font pixel is a whole
## number of screen pixels, which keeps it crisp: 1.2 is 2 screen pixels at 1080p
@export var pixel_size := 1.2
## Seconds on screen
@export var lifetime := 0.75
## Put before and after the text, such as "+" for heals
@export var prefix := ""
@export var suffix := ""
## Higher draws on top of lower; newer draws on top of older with the same z
@export var z := 0

@export_group("Pop")
## Scale on the hit frame
@export var pop_from := 0.4
## Biggest scale, reached pop_in_time after the hit
@export var pop_peak := 1.35
@export var pop_in_time := 0.07
## Seconds from the peak back to full size, with a small dip below
@export var settle_time := 0.12
## Stretch while shooting out, then a wide wobble that dies down. 0 is none
@export var squash := 0.12
## Degrees of tilt that springs back to straight. 0 is none
@export var tilt_deg := 0.0

@export_group("Motion")
## Upward speed at launch, canvas units per second, picked between min and max
@export var launch_speed_min := 168.0
@export var launch_speed_max := 204.0
## Largest sideways speed at launch, either way
@export var side_speed := 54.0
## Pull down, canvas units per second squared. 0 keeps rising
@export var gravity := 480.0
## How fast speed dies down, per second
@export var drag := 2.5
## Random jitter at the start, canvas units, dying down over shake_time
@export var shake := 0.0
@export var shake_time := 0.15
## Barks: where the text sits above the speaker's origin, in metres
@export var world_offset := Vector3.ZERO
## A slow up-down float while the text lingers, canvas units each way. 0: none
@export var bob_amplitude := 0.0
## Up-down floats per second
@export var bob_speed := 0.5

@export_group("Exit")
## Seconds at the end in which it shrinks and fades
@export var fade_time := 0.18
## Scale at the very end
@export var end_scale := 0.6

@export_group("Letters")
## Seconds between letters hopping in one by one. 0 shows the text at once
@export var letter_stagger := 0.0
## How high each letter hops, in font pixels
@export var letter_hop := 3.0

@export_group("Amount")
## How much bigger hits look than reference_damage (FloatingTexts): 1 + gain * log10(amount / reference)
@export var magnitude_gain := 0.35
## Seconds after a number appears in which more of the same style on the same target add to it. 0 is off
@export var merge_window := 0.0
