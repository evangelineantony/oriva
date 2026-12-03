# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/oriva_mot_ball.gd
# Description: Interactive Tracking Sphere for ORIVA Module 6 (MOT)
#              Renders clean ORIVA 60:30:10 spheres that become 100% visually
#              identical once tracking highlight disappears.
# ==============================================================================
class_name OrivaMotBall
extends Button

enum BallVisualState {
	NEUTRAL,
	HIGHLIGHTED,
	SELECTED,
	FEEDBACK_HIT,
	FEEDBACK_FALSE_ALARM,
	FEEDBACK_MISSED
}

var ball_index: int = 0
var is_designated_target: bool = false
var center_pos: Vector2 = Vector2.ZERO
var velocity: Vector2 = Vector2.ZERO
var sphere_radius: float = 38.0
var turn_phase: float = 0.0
var turn_freq: float = 1.6
var visual_state: BallVisualState = BallVisualState.NEUTRAL


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	add_theme_stylebox_override("normal", empty)
	add_theme_stylebox_override("hover", empty)
	add_theme_stylebox_override("pressed", empty)
	add_theme_stylebox_override("disabled", empty)
	add_theme_stylebox_override("focus", empty)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(sphere_radius * 2.4, sphere_radius * 2.4)
	size = custom_minimum_size


func set_sphere_radius(r: float) -> void:
	sphere_radius = r
	custom_minimum_size = Vector2(r * 2.5, r * 2.5)
	size = custom_minimum_size
	position = center_pos - (size * 0.5)
	queue_redraw()


func set_center_pos(pos: Vector2) -> void:
	center_pos = pos
	position = center_pos - (size * 0.5)


func set_visual_state(st: BallVisualState) -> void:
	visual_state = st
	queue_redraw()


func _has_point(point: Vector2) -> bool:
	return point.distance_to(size * 0.5) <= sphere_radius * 1.18


func _draw() -> void:
	var c := size * 0.5
	var r := sphere_radius
	var cream := Color(0.945098, 0.898039, 0.807843, 1.0)
	var juniper := Color(0.207843, 0.282353, 0.239216, 1.0)
	var juniper_edge := Color(0.141176, 0.196078, 0.164706, 1.0)
	var sriracha := Color(0.85098, 0.294118, 0.207843, 1.0)

	match visual_state:
		BallVisualState.NEUTRAL:
			draw_circle(c, r, juniper)
			draw_arc(c, r, 0.0, TAU, 48, juniper_edge, 2.5, true)
			draw_circle(c, r * 0.28, cream)
		BallVisualState.HIGHLIGHTED:
			draw_arc(c, r + 8.0, 0.0, TAU, 48, sriracha, 3.5, true)
			draw_circle(c, r, sriracha)
			draw_arc(c, r, 0.0, TAU, 48, juniper_edge, 2.5, true)
			draw_circle(c, r * 0.30, cream)
		BallVisualState.SELECTED:
			draw_arc(c, r + 6.0, 0.0, TAU, 48, juniper_edge, 2.5, true)
			draw_circle(c, r, sriracha)
			draw_arc(c, r, 0.0, TAU, 48, cream, 3.0, true)
			draw_circle(c, r * 0.30, cream)
		BallVisualState.FEEDBACK_HIT:
			draw_circle(c, r, juniper)
			draw_arc(c, r + 6.0, 0.0, TAU, 48, sriracha, 4.0, true)
			draw_circle(c, r * 0.34, cream)
		BallVisualState.FEEDBACK_FALSE_ALARM:
			draw_circle(c, r, Color(0.55, 0.18, 0.14, 1.0))
			draw_arc(c, r, 0.0, TAU, 48, cream, 2.0, true)
		BallVisualState.FEEDBACK_MISSED:
			draw_circle(c, r, juniper)
			draw_arc(c, r + 7.0, 0.0, TAU, 48, sriracha, 3.5, true)
			draw_arc(c, r * 0.48, 0.0, TAU, 32, cream, 2.5, true)
