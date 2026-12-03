# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/depth_perspective_backdrop.gd
# Description: Draws subtle receding perspective depth corridor & horizon line
#              inside Module 3 DepthArena to establish clear 3D visual distinction
#              from Module 2 (Contrast Sensitivity).
# ==============================================================================
extends Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 10.0 or h <= 10.0:
		return

	var horizon_y := h * 0.22
	var floor_y := h * 0.92
	var line_col := Color(0.207843, 0.282353, 0.239216, 0.16)
	var strong_col := Color(0.207843, 0.282353, 0.239216, 0.26)

	# Horizon line & outer frame
	draw_line(Vector2(w * 0.08, horizon_y), Vector2(w * 0.92, horizon_y), strong_col, 1.5, true)
	draw_line(Vector2(w * 0.04, floor_y), Vector2(w * 0.96, floor_y), line_col, 1.2, true)

	# Receding perspective floor depth lines toward vanishing center
	var vp := Vector2(w * 0.5, horizon_y - h * 0.16)
	for frac in [0.12, 0.30, 0.50, 0.70, 0.88]:
		var bottom_pt := Vector2(w * frac, floor_y)
		var top_pt := bottom_pt.lerp(vp, 0.76)
		draw_line(bottom_pt, top_pt, line_col, 1.2, true)

	# Horizontal distance rungs
	for t in [0.28, 0.55, 0.80]:
		var y := lerpf(horizon_y, floor_y, t)
		var pad := lerpf(w * 0.10, w * 0.04, t)
		draw_line(Vector2(pad, y), Vector2(w - pad, y), Color(0.207843, 0.282353, 0.239216, 0.10), 1.0, true)
