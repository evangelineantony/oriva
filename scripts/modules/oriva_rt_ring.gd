# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/oriva_rt_ring.gd
# Description: Touch/Mouse Response Ring Control for Module 7: Reaction Time
#              Supports press-hold detection, lift release detection, and
#              high-contrast ORIVA Sriracha Red stimulus onset.
# ==============================================================================
class_name OrivaRtRing
extends Control

signal ring_pressed(ring_index: int)
signal ring_released(ring_index: int)

enum RingState {
	IDLE,
	HOLDING,
	STIMULUS_RED,
	FEEDBACK_HIT,
	FEEDBACK_ERROR
}

var ring_index: int = 0
var ring_state: RingState = RingState.IDLE
var caption_text: String = ""
var is_pointer_down: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resized.connect(queue_redraw)


func set_ring_state(st: RingState, caption: String = "") -> void:
	ring_state = st
	caption_text = caption
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var c := size * 0.5
		var max_r := minf(size.x, size.y) * 0.46
		if event.pressed:
			if event.position.distance_to(c) <= max_r:
				is_pointer_down = true
				ring_pressed.emit(ring_index)
		else:
			if is_pointer_down:
				is_pointer_down = false
				ring_released.emit(ring_index)
	elif event is InputEventScreenTouch:
		var c := size * 0.5
		var max_r := minf(size.x, size.y) * 0.46
		if event.pressed:
			if event.position.distance_to(c) <= max_r:
				is_pointer_down = true
				ring_pressed.emit(ring_index)
		else:
			if is_pointer_down:
				is_pointer_down = false
				ring_released.emit(ring_index)


func _draw() -> void:
	var c := size * 0.5
	var r := clampf(minf(size.x, size.y) * 0.36, 76.0, 210.0)
	var cream := Color(0.945098, 0.898039, 0.807843, 1.0)
	var juniper := Color(0.207843, 0.282353, 0.239216, 1.0)
	var juniper_edge := Color(0.141176, 0.196078, 0.164706, 1.0)
	var sriracha := Color(0.85098, 0.294118, 0.207843, 1.0)

	match ring_state:
		RingState.IDLE:
			draw_circle(c, r, Color(0.207843, 0.282353, 0.239216, 0.08))
			draw_arc(c, r, 0.0, TAU, 72, juniper, 7.0, true)
			draw_arc(c, r * 0.62, 0.0, TAU, 56, Color(0.207843, 0.282353, 0.239216, 0.32), 2.0, true)
			draw_circle(c, r * 0.12, Color(0.207843, 0.282353, 0.239216, 0.45))
		RingState.HOLDING:
			draw_circle(c, r, juniper)
			draw_arc(c, r, 0.0, TAU, 72, juniper_edge, 6.0, true)
			draw_arc(c, r * 0.62, 0.0, TAU, 56, Color(0.945098, 0.898039, 0.807843, 0.42), 2.5, true)
			draw_circle(c, r * 0.16, cream)
		RingState.STIMULUS_RED:
			draw_arc(c, r + 14.0, 0.0, TAU, 72, Color(0.85098, 0.294118, 0.207843, 0.40), 5.0, true)
			draw_circle(c, r, sriracha)
			draw_arc(c, r, 0.0, TAU, 72, juniper_edge, 5.0, true)
			draw_circle(c, r * 0.20, cream)
		RingState.FEEDBACK_HIT:
			draw_circle(c, r, juniper)
			draw_arc(c, r + 10.0, 0.0, TAU, 72, sriracha, 5.0, true)
			draw_circle(c, r * 0.20, cream)
		RingState.FEEDBACK_ERROR:
			draw_circle(c, r, Color(0.55, 0.16, 0.12, 1.0))
			draw_arc(c, r, 0.0, TAU, 72, cream, 4.0, true)

	if not caption_text.is_empty():
		var font := get_theme_default_font()
		if font:
			var fsz := int(clampf(r * 0.18, 16.0, 26.0))
			var txt_col := cream if (ring_state != RingState.IDLE) else juniper_edge
			var sz := font.get_string_size(caption_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsz)
			draw_string(font, Vector2(c.x - sz.x * 0.5, c.y + r + fsz + 14.0), caption_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, juniper_edge)
			if ring_state == RingState.HOLDING or ring_state == RingState.STIMULUS_RED:
				var tag := "HOLDING" if ring_state == RingState.HOLDING else "TAP RED"
				var t_sz := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_CENTER, -1, fsz)
				draw_string(font, Vector2(c.x - t_sz.x * 0.5, c.y - r * 0.34), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, txt_col)
