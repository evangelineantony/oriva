# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/assessment_results.gd
# Description: Professional Assessment Battery Progression & Results Card Screen
# Inspired by: Professional Sensory Station sensory profile & progression map
# ==============================================================================
extends Control

@onready var candidate_name_lbl: Label = %CandidateNameLabel
@onready var session_id_lbl: Label = %SessionIdLabel
@onready var overall_accuracy_lbl: Label = %OverallAccuracyLabel
@onready var modules_completed_lbl: Label = %ModulesCompletedLabel
@onready var total_time_lbl: Label = %TotalTimeLabel
@onready var top_strength_lbl: Label = %TopStrengthLabel
@onready var radar_chart = %RadarChart
@onready var scorecard_vbox = get_node_or_null("%ScorecardContainer") if get_node_or_null("%ScorecardContainer") else get_node_or_null("%ScorecardVBox")
@onready var return_dashboard_btn: Button = %ReturnDashboardBtn
@onready var export_report_btn: Button = %ExportReportBtn
@onready var exit_btn: Button = %ExitBtn

var _is_navigating: bool = false

const MODULE_NAMES := [
	"Contrast Sensitivity",
	"Near-Far Quickness",
	"Target Capture",
	"Depth Sensitivity",
	"Perception Span",
	"Multiple Object Tracking",
	"Reaction Time",
	"Peripheral Reaction",
	"Go / No-Go",
	"Visual Clarity"
]


func _ready() -> void:
	# Stop assessment timer on results screen
	AssessmentManager.is_timer_running = false

	_populate_candidate_info()
	_populate_assessment_data()
	_connect_signals()

	if return_dashboard_btn:
		return_dashboard_btn.grab_focus()


func _connect_signals() -> void:
	if return_dashboard_btn:
		return_dashboard_btn.pressed.connect(_on_return_dashboard_pressed)
	if export_report_btn:
		export_report_btn.pressed.connect(_on_export_report_pressed)
	if exit_btn:
		exit_btn.pressed.connect(_on_exit_pressed)


func _populate_candidate_info() -> void:
	var user: Dictionary = AuthManager.get_current_user()
	var full_name: String = str(user.get("full_name", user.get("username", "Candidate")))
	var facility: String = str(user.get("facility", "Oryva Performance Center"))

	if candidate_name_lbl:
		candidate_name_lbl.text = "%s  •  %s" % [full_name, facility]

	if session_id_lbl:
		session_id_lbl.text = "Session ID: %s  •  Evaluation Battery: 10 Standard Visual Sensory Modules" % AuthManager.get_current_session_id()

	if total_time_lbl:
		var elapsed_sec: float = AssessmentManager.TOTAL_ASSESSMENT_DURATION_SECONDS - AssessmentManager.time_remaining
		if elapsed_sec <= 0.0 or elapsed_sec > AssessmentManager.TOTAL_ASSESSMENT_DURATION_SECONDS:
			elapsed_sec = 0.0
		var elapsed_min := int(elapsed_sec) / 60
		var elapsed_s := int(elapsed_sec) % 60
		total_time_lbl.text = "%02d:%02d" % [elapsed_min, elapsed_s]


