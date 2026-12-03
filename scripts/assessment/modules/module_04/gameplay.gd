# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_04/gameplay.gd
# Description: Gameplay Controller for Module 04: Depth Sensitivity
# Standard: ORYVA Global Gameplay Design Standard (Pure Black #000000, Geometric Neon Targets)
# ==============================================================================
extends Control

# State Machine
enum GameState {
	INITIALIZING,
	FIXATION_ITI,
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
@onready var targets_container: Control = %TargetsContainer

# Level Completion Modal Nodes
@onready var level_modal: PanelContainer = %LevelCompleteModal
@onready var level_modal_title: Label = %LevelModalTitle
@onready var level_modal_stats: Label = %LevelModalStats
@onready var level_modal_btn: Button = %LevelModalBtn

# Module Completion Modal Nodes
@onready var module_modal: PanelContainer = %ModuleCompleteModal
@onready var module_modal_summary: Label = %ModuleModalSummary
@onready var module_continue_btn: Button = %ModuleContinueBtn

# Gameplay State
var current_level: int = 1
var current_trial_index: int = 0
var current_state: GameState = GameState.INITIALIZING

var current_trial_spec: Dictionary = {}
var trial_start_ticks_msec: int = 0
var has_responded_this_trial: bool = false
var active_target_buttons: Array[Button] = []

# Cumulative Data Collection
var all_trials_raw: Array[Dictionary] = []
var level_summaries: Dictionary = {}

# RNG for random odd-target assignment
var rng: RandomNumberGenerator

# Timers
var _iti_timer: Timer
var _response_window_timer: Timer


func _ready() -> void:
	rng = RandomNumberGenerator.new()
	rng.randomize()

	_setup_timers()
	_update_timer_display()
	_connect_signals()

	# Set module index to Module 4 (0-indexed: 3)
	AssessmentManager.set_current_module(3)
	if not AssessmentManager.is_timer_active():
		AssessmentManager.start_assessment_timer()

	_start_level(1)


func _setup_timers() -> void:
	_iti_timer = Timer.new()
	_iti_timer.one_shot = true
	_iti_timer.timeout.connect(_on_iti_timeout)
	add_child(_iti_timer)

	_response_window_timer = Timer.new()
	_response_window_timer.one_shot = true
	_response_window_timer.timeout.connect(_on_response_window_timeout)
	add_child(_response_window_timer)


func _connect_signals() -> void:
	AssessmentManager.timer_tick.connect(_on_assessment_timer_tick)
	AssessmentManager.timer_expired.connect(_on_assessment_timer_expired)

	if back_btn:
		back_btn.pressed.connect(_on_exit_requested)
	if exit_btn:
		exit_btn.pressed.connect(_on_exit_requested)

	if arena_bg:
		arena_bg.gui_input.connect(_on_arena_bg_input)

	if level_modal_btn:
		level_modal_btn.pressed.connect(_on_proceed_next_level_pressed)

	if module_continue_btn:
		module_continue_btn.pressed.connect(_on_continue_to_module_5_pressed)


func _on_assessment_timer_tick(_remaining_seconds: float) -> void:
	_update_timer_display()


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_assessment_timer_expired() -> void:
	current_state = GameState.SESSION_EXPIRED
	_iti_timer.stop()
	_response_window_timer.stop()
	_hide_stimulus()
	if cue_label:
		cue_label.text = "Assessment session time elapsed (25:00 limit reached)."


# ==============================================================================
# LEVEL & TRIAL MANAGEMENT
# ==============================================================================

func _start_level(level: int) -> void:
	current_level = level
	current_trial_index = 0
	_update_level_header()

	if level_modal:
		level_modal.visible = false
	if module_modal:
		module_modal.visible = false

	_start_next_trial_sequence()


func _update_level_header() -> void:
	var lvl_data: Dictionary = DepthSensitivityConfig.get_level_data(current_level)
	if level_label:
		level_label.text = "LEVEL %d OF 3  •  %s" % [current_level, lvl_data["name"]]
	if trials_label:
		trials_label.text = "TRIAL %d OF %d" % [current_trial_index + 1, lvl_data["trials_count"]]
	if cue_label:
		cue_label.text = "Select the target with the apparent depth difference."


func _start_next_trial_sequence() -> void:
	if current_state == GameState.SESSION_EXPIRED:
		return

