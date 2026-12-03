# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_09/gameplay.gd
# Description: Gameplay Controller for Module 09: Go / No-Go
# Standard: ORYVA Global Gameplay Design Standard (Pure Black #000000, Geometric Neon Targets)
# Note: Prototype assessment measuring visual response execution vs. motor inhibition.
# ==============================================================================
extends Control

const GoNoGoConfig = preload("res://scripts/assessment/modules/module_09/go_no_go_config.gd")

# State Machine
enum GameState {
	INITIALIZING,
	WAITING_PRE_STIMULUS,
	STIMULUS_ACTIVE,
	TRIAL_RESOLVED,
	LEVEL_COMPLETED,
	MODULE_COMPLETED,
	SESSION_EXPIRED
}

# Node References
@onready var timer_label: Label = %TimerLabel
@onready var level_label: Label = %LevelLabel
@onready var trials_label: Label = %TrialsLabel
@onready var cue_label: Label = %CueLabel
@onready var back_btn: Button = %BackBtn
@onready var exit_btn: Button = %ExitBtn

@onready var arena_area: Control = %ArenaArea
@onready var arena_bg: ColorRect = %ArenaBg
@onready var fixation_marker: Control = %FixationMarker
@onready var target_button: Button = %TargetButton

# Level Completion Modal Nodes
@onready var level_modal: PanelContainer = %LevelCompleteModal
@onready var level_modal_title: Label = %LevelModalTitle
@onready var level_modal_stats: Label = %LevelModalStats
@onready var level_modal_btn: Button = %LevelModalBtn

# Module Completion Modal Nodes
@onready var module_modal: PanelContainer = %ModuleCompleteModal
@onready var module_modal_summary: Label = %ModuleModalSummary
@onready var module_continue_btn: Button = %ModuleContinueBtn

# Timers
var _delay_timer: Timer
var _response_window_timer: Timer
var _feedback_timer: Timer

# Gameplay State
var current_level: int = 1
var current_trial_index: int = 0
var current_state: GameState = GameState.INITIALIZING
var rng: RandomNumberGenerator

var current_level_sequence: Array[String] = []
var current_trial_spec: Dictionary = {}
var trial_start_ticks_msec: int = 0
var has_responded_this_trial: bool = false
var trial_premature_count: int = 0

# Data Collection & Trial Logs
var all_trials_raw: Array[Dictionary] = []
var level_summaries: Dictionary = {}


func _ready() -> void:
	# Set active module index in AssessmentManager without resetting persistent timer
	AssessmentManager.set_current_module(8) # Module 9 (0-indexed: 8)

	rng = RandomNumberGenerator.new()
	rng.randomize()

	_setup_timers()
	_connect_signals()
	_update_timer_display()

	# Start Level 1
	_start_level(1)


func _setup_timers() -> void:
	_delay_timer = Timer.new()
	_delay_timer.one_shot = true
	_delay_timer.timeout.connect(_on_delay_timeout)
	add_child(_delay_timer)

	_response_window_timer = Timer.new()
	_response_window_timer.one_shot = true
	_response_window_timer.timeout.connect(_on_response_window_timeout)
	add_child(_response_window_timer)

	_feedback_timer = Timer.new()
	_feedback_timer.one_shot = true
	_feedback_timer.timeout.connect(_proceed_after_feedback)
	add_child(_feedback_timer)


func _connect_signals() -> void:
	AssessmentManager.timer_tick.connect(_on_assessment_timer_tick)
	AssessmentManager.timer_expired.connect(_on_assessment_timer_expired)

	if back_btn:
		back_btn.pressed.connect(_on_exit_requested)
	if exit_btn:
		exit_btn.pressed.connect(_on_exit_requested)

	if target_button:
		target_button.pressed.connect(_on_target_pressed)

	if arena_bg:
		arena_bg.gui_input.connect(_on_arena_input)

	if level_modal_btn:
		level_modal_btn.pressed.connect(_on_proceed_next_level_pressed)

	if module_continue_btn:
		module_continue_btn.pressed.connect(_on_continue_to_module_10_pressed)


