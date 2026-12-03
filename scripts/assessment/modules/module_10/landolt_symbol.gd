# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_10/landolt_symbol.gd
# Description: Mathematically precise, calibrated Landolt C stimulus drawing node
# Standard: Zero glow, sharp boundaries, pure black contrast
# ==============================================================================
class_name LandoltSymbol
extends Control

@export var symbol_diameter: float = 160.0
@export var stroke_width: float = 32.0
@export var gap_size: float = 32.0
@export var orientation: String = "UP" # "UP", "RIGHT", "DOWN", "LEFT"
@export var symbol_color: Color = Color(1.0, 1.0, 1.0, 1.0)


func _draw() -> void:
	var center := size * 0.5
	var radius := (symbol_diameter - stroke_width) * 0.5
	if radius <= 0.0 or stroke_width <= 0.0:
		return

	# Calculate true angular width of the gap in radians (genuine Landolt C down to resolution limit)
	var gap_angle := clampf(gap_size / maxf(radius, 0.25), 0.12, PI * 0.85)
	var gap_center_angle := 0.0

	match orientation:
		"UP":
			gap_center_angle = -PI * 0.5 # 270 deg / pointing upwards (-Y)
		"RIGHT":
			gap_center_angle = 0.0       # 0 deg / pointing right (+X)
		"DOWN":
			gap_center_angle = PI * 0.5  # 90 deg / pointing downwards (+Y)
		"LEFT":
			gap_center_angle = PI        # 180 deg / pointing left (-X)

	var start_angle := gap_center_angle + (gap_angle * 0.5)
	var end_angle := gap_center_angle + TAU - (gap_angle * 0.5)

	if symbol_diameter >= 22.0:
		draw_arc(center, radius, start_angle, end_angle, 72, symbol_color, stroke_width, true)
	else:
		# Exact annular sector polygon preserves flat radial gap walls down to tiny sizes
		var r_in := maxf(0.45, radius - stroke_width * 0.5)
		var r_out := radius + stroke_width * 0.5
		var segs := 48
		var pts := PackedVector2Array()
		pts.resize((segs + 1) * 2)
		for i in range(segs + 1):
			var t := float(i) / float(segs)
			var ang := lerpf(start_angle, end_angle, t)
			var dir := Vector2(cos(ang), sin(ang))
			pts[i] = center + dir * r_out
			pts[(segs * 2 + 1) - i] = center + dir * r_in
		draw_colored_polygon(pts, symbol_color)

