class_name BodyShapes
extends Node3D

## Goes on the root of a worn item's scene (chest, legs, shoes, hats). Each slider is how much of
## one of the skeleton model's blend shapes this item uses, so the body does not poke through it.
## When several items use the same shape, the highest value wins. Only the bottom hat of the
## stack counts; hats stacked on it, and hats on enemies, leave the body alone. The shapes are
## fixed by the model (Skelly.glb); none are added here. Only read by EquipmentVisuals, nothing
## runs on its own

@export_range(0.0, 1.0, 0.01) var hide_shoulder_blades := 0.0
@export_range(0.0, 1.0, 0.01) var rib_cage_smaller := 0.0
@export_range(0.0, 1.0, 0.01) var hips_smaller := 0.0
@export_range(0.0, 1.0, 0.01) var thigh_bone_in := 0.0
@export_range(0.0, 1.0, 0.01) var feet_shrink := 0.0
@export_range(0.0, 1.0, 0.01) var feet_hide := 0.0
@export_range(0.0, 1.0, 0.01) var clavicles_smaller := 0.0

## Blend shape name on the model -> the slider above
const SHAPES: Dictionary[StringName, StringName] = {
	&"HideShoulderBlades": &"hide_shoulder_blades",
	&"RibCageSmaller": &"rib_cage_smaller",
	&"HipsSmaller": &"hips_smaller",
	&"ThighBoneIn": &"thigh_bone_in",
	&"Feetshrink": &"feet_shrink",
	&"FeetHide": &"feet_hide",
	&"ClaviclesSmaller": &"clavicles_smaller",
}