func _on_assessment_timer_tick(_remaining_seconds: float) -> void:
	_update_timer_display()


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_assessment_timer_expired() -> void:
	current_state = GameState.SESSION_EXPIRED
	_delay_timer.stop()
	_response_window_timer.stop()
	_feedback_timer.stop()
	_hide_stimulus()
	if cue_label:
		cue_label.text = "Assessment session time elapsed (25:00 limit reached)."
	SceneManager.goto_welcome()


# ==============================================================================
# LEVEL & TRIAL MANAGEMENT
# ==============================================================================

func _start_level(level: int) -> void:
	current_level = level
	current_trial_index = 0
	current_level_sequence = GoNoGoConfig.generate_level_sequence(current_level, rng)
	_update_level_header()

	if level_modal:
		level_modal.visible = false
	if module_modal:
		module_modal.visible = false

	_start_next_trial_sequence()


func _update_level_header() -> void:
	var lvl_data: Dictionary = GoNoGoConfig.get_level_data(current_level)
	if level_label:
		level_label.text = "LEVEL %d OF 3  •  %s" % [current_level, lvl_data["name"]]
	if trials_label:
		trials_label.text = "TRIAL %d OF %d" % [current_trial_index + 1, lvl_data["trials_count"]]
	if cue_label:
		cue_label.text = "Focus on reticle. Tap Juniper GO immediately; withhold tap on Red ✕ NO-GO."


func _start_next_trial_sequence() -> void:
	if current_state == GameState.SESSION_EXPIRED:
		return

	var lvl_data: Dictionary = GoNoGoConfig.get_level_data(current_level)
	if current_trial_index >= lvl_data["trials_count"]:
		_finish_current_level()
		return

	var arena_sz: Vector2 = arena_area.size if arena_area and arena_area.size.x > 0 else Vector2(1920, 968)
	current_trial_spec = GoNoGoConfig.get_trial_spec(
		current_level,
		current_trial_index,
		current_level_sequence,
		rng,
		arena_sz
	)
	_update_level_header()

	# Begin randomized pre-stimulus waiting delay with central fixation active
	current_state = GameState.WAITING_PRE_STIMULUS
	has_responded_this_trial = false
	trial_premature_count = 0
	_hide_stimulus()
	_show_fixation(true)

	if cue_label:
		cue_label.text = "Ready... (Do not tap before stimulus)"
		cue_label.modulate = Color(0.141176, 0.196078, 0.164706, 1.0)

	_delay_timer.start(current_trial_spec["delay_seconds"])


func _on_delay_timeout() -> void:
	if current_state != GameState.WAITING_PRE_STIMULUS or current_state == GameState.SESSION_EXPIRED:
		return

	_show_fixation(false)
	_present_stimulus(current_trial_spec)


func _show_fixation(visible_flag: bool) -> void:
	if fixation_marker:
		fixation_marker.visible = visible_flag


func _present_stimulus(spec: Dictionary) -> void:
	current_state = GameState.STIMULUS_ACTIVE
	has_responded_this_trial = false

	var diameter: float = spec["target_diameter"]
	var target_pos: Vector2 = spec["target_position"]
	var is_go: bool = spec["is_go"]
	var color: Color = spec["stimulus_color"]

	target_button.size = Vector2(diameter, diameter)
	target_button.position = target_pos
	target_button.visible = true
	target_button.disabled = false
	target_button.mouse_filter = Control.MOUSE_FILTER_STOP
	target_button.text = "GO" if is_go else "✕"

	_apply_target_style(color, diameter, is_go)

	if cue_label:
		if is_go:
			cue_label.text = "GO STIMULUS — TAP NOW!"
			cue_label.modulate = GoNoGoConfig.COLOR_GO
		else:
			cue_label.text = "NO-GO STIMULUS — DO NOT TAP!"
			cue_label.modulate = GoNoGoConfig.COLOR_NOGO

	trial_start_ticks_msec = Time.get_ticks_msec()
	_response_window_timer.start(spec["response_window"])


