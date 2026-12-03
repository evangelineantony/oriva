# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/depth_target_button.gd
# Description: Modular Depth Stimulus Target for Module 3: Depth Perception
#              Distinct from Module 2's concentric rings: renders a convex 3D
#              depth-shaded sphere above a perspective ground cast shadow + subtle
#              horizon elevation cue driven strictly by optic scale & depth cue
#              (identical albedo across all 4 targets in 2D pictorial mode).
# ==============================================================================
class_name DepthTargetButton
extends Button

enum FeedbackState {
	NONE,
	CORRECT,
	INCORRECT
}

var is_odd_target: bool = false
var depth_cue: String = "REF" # "CLOSER", "FARTHER", "REF"
var base_diameter_px: float = 156.0
var depth_scale: float = 1.0
var stereo_mode: int = Module3DepthConfig.DepthDisplayMode.SIMULATED_2D_PICTORIAL
var stereo_disparity_px: float = 0.0
var feedback_state: FeedbackState = FeedbackState.NONE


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


func configure_target(
	p_is_odd: bool,
	p_cue: String,
	p_base_diameter_px: float,
	p_disparity_pct: float,
	p_stereo_mode: int = Module3DepthConfig.DepthDisplayMode.SIMULATED_2D_PICTORIAL
) -> void:
	is_odd_target = p_is_odd
	depth_cue = p_cue if p_is_odd else "REF"
	base_diameter_px = p_base_diameter_px
	stereo_mode = p_stereo_mode
	feedback_state = FeedbackState.NONE

	if not p_is_odd:
		depth_scale = 1.0
		stereo_disparity_px = 0.0
	elif p_cue == Module3DepthConfig.CUE_CLOSER:
		depth_scale = 1.0 + (p_disparity_pct / 100.0)
		stereo_disparity_px = -(p_disparity_pct * 0.4)
	else:
		depth_scale = 1.0 / (1.0 + (p_disparity_pct / 100.0))
		stereo_disparity_px = (p_disparity_pct * 0.4)

	queue_redraw()


func set_feedback(state: FeedbackState) -> void:
	feedback_state = state
	queue_redraw()


func _get_sphere_center() -> Vector2:
	var base_c := size * 0.5
	# Subtle perspective vertical ground-plane offset: closer drops slightly forward; farther sits toward horizon
	var y_offset := clampf((1.0 - depth_scale) * 26.0, -18.0, 18.0)
	return Vector2(base_c.x, base_c.y + y_offset)


func _has_point(point: Vector2) -> bool:
	var center := _get_sphere_center()
	var hit_r := clampf((base_diameter_px * depth_scale) * 0.52, 56.0, minf(size.x, size.y) * 0.5)
	return point.distance_to(center) <= hit_r


func _draw() -> void:
	var center := _get_sphere_center()
	var radius := clampf((base_diameter_px * depth_scale) * 0.5, 22.0, minf(size.x, size.y) * 0.42)

	# 1. Perspective cast floor shadow (ellipse below sphere, identical color law for all targets)
	var shadow_y := center.y + radius + clampf(radius * 0.24, 10.0, 22.0)
	var shadow_rx := radius * 0.88
	var shadow_ry := radius * 0.22
	_draw_filled_ellipse(Vector2(center.x, shadow_y), Vector2(shadow_rx, shadow_ry), Color(0.207843, 0.282353, 0.239216, 0.22))
	_draw_filled_ellipse(Vector2(center.x, shadow_y), Vector2(shadow_rx * 0.62, shadow_ry * 0.62), Color(0.141176, 0.196078, 0.164706, 0.20))

	# 2. Convex 3D shaded neutral sphere (NO concentric target rings/spirals)
	var base_col := Color(0.243, 0.275, 0.259, 1.0)     # Deep neutral juniper-slate
	var mid_col := Color(0.325, 0.365, 0.345, 1.0)      # Smooth spherical volume
	var spec_col := Color(0.56, 0.60, 0.57, 0.42)       # Subtle specular curvature highlight
	var rim_col := Color(0.141176, 0.196078, 0.164706, 0.85)

	draw_circle(center, radius, base_col)
	draw_circle(center + Vector2(-radius * 0.14, -radius * 0.14), radius * 0.72, mid_col)
	draw_circle(center + Vector2(-radius * 0.30, -radius * 0.30), radius * 0.34, spec_col)
	draw_circle(center + Vector2(-radius * 0.36, -radius * 0.36), maxf(3.0, radius * 0.12), Color(0.945098, 0.898039, 0.807843, 0.30))
	draw_arc(center, radius, 0.0, TAU, 72, rim_col, 1.8, true)

	# 3. Delicate equatorial depth-axis hairline (distinct depth reticle, zero spirals)
	var tick := maxf(5.0, radius * 0.14)
	draw_line(center + Vector2(-tick, 0.0), center + Vector2(tick, 0.0), Color(0.945098, 0.898039, 0.807843, 0.22), 1.3, true)
	draw_line(center + Vector2(0.0, -tick), center + Vector2(0.0, tick), Color(0.945098, 0.898039, 0.807843, 0.22), 1.3, true)

	# 4. Post-response feedback ring (drawn ONLY after selection)
	if feedback_state == FeedbackState.CORRECT:
		draw_arc(center, radius + 7.0, 0.0, TAU, 72, Color(0.207843, 0.282353, 0.239216, 1.0), 4.0, true)
		draw_arc(center, radius + 11.0, 0.0, TAU, 72, Color(0.945098, 0.898039, 0.807843, 0.9), 2.0, true)
	elif feedback_state == FeedbackState.INCORRECT:
		draw_arc(center, radius + 7.0, 0.0, TAU, 72, Color(0.85098, 0.294118, 0.207843, 1.0), 4.0, true)


func _draw_filled_ellipse(center: Vector2, radii: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	var segs := 32
	for i in range(segs):
		var ang := (float(i) / float(segs)) * TAU
		pts.append(center + Vector2(cos(ang) * radii.x, sin(ang) * radii.y))
	draw_colored_polygon(pts, col)
