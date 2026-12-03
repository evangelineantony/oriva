# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_05/gameplay.gd
# Description: Gameplay Controller for Module 05: Perception Span
# Standard: ORYVA Global Gameplay Design Standard (Pure Black #000000, Geometric Neon Matrix)
# ==============================================================================
extends Control

# State Machine
enum GameState {
	INITIALIZING,
	FIXATION_ITI,
	PRESENTATION_STIMULUS,
	RETENTION_BLANK,
	RECALL_ACTIVE,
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
@onready var grid_container: GridContainer = %MatrixGrid
@onready var submit_container: Control = %SubmitContainer
@onready var submit_btn: Button = %SubmitBtn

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
var recall_start_ticks_msec: int = 0
var has_submitted_this_trial: bool = false
var active_cell_buttons: Array[Button] = []
var selected_cell_indices: Array[int] = []

# Cumulative Data Collection
var all_trials_raw: Array[Dictionary] = []
var level_summaries: Dictionary = {}

# RNG for random target cells
var rng: RandomNumberGenerator

# Timers
var _iti_timer: Timer
var _presentation_timer: Timer
var _retention_timer: Timer
var _response_window_timer: Timer


func _ready() -> void:
	rng = RandomNumberGenerator.new()
	rng.randomize()

	_setup_timers()
	_update_timer_display()
	_connect_signals()

	# Set module index to Module 5 (0-indexed: 4)
	AssessmentManager.set_current_module(4)
	if not AssessmentManager.is_timer_active():
		AssessmentManager.start_assessment_timer()

	_start_level(1)


func _setup_timers() -> void:
	_iti_timer = Timer.new()
	_iti_timer.one_shot = true
	_iti_timer.timeout.connect(_on_iti_timeout)
	add_child(_iti_timer)

	_presentation_timer = Timer.new()
	_presentation_timer.one_shot = true
	_presentation_timer.timeout.connect(_on_presentation_timeout)
	add_child(_presentation_timer)

	_retention_timer = Timer.new()
	_retention_timer.one_shot = true
	_retention_timer.timeout.connect(_on_retention_timeout)
	add_child(_retention_timer)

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

	if submit_btn:
		submit_btn.pressed.connect(_on_submit_pressed)

	if level_modal_btn:
		level_modal_btn.pressed.connect(_on_proceed_next_level_pressed)

	if module_continue_btn:
		module_continue_btn.pressed.connect(_on_continue_to_module_6_pressed)


func _on_assessment_timer_tick(_remaining_seconds: float) -> void:
	_update_timer_display()


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_assessment_timer_expired() -> void:
	current_state = GameState.SESSION_EXPIRED
	_iti_timer.stop()
	_presentation_timer.stop()
	_retention_timer.stop()
	_response_window_timer.stop()
	_lock_all_inputs()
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
	var lvl_data: Dictionary = PerceptionSpanConfig.get_level_data(current_level)
	if level_label:
		level_label.text = "LEVEL %d OF 3  •  %s" % [current_level, lvl_data["name"]]
	if trials_label:
		trials_label.text = "TRIAL %d OF %d" % [current_trial_index + 1, lvl_data["trials_count"]]
	if cue_label:
		cue_label.text = "Observe and remember the highlighted symbols..."


func _start_next_trial_sequence() -> void:
	if current_state == GameState.SESSION_EXPIRED:
		return

	var lvl_data: Dictionary = PerceptionSpanConfig.get_level_data(current_level)
	if current_trial_index >= lvl_data["trials_count"]:
		_finish_current_level()
		return

	current_trial_spec = PerceptionSpanConfig.get_trial_spec(current_level, current_trial_index, rng)
	_update_level_header()

	# Inter-Trial Interval (ITI) with fixation reticle
	current_state = GameState.FIXATION_ITI
	has_submitted_this_trial = false
	selected_cell_indices.clear()
	_hide_matrix()
	_show_submit_button(false)
	_show_fixation(true)

	_iti_timer.start(current_trial_spec["inter_trial_interval"])


func _on_iti_timeout() -> void:
	if current_state != GameState.FIXATION_ITI or current_state == GameState.SESSION_EXPIRED:
		return

	_show_fixation(false)
	_start_stimulus_presentation()


func _show_fixation(visible_flag: bool) -> void:
	if fixation_marker:
		fixation_marker.visible = visible_flag


func _start_stimulus_presentation() -> void:
	current_state = GameState.PRESENTATION_STIMULUS
	has_submitted_this_trial = false
	selected_cell_indices.clear()