	var lvl_data: Dictionary = DepthSensitivityConfig.get_level_data(current_level)
	if current_trial_index >= lvl_data["trials_count"]:
		_finish_current_level()
		return

	var arena_rect := arena_area.size
	if arena_rect.x < 200.0 or arena_rect.y < 200.0:
		arena_rect = Vector2(1920.0, 960.0)
	else:
		arena_rect.x = minf(arena_rect.x, 1920.0)
		arena_rect.y = minf(arena_rect.y, 960.0)

	current_trial_spec = DepthSensitivityConfig.get_trial_spec(current_level, current_trial_index, arena_rect, rng)
	_update_level_header()

	# Inter-Trial Interval (ITI) with central fixation reticle
	current_state = GameState.FIXATION_ITI
	has_responded_this_trial = false
	_hide_stimulus()
	_show_fixation(true)

	_iti_timer.start(current_trial_spec["inter_trial_interval"])


func _on_iti_timeout() -> void:
	if current_state != GameState.FIXATION_ITI or current_state == GameState.SESSION_EXPIRED:
		return

	_show_fixation(false)
	_present_stimulus(current_trial_spec)


func _show_fixation(visible_flag: bool) -> void:
	if fixation_marker:
		fixation_marker.visible = visible_flag


func _present_stimulus(spec: Dictionary) -> void:
	current_state = GameState.STIMULUS_ACTIVE
	has_responded_this_trial = false
	_clear_target_buttons()

	var targets: Array = spec["targets"]

	for t_info in targets:
		var btn := Button.new()
		var d: float = t_info["diameter"]
		var center_pos: Vector2 = t_info["center_position"]
		var is_odd: bool = t_info["is_odd_target"]
		var idx: int = t_info["index"]

		btn.name = "Target_%d" % idx
		btn.custom_minimum_size = Vector2(d, d)
		btn.size = btn.custom_minimum_size
		btn.position = center_pos - (btn.size / 2.0)
		btn.pivot_offset = btn.size / 2.0
		btn.focus_mode = Control.FOCUS_NONE

		# Crisp circular optic style
		_apply_target_style(btn, DepthSensitivityConfig.COLOR_STANDARD, d)

		btn.pressed.connect(_on_target_button_pressed.bind(idx, is_odd, btn))
		btn.mouse_filter = Control.MOUSE_FILTER_STOP

		targets_container.add_child(btn)
		active_target_buttons.append(btn)

	trial_start_ticks_msec = Time.get_ticks_msec()
	_response_window_timer.start(spec["response_window"])


func _apply_target_style(btn: Button, color: Color, diameter: float) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.04, 0.06, 0.95)
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.border_color = color
	var radius := int(diameter / 2.0)
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_right = radius
	style.corner_radius_bottom_left = radius
	style.shadow_size = 0 # STRICT NO GLOW

	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", style)
	btn.add_theme_stylebox_override("pressed", style)
	btn.add_theme_stylebox_override("disabled", style)


func _hide_stimulus() -> void:
	_clear_target_buttons()


func _clear_target_buttons() -> void:
	for btn in active_target_buttons:
		if is_instance_valid(btn):
			btn.queue_free()
	active_target_buttons.clear()


# ==============================================================================
# INPUT DETECTION & EVALUATION
# ==============================================================================

func _on_target_button_pressed(selected_idx: int, is_odd_target: bool, btn_node: Button) -> void:
	if current_state != GameState.STIMULUS_ACTIVE or has_responded_this_trial:
		return

	# Lock input immediately to prevent double touches
	has_responded_this_trial = true
	_response_window_timer.stop()
	_lock_all_buttons()

	var rt_ms := Time.get_ticks_msec() - trial_start_ticks_msec
	_record_trial_outcome(is_odd_target, false, rt_ms, "hit" if is_odd_target else "wrong_target", selected_idx)

	_animate_feedback(is_odd_target, btn_node)