func _populate_assessment_data() -> void:
	var scores: Array[float] = []
	var raw_labels: Array[String] = []
	var completed_mask: Array[bool] = []

	var completed_count := 0
	var sum_score := 0.0
	var highest_score := -1.0
	var highest_idx := -1

	for c in scorecard_vbox.get_children():
		c.queue_free()

	for m_idx in range(1, 11):
		var has_res := AssessmentManager.has_module_result(m_idx)
		var res: Dictionary = AssessmentManager.get_module_result(m_idx) if has_res else {}

		var is_completed := has_res
		var is_in_progress := (not is_completed) and (m_idx == AssessmentManager.current_module_index + 1)
		
		var norm_score := 0.0
		var raw_str := ""
		
		if is_completed:
			completed_count += 1
			norm_score = float(res.get("accuracy_percentage", 100.0))
			sum_score += norm_score

			if norm_score > highest_score:
				highest_score = norm_score
				highest_idx = m_idx - 1

			# Extract primary raw metric
			if res.has("contrast_threshold"):
				raw_str = "Threshold: %.3f logCS" % float(res["contrast_threshold"])
			elif res.has("average_switch_time_ms"):
				raw_str = "Avg Switch: %d ms" % int(res["average_switch_time_ms"])
			elif res.has("average_acquisition_time_ms"):
				raw_str = "Acquisition: %d ms" % int(res["average_acquisition_time_ms"])
			elif res.has("stereopsis_threshold_arcsec"):
				raw_str = "Threshold: %d arcsec" % int(res["stereopsis_threshold_arcsec"])
			elif res.has("max_span"):
				raw_str = "Max Span: %d items" % int(res["max_span"])
			elif res.has("average_peripheral_rt_ms"):
				raw_str = "Peripheral RT: %d ms" % int(res["average_peripheral_rt_ms"])
			elif res.has("average_go_reaction_time_ms"):
				raw_str = "Go RT: %d ms" % int(res["average_go_reaction_time_ms"])
			elif res.has("average_reaction_time_ms"):
				raw_str = "Avg RT: %d ms" % int(res["average_reaction_time_ms"])
			elif res.has("visual_acuity_logmar"):
				raw_str = "Acuity: %.2f LogMAR" % float(res["visual_acuity_logmar"])
			else:
				raw_str = "Accuracy: %.0f%%" % norm_score
		elif is_in_progress:
			raw_str = "Current Module (In Progress)"
		else:
			raw_str = "Not Attempted"

		scores.append(norm_score)
		raw_labels.append(raw_str)
		completed_mask.append(is_completed)

		# Build Module Scorecard Row
		var row := _create_scorecard_row(m_idx, MODULE_NAMES[m_idx - 1], is_completed, is_in_progress, norm_score, raw_str)
		scorecard_vbox.add_child(row)

	# Update Summary Metrics
	if modules_completed_lbl:
		modules_completed_lbl.text = "%d / 10" % completed_count

	var overall_acc := (sum_score / float(completed_count)) if completed_count > 0 else 0.0
	if overall_accuracy_lbl:
		overall_accuracy_lbl.text = "%.1f%%" % overall_acc if completed_count > 0 else "N/A"

	if top_strength_lbl:
		if highest_idx >= 0:
			top_strength_lbl.text = "%s (%.0f%%)" % [MODULE_NAMES[highest_idx], highest_score]
		else:
			top_strength_lbl.text = "Pending Assessment"

	# Update Radar Chart
	if radar_chart:
		radar_chart.set_module_data(scores, raw_labels, completed_mask)


