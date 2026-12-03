# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_10/gameplay.gd
# Description: Gameplay Controller for Module 10: Visual Clarity
# Standard: ORYVA Global Gameplay Design Standard (Pure Black #000000, Geometric Stimuli)
# Note: Configurable Landolt C orientation task evaluating visual discrimination.
# ==============================================================================
extends Control

const VisualClarityConfig = preload("res://scripts/assessment/modules/module_10/visual_clarity_config.gd")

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
@onready var symbol_container: Control = %SymbolContainer
@onready var landolt_symbol: Control = %LandoltSymbol

# Response Pad Buttons
@onready var response_pad: Control = %ResponsePad
@onready var btn_up: Button = %BtnUp
@onready var btn_left: Button = %BtnLeft
@onready var btn_down: Button = %BtnDown
@onready var btn_right: Button = %BtnRight

# Level Completion Modal Nodes
@onready var level_modal: PanelContainer = %LevelCompleteModal
@onready var level_modal_title: Label = %LevelModalTitle
@onready var level_modal_stats: Label = %LevelModalStats
@onready var level_modal_btn: Button = %LevelModalBtn

# Module Completion Modal Nodes
@onready var module_modal: PanelContainer = %ModuleCompleteModal
@onready var module_modal_summary: Label = %ModuleModalSummary
@onready var module_finish_btn: Button = %ModuleFinishBtn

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
	AssessmentManager.set_current_module(9) # Module 10 (0-indexed: 9)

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
	if back_btn:
		back_btn.pressed.connect(_on_back_pressed)
	if exit_btn:
		exit_btn.pressed.connect(_on_exit_requested)

	AssessmentManager.timer_tick.connect(_on_assessment_timer_tick)
	AssessmentManager.timer_expired.connect(_on_assessment_timer_expired)

	# Response buttons
	if btn_up:
		btn_up.pressed.connect(_on_orientation_selected.bind(VisualClarityConfig.ORIENTATION_UP))
	if btn_left:
		btn_left.pressed.connect(_on_orientation_selected.bind(VisualClarityConfig.ORIENTATION_LEFT))
	if btn_down:
		btn_down.pressed.connect(_on_orientation_selected.bind(VisualClarityConfig.ORIENTATION_DOWN))
	if btn_right:
		btn_right.pressed.connect(_on_orientation_selected.bind(VisualClarityConfig.ORIENTATION_RIGHT))

	# Modals
	if level_modal_btn:
		level_modal_btn.pressed.connect(_on_level_continue_pressed)
	if module_finish_btn:
		module_finish_btn.pressed.connect(_on_finish_assessment_pressed)


func _on_assessment_timer_tick(_seconds_left: float) -> void:
	_update_timer_display()


func _on_assessment_timer_expired() -> void:
	current_state = GameState.SESSION_EXPIRED
	_delay_timer.stop()
	_response_window_timer.stop()
	_feedback_timer.stop()
	_hide_stimulus()
	_set_response_pad_enabled(false)

	if cue_label:
		cue_label.text = "Session time expired."
		cue_label.modulate = VisualClarityConfig.COLOR_INCORRECT


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


# ==============================================================================
# LEVEL MANAGEMENT
# ==============================================================================

func _start_level(lvl: int) -> void:
	current_level = lvl
	current_trial_index = 0
	current_level_sequence = VisualClarityConfig.generate_level_sequence(current_level, rng)

	var lvl_data := VisualClarityConfig.get_level_data(current_level)
	if level_label:
		level_label.text = "LEVEL %d OF 3  •  %s" % [current_level, lvl_data["name"]]

	if level_modal:
		level_modal.visible = false

	_start_trial_sequence()


func _start_trial_sequence() -> void:
	var lvl_data := VisualClarityConfig.get_level_data(current_level)
	if current_trial_index >= lvl_data["trials_count"]:
		_finish_level()
		return

	current_state = GameState.WAITING_PRE_STIMULUS
	has_responded_this_trial = false
	trial_premature_count = 0

	current_trial_spec = VisualClarityConfig.generate_trial_spec(
		current_level,
		current_trial_index,
		current_level_sequence,
		rng
	)

	_hide_stimulus()
	_set_response_pad_enabled(false)

	if trials_label:
		trials_label.text = "TRIAL %d OF %d" % [
			current_trial_index + 1,
			current_trial_spec["total_trials"]
		]

	if cue_label:
		cue_label.text = "Observe symbol orientation..."
		cue_label.modulate = Color(0.207843, 0.282353, 0.239216, 0.85)

	_show_fixation(true)

	# Pre-stimulus delay
	var delay: float = current_trial_spec["inter_trial_interval"]
	_delay_timer.start(delay)


func _on_delay_timeout() -> void:
	if current_state != GameState.WAITING_PRE_STIMULUS:
		return

	_show_fixation(false)
	_present_stimulus()