func _on_arena_bg_input(event: InputEvent) -> void:
	# Catch touches outside comparison targets
	if current_state != GameState.STIMULUS_ACTIVE or has_responded_this_trial:
		return

	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.is_pressed()) \
	   or (event is InputEventScreenTouch and event.is_pressed()):
		has_responded_this_trial = true
		_response_window_timer.stop()
		_lock_all_buttons()

		var rt_ms := Time.get_ticks_msec() - trial_start_ticks_msec
		_record_trial_outcome(false, false, rt_ms, "outside_target", -1)
		_animate_arena_miss_feedback()


func _on_response_window_timeout() -> void:
	if current_state != GameState.STIMULUS_ACTIVE or has_responded_this_trial:
		return

	# Missed response
	has_responded_this_trial = true
	_lock_all_buttons()

	var rt_ms := int(current_trial_spec["response_window"] * 1000.0)
	_record_trial_outcome(false, true, rt_ms, "missed", -1)
	_proceed_after_trial()


func _lock_all_buttons() -> void:
	for btn in active_target_buttons:
		if is_instance_valid(btn):
			btn.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _record_trial_outcome(is_correct: bool, is_missed: bool, rt_ms: int, resp_code: String, selected_idx: int) -> void:
	current_state = GameState.TRIAL_RESOLVED

	var trial_record := {
		"session_id": AuthManager.get_current_session_id(),
		"module_id": 4,
		"level": current_level,
		"trial_index": current_trial_index,
		"trial_number": current_trial_index + 1,
		"target_count": current_trial_spec["target_count"],
		"disparity_pct": current_trial_spec["disparity_pct"],
		"odd_target_index": current_trial_spec["odd_target_index"],
		"selected_index": selected_idx,
		"response_code": resp_code,
		"is_correct": is_correct,
		"is_missed": is_missed,
		"response_time_ms": rt_ms,
		"timestamp": Time.get_datetime_string_from_system()
	}
	all_trials_raw.append(trial_record)

	if cue_label:
		if is_correct:
			cue_label.text = "Correct! Depth target identified in %d ms." % rt_ms
		elif is_missed:
			cue_label.text = "Trial expired (no response detected)."
		else:
			cue_label.text = "Incorrect target selected."


func _animate_feedback(is_correct: bool, btn_node: Button) -> void:
	if not is_instance_valid(btn_node):
		_proceed_after_trial()
		return

	var d: float = btn_node.size.x
	var color := DepthSensitivityConfig.COLOR_CORRECT if is_correct else DepthSensitivityConfig.COLOR_INCORRECT
	_apply_target_style(btn_node, color, d)

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)

	if is_correct:
		tween.tween_property(btn_node, "scale", Vector2(1.10, 1.10), 0.05)
		tween.tween_property(btn_node, "scale", Vector2(1.0, 1.0), 0.07)
	else:
		tween.tween_property(btn_node, "modulate:a", 0.4, 0.05)
		tween.tween_property(btn_node, "modulate:a", 1.0, 0.07)

	tween.finished.connect(_proceed_after_trial)


func _animate_arena_miss_feedback() -> void:
	if cue_label:
		cue_label.text = "Off-target tap detected."
	get_tree().create_timer(0.12).timeout.connect(_proceed_after_trial)


func _proceed_after_trial() -> void:
	_hide_stimulus()
	current_trial_index += 1
	_start_next_trial_sequence()


# ==============================================================================
# LEVEL & MODULE COMPLETION
# ==============================================================================

func _finish_current_level() -> void:
	current_state = GameState.LEVEL_COMPLETED
	_hide_stimulus()
	_show_fixation(false)

	var level_trials: Array[Dictionary] = []
	for t in all_trials_raw:
		if t["level"] == current_level:
			level_trials.append(t)

	var correct_count: int = 0
	var total_rt: float = 0.0
	for t in level_trials:
		if t["is_correct"]:
			correct_count += 1
			total_rt += t["response_time_ms"]

	var total_level_trials: int = level_trials.size()
	var accuracy: float = (float(correct_count) / float(total_level_trials)) * 100.0 if total_level_trials > 0 else 0.0
	var avg_rt: float = (total_rt / float(correct_count)) if correct_count > 0 else 0.0

	level_summaries[current_level] = {
		"level": current_level,
		"trials": total_level_trials,
		"correct": correct_count,
		"accuracy_pct": accuracy,
		"avg_rt_ms": avg_rt
	}

	if current_level < 3:
		_show_level_complete_modal(current_level, accuracy, avg_rt)
	else:
		_finish_full_module()


