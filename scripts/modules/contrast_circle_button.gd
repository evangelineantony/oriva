# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/contrast_circle_button.gd
# Description: Calibrated circular patch control for Contrast Sensitivity 4-AFC
#              Target and distractors both render identical equal-mean concentric-
#              ring structures around base_luminance (0.24), differing strictly by
#              controlled contrast modulation amplitude (no color/size/noise cue).
# ==============================================================================
class_name ContrastCircleButton
extends Button

enum FeedbackState {
	NONE,
	CORRECT,
	INCORRECT
}

var is_target_pattern: bool = false
var base_luminance: float = 0.24
var ring_contrast_delta: float = 0.155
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


func configure_stimulus(p_is_target: bool, p_base_lum: float, p_contrast_delta: float) -> void:
	is_target_pattern = p_is_target
	base_luminance = clampf(p_base_lum, 0.05, 0.85)
	ring_contrast_delta = clampf(p_contrast_delta, 0.002, 0.22)
	feedback_state = FeedbackState.NONE
	queue_redraw()


func set_feedback(state: FeedbackState) -> void:
	feedback_state = state
	queue_redraw()


func _has_point(point: Vector2) -> bool:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	return point.distance_to(center) <= radius


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.47

	# Uniform calibrated base disc shared identically by target and distractors
	var base_col := Color(base_luminance, base_luminance, base_luminance, 1.0)
	draw_circle(center, radius, base_col)

	# Identical 7-band equal-mean concentric ring geometry on both target & distractors,
	# varying strictly by controlled contrast delta (no brightness shift or visual noise)
	var light_lum := clampf(base_luminance + ring_contrast_delta, 0.0, 1.0)
	var dark_lum := clampf(base_luminance - ring_contrast_delta, 0.0, 1.0)
	var light_col := Color(light_lum, light_lum, light_lum, 1.0)
	var dark_col := Color(dark_lum, dark_lum, dark_lum, 1.0)

	draw_circle(center, radius * 0.88, light_col)
	draw_circle(center, radius * 0.75, dark_col)
	draw_circle(center, radius * 0.62, light_col)
	draw_circle(center, radius * 0.49, dark_col)
	draw_circle(center, radius * 0.36, light_col)
	draw_circle(center, radius * 0.22, dark_col)
	draw_circle(center, radius * 0.10, light_col)

	# Subtle crisp neutral disc rim so all 4 circles stay identically framed
	draw_arc(center, radius, 0.0, TAU, 72, Color(0.32, 0.34, 0.33, 0.55), 1.5, true)

	# Post-response interface feedback ring (shown ONLY after user selects a circle)
	if feedback_state == FeedbackState.CORRECT:
		draw_arc(center, radius + 7.0, 0.0, TAU, 72, Color(0.207843, 0.282353, 0.239216, 1.0), 4.0, true)
		draw_arc(center, radius + 11.0, 0.0, TAU, 72, Color(0.945098, 0.898039, 0.807843, 0.9), 2.0, true)
	elif feedback_state == FeedbackState.INCORRECT:
		draw_arc(center, radius + 7.0, 0.0, TAU, 72, Color(0.85098, 0.294118, 0.207843, 1.0), 4.0, true)