func _apply_target_style(color: Color, diameter: float, _is_go: bool) -> void:
	var cream := Color(0.980392, 0.956863, 0.909804, 1.0)
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_width_left = 4
	style.border_width_top = 4
	style.border_width_right = 4
	style.border_width_bottom = 4
	style.border_color = Color(0.141176, 0.196078, 0.164706, 1.0)
	var radius := int(diameter / 2.0)
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_right = radius
	style.corner_radius_bottom_left = radius
	style.shadow_size = 0 # STRICT NO GLOW

	target_button.add_theme_stylebox_override("normal", style)
	target_button.add_theme_stylebox_override("hover", style)
	target_button.add_theme_stylebox_override("pressed", style)
	target_button.add_theme_stylebox_override("disabled", style)

	target_button.add_theme_color_override("font_color", cream)
	target_button.add_theme_color_override("font_hover_color", cream)
	target_button.add_theme_color_override("font_pressed_color", cream)
	target_button.add_theme_font_size_override("font_size", int(diameter * 0.28))


func _hide_stimulus() -> void:
	if target_button:
		target_button.visible = false
		target_button.disabled = true


# ==============================================================================
# INPUT & RESPONSE HANDLING
# ==============================================================================

func _on_arena_input(event: InputEvent) -> void:
	var is_pressed := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		is_pressed = true
	elif event is InputEventScreenTouch and event.pressed:
		is_pressed = true

	if not is_pressed:
		return

	if current_state == GameState.WAITING_PRE_STIMULUS:
		_handle_premature_touch()
	elif current_state == GameState.STIMULUS_ACTIVE and not has_responded_this_trial:
		# If user tapped arena outside stimulus:
		has_responded_this_trial = true
		_response_window_timer.stop()
		var rt_ms := maxi(Time.get_ticks_msec() - trial_start_ticks_msec, 1)
		if current_trial_spec["is_go"]:
			# User intended to tap GO but clicked slightly outside
			_resolve_trial(false, true, false, false, false, rt_ms)
		else:
			# User clicked during NO-GO -> inhibition error
			_resolve_trial(false, false, false, false, true, rt_ms)


func _handle_premature_touch() -> void:
	trial_premature_count += 1
	if cue_label:
		cue_label.text = "Premature tap! Wait until stimulus appears."
		cue_label.modulate = GoNoGoConfig.COLOR_PREMATURE

	# Restart delay with randomized interval
	var lvl_data := GoNoGoConfig.get_level_data(current_level)
	var new_delay: float = rng.randf_range(lvl_data["min_delay"], lvl_data["max_delay"])
	_delay_timer.stop()
	_delay_timer.start(new_delay)


func _on_target_pressed() -> void:
	if current_state != GameState.STIMULUS_ACTIVE or has_responded_this_trial:
		return

	has_responded_this_trial = true
	_response_window_timer.stop()
	var rt_ms := maxi(Time.get_ticks_msec() - trial_start_ticks_msec, 1)

	if current_trial_spec["is_go"]:
		# Correct GO Hit
		_resolve_trial(true, false, true, false, false, rt_ms)
	else:
		# Inhibition Error (Tapped NO-GO)
		_resolve_trial(false, false, false, false, true, rt_ms)


func _on_response_window_timeout() -> void:
	if current_state != GameState.STIMULUS_ACTIVE or has_responded_this_trial:
		return

	has_responded_this_trial = true

	if current_trial_spec["is_go"]:
		# Missed GO response (Omission error)
		_resolve_trial(false, false, false, true, false, 0)
	else:
		# Correct NO-GO withholding
		_resolve_trial(true, false, false, false, false, 0)