	_build_grid_cells(current_trial_spec["grid_dimension"])

	# Highlight target cells
	var target_indices: Array = current_trial_spec["target_indices"]
	for idx in target_indices:
		if idx >= 0 and idx < active_cell_buttons.size():
			_set_cell_visual_state(active_cell_buttons[idx], "stimulus")

	if cue_label:
		cue_label.text = "Memorize the highlighted symbol positions..."

	_presentation_timer.start(current_trial_spec["presentation_duration"])


func _on_presentation_timeout() -> void:
	if current_state != GameState.PRESENTATION_STIMULUS or current_state == GameState.SESSION_EXPIRED:
		return

	# Transition to Retention Phase (blank grid)
	current_state = GameState.RETENTION_BLANK

	# Clear highlights on all cells
	for btn in active_cell_buttons:
		_set_cell_visual_state(btn, "unselected")

	if cue_label:
		cue_label.text = "..."

	_retention_timer.start(current_trial_spec["retention_duration"])


func _on_retention_timeout() -> void:
	if current_state != GameState.RETENTION_BLANK or current_state == GameState.SESSION_EXPIRED:
		return

	# Transition to Recall Active Phase
	current_state = GameState.RECALL_ACTIVE
	recall_start_ticks_msec = Time.get_ticks_msec()

	# Enable input on all grid cells
	for btn in active_cell_buttons:
		btn.mouse_filter = Control.MOUSE_FILTER_STOP

	_show_submit_button(true)

	if cue_label:
		cue_label.text = "Select the remembered positions and press SUBMIT."

	_response_window_timer.start(current_trial_spec["response_window"])


func _build_grid_cells(dim: int) -> void:
	_clear_cell_buttons()

	grid_container.columns = dim

	var cell_size := Vector2(100.0, 100.0) if dim == 4 else Vector2(120.0, 120.0)
	var total_cells := dim * dim

	for i in range(total_cells):
		var btn := Button.new()
		btn.name = "Cell_%d" % i
		btn.custom_minimum_size = cell_size
		btn.size = cell_size
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_filter = Control.MOUSE_FILTER_IGNORE # Locked during presentation

		_set_cell_visual_state(btn, "unselected")

		btn.pressed.connect(_on_cell_pressed.bind(i, btn))

		grid_container.add_child(btn)
		active_cell_buttons.append(btn)

	grid_container.visible = true


func _set_cell_visual_state(btn: Button, state_name: String) -> void:
	var style := StyleBoxFlat.new()
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_right = 12
	style.corner_radius_bottom_left = 12
	style.shadow_size = 0 # STRICT NO GLOW

	match state_name:
		"stimulus":
			style.bg_color = PerceptionSpanConfig.COLOR_STIMULUS
			style.border_width_left = 3
			style.border_width_top = 3
			style.border_width_right = 3
			style.border_width_bottom = 3
			style.border_color = PerceptionSpanConfig.COLOR_STIMULUS
		"selected":
			style.bg_color = Color(0.04, 0.20, 0.14, 0.95)
			style.border_width_left = 3
			style.border_width_top = 3
			style.border_width_right = 3
			style.border_width_bottom = 3
			style.border_color = PerceptionSpanConfig.COLOR_SELECTED
		"correct":
			style.bg_color = PerceptionSpanConfig.COLOR_SELECTED
			style.border_width_left = 3
			style.border_width_top = 3
			style.border_width_right = 3
			style.border_width_bottom = 3
			style.border_color = PerceptionSpanConfig.COLOR_SELECTED
		"incorrect":
			style.bg_color = PerceptionSpanConfig.COLOR_INCORRECT
			style.border_width_left = 3
			style.border_width_top = 3
			style.border_width_right = 3
			style.border_width_bottom = 3
			style.border_color = PerceptionSpanConfig.COLOR_INCORRECT
		"omitted":
			style.bg_color = Color(0.02, 0.04, 0.06, 0.95)
			style.border_width_left = 2
			style.border_width_top = 2
			style.border_width_right = 2
			style.border_width_bottom = 2
			style.border_color = PerceptionSpanConfig.COLOR_STIMULUS
		"unselected":
			style.bg_color = PerceptionSpanConfig.COLOR_CELL_BG
			style.border_width_left = 1
			style.border_width_top = 1
			style.border_width_right = 1
			style.border_width_bottom = 1
			style.border_color = PerceptionSpanConfig.COLOR_CELL_BORDER

	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", style)
	btn.add_theme_stylebox_override("pressed", style)
	btn.add_theme_stylebox_override("disabled", style)


func _on_cell_pressed(cell_idx: int, btn: Button) -> void:
	if current_state != GameState.RECALL_ACTIVE or has_submitted_this_trial:
		return

