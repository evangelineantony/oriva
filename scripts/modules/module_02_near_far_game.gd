# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_02_near_far_game.gd
# Description: Playable Gameplay Controller for Module 02: Near-Far Quickness
# Standard: ORYVA Global Gameplay Design Standard (Pure Black #000000, Neon Target Palette)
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
@onready var target_button: Button = %TargetButton
@onready var target_label: Label = %TargetLabel
@onready var target_subring: Control = %TargetSubring

# Level Completion Modal Nodes
@onready var level_modal: PanelContainer = %LevelCompleteModal
@onready var level_modal_title: Label = %LevelModalTitle
@onready var level_modal_stats: Label = %LevelModalStats
@onready var level_modal_btn: Button = %LevelModalBtn

# Module Completion Modal Nodes
@onready var module_modal: PanelContainer = %ModuleCompleteModal
@onready var module_modal_summary: Label = %ModuleModalSummary
@onready var module_continue_btn: Button = %ModuleContinueBtn

# Gameplay & Trial State
var current_level: int = 1
var current_trial_index: int = 0
var current_state: GameState = GameState.INITIALIZING

var current_trial_spec: Dictionary = {}
var trial_start_ticks_msec: int = 0
var has_responded_this_trial: bool = false
var last_condition: String = ""

# Data Recording Structures
var all_trials_raw: Array[Dictionary] = []
var level_summaries: Dictionary = {}

# Timers
var _iti_timer: Timer
var _response_window_timer: Timer


func _ready() -> void:
	_setup_timers()
	_update_timer_display()
	_connect_signals()

	# Start Module 2 session
	AssessmentManager.set_current_module(1) # Module 2 (0-indexed: 1)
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

	if target_button:
		target_button.pressed.connect(_on_target_pressed)

	if arena_bg:
		arena_bg.gui_input.connect(_on_arena_bg_input)

	if level_modal_btn:
		level_modal_btn.pressed.connect(_on_proceed_next_level_pressed)

	if module_continue_btn:
		module_continue_btn.pressed.connect(_on_continue_to_module_3_pressed)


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
# LEVEL & TRIAL LIFECYCLE
# ==============================================================================

func _start_level(level: int) -> void:
	current_level = level
	current_trial_index = 0
	last_condition = ""
	_update_level_header()
	if level_modal:
		level_modal.visible = false
	if module_modal:
		module_modal.visible = false

	_start_next_trial_sequence()


func _update_level_header() -> void:
	var lvl_data: Dictionary = NearFarLevelConfig.get_level_data(current_level)
	if level_label:
		level_label.text = "LEVEL %d OF 3  •  %s" % [current_level, lvl_data["name"]]
	if trials_label:
		trials_label.text = "TRIAL %d OF %d" % [current_trial_index + 1, lvl_data["total_trials"]]
	if cue_label:
		cue_label.text = "Shift visual focus as target changes. Tap target quickly."


func _start_next_trial_sequence() -> void:
	if current_state == GameState.SESSION_EXPIRED:
		return

	var lvl_data: Dictionary = NearFarLevelConfig.get_level_data(current_level)
	if current_trial_index >= lvl_data["total_trials"]:
		_finish_current_level()
		return

	current_trial_spec = NearFarLevelConfig.get_trial_spec(current_level, current_trial_index, last_condition)
	_update_level_header()

	# Begin Inter-Trial Interval (ITI) with central fixation cue
	current_state = GameState.FIXATION_ITI
	has_responded_this_trial = false
	_hide_stimulus()
	_show_fixation(true)

	_iti_timer.start(current_trial_spec["inter_trial_interval"])


func _on_iti_timeout() -> void:
	if current_state != GameState.FIXATION_ITI or current_state == GameState.SESSION_EXPIRED:
		return

	# Present Stimulus
	_show_fixation(false)
	_present_stimulus(current_trial_spec)