func _present_stimulus() -> void:
	current_state = GameState.STIMULUS_ACTIVE
	trial_start_ticks_msec = Time.get_ticks_msec()
	has_responded_this_trial = false

	# Configure Landolt C Symbol
	if landolt_symbol:
		landolt_symbol.visible = true
		landolt_symbol.set("symbol_diameter", current_trial_spec["symbol_diameter"])
		landolt_symbol.set("stroke_width", current_trial_spec["stroke_width"])
		landolt_symbol.set("gap_size", current_trial_spec["gap_size"])
		landolt_symbol.set("orientation", current_trial_spec["orientation"])
		landolt_symbol.set("symbol_color", VisualClarityConfig.COLOR_STIMULUS)
		landolt_symbol.queue_redraw()

	_set_response_pad_enabled(true)

	if cue_label:
		cue_label.text = "Tap direction of gap: UP, RIGHT, DOWN, or LEFT"
		cue_label.modulate = Color(0.141176, 0.196078, 0.164706, 1.0)

	# Start response window timer
	_response_window_timer.start(current_trial_spec["response_window"])


func _hide_stimulus() -> void:
	if landolt_symbol:
		landolt_symbol.visible = false


func _show_fixation(show_flag: bool) -> void:
	if fixation_marker:
		fixation_marker.visible = show_flag


func _set_response_pad_enabled(enabled: bool) -> void:
	if btn_up:
		btn_up.disabled = not enabled
	if btn_left:
		btn_left.disabled = not enabled
	if btn_down:
		btn_down.disabled = not enabled
	if btn_right:
		btn_right.disabled = not enabled


# ==============================================================================
# INPUT & RESPONSE HANDLING
# ==============================================================================

func _on_orientation_selected(selected_dir: String) -> void:
	if current_state != GameState.STIMULUS_ACTIVE or has_responded_this_trial:
		return

	has_responded_this_trial = true
	_response_window_timer.stop()
	_set_response_pad_enabled(false)

	var rt_ms := maxi(Time.get_ticks_msec() - trial_start_ticks_msec, 1)
	var correct_dir: String = current_trial_spec["orientation"]
	var is_correct: bool = (selected_dir == correct_dir)

	_resolve_trial(is_correct, selected_dir, false, rt_ms)


func _on_response_window_timeout() -> void:
	if current_state != GameState.STIMULUS_ACTIVE or has_responded_this_trial:
		return

	has_responded_this_trial = true
	_set_response_pad_enabled(false)

	# Timeout omission
	_resolve_trial(false, "NONE", true, 0)


func _resolve_trial(is_correct: bool, selected_dir: String, is_timeout: bool, rt_ms: int) -> void:
	current_state = GameState.TRIAL_RESOLVED

	# Visual Feedback on Stimulus
	if landolt_symbol:
		var feedback_color := VisualClarityConfig.COLOR_CORRECT if is_correct else VisualClarityConfig.COLOR_INCORRECT
		landolt_symbol.set("symbol_color", feedback_color)
		landolt_symbol.queue_redraw()

	if cue_label:
		if is_correct:
			cue_label.text = "CORRECT  •  %s (%d ms)" % [selected_dir, rt_ms]
			cue_label.modulate = VisualClarityConfig.COLOR_CORRECT
		elif is_timeout:
			cue_label.text = "TIME EXPIRED  •  Response Window Ended"
			cue_label.modulate = VisualClarityConfig.COLOR_INCORRECT
		else:
			cue_label.text = "INCORRECT  •  Selected %s (Target was %s)" % [selected_dir, current_trial_spec["orientation"]]
			cue_label.modulate = VisualClarityConfig.COLOR_INCORRECT

	# Log Trial Record
	var record := {
		"session_id": AuthManager.get_current_session_id(),
		"module_id": 10,
		"level": current_level,
		"trial_index": current_trial_index,
		"trial_number": current_trial_index + 1,
		"orientation": current_trial_spec["orientation"],
		"selected_orientation": selected_dir,
		"symbol_diameter": current_trial_spec["symbol_diameter"],
		"stroke_width": current_trial_spec["stroke_width"],
		"gap_size": current_trial_spec["gap_size"],
		"is_correct": is_correct,
		"is_timeout": is_timeout,
		"response_time_ms": rt_ms,
		"timestamp": Time.get_datetime_string_from_system()
	}
	all_trials_raw.append(record)

	# Brief feedback interval
	_feedback_timer.start(0.40)


func _proceed_after_feedback() -> void:
	_hide_stimulus()
	current_trial_index += 1
	_start_trial_sequence()


# ==============================================================================
# COMPLETION MODALS & RESULTS
# ==============================================================================