func _resolve_trial(
	is_correct: bool,
	is_spatial_miss: bool,
	is_go_hit: bool,
	is_omission_error: bool,
	is_inhibition_error: bool,
	rt_ms: int
) -> void:
	current_state = GameState.TRIAL_RESOLVED
	_hide_stimulus()

	var is_go: bool = current_trial_spec["is_go"]
	var is_nogo_withheld: bool = (!is_go and is_correct)

	var record := {
		"session_id": AuthManager.get_current_session_id(),
		"module_id": 9,
		"level": current_level,
		"trial_index": current_trial_index,
		"trial_number": current_trial_index + 1,
		"stimulus_type": current_trial_spec["stimulus_type"],
		"is_go": is_go,
		"target_diameter": current_trial_spec["target_diameter"],
		"target_position": current_trial_spec["target_position"],
		"premature_touches": trial_premature_count,
		"is_correct": is_correct,
		"is_go_hit": is_go_hit,
		"is_omission_error": is_omission_error,
		"is_nogo_withheld": is_nogo_withheld,
		"is_inhibition_error": is_inhibition_error,
		"is_spatial_miss": is_spatial_miss,
		"response_code": "go_hit" if is_go_hit else ("nogo_withheld" if is_nogo_withheld else ("inhibition_error" if is_inhibition_error else "omission_error")),
		"response_time_ms": rt_ms if is_go_hit else 0, # DO NOT mix NO-GO withholding with RT
		"timestamp": Time.get_datetime_string_from_system()
	}
	all_trials_raw.append(record)

	# Visual Feedback
	if is_go_hit:
		if cue_label:
			cue_label.text = "Registered: GO in %d ms" % rt_ms
			cue_label.modulate = GoNoGoConfig.COLOR_GO
	elif is_nogo_withheld:
		if cue_label:
			cue_label.text = "Correct: Response Withheld"
			cue_label.modulate = GoNoGoConfig.COLOR_GO
	elif is_inhibition_error:
		if cue_label:
			cue_label.text = "Inhibition Error: Tapped NO-GO!"
			cue_label.modulate = GoNoGoConfig.COLOR_NOGO
	elif is_omission_error:
		if cue_label:
			cue_label.text = "Omission Error: Missed GO Target"
			cue_label.modulate = GoNoGoConfig.COLOR_TIMEOUT
	else:
		if cue_label:
			cue_label.text = "Target Missed"
			cue_label.modulate = GoNoGoConfig.COLOR_TIMEOUT

	_feedback_timer.start(0.40)


func _proceed_after_feedback() -> void:
	current_trial_index += 1
	_start_next_trial_sequence()


# ==============================================================================
# LEVEL & MODULE PROGRESSION
# ==============================================================================

func _finish_current_level() -> void:
	current_state = GameState.LEVEL_COMPLETED
	_show_fixation(false)
	_hide_stimulus()

	var lvl_trials: Array[Dictionary] = []
	for r in all_trials_raw:
		if r["level"] == current_level:
			lvl_trials.append(r)

	var correct_count := 0
	var go_hits := 0
	var sum_go_rt := 0
	var fastest_go_rt := 999999
	var slowest_go_rt := 0

	var omissions := 0
	var inhibitions := 0
	var nogo_withheld := 0

	for r in lvl_trials:
		if r["is_correct"]:
			correct_count += 1
		if r["is_go_hit"]:
			go_hits += 1
			sum_go_rt += r["response_time_ms"]
			if r["response_time_ms"] < fastest_go_rt:
				fastest_go_rt = r["response_time_ms"]
			if r["response_time_ms"] > slowest_go_rt:
				slowest_go_rt = r["response_time_ms"]
		elif r["is_omission_error"]:
			omissions += 1
		elif r["is_inhibition_error"]:
			inhibitions += 1
		elif r["is_nogo_withheld"]:
			nogo_withheld += 1

	var avg_go_rt := (float(sum_go_rt) / float(go_hits)) if go_hits > 0 else 0.0
	var acc_pct := (float(correct_count) / float(lvl_trials.size()) * 100.0) if lvl_trials.size() > 0 else 0.0
	if fastest_go_rt == 999999:
		fastest_go_rt = 0

	level_summaries[current_level] = {
		"level": current_level,
		"trials": lvl_trials.size(),
		"correct": correct_count,
		"go_hits": go_hits,
		"nogo_withheld": nogo_withheld,
		"omissions": omissions,
		"inhibition_errors": inhibitions,
		"accuracy_pct": acc_pct,
		"avg_go_rt_ms": avg_go_rt,
		"fastest_go_rt_ms": fastest_go_rt,
		"slowest_go_rt_ms": slowest_go_rt
	}

	if current_level < 3:
		if level_modal_title:
			level_modal_title.text = "LEVEL %d COMPLETED" % current_level
		if level_modal_stats:
			level_modal_stats.text = "Accuracy: %.0f%%    •    Avg GO RT: %d ms    •    Omissions: %d    •    Inhibitions: %d" % [
				acc_pct,
				int(avg_go_rt),
				omissions,
				inhibitions
			]
		if level_modal_btn:
			var next_lvl_name: String = GoNoGoConfig.get_level_data(current_level + 1)["name"]
			level_modal_btn.text = "PROCEED TO LEVEL %d: %s" % [current_level + 1, next_lvl_name]

		if level_modal:
			level_modal.visible = true
	else:
		_finish_full_module()


