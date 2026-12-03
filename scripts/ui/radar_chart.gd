# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/ui/radar_chart.gd
# Description: Professional 10-Axis Sensory Performance Profile Radar / Spider Chart
# Standard: ORIVA 60:30:10 Nugent Cream (#F1E5CE), Juniper Velvet (#35483D), Sriracha Red (#D94B35)
# ==============================================================================
class_name RadarChart
extends Control

# Palette (ORIVA 60:30:10 — Deep Juniper surface inside Cream page, Cream grid/series, Sriracha Red peak)
const COLOR_BG_PANEL := Color(0.152941, 0.215686, 0.180392, 1.0)  # Deep Juniper Velvet #27372E
const COLOR_GRID_LINE := Color(0.945098, 0.898039, 0.807843, 0.22) # Nugent Cream 22%
const COLOR_GRID_OUTER := Color(0.945098, 0.898039, 0.807843, 0.62)# Nugent Cream 62%
const COLOR_AXIS_LINE := Color(0.945098, 0.898039, 0.807843, 0.28) # Nugent Cream 28%
const COLOR_SERIES_FILL := Color(0.945098, 0.898039, 0.807843, 0.20)# Nugent Cream 20%
const COLOR_SERIES_STROKE := Color(0.945098, 0.898039, 0.807843, 0.94)# Nugent Cream 94%
const COLOR_POINT_CORE := Color(0.207843, 0.282353, 0.239216, 1.0) # Juniper Velvet #35483D
const COLOR_ACCENT_PEAK := Color(0.85098, 0.294118, 0.207843, 1.0) # Sriracha Red #D94B35
const COLOR_TEXT_LABEL := Color(0.980392, 0.956863, 0.909804, 1.0) # Bright Cream
const COLOR_TEXT_SUB := Color(0.945098, 0.898039, 0.807843, 0.56)  # Muted Cream
const COLOR_TEXT_VALUE := Color(0.945098, 0.898039, 0.807843, 1.0) # Nugent Cream

const AXIS_TITLES: Array[String] = [
	"1. Contrast",
	"2. Near-Far",
	"3. Target Capture",
	"4. Depth Sens.",
	"5. Perception Span",
	"6. MOT",
	"7. Reaction Time",
	"8. Peripheral",
	"9. Go / No-Go",
	"10. Visual Clarity"
]

var _scores: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _raw_labels: Array[String] = ["-", "-", "-", "-", "-", "-", "-", "-", "-", "-"]
var _completed_mask: Array[bool] = [false, false, false, false, false, false, false, false, false, false]
var _peak_index: int = -1

var _font: Font = null


func _ready() -> void:
	custom_minimum_size = Vector2(520, 520)
	_font = ThemeDB.fallback_font