	if selected_cell_indices.has(cell_idx):
		# Deselect
		selected_cell_indices.erase(cell_idx)
		_set_cell_visual_state(btn, "unselected")
	else:
		# Select
		selected_cell_indices.append(cell_idx)
		_set_cell_visual_state(btn, "selected")


func _show_submit_button(show_flag: bool) -> void:
	if submit_container:
		submit_container.visible = show_flag
	if submit_btn:
		submit_btn.disabled = not show_flag


func _hide_matrix() -> void:
	if grid_container:
		grid_container.visible = false
	_clear_cell_buttons()


func _clear_cell_buttons() -> void:
	for btn in active_cell_buttons:
		if is_instance_valid(btn):
			btn.queue_free()
	active_cell_buttons.clear()


func _lock_all_inputs() -> void:
	for btn in active_cell_buttons:
		if is_instance_valid(btn):
			btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if submit_btn:
		submit_btn.disabled = true


# ==============================================================================
# SUBMISSION & RECALL VALIDATION
# ==============================================================================

func _on_submit_pressed() -> void:
	if current_state != GameState.RECALL_ACTIVE or has_submitted_this_trial:
		return

	has_submitted_this_trial = true
	_response_window_timer.stop()
	_lock_all_inputs()

	var rt_ms := Time.get_ticks_msec() - recall_start_ticks_msec
	_evaluate_trial_submission(rt_ms, false)


func _on_response_window_timeout() -> void:
	if current_state != GameState.RECALL_ACTIVE or has_submitted_this_trial:
		return

	has_submitted_this_trial = true
	_lock_all_inputs()

	var rt_ms := int(current_trial_spec["response_window"] * 1000.0)
	_evaluate_trial_submission(rt_ms, true)


func _evaluate_trial_submission(rt_ms: int, is_timeout: bool) -> void:
	current_state = GameState.TRIAL_RESOLVED

	var target_indices: Array = current_trial_spec["target_indices"]
	var correct_count: int = 0
	var incorrect_count: int = 0
	var omitted_count: int = 0

	for sel in selected_cell_indices:
		if target_indices.has(sel):
			correct_count += 1
			if sel < active_cell_buttons.size():
				_set_cell_visual_state(active_cell_buttons[sel], "correct")
		else:
			incorrect_count += 1
			if sel < active_cell_buttons.size():
				_set_cell_visual_state(active_cell_buttons[sel], "incorrect")

	for tgt in target_indices:
		if not selected_cell_indices.has(tgt):
			omitted_count += 1
			if tgt < active_cell_buttons.size():
				_set_cell_visual_state(active_cell_buttons[tgt], "omitted")

	var total_target_items: int = current_trial_spec["target_count"]
	var accuracy_pct: float = (float(correct_count) / float(total_target_items) * 100.0) if total_target_items > 0 else 0.0

	var trial_record := {
		"session_id": AuthManager.get_current_session_id(),
		"module_id": 5,
		"level": current_level,
		"trial_index": current_trial_index,
		"trial_number": current_trial_index + 1,
		"grid_dimension": current_trial_spec["grid_dimension"],
		"total_target_items": total_target_items,
		"target_indices": target_indices.duplicate(),
		"selected_indices": selected_cell_indices.duplicate(),
		"correct_count": correct_count,
		"incorrect_count": incorrect_count,
		"omitted_count": omitted_count,
		"accuracy_pct": accuracy_pct,
		"response_time_ms": rt_ms,
		"is_timeout": is_timeout,
		"timestamp": Time.get_datetime_string_from_system()
	}
	all_trials_raw.append(trial_record)

	if cue_label:
		if is_timeout:
			cue_label.text = "Recall window expired."
		else:
			cue_label.text = "Recall submitted: %d/%d correct (%d error, %d omitted)." % [
				correct_count, total_target_items, incorrect_count, omitted_count
			]

	# Brief feedback interval before next trial
	get_tree().create_timer(0.50).timeout.connect(_proceed_after_trial)


func _proceed_after_trial() -> void:
	_hide_matrix()
	_show_submit_button(false)
	current_trial_index += 1
	_start_next_trial_sequence()


# ==============================================================================
# LEVEL & MODULE COMPLETION
# ==============================================================================

func _finish_current_level() -> void:
	current_state = GameState.LEVEL_COMPLETED
	_hide_matrix()
	_show_submit_button(false)
	_show_fixation(false)