func _show_fixation(visible_flag: bool) -> void:
	if fixation_marker:
		fixation_marker.visible = visible_flag


func _present_stimulus(spec: Dictionary) -> void:
	current_state = GameState.STIMULUS_ACTIVE
	has_responded_this_trial = false

	var condition: String = spec["condition"]
	var target_size: Vector2 = spec["target_size"]
	var target_color: Color = spec["target_color"]
	var norm_pos: Vector2 = spec["normalized_position"]

	# Compute arena pixel coordinates with strict boundary margins
	var arena_rect: Vector2 = arena_area.size
	if arena_rect.x < 200.0 or arena_rect.y < 200.0:
		arena_rect = Vector2(get_viewport_rect().size.x, get_viewport_rect().size.y - 112.0)

	var margin_x := 60.0
	var margin_y := 40.0
	var usable_w: float = maxf(100.0, arena_rect.x - target_size.x - margin_x * 2.0)
	var usable_h: float = maxf(100.0, arena_rect.y - target_size.y - margin_y * 2.0)

	var target_pos := Vector2(
		margin_x + norm_pos.x * usable_w,
		margin_y + norm_pos.y * usable_h
	)

	# Configure target button geometry
	target_button.size = target_size
	target_button.position = target_pos
	target_button.visible = true
	target_button.disabled = false
	target_button.mouse_filter = Control.MOUSE_FILTER_STOP

	# Set label text
	if target_label:
		target_label.text = condition
		target_label.modulate = target_color
		target_label.add_theme_font_size_override("font_size", 20 if condition == "NEAR" else 13)

	# Style target with sharp borders - strictly NO glow or bloom
	_apply_target_style(target_color, condition)

	# Record stimulus onset timestamp
	trial_start_ticks_msec = Time.get_ticks_msec()

	# Start response window timer
	_response_window_timer.start(spec["response_window"])


func _apply_target_style(color: Color, condition: String) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.95)
	style.border_width_left = 3 if condition == "NEAR" else 2
	style.border_width_top = 3 if condition == "NEAR" else 2
	style.border_width_right = 3 if condition == "NEAR" else 2
	style.border_width_bottom = 3 if condition == "NEAR" else 2
	style.border_color = color
	var radius := int(target_button.size.x / 2.0)
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_right = radius
	style.corner_radius_bottom_left = radius
	style.shadow_size = 0 # STRICT NO GLOW

	target_button.add_theme_stylebox_override("normal", style)
	target_button.add_theme_stylebox_override("hover", style)
	target_button.add_theme_stylebox_override("pressed", style)
	target_button.add_theme_stylebox_override("disabled", style)


func _hide_stimulus() -> void:
	if target_button:
		target_button.visible = false
		target_button.disabled = true


# ==============================================================================
# INPUT & RESPONSE HANDLING
# ==============================================================================

func _on_target_pressed() -> void:
	if current_state != GameState.STIMULUS_ACTIVE or has_responded_this_trial:
		return

	has_responded_this_trial = true
	var rt_ms: int = Time.get_ticks_msec() - trial_start_ticks_msec
	_response_window_timer.stop()

	_evaluate_response(true, false, rt_ms)


func _on_arena_bg_input(event: InputEvent) -> void:
	if current_state != GameState.STIMULUS_ACTIVE or has_responded_this_trial:
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		has_responded_this_trial = true
		var rt_ms: int = Time.get_ticks_msec() - trial_start_ticks_msec
		_response_window_timer.stop()
		_evaluate_response(false, false, rt_ms)
	elif event is InputEventScreenTouch and event.pressed:
		has_responded_this_trial = true
		var rt_ms: int = Time.get_ticks_msec() - trial_start_ticks_msec
		_response_window_timer.stop()
		_evaluate_response(false, false, rt_ms)


func _on_response_window_timeout() -> void:
	if current_state != GameState.STIMULUS_ACTIVE or has_responded_this_trial:
		return

	has_responded_this_trial = true
	var rt_ms: int = int(current_trial_spec["response_window"] * 1000.0)
	_evaluate_response(false, true, rt_ms)