## Sets the 10 module normalized scores (0.0 to 100.0) and raw measurement strings
func set_module_data(scores: Array[float], raw_labels: Array[String], completed_mask: Array[bool]) -> void:
	_scores = scores.duplicate()
	_raw_labels = raw_labels.duplicate()
	_completed_mask = completed_mask.duplicate()
	
	# Determine peak module
	_peak_index = -1
	var highest := -1.0
	for i in range(_scores.size()):
		if i < _completed_mask.size() and _completed_mask[i]:
			if _scores[i] > highest:
				highest = _scores[i]
				_peak_index = i
				
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.315
	var num_axes := AXIS_TITLES.size()
	if num_axes == 0:
		return

	if not _font:
		_font = ThemeDB.fallback_font

	var angle_step := (PI * 2.0) / float(num_axes)
	var start_angle := -PI * 0.5 # Start at 12 o'clock

	# 1. Draw Concentric Reference Rings (20%, 40%, 60%, 80%, 100%)
	var ring_fractions := [0.2, 0.4, 0.6, 0.8, 1.0]
	for r_frac in ring_fractions:
		var ring_pts: PackedVector2Array = []
		for a_idx in range(num_axes):
			var a := start_angle + float(a_idx) * angle_step
			ring_pts.append(center + Vector2(cos(a), sin(a)) * (radius * r_frac))
		
		# Close ring polygon
		ring_pts.append(ring_pts[0])
		var line_color := COLOR_GRID_OUTER if r_frac >= 0.99 else COLOR_GRID_LINE
		var line_width := 1.5 if r_frac >= 0.99 else 1.0
		draw_polyline(ring_pts, line_color, line_width, true)

		# Label ring percentage near top vertical axis
		if _font:
			var ring_lbl := "%d" % int(r_frac * 100.0)
			var lbl_pos := center + Vector2(6, -radius * r_frac + 4)
			draw_string(_font, lbl_pos, ring_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COLOR_TEXT_SUB)

	# 2. Draw Spokes / Axis Lines
	for a_idx in range(num_axes):
		var a := start_angle + float(a_idx) * angle_step
		var spoke_end := center + Vector2(cos(a), sin(a)) * radius
		draw_line(center, spoke_end, COLOR_AXIS_LINE, 1.0, true)

	# 3. Draw Data Polygon
	var data_pts: PackedVector2Array = []
	var has_any_completed := false

	for a_idx in range(num_axes):
		var is_done := false
		if a_idx < _completed_mask.size():
			is_done = _completed_mask[a_idx]
		
		var sc := 0.0
		if is_done and a_idx < _scores.size():
			sc = clampf(_scores[a_idx], 5.0, 100.0) # minimum visual baseline
			has_any_completed = true
		else:
			sc = 0.0 # Origin if not attempted

		var a := start_angle + float(a_idx) * angle_step
		var pt := center + Vector2(cos(a), sin(a)) * (radius * (sc / 100.0))
		data_pts.append(pt)

	if has_any_completed and data_pts.size() >= 3:
		# Shaded Polygon
		var closed_polygon := data_pts.duplicate()
		closed_polygon.append(data_pts[0])
		
		# Draw Pewter Mist filled polygon & stroke
		draw_colored_polygon(data_pts, COLOR_SERIES_FILL)
		draw_polyline(closed_polygon, COLOR_SERIES_STROKE, 2.5, true)

	# 4. Draw Vertex Data Points
	for a_idx in range(num_axes):
		var is_done := false
		if a_idx < _completed_mask.size():
			is_done = _completed_mask[a_idx]

		var a := start_angle + float(a_idx) * angle_step
		var pt := data_pts[a_idx]

		if is_done:
			if a_idx == _peak_index:
				# Highlight peak score in Sriracha Red
				draw_circle(pt, 7.5, COLOR_ACCENT_PEAK)
				draw_circle(pt, 4.0, COLOR_BG_PANEL)
				draw_circle(pt, 2.5, COLOR_ACCENT_PEAK)
			else:
				# Cream Data Point
				draw_circle(pt, 5.0, COLOR_SERIES_STROKE)
				draw_circle(pt, 2.5, COLOR_POINT_CORE)
		else:
			# Not attempted indicator at axis base
			draw_circle(center + Vector2(cos(a), sin(a)) * (radius * 0.05), 2.5, COLOR_TEXT_SUB)

	# 5. Draw Axis Labels & Module Values
	if _font:
		for a_idx in range(num_axes):
			var a := start_angle + float(a_idx) * angle_step
			var dir := Vector2(cos(a), sin(a))
			var label_distance := radius + 24.0
			var base_pos := center + dir * label_distance

			var title: String = AXIS_TITLES[a_idx]
			var is_done: bool = _completed_mask[a_idx] if a_idx < _completed_mask.size() else false
			var sc_val: float = _scores[a_idx] if a_idx < _scores.size() else 0.0

			var score_text := "%.0f%%" % sc_val if is_done else "NOT TESTED"
			var val_color := COLOR_ACCENT_PEAK if a_idx == _peak_index else (COLOR_TEXT_VALUE if is_done else COLOR_TEXT_SUB)
			var title_color := COLOR_TEXT_LABEL if is_done else COLOR_TEXT_SUB

			# Alignment based on X position relative to center
			var h_align := HORIZONTAL_ALIGNMENT_CENTER
			var title_offset := Vector2(-60, -10)
			if dir.x > 0.25:
				h_align = HORIZONTAL_ALIGNMENT_LEFT
				title_offset = Vector2(4, -10)
			elif dir.x < -0.25:
				h_align = HORIZONTAL_ALIGNMENT_RIGHT
				title_offset = Vector2(-124, -10)

			draw_string(_font, base_pos + title_offset, title, h_align, 120, 12, title_color)
			draw_string(_font, base_pos + title_offset + Vector2(0, 14), score_text, h_align, 120, 11, val_color)