	var level_trials: Array[Dictionary] = []
	for t in all_trials_raw:
		if t["level"] == current_level:
			level_trials.append(t)

	var total_targets: int = 0
	var total_correct: int = 0
	var total_incorrect: int = 0
	var total_omitted: int = 0
	var total_rt: float = 0.0

	for t in level_trials:
		total_targets += t["total_target_items"]
		total_correct += t["correct_count"]
		total_incorrect += t["incorrect_count"]
		total_omitted += t["omitted_count"]
		total_rt += t["response_time_ms"]

	var level_accuracy: float = (float(total_correct) / float(total_targets) * 100.0) if total_targets > 0 else 0.0
	var avg_rt: float = (total_rt / float(level_trials.size())) if level_trials.size() > 0 else 0.0

	level_summaries[current_level] = {
		"level": current_level,
		"trials": level_trials.size(),
		"total_targets": total_targets,
		"correct": total_correct,
		"incorrect": total_incorrect,
		"omitted": total_omitted,
		"accuracy_pct": level_accuracy,
		"avg_rt_ms": avg_rt
	}

	if current_level < 3:
		_show_level_complete_modal(current_level, level_accuracy, avg_rt)
	else:
		_finish_full_module()


func _show_level_complete_modal(completed_level: int, accuracy: float, avg_rt: float) -> void:
	var next_lvl := completed_level + 1
	var next_name: String = PerceptionSpanConfig.get_level_data(next_lvl)["name"]

	if level_modal_title:
		level_modal_title.text = "LEVEL %d COMPLETED" % completed_level
	if level_modal_stats:
		level_modal_stats.text = "Recall Accuracy: %.1f%%    •    Average RT: %d ms" % [accuracy, int(avg_rt)]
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
	AssessmentManager.record_module_result(5, full_summary)

	_show_module_complete_modal(full_summary)


func _calculate_full_module_metrics() -> Dictionary:
	var total_trials: int = all_trials_raw.size()
	var total_target_items: int = 0
	var total_correct_recalled: int = 0
	var total_incorrect_recalled: int = 0
	var total_omitted_items: int = 0
	var total_rt: float = 0.0

	for t in all_trials_raw:
		total_target_items += t["total_target_items"]
		total_correct_recalled += t["correct_count"]
		total_incorrect_recalled += t["incorrect_count"]
		total_omitted_items += t["omitted_count"]
		total_rt += t["response_time_ms"]

	var accuracy_pct: float = (float(total_correct_recalled) / float(total_target_items) * 100.0) if total_target_items > 0 else 0.0
	var avg_rt: float = (total_rt / float(total_trials)) if total_trials > 0 else 0.0

	return {
		"module_id": 5,
		"module_name": "PERCEPTION SPAN",
		"session_id": AuthManager.get_current_session_id(),
		"timestamp": Time.get_datetime_string_from_system(),
		"status": "completed",
		"total_trials": total_trials,
		"total_target_items": total_target_items,
		"correct_recalled": total_correct_recalled,
		"incorrect_recalled": total_incorrect_recalled,
		"omitted_items": total_omitted_items,
		"accuracy_percentage": accuracy_pct,
		"average_response_time_ms": avg_rt,
		"level_summaries": level_summaries.duplicate(),
		"trial_log": all_trials_raw.duplicate()
	}


func _show_module_complete_modal(summary: Dictionary) -> void:
	if level_modal:
		level_modal.visible = false

	if module_modal_summary:
		var txt := "Overall Recall Accuracy: %.1f%%  •  Average Reaction Time: %d ms\n\n" % [
			summary["accuracy_percentage"],
			int(summary["average_response_time_ms"])
		]
		txt += "Items Recalled: %d of %d  |  Errors: %d  |  Omitted: %d\n" % [
			summary["correct_recalled"],
			summary["total_target_items"],
			summary["incorrect_recalled"],
			summary["omitted_items"]
		]
		txt += "\nAll 3 levels completed successfully. Results saved to participant session."
		module_modal_summary.text = txt

	if module_modal:
		module_modal.visible = true


func _on_continue_to_module_6_pressed() -> void:
	SceneManager.goto_module_6()


func _on_exit_requested() -> void:
	_iti_timer.stop()
	_presentation_timer.stop()
	_retention_timer.stop()
	_response_window_timer.stop()
	_clear_cell_buttons()
	SceneManager.goto_module_5_instruction()