func _evaluate_response(is_hit: bool, is_miss: bool, rt_ms: int) -> void:
	current_state = GameState.TRIAL_RESOLVED
	_hide_stimulus()

	var record := {
		"session_id": AuthManager.get_current_session_id(),
		"module_id": 2,
		"level": current_level,
		"trial_index": current_trial_index,
		"trial_number": current_trial_index + 1,
		"condition": current_trial_spec["condition"],
		"is_shift": current_trial_spec["is_shift"],
		"prev_condition": current_trial_spec["prev_condition"],
		"is_hit": is_hit,
		"is_miss": is_miss,
		"response_code": "hit" if is_hit else ("miss" if is_miss else "arena_touch"),
		"response_time_ms": rt_ms,
		"timestamp": Time.get_datetime_string_from_system()
	}
	all_trials_raw.append(record)
	last_condition = current_trial_spec["condition"]

	# Subtle, fast visual feedback
	if is_hit:
		if cue_label:
			cue_label.text = "Registered: %s in %d ms" % [current_trial_spec["condition"], rt_ms]
	elif is_miss:
		if cue_label:
			cue_label.text = "Missed: Time limit expired."
	else:
		if cue_label:
			cue_label.text = "Spatial inaccuracy: Target missed."

	# Advance to next trial after brief feedback interval
	get_tree().create_timer(0.35).timeout.connect(_proceed_after_feedback)


func _proceed_after_feedback() -> void:
	current_trial_index += 1
	_start_next_trial_sequence()


# ==============================================================================
# LEVEL & MODULE PROGRESSION
# ==============================================================================

func _finish_current_level() -> void:
	current_state = GameState.LEVEL_COMPLETED
	_hide_stimulus()
	_show_fixation(false)

	var level_trials: Array[Dictionary] = []
	for t in all_trials_raw:
		if t["level"] == current_level:
			level_trials.append(t)

	var hits: int = 0
	var misses: int = 0
	var errors: int = 0
	var total_rt_hits: float = 0.0

	for t in level_trials:
		if t["is_hit"]:
			hits += 1
			total_rt_hits += float(t["response_time_ms"])
		elif t["is_miss"]:
			misses += 1
		else:
			errors += 1

	var accuracy: float = (float(hits) / float(level_trials.size()) * 100.0) if level_trials.size() > 0 else 0.0
	var avg_rt: float = (total_rt_hits / float(hits)) if hits > 0 else 0.0

	level_summaries[current_level] = {
		"level": current_level,
		"trials": level_trials.size(),
		"hits": hits,
		"misses": misses,
		"errors": errors,
		"accuracy_pct": accuracy,
		"avg_reaction_time_ms": avg_rt
	}

	if current_level >= 3:
		_finish_full_module()
	else:
		_show_level_complete_modal(level_summaries[current_level])


func _show_level_complete_modal(summary: Dictionary) -> void:
	if level_modal_title:
		level_modal_title.text = "LEVEL %d COMPLETED" % current_level

	if level_modal_stats:
		var txt := "Accuracy: %.1f%%  •  Average Reaction Time: %d ms\n" % [
			summary["accuracy_pct"],
			int(summary["avg_reaction_time_ms"])
		]
		txt += "Hits: %d | Misses: %d | Spatial Errors: %d\n" % [
			summary["hits"],
			summary["misses"],
			summary["errors"]
		]
		var next_lvl_data: Dictionary = NearFarLevelConfig.get_level_data(current_level + 1)
		txt += "\nNext Level: %s (%s)" % [next_lvl_data["name"], next_lvl_data["description"]]
		level_modal_stats.text = txt

	if level_modal_btn:
		level_modal_btn.text = "PROCEED TO LEVEL %d: %s" % [
			current_level + 1,
			NearFarLevelConfig.get_level_data(current_level + 1)["name"]
		]

	if level_modal:
		level_modal.visible = true