func _on_proceed_next_level_pressed() -> void:
	if level_modal:
		level_modal.visible = false
	_start_level(current_level + 1)


func _finish_full_module() -> void:
	current_state = GameState.MODULE_COMPLETED

	var total_trials: int = all_trials_raw.size()
	var total_correct := 0
	var total_go_hits := 0
	var total_nogo_withheld := 0
	var total_omissions := 0
	var total_inhibitions := 0
	var total_premature := 0
	var sum_go_rt := 0
	var overall_fastest_go := 999999
	var overall_slowest_go := 0

	for r in all_trials_raw:
		total_premature += r.get("premature_touches", 0)
		if r["is_correct"]:
			total_correct += 1
		if r["is_go_hit"]:
			total_go_hits += 1
			sum_go_rt += r["response_time_ms"]
			if r["response_time_ms"] < overall_fastest_go:
				overall_fastest_go = r["response_time_ms"]
			if r["response_time_ms"] > overall_slowest_go:
				overall_slowest_go = r["response_time_ms"]
		elif r["is_omission_error"]:
			total_omissions += 1
		elif r["is_inhibition_error"]:
			total_inhibitions += 1
		elif r["is_nogo_withheld"]:
			total_nogo_withheld += 1

	var overall_avg_go_rt := (float(sum_go_rt) / float(total_go_hits)) if total_go_hits > 0 else 0.0
	var overall_acc := (float(total_correct) / float(total_trials) * 100.0) if total_trials > 0 else 0.0
	if overall_fastest_go == 999999:
		overall_fastest_go = 0

	var full_summary := {
		"module_id": 9,
		"module_name": "GO / NO-GO",
		"session_id": AuthManager.get_current_session_id(),
		"timestamp": Time.get_datetime_string_from_system(),
		"status": "completed",
		"total_trials": total_trials,
		"correct_responses": total_correct,
		"correct_go_responses": total_go_hits,
		"missed_go_responses": total_omissions,
		"correct_nogo_responses": total_nogo_withheld,
		"incorrect_nogo_responses": total_inhibitions,
		"premature_responses": total_premature,
		"accuracy_percentage": overall_acc,
		"average_go_reaction_time_ms": overall_avg_go_rt,
		"fastest_go_reaction_time_ms": overall_fastest_go,
		"slowest_go_reaction_time_ms": overall_slowest_go,
		"level_summaries": level_summaries,
		"trial_log": all_trials_raw
	}

	AssessmentManager.record_module_result(9, full_summary)

	if module_modal_summary:
		module_modal_summary.text = "Overall Accuracy: %.0f%%  •  Avg GO RT: %d ms  •  Best: %d ms\nGO Hits: %d  |  Missed GO: %d  |  Correct NO-GO: %d  |  Inhibition Errors: %d  |  Premature: %d\nAll 3 levels completed successfully. Results saved to participant session." % [
			overall_acc,
			int(overall_avg_go_rt),
			overall_fastest_go,
			total_go_hits,
			total_omissions,
			total_nogo_withheld,
			total_inhibitions,
			total_premature
		]

	if module_modal:
		module_modal.visible = true


func _on_continue_to_module_10_pressed() -> void:
	if module_continue_btn:
		module_continue_btn.disabled = true
	SceneManager.goto_module_10()


func _on_exit_requested() -> void:
	SceneManager.goto_welcome()
