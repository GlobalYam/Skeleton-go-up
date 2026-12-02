@tool
class_name EdgeOutlineEffect
extends CompositorEffect

## Experimental: outlines everything on screen from the depth buffer, one game pixel wide, wherever
## something stands in front of something further away (characters, props, walls against the sky).
## Put it on the same Compositor as the PixelateEffect, before it, and set pixelate so the lines
## use its blocks. Debug key O (debug menu open) switches it on and off

const SHADER_PATH := "res://Scripts/Rendering/edge_outline.glsl"

## The pixelation whose blocks the lines follow. Empty: one screen pixel
@export var pixelate: PixelateEffect
@export var line_color := Color(0.0, 0.0, 0.0, 1.0)
## How much nearer a neighbouring block must be to draw a line, as a share of the distance:
## 0.005 is 0.5 %. Lower draws lines at smaller steps (more lines inside objects), higher fewer
@export_range(0.001, 0.5, 0.001) var threshold := 0.005

var _rd: RenderingDevice
var _shader: RID
var _pipeline: RID
var _sampler: RID


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	_rd = RenderingServer.get_rendering_device()
	RenderingServer.call_on_render_thread(_create_pipeline)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _sampler.is_valid():
			_rd.free_rid(_sampler)
		if _shader.is_valid():
			_rd.free_rid(_shader)


func _create_pipeline() -> void:
	if _rd == null:
		return # Compatibility renderer or headless: no RenderingDevice
	var shader_file := load(SHADER_PATH) as RDShaderFile
	_shader = _rd.shader_create_from_spirv(shader_file.get_spirv())
	if _shader.is_valid():
		_pipeline = _rd.compute_pipeline_create(_shader)
	var state := RDSamplerState.new()
	state.min_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	state.mag_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	_sampler = _rd.sampler_create(state)


func _render_callback(callback_type: int, render_data: RenderData) -> void:
	if callback_type != EFFECT_CALLBACK_TYPE_POST_TRANSPARENT or not _pipeline.is_valid():
		return
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null:
		return
	var size := buffers.get_internal_size()
	if size.x == 0 or size.y == 0:
		return

	var block := 1.0
	if pixelate != null and pixelate.enabled:
		block = maxf(1.0, roundf(pixelate.pixel_size * size.y / 1080.0))
	var push := PackedFloat32Array([
		line_color.r, line_color.g, line_color.b, line_color.a,
		size.x, size.y, block, threshold,
		0.0, 0.0, 0.0, 0.0,
	]).to_byte_array()
	var groups := Vector2i((size.x - 1) / 8 + 1, (size.y - 1) / 8 + 1)

	for view in buffers.get_view_count():
		var image := RDUniform.new()
		image.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		image.binding = 0
		image.add_id(buffers.get_color_layer(view))
		var depth := RDUniform.new()
		depth.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		depth.binding = 1
		depth.add_id(_sampler)
		depth.add_id(buffers.get_depth_layer(view))
		var uniform_set := UniformSetCacheRD.get_cache(_shader, 0, [image, depth])

		var list := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(list, _pipeline)
		_rd.compute_list_bind_uniform_set(list, uniform_set, 0)
		_rd.compute_list_set_push_constant(list, push, push.size())
		_rd.compute_list_dispatch(list, groups.x, groups.y, 1)
		_rd.compute_list_end()