func _create_scorecard_row(m_idx: int, m_name: String, is_completed: bool, is_in_progress: bool, score: float, raw_str: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 48)

	var style := StyleBoxFlat.new()
	if is_completed:
		style.bg_color = Color(0.152941, 0.215686, 0.180392, 1.0) # Deep Juniper Velvet
		style.border_color = Color(0.945098, 0.898039, 0.807843, 0.32) # Cream border
	elif is_in_progress:
		style.bg_color = Color(0.247059, 0.333333, 0.286275, 1.0)
		style.border_color = Color(0.85098, 0.294118, 0.207843, 0.90) # Sriracha Red #D94B35
	else:
		style.bg_color = Color(0.152941, 0.215686, 0.180392, 0.65)
		style.border_color = Color(0.945098, 0.898039, 0.807843, 0.16)

	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(hbox)

	# Module Number & Title
	var title_lbl := Label.new()
	title_lbl.text = "%02d  %s" % [m_idx, m_name]
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_color := Color(0.980392, 0.956863, 0.909804, 1.0) if (is_completed or is_in_progress) else Color(0.945098, 0.898039, 0.807843, 0.55)
	title_lbl.add_theme_color_override("font_color", title_color)
	title_lbl.add_theme_font_size_override("font_size", 15)
	hbox.add_child(title_lbl)

	# Status Badges
	var levels_hbox := HBoxContainer.new()
	levels_hbox.add_theme_constant_override("separation", 4)
	for lvl in range(1, 4):
		var badge := Label.new()
		badge.text = "L%d" % lvl
		badge.add_theme_font_size_override("font_size", 11)
		
		var b_style := StyleBoxFlat.new()
		b_style.set_corner_radius_all(2)
		b_style.content_margin_left = 6
		b_style.content_margin_right = 6
		b_style.content_margin_top = 2
		b_style.content_margin_bottom = 2
		
		if is_completed:
			b_style.bg_color = Color(0.207843, 0.282353, 0.239216, 1.0)
			b_style.border_color = Color(0.945098, 0.898039, 0.807843, 0.55)
			b_style.set_border_width_all(1)
			badge.add_theme_color_override("font_color", Color(0.980392, 0.956863, 0.909804, 1.0))
		elif is_in_progress:
			if lvl == 1:
				b_style.bg_color = Color(0.207843, 0.282353, 0.239216, 1.0)
				b_style.border_color = Color(0.945098, 0.898039, 0.807843, 0.55)
				b_style.set_border_width_all(1)
				badge.add_theme_color_override("font_color", Color(0.945098, 0.898039, 0.807843, 1.0))
			else:
				b_style.bg_color = Color(0.85098, 0.294118, 0.207843, 0.20)
				b_style.border_color = Color(0.85098, 0.294118, 0.207843, 0.85)
				b_style.set_border_width_all(1)
				badge.add_theme_color_override("font_color", Color(0.980392, 0.956863, 0.909804, 1.0))
		else:
			b_style.bg_color = Color(0.207843, 0.282353, 0.239216, 0.35)
			b_style.border_color = Color(0.945098, 0.898039, 0.807843, 0.20)
			b_style.set_border_width_all(1)
			badge.add_theme_color_override("font_color", Color(0.945098, 0.898039, 0.807843, 0.45))
			
		badge.add_theme_stylebox_override("normal", b_style)
		levels_hbox.add_child(badge)
	hbox.add_child(levels_hbox)

	# Raw Metric
	var raw_lbl := Label.new()
	raw_lbl.custom_minimum_size = Vector2(180, 0)
	raw_lbl.text = raw_str
	raw_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	raw_lbl.add_theme_font_size_override("font_size", 13)
	raw_lbl.add_theme_color_override("font_color", Color(0.945098, 0.898039, 0.807843, 0.92) if is_completed else Color(0.945098, 0.898039, 0.807843, 0.55))
	hbox.add_child(raw_lbl)

	# Normalized Score Badge
	var score_lbl := Label.new()
	score_lbl.custom_minimum_size = Vector2(72, 0)
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_lbl.add_theme_font_size_override("font_size", 15)
	if is_completed:
		score_lbl.text = "%.0f%%" % score
		score_lbl.add_theme_color_override("font_color", Color(0.980392, 0.956863, 0.909804, 1.0))
	elif is_in_progress:
		score_lbl.text = "RUNNING"
		score_lbl.add_theme_font_size_override("font_size", 12)
		score_lbl.add_theme_color_override("font_color", Color(0.85098, 0.294118, 0.207843, 1.0))
	else:
		score_lbl.text = "—"
		score_lbl.add_theme_color_override("font_color", Color(0.945098, 0.898039, 0.807843, 0.4))
	hbox.add_child(score_lbl)

	return panel


func _on_return_dashboard_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_welcome()


func _on_export_report_pressed() -> void:
	print("[AssessmentResults] Export Report triggered. Session saved.")
	# Flash notification or feedback if needed


func _on_exit_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	AuthManager.logout()
	SceneManager.goto_login()