func _on_proceed_next_level_pressed() -> void:
	if current_level < 3:
		_start_level(current_level + 1)


func _finish_full_module() -> void:
	current_state = GameState.MODULE_COMPLETED
	var full_summary: Dictionary = _calculate_full_module_metrics()

	# Save results to central AssessmentManager
	AssessmentManager.record_module_result(2, full_summary)

	_show_module_complete_modal(full_summary)


func _calculate_full_module_metrics() -> Dictionary:
	var total_trials: int = all_trials_raw.size()
	var total_hits: int = 0
	var total_misses: int = 0
	var total_errors: int = 0
	var total_rt: float = 0.0

	var near_hits: int = 0
	var near_rt_sum: float = 0.0
	var far_hits: int = 0
	var far_rt_sum: float = 0.0

	var shift_hits: int = 0
	var shift_rt_sum: float = 0.0

	for t in all_trials_raw:
		if t["is_hit"]:
			total_hits += 1
			var rt: float = float(t["response_time_ms"])
			total_rt += rt

			if t["condition"] == "NEAR":
				near_hits += 1
				near_rt_sum += rt
			else:
				far_hits += 1
				far_rt_sum += rt

			if t["is_shift"]:
				shift_hits += 1
				shift_rt_sum += rt
		elif t["is_miss"]:
			total_misses += 1
		else:
			total_errors += 1

	var accuracy_pct: float = (float(total_hits) / float(total_trials) * 100.0) if total_trials > 0 else 0.0
	var avg_rt: float = (total_rt / float(total_hits)) if total_hits > 0 else 0.0
	var avg_near_rt: float = (near_rt_sum / float(near_hits)) if near_hits > 0 else 0.0
	var avg_far_rt: float = (far_rt_sum / float(far_hits)) if far_hits > 0 else 0.0
	var avg_shift_rt: float = (shift_rt_sum / float(shift_hits)) if shift_hits > 0 else 0.0

	return {
		"module_id": 2,
		"module_name": "NEAR-FAR QUICKNESS",
		"session_id": AuthManager.get_current_session_id(),
		"timestamp": Time.get_datetime_string_from_system(),
		"status": "completed",
		"total_trials": total_trials,
		"hits": total_hits,
		"misses": total_misses,
		"errors": total_errors,
		"accuracy_percentage": accuracy_pct,
		"average_reaction_time_ms": avg_rt,
		"near_reaction_time_ms": avg_near_rt,
		"far_reaction_time_ms": avg_far_rt,
		"shift_quickness_cost_ms": maxf(0.0, avg_shift_rt - avg_rt),
		"level_summaries": level_summaries.duplicate(),
		"trial_log": all_trials_raw.duplicate()
	}


func _show_module_complete_modal(summary: Dictionary) -> void:
	if level_modal:
		level_modal.visible = false

	if module_modal_summary:
		var txt := "Overall Accuracy: %.1f%%  •  Average Reaction Time: %d ms\n\n" % [
			summary["accuracy_percentage"],
			int(summary["average_reaction_time_ms"])
		]
		txt += "Near Targets: %d ms  |  Far Targets: %d ms\n" % [
			int(summary["near_reaction_time_ms"]),
			int(summary["far_reaction_time_ms"])
		]
		txt += "Accommodation Shift Cost: %d ms\n" % int(summary["shift_quickness_cost_ms"])
		txt += "\nAll 3 levels completed successfully. Results saved to participant session."
		module_modal_summary.text = txt

	if module_modal:
		module_modal.visible = true


func _on_continue_to_module_3_pressed() -> void:
	SceneManager.goto_module_3()


func _on_exit_requested() -> void:
	_iti_timer.stop()
	_response_window_timer.stop()
	_hide_stimulus()
	SceneManager.goto_module_2_instruction()