func _show_level_complete_modal(completed_level: int, accuracy: float, avg_rt: float) -> void:
	var next_lvl := completed_level + 1
	var next_name: String = DepthSensitivityConfig.get_level_data(next_lvl)["name"]

	if level_modal_title:
		level_modal_title.text = "LEVEL %d COMPLETED" % completed_level
	if level_modal_stats:
		level_modal_stats.text = "Accuracy: %.1f%%    •    Average RT: %d ms" % [accuracy, int(avg_rt)]
	if level_modal_btn:
		level_modal_btn.text = "PROCEED TO LEVEL %d: %s" % [next_lvl, next_name]

	if level_modal:
		level_modal.visible = true


func _on_proceed_next_level_pressed() -> void:
	if current_level < 3:
		_start_level(current_level + 1)


func _finish_full_module() -> void:
	current_state = GameState.MODULE_COMPLETED
	var full_summary: Dictionary = _calculate_full_module_metrics()

	# Save results to central AssessmentManager
	AssessmentManager.record_module_result(4, full_summary)

	_show_module_complete_modal(full_summary)


func _calculate_full_module_metrics() -> Dictionary:
	var total_trials: int = all_trials_raw.size()
	var correct_count: int = 0
	var incorrect_count: int = 0
	var missed_count: int = 0
	var total_rt: float = 0.0

	var fastest_rt: float = INF
	var slowest_rt: float = 0.0

	for t in all_trials_raw:
		if t["is_correct"]:
			correct_count += 1
			var rt: float = float(t["response_time_ms"])
			total_rt += rt
			if rt < fastest_rt:
				fastest_rt = rt
			if rt > slowest_rt:
				slowest_rt = rt
		elif t["is_missed"]:
			missed_count += 1
		else:
			incorrect_count += 1

	var accuracy_pct: float = (float(correct_count) / float(total_trials) * 100.0) if total_trials > 0 else 0.0
	var avg_rt: float = (total_rt / float(correct_count)) if correct_count > 0 else 0.0
	if fastest_rt == INF:
		fastest_rt = 0.0

	return {
		"module_id": 4,
		"module_name": "DEPTH SENSITIVITY",
		"session_id": AuthManager.get_current_session_id(),
		"timestamp": Time.get_datetime_string_from_system(),
		"status": "completed",
		"total_trials": total_trials,
		"correct_responses": correct_count,
		"incorrect_responses": incorrect_count,
		"missed_responses": missed_count,
		"accuracy_percentage": accuracy_pct,
		"average_response_time_ms": avg_rt,
		"fastest_response_time_ms": fastest_rt,
		"slowest_response_time_ms": slowest_rt,
		"level_summaries": level_summaries.duplicate(),
		"trial_log": all_trials_raw.duplicate()
	}


func _show_module_complete_modal(summary: Dictionary) -> void:
	if level_modal:
		level_modal.visible = false

	if module_modal_summary:
		var txt := "Overall Accuracy: %.1f%%  •  Average Reaction Time: %d ms\n\n" % [
			summary["accuracy_percentage"],
			int(summary["average_response_time_ms"])
		]
		txt += "Fastest Discrimination: %d ms  |  Slowest: %d ms\n" % [
			int(summary["fastest_response_time_ms"]),
			int(summary["slowest_response_time_ms"])
		]
		txt += "Depth Targets Identified: %d of %d\n" % [
			summary["correct_responses"],
			summary["total_trials"]
		]
		txt += "\nAll 3 levels completed successfully. Results saved to participant session."
		module_modal_summary.text = txt

	if module_modal:
		module_modal.visible = true


func _on_continue_to_module_5_pressed() -> void:
	SceneManager.goto_module_5()


func _on_exit_requested() -> void:
	_iti_timer.stop()
	_response_window_timer.stop()
	_clear_target_buttons()
	SceneManager.goto_module_4_instruction()