func _finish_level() -> void:
	current_state = GameState.LEVEL_COMPLETED
	_hide_stimulus()
	_show_fixation(false)
	_set_response_pad_enabled(false)

	var lvl_records: Array[Dictionary] = []
	var correct_count := 0
	var sum_rt := 0

	for r in all_trials_raw:
		if r["level"] == current_level:
			lvl_records.append(r)
			if r["is_correct"]:
				correct_count += 1
				sum_rt += r["response_time_ms"]

	var total_lvl := lvl_records.size()
	var acc_pct := (float(correct_count) / float(total_lvl) * 100.0) if total_lvl > 0 else 0.0
	var avg_rt := (float(sum_rt) / float(correct_count)) if correct_count > 0 else 0.0

	level_summaries[current_level] = {
		"level": current_level,
		"trials": total_lvl,
		"correct": correct_count,
		"accuracy_pct": acc_pct,
		"avg_reaction_time_ms": avg_rt
	}

	if current_level < 3:
		if level_modal_title:
			var lvl_data := VisualClarityConfig.get_level_data(current_level)
			level_modal_title.text = "LEVEL %d COMPLETED: %s" % [current_level, lvl_data["name"]]
		if level_modal_stats:
			level_modal_stats.text = "Accuracy: %.0f%%  (%d of %d correct)\nAverage RT: %d ms\nSymbol Diameter: %.0fpx" % [
				acc_pct,
				correct_count,
				total_lvl,
				int(avg_rt),
				current_trial_spec["symbol_diameter"]
			]
		if level_modal_btn:
			var next_data := VisualClarityConfig.get_level_data(current_level + 1)
			level_modal_btn.text = "CONTINUE TO LEVEL %d (%s)" % [current_level + 1, next_data["name"]]

		if level_modal:
			level_modal.visible = true
	else:
		_finish_full_module()


func _on_level_continue_pressed() -> void:
	if level_modal:
		level_modal.visible = false
	_start_level(current_level + 1)


func _finish_full_module() -> void:
	current_state = GameState.MODULE_COMPLETED

	var total_trials: int = all_trials_raw.size()
	var total_correct := 0
	var total_incorrect := 0
	var sum_rt := 0
	var fastest_rt := 999999
	var slowest_rt := 0

	# Accuracy by size
	var size_perf: Dictionary = {}

	for r in all_trials_raw:
		var diam_key := "%.0fpx" % r["symbol_diameter"]
		if not size_perf.has(diam_key):
			size_perf[diam_key] = {"trials": 0, "correct": 0, "acc_pct": 0.0}
		size_perf[diam_key]["trials"] += 1

		if r["is_correct"]:
			total_correct += 1
			size_perf[diam_key]["correct"] += 1
			sum_rt += r["response_time_ms"]
			if r["response_time_ms"] < fastest_rt:
				fastest_rt = r["response_time_ms"]
			if r["response_time_ms"] > slowest_rt:
				slowest_rt = r["response_time_ms"]
		else:
			total_incorrect += 1

	for k in size_perf.keys():
		var t: int = size_perf[k]["trials"]
		var c: int = size_perf[k]["correct"]
		size_perf[k]["acc_pct"] = (float(c) / float(t) * 100.0) if t > 0 else 0.0

	var overall_avg_rt := (float(sum_rt) / float(total_correct)) if total_correct > 0 else 0.0
	var overall_acc := (float(total_correct) / float(total_trials) * 100.0) if total_trials > 0 else 0.0
	if fastest_rt == 999999:
		fastest_rt = 0

	var full_summary := {
		"module_id": 10,
		"module_name": "VISUAL CLARITY",
		"session_id": AuthManager.get_current_session_id(),
		"timestamp": Time.get_datetime_string_from_system(),
		"status": "completed",
		"total_trials": total_trials,
		"correct_responses": total_correct,
		"incorrect_responses": total_incorrect,
		"accuracy_percentage": overall_acc,
		"average_reaction_time_ms": overall_avg_rt,
		"fastest_reaction_time_ms": fastest_rt,
		"slowest_reaction_time_ms": slowest_rt,
		"accuracy_by_size": size_perf,
		"level_summaries": level_summaries,
		"trial_log": all_trials_raw
	}

	AssessmentManager.record_module_result(10, full_summary)

	if module_modal_summary:
		module_modal_summary.text = "Overall Accuracy: %.0f%%  •  Average RT: %d ms  •  Best: %d ms\nCorrect: %d of %d  |  Incorrect: %d\nVisual Clarity Assessment battery completed successfully." % [
			overall_acc,
			int(overall_avg_rt),
			fastest_rt,
			total_correct,
			total_trials,
			total_incorrect
		]

	if module_modal:
		module_modal.visible = true


func _on_finish_assessment_pressed() -> void:
	if module_finish_btn:
		module_finish_btn.disabled = true
	# Finalize the entire assessment battery and stop timer
	AssessmentManager.complete_assessment()
	# Navigate to Overall Assessment Results Screen
	SceneManager.goto_assessment_results()


func _on_back_pressed() -> void:
	SceneManager.goto_module_10_instruction()


func _on_exit_requested() -> void:
	SceneManager.goto_welcome()

