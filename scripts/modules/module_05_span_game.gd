# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_05_span_game.gd
# Description: Active Gameplay Controller for Module 5: Perception Span
#              Phase 2: 3 unscored practice trials -> transition notice ->
#              Phase 3: Performance-adaptive 3x3 to 9x9 (up to 81 positions)
#              assessment: 7 base trials + up to 2 slower-than-mean trials -> Results.
# ==============================================================================
extends Control

enum Phase {
	PRACTICE,
	PRACTICE_TRANSITION,
	FORMAL_TEST,
	COMPLETED
}

enum TrialStage {
	IDLE,
	ITI,
	PRESENT,
	RETENTION,
	RECALL,
	FEEDBACK
}

const PRACTICE_TRIAL_COUNT := 3
const PRACTICE_BUDGET_SEC := 25.0
const PRACTICE_PRESENT_SEC := 1.45
const PRACTICE_ITI_SEC := 0.45
const PRACTICE_RESPONSE_WINDOW := 12.0
const PRACTICE_TRANSITION_SEC := 1.4
const FEEDBACK_HOLD_PRACTICE := 0.50
const FEEDBACK_HOLD_FORMAL := 0.32

const BASE_FORMAL_TRIALS := 7
const MAX_ADDITIONAL_TRIALS := 2
const MAX_GRID_LEVEL := 7

const LEVEL_SPECS := {
	1: {"grid_dimension": 3, "target_count": 3, "presentation_duration": 1.10, "response_window": 8.5, "inter_trial_interval": 0.50},
	2: {"grid_dimension": 4, "target_count": 4, "presentation_duration": 0.95, "response_window": 9.0, "inter_trial_interval": 0.48},
	3: {"grid_dimension": 5, "target_count": 5, "presentation_duration": 0.85, "response_window": 9.5, "inter_trial_interval": 0.45},
	4: {"grid_dimension": 6, "target_count": 6, "presentation_duration": 0.75, "response_window": 10.0, "inter_trial_interval": 0.42},
	5: {"grid_dimension": 7, "target_count": 7, "presentation_duration": 0.68, "response_window": 10.5, "inter_trial_interval": 0.40},
	6: {"grid_dimension": 8, "target_count": 8, "presentation_duration": 0.60, "response_window": 11.0, "inter_trial_interval": 0.38},
	7: {"grid_dimension": 9, "target_count": 10, "presentation_duration": 0.52, "response_window": 11.5, "inter_trial_interval": 0.35}
}

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var back_btn: Button = %BackBtn
@onready var phase_badge_lbl: Label = %PhaseBadgeLabel
@onready var budget_label: Label = %BudgetLabel
@onready var timer_label: Label = %TimerLabel
@onready var pause_btn: Button = %PauseBtn
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")

@onready var trial_counter_label: Label = %TrialCounterLabel
@onready var grid_info_label: Label = %GridInfoLabel
@onready var progress_bar: ProgressBar = %PhaseProgressBar
@onready var cue_prompt_label: Label = %CuePromptLabel

@onready var matrix_card: PanelContainer = %MatrixCard
@onready var matrix_grid: GridContainer = %MatrixGrid
@onready var submit_btn: Button = %SubmitBtn
@onready var feedback_label: Label = %FeedbackLabel

@onready var transition_modal: PanelContainer = %TransitionModal
@onready var level_modal: PanelContainer = %LevelModal
@onready var pause_modal: PanelContainer = %PauseModal
@onready var resume_btn: Button = %ResumeBtn
@onready var pause_exit_btn: Button = %PauseExitBtn

var current_phase: Phase = Phase.PRACTICE
var current_stage: TrialStage = TrialStage.IDLE
var _rng := RandomNumberGenerator.new()

# Practice (strictly isolated)
var _practice_completed: int = 0
var _practice_log: Array[Dictionary] = []

# Formal adaptive 3x3 -> 9x9 state (7 base trials + up to 2 slower-than-mean trials)
var current_level: int = 1
var peak_level_reached: int = 1
var max_span_recalled: int = 0
var _planned_formal_trials: int = BASE_FORMAL_TRIALS
var _additional_trials_added: int = 0
var _base_mean_rt_ms: float = 0.0
var _formal_completed_count: int = 0
var _formal_log: Array[Dictionary] = []
var _miss_window_streak: int = 0
var _prev_target_indices: Array[int] = []
var current_trial_spec: Dictionary = {}
var _formal_duration_sec: float = 0.0
var _phase_elapsed_sec: float = 0.0

# Matrix UI & active trial tracking
var _cell_buttons: Array[Button] = []
var _cell_dots: Array[ColorRect] = []
var _selected_indices: Array[int] = []
var _recall_start_msec: int = 0
var _is_paused: bool = false
var _paused_by_utility: bool = false

var _iti_timer: Timer
var _presentation_timer: Timer
var _retention_timer: Timer
var _response_timer: Timer
var _feedback_timer: Timer
var _transition_timer: Timer
var _utility: ModuleUtilityControls

var _style_empty: StyleBoxFlat
var _style_flash: StyleBoxFlat
var _style_selected: StyleBoxFlat
var _style_hit: StyleBoxFlat
var _style_false_alarm: StyleBoxFlat
var _style_omitted: StyleBoxFlat


func _ready() -> void:
	AssessmentManager.set_current_module(4)
	_rng.randomize()

	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	_configure_lightweight_matrix_frame()
	_build_cell_styles()
	_setup_timers()
	_connect_signals()
	_update_timer_display()

	_utility = ModuleUtilityControls.new()
	_utility.setup(
		self,
		bluetooth_btn,
		help_btn,
		"PERCEPTION SPAN HELP",
		"Memorize the flashed Cream positions on the spatial grid. Accurate recall expands the matrix progressively from 3x3 (9 positions) up to 9x9 (81 positions). Press Submit after tapping your recalled cells."
	)
	_utility.overlay_opened.connect(_on_utility_opened)
	_utility.overlay_closed.connect(_on_utility_closed)

	if not AssessmentManager.is_timer_active():
		AssessmentManager.start_assessment_timer()

	call_deferred("_begin_practice_phase")


func _configure_lightweight_matrix_frame() -> void:
	if not matrix_card:
		return
	var sb := StyleBoxFlat.new()
	sb.content_margin_left = 18.0
	sb.content_margin_top = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_bottom = 18.0
	sb.bg_color = Color(0.207843, 0.282353, 0.239216, 1)
	sb.border_color = Color(0.141176, 0.196078, 0.164706, 1)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.shadow_size = 0
	matrix_card.add_theme_stylebox_override("panel", sb)


func _make_cell_style(bg: Color, border: Color, border_w: int = 1, radius: int = 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(border_w)
	s.border_color = border
	s.set_corner_radius_all(radius)
	s.shadow_size = 0
	return s


func _build_cell_styles() -> void:
	_style_empty = _make_cell_style(Color(0.152941, 0.215686, 0.180392, 1), Color(0.945098, 0.898039, 0.807843, 0.24), 1, 3)
	_style_flash = _make_cell_style(Color(0.945098, 0.898039, 0.807843, 1), Color(0.85098, 0.294118, 0.207843, 1), 2, 3)
	_style_selected = _make_cell_style(Color(0.85098, 0.294118, 0.207843, 1), Color(0.945098, 0.898039, 0.807843, 1), 2, 3)
	_style_hit = _make_cell_style(Color(0.945098, 0.898039, 0.807843, 1), Color(0.141176, 0.196078, 0.164706, 1), 2, 3)
	_style_false_alarm = _make_cell_style(Color(0.55, 0.19, 0.14, 1), Color(0.945098, 0.898039, 0.807843, 0.45), 1, 3)
	_style_omitted = _make_cell_style(Color(0.152941, 0.215686, 0.180392, 1), Color(0.945098, 0.898039, 0.807843, 0.92), 2, 3)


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

	_response_timer = Timer.new()
	_response_timer.one_shot = true
	_response_timer.timeout.connect(_on_response_timeout)
	add_child(_response_timer)

	_feedback_timer = Timer.new()
	_feedback_timer.one_shot = true
	_feedback_timer.timeout.connect(_on_feedback_timeout)
	add_child(_feedback_timer)

	_transition_timer = Timer.new()
	_transition_timer.one_shot = true
	_transition_timer.timeout.connect(_on_transition_timeout)
	add_child(_transition_timer)


func _connect_signals() -> void:
	AssessmentManager.timer_tick.connect(func(_s): _update_timer_display())
	if back_btn:
		back_btn.pressed.connect(func(): SceneManager.goto_module_5_instruction())
	if submit_btn:
		submit_btn.pressed.connect(_on_submit_pressed)
	if pause_btn:
		pause_btn.pressed.connect(_on_pause_pressed)
	if resume_btn:
		resume_btn.pressed.connect(_on_resume_pressed)
	if pause_exit_btn:
		pause_exit_btn.pressed.connect(func(): SceneManager.goto_module_5_instruction())


func _process(delta: float) -> void:
	if _is_paused or current_phase == Phase.COMPLETED:
		return
	if current_phase == Phase.PRACTICE:
		_phase_elapsed_sec += delta
		_update_budget_display()
	elif current_phase == Phase.FORMAL_TEST:
		_formal_duration_sec += delta
		_update_budget_display()


func _begin_practice_phase() -> void:
	current_phase = Phase.PRACTICE
	_practice_completed = 0
	_practice_log.clear()
	_formal_log.clear()
	_prev_target_indices.clear()
	_formal_completed_count = 0
	_miss_window_streak = 0
	_planned_formal_trials = BASE_FORMAL_TRIALS
	_additional_trials_added = 0
	_base_mean_rt_ms = 0.0
	current_level = 1
	peak_level_reached = 1
	max_span_recalled = 0
	_formal_duration_sec = 0.0
	_phase_elapsed_sec = 0.0

	if transition_modal:
		transition_modal.visible = false
	if level_modal:
		level_modal.visible = false
	if matrix_card:
		matrix_card.visible = true
	_start_iti_for_next_trial()


func _begin_formal_phase() -> void:
	current_phase = Phase.FORMAL_TEST
	current_level = 1
	peak_level_reached = 1
	max_span_recalled = 0
	_planned_formal_trials = BASE_FORMAL_TRIALS
	_additional_trials_added = 0
	_base_mean_rt_ms = 0.0
	_formal_completed_count = 0
	_miss_window_streak = 0
	_formal_log.clear()
	_prev_target_indices.clear()
	_formal_duration_sec = 0.0
	_phase_elapsed_sec = 0.0

	if transition_modal:
		transition_modal.visible = false
	if level_modal:
		level_modal.visible = false
	if matrix_card:
		matrix_card.visible = true
	_start_iti_for_next_trial()


func _start_iti_for_next_trial() -> void:
	_stop_trial_timers()
	current_stage = TrialStage.ITI
	_selected_indices.clear()

	if current_phase == Phase.PRACTICE:
		current_trial_spec = _build_practice_trial_spec(_practice_completed)
	else:
		current_trial_spec = _build_formal_trial_spec(current_level, _formal_completed_count)

	_rebuild_matrix(int(current_trial_spec["grid_dimension"]))
	_set_all_cells_empty(true)

	if submit_btn:
		submit_btn.visible = false
	if feedback_label:
		feedback_label.text = ""
	if cue_prompt_label:
		cue_prompt_label.text = "Get ready — focus on the %dx%d spatial grid..." % [
			int(current_trial_spec["grid_dimension"]),
			int(current_trial_spec["grid_dimension"])
		]

	_update_hud()
	_iti_timer.start(float(current_trial_spec["inter_trial_interval"]))


func _build_practice_trial_spec(idx: int) -> Dictionary:
	var dim := 3 if idx < 2 else 4
	var target_cnt := 2 if idx == 0 else 3
	var picks := _generate_non_repeating_targets(dim, target_cnt)
	return {
		"level": 1 if dim == 3 else 2,
		"trial_index": idx,
		"grid_dimension": dim,
		"total_cells": dim * dim,
		"target_indices": picks,
		"target_count": target_cnt,
		"presentation_duration": PRACTICE_PRESENT_SEC,
		"retention_duration": PerceptionSpanConfig.RETENTION_INTERVAL,
		"response_window": PRACTICE_RESPONSE_WINDOW,
		"inter_trial_interval": PRACTICE_ITI_SEC
	}


func _build_formal_trial_spec(level: int, trial_idx: int) -> Dictionary:
	var lvl := clampi(level, 1, MAX_GRID_LEVEL)
	var data: Dictionary = LEVEL_SPECS[lvl]
	var dim: int = int(data["grid_dimension"])
	var target_cnt: int = int(data["target_count"])
	var picks := _generate_non_repeating_targets(dim, target_cnt)
	_prev_target_indices = picks.duplicate()
	return {
		"level": lvl,
		"trial_index": trial_idx,
		"grid_dimension": dim,
		"total_cells": dim * dim,
		"target_indices": picks,
		"target_count": target_cnt,
		"presentation_duration": float(data["presentation_duration"]),
		"retention_duration": PerceptionSpanConfig.RETENTION_INTERVAL,
		"response_window": float(data["response_window"]),
		"inter_trial_interval": float(data["inter_trial_interval"])
	}


func _generate_non_repeating_targets(dim: int, count: int) -> Array[int]:
	var total := dim * dim
	var picks: Array[int] = []
	for attempt in range(25):
		var avail: Array[int] = []
		for i in range(total):
			avail.append(i)
		picks.clear()
		for _c in range(count):
			var p := _rng.randi_range(0, avail.size() - 1)
			picks.append(avail[p])
			avail.remove_at(p)
		picks.sort()

		if picks == _prev_target_indices:
			continue

		# Enforce non-degenerate spatial dispersion across the grid on 4x4+ matrices
		if dim >= 4:
			var rows := {}
			var cols := {}
			var min_r := dim
			var max_r := -1
			var min_c := dim
			var max_c := -1
			var quadrants := {}
			var half := float(dim) * 0.5
			for idx in picks:
				var r := int(idx / dim)
				var c := idx % dim
				rows[r] = true
				cols[c] = true
				min_r = mini(min_r, r)
				max_r = maxi(max_r, r)
				min_c = mini(min_c, c)
				max_c = maxi(max_c, c)
				var q := (0 if float(r) < half else 2) + (0 if float(c) < half else 1)
				quadrants[q] = true
			if rows.size() < 2 or cols.size() < 2:
				continue
			if (max_r - min_r) < dim - 2 or (max_c - min_c) < dim - 2:
				continue
			if dim >= 5 and quadrants.size() < 3:
				continue
		break
	return picks


func _get_cell_metrics(dim: int) -> Dictionary:
	match dim:
		3: return {"cell": 132.0, "gap": 10, "dot": 22.0}
		4: return {"cell": 112.0, "gap": 8, "dot": 18.0}
		5: return {"cell": 96.0, "gap": 7, "dot": 16.0}
		6: return {"cell": 86.0, "gap": 6, "dot": 14.0}
		7: return {"cell": 76.0, "gap": 5, "dot": 12.0}
		8: return {"cell": 70.0, "gap": 4, "dot": 11.0}
		_: return {"cell": 64.0, "gap": 4, "dot": 10.0}


func _rebuild_matrix(dim: int) -> void:
	_clear_matrix()
	if not matrix_grid:
		return

	var metrics := _get_cell_metrics(dim)
	var cell_px := float(metrics["cell"])
	var gap := int(metrics["gap"])
	var dot_px := float(metrics["dot"])

	matrix_grid.columns = dim
	matrix_grid.add_theme_constant_override("h_separation", gap)
	matrix_grid.add_theme_constant_override("v_separation", gap)
	var total := dim * dim

	for i in range(total):
		var btn := Button.new()
		btn.name = "SpanCell_%d" % i
		btn.custom_minimum_size = Vector2(cell_px, cell_px)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.disabled = true
		btn.pressed.connect(_on_cell_pressed.bind(i))

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(dot_px, dot_px)
		dot.color = Color(0.85098, 0.294118, 0.207843, 1)
		dot.visible = false
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(dot)
		btn.add_child(center)

		matrix_grid.add_child(btn)
		_cell_buttons.append(btn)
		_cell_dots.append(dot)


func _clear_matrix() -> void:
	for btn in _cell_buttons:
		if is_instance_valid(btn):
			btn.queue_free()
	_cell_buttons.clear()
	_cell_dots.clear()


func _apply_cell_style(btn: Button, st: StyleBoxFlat) -> void:
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", st)
	btn.add_theme_stylebox_override("pressed", st)
	btn.add_theme_stylebox_override("disabled", st)
	btn.add_theme_stylebox_override("focus", st)


func _set_all_cells_empty(locked: bool) -> void:
	for i in range(_cell_buttons.size()):
		var btn := _cell_buttons[i]
		if is_instance_valid(btn):
			btn.disabled = locked
			_apply_cell_style(btn, _style_empty)
		if i < _cell_dots.size() and is_instance_valid(_cell_dots[i]):
			_cell_dots[i].visible = false


func _on_iti_timeout() -> void:
	current_stage = TrialStage.PRESENT
	var targets: Array = current_trial_spec["target_indices"]
	for i in range(_cell_buttons.size()):
		var is_t := i in targets
		_cell_buttons[i].disabled = true
		_apply_cell_style(_cell_buttons[i], _style_flash if is_t else _style_empty)
		_cell_dots[i].visible = is_t
		_cell_dots[i].color = Color(0.85098, 0.294118, 0.207843, 1)

	if cue_prompt_label:
		cue_prompt_label.text = "OBSERVE — Memorize %d positions (%dx%d = %d possible)" % [
			int(current_trial_spec["target_count"]),
			int(current_trial_spec["grid_dimension"]),
			int(current_trial_spec["grid_dimension"]),
			int(current_trial_spec["total_cells"])
		]

	_presentation_timer.start(float(current_trial_spec["presentation_duration"]))


func _on_presentation_timeout() -> void:
	current_stage = TrialStage.RETENTION
	_set_all_cells_empty(true)
	if cue_prompt_label:
		cue_prompt_label.text = "RETAIN — Hold spatial pattern in memory..."
	_retention_timer.start(float(current_trial_spec["retention_duration"]))


func _on_retention_timeout() -> void:
	current_stage = TrialStage.RECALL
	_selected_indices.clear()
	_set_all_cells_empty(false)
	if submit_btn:
		submit_btn.visible = true
		submit_btn.disabled = false
	_update_recall_prompt()
	_recall_start_msec = Time.get_ticks_msec()
	_response_timer.start(float(current_trial_spec["response_window"]))


func _on_cell_pressed(idx: int) -> void:
	if current_stage != TrialStage.RECALL or _is_paused:
		return
	if idx < 0 or idx >= _cell_buttons.size():
		return

	if idx in _selected_indices:
		_selected_indices.erase(idx)
		_apply_cell_style(_cell_buttons[idx], _style_empty)
		_cell_dots[idx].visible = false
	else:
		_selected_indices.append(idx)
		_apply_cell_style(_cell_buttons[idx], _style_selected)
		_cell_dots[idx].visible = true
		_cell_dots[idx].color = Color(0.945098, 0.898039, 0.807843, 1)

	_update_recall_prompt()


func _update_recall_prompt() -> void:
	if cue_prompt_label:
		var target_cnt := int(current_trial_spec.get("target_count", 0))
		cue_prompt_label.text = "RECALL — Tap the %d remembered positions and press Submit  (Selected: %d / %d)" % [
			target_cnt,
			_selected_indices.size(),
			target_cnt
		]


func _on_submit_pressed() -> void:
	if current_stage != TrialStage.RECALL or _is_paused:
		return
	_response_timer.stop()
	var rt_ms := float(Time.get_ticks_msec() - _recall_start_msec)
	_finalize_trial(rt_ms, false)


func _on_response_timeout() -> void:
	if current_stage != TrialStage.RECALL or _is_paused:
		return
	var rt_ms := float(current_trial_spec["response_window"]) * 1000.0
	_finalize_trial(rt_ms, true)


func _finalize_trial(rt_ms: float, timed_out: bool) -> void:
	current_stage = TrialStage.FEEDBACK
	if submit_btn:
		submit_btn.visible = false

	var targets: Array = current_trial_spec["target_indices"]
	var hits := 0
	var false_alarms := 0
	var omissions := 0

	for i in range(_cell_buttons.size()):
		_cell_buttons[i].disabled = true
		var in_targets := i in targets
		var in_selected := i in _selected_indices
		if in_targets and in_selected:
			hits += 1
			_apply_cell_style(_cell_buttons[i], _style_hit)
			_cell_dots[i].visible = true
			_cell_dots[i].color = Color(0.207843, 0.282353, 0.239216, 1)
		elif in_selected and not in_targets:
			false_alarms += 1
			_apply_cell_style(_cell_buttons[i], _style_false_alarm)
			_cell_dots[i].visible = false
		elif in_targets and not in_selected:
			omissions += 1
			_apply_cell_style(_cell_buttons[i], _style_omitted)
			_cell_dots[i].visible = true
			_cell_dots[i].color = Color(0.945098, 0.898039, 0.807843, 0.75)
		else:
			_apply_cell_style(_cell_buttons[i], _style_empty)
			_cell_dots[i].visible = false

	var total_items := targets.size()
	var perfect_recall := (not timed_out and hits == total_items and false_alarms == 0)

	if current_phase == Phase.PRACTICE:
		_practice_completed += 1
		_practice_log.append({
			"trial": _practice_completed,
			"grid_dimension": int(current_trial_spec["grid_dimension"]),
			"correct_count": hits,
			"incorrect_count": false_alarms,
			"omitted_count": omissions,
			"timed_out": timed_out,
			"response_time_ms": rt_ms
		})
		if feedback_label:
			feedback_label.text = "Practice Complete! Perfect (%d/%d)" % [hits, total_items] if perfect_recall else ("Time Limit — %d/%d recalled" % [hits, total_items] if timed_out else "Practice: %d/%d hits  (%d extra)" % [hits, total_items, false_alarms])
		_feedback_timer.start(FEEDBACK_HOLD_PRACTICE)
	else:
		_formal_completed_count += 1
		var lvl_used := current_level
		peak_level_reached = maxi(peak_level_reached, lvl_used)
		if perfect_recall:
			max_span_recalled = maxi(max_span_recalled, total_items)

		_formal_log.append({
			"trial": _formal_completed_count,
			"level": lvl_used,
			"grid_dimension": int(current_trial_spec["grid_dimension"]),
			"total_cells": int(current_trial_spec["total_cells"]),
			"total_target_items": total_items,
			"target_indices": targets.duplicate(),
			"selected_indices": _selected_indices.duplicate(),
			"correct_count": hits,
			"incorrect_count": false_alarms,
			"omitted_count": omissions,
			"perfect_recall": perfect_recall,
			"is_extension_trial": (_formal_completed_count > BASE_FORMAL_TRIALS),
			"timed_out": timed_out,
			"response_time_ms": rt_ms
		})

		# Performance-based difficulty adaptation with 2-trial miss-window stabilization
		var item_acc := float(hits) / maxf(1.0, float(total_items))
		if perfect_recall:
			_miss_window_streak = 0
			current_level = mini(MAX_GRID_LEVEL, current_level + 1)
		else:
			_miss_window_streak += 1
			if timed_out or item_acc < 0.65 or false_alarms >= 2 or _miss_window_streak >= 2:
				current_level = maxi(1, current_level - 1)
				_miss_window_streak = 0

		# Evaluate slower-than-mean criterion at Trial 7 & Trial 8 (up to +2 extra trials)
		if _formal_completed_count == BASE_FORMAL_TRIALS:
			var sum_rt := 0.0
			for entry in _formal_log:
				sum_rt += float(entry["response_time_ms"])
			_base_mean_rt_ms = sum_rt / float(BASE_FORMAL_TRIALS)
			if rt_ms > _base_mean_rt_ms and _additional_trials_added < MAX_ADDITIONAL_TRIALS:
				_additional_trials_added += 1
				_planned_formal_trials = BASE_FORMAL_TRIALS + _additional_trials_added
		elif _formal_completed_count > BASE_FORMAL_TRIALS and _formal_completed_count == _planned_formal_trials:
			if rt_ms > _base_mean_rt_ms and _additional_trials_added < MAX_ADDITIONAL_TRIALS:
				_additional_trials_added += 1
				_planned_formal_trials = BASE_FORMAL_TRIALS + _additional_trials_added

		if feedback_label:
			if perfect_recall:
				feedback_label.text = "Exact Recall (%d/%d) — Advancing to %dx%d Grid!" % [hits, total_items, int(LEVEL_SPECS[current_level]["grid_dimension"]), int(LEVEL_SPECS[current_level]["grid_dimension"])] if current_level > lvl_used else "Exact Recall (%d/%d) at Max Grid!" % [hits, total_items]
			elif timed_out:
				feedback_label.text = "Time Limit — Recalled %d / %d" % [hits, total_items]
			else:
				feedback_label.text = "Recalled %d / %d  •  %d Extra (%d ms)" % [hits, total_items, false_alarms, int(roundf(rt_ms))]

		_feedback_timer.start(FEEDBACK_HOLD_FORMAL)

	_update_hud()


func _on_feedback_timeout() -> void:
	if current_phase == Phase.PRACTICE:
		if _practice_completed >= PRACTICE_TRIAL_COUNT:
			_enter_practice_transition()
		else:
			_start_iti_for_next_trial()
		return

	if current_phase == Phase.FORMAL_TEST:
		if _formal_completed_count < _planned_formal_trials:
			_start_iti_for_next_trial()
		else:
			_finish_formal_assessment()


func _enter_practice_transition() -> void:
	current_phase = Phase.PRACTICE_TRANSITION
	current_stage = TrialStage.IDLE
	_stop_trial_timers()
	if matrix_card:
		matrix_card.visible = false
	if submit_btn:
		submit_btn.visible = false
	if feedback_label:
		feedback_label.text = ""
	if cue_prompt_label:
		cue_prompt_label.text = ""
	if transition_modal:
		transition_modal.visible = true
	_update_hud()
	_transition_timer.start(PRACTICE_TRANSITION_SEC)


func _on_transition_timeout() -> void:
	_begin_formal_phase()


func _finish_formal_assessment() -> void:
	current_phase = Phase.COMPLETED
	_stop_trial_timers()
	_clear_matrix()

	var total_trials := _formal_log.size()
	var total_target_items := 0
	var total_hits := 0
	var total_fa := 0
	var total_om := 0
	var total_rt := 0.0

	for t in _formal_log:
		total_target_items += int(t["total_target_items"])
		total_hits += int(t["correct_count"])
		total_fa += int(t["incorrect_count"])
		total_om += int(t["omitted_count"])
		total_rt += float(t["response_time_ms"])

	var acc_pct := (float(total_hits) / float(total_target_items) * 100.0) if total_target_items > 0 else 0.0
	var avg_rt := (total_rt / float(total_trials)) if total_trials > 0 else 0.0
	var peak_dim := int(LEVEL_SPECS[peak_level_reached]["grid_dimension"])

	var summary := {
		"module_id": 5,
		"module_name": "PERCEPTION SPAN",
		"session_id": AuthManager.get_current_session_id(),
		"timestamp": Time.get_datetime_string_from_system(),
		"status": "completed",
		"total_trials": total_trials,
		"base_trials": BASE_FORMAL_TRIALS,
		"additional_trials_added": _additional_trials_added,
		"base_mean_rt_ms": _base_mean_rt_ms,
		"peak_level_reached": peak_level_reached,
		"peak_grid_dimension": peak_dim,
		"peak_possible_positions": peak_dim * peak_dim,
		"max_span_recalled": max_span_recalled,
		"total_target_items": total_target_items,
		"correct_recalled": total_hits,
		"incorrect_recalled": total_fa,
		"omitted_items": total_om,
		"accuracy_percentage": acc_pct,
		"average_response_time_ms": avg_rt,
		"formal_duration_sec": _formal_duration_sec,
		"practice_trials_excluded": PRACTICE_TRIAL_COUNT,
		"trial_log": _formal_log.duplicate(true)
	}

	AssessmentManager.record_module_result(5, summary)
	SceneManager.goto_module_5_results()


func _update_hud() -> void:
	if phase_badge_lbl:
		if current_phase == Phase.PRACTICE or current_phase == Phase.PRACTICE_TRANSITION:
			phase_badge_lbl.text = "PRACTICE"
		else:
			phase_badge_lbl.text = "FORMAL TEST"

	if current_phase == Phase.PRACTICE:
		if trial_counter_label:
			trial_counter_label.text = "Practice Trial %d of %d" % [mini(_practice_completed + 1, PRACTICE_TRIAL_COUNT), PRACTICE_TRIAL_COUNT]
		if grid_info_label:
			var dim := int(current_trial_spec.get("grid_dimension", 3))
			grid_info_label.text = "%dx%d Grid (%d pos)  •  %d Targets  •  Unscored" % [dim, dim, dim * dim, int(current_trial_spec.get("target_count", 2))]
		if progress_bar:
			progress_bar.max_value = PRACTICE_TRIAL_COUNT
			progress_bar.value = _practice_completed
	elif current_phase == Phase.FORMAL_TEST:
		var dim := int(current_trial_spec.get("grid_dimension", 3))
		var cur_num := mini(_formal_completed_count + 1, _planned_formal_trials)
		var ext_tag := " (Extended)" if cur_num > BASE_FORMAL_TRIALS else ""
		if trial_counter_label:
			trial_counter_label.text = "Trial %d of %d%s  •  Grid Level %d / 7" % [cur_num, _planned_formal_trials, ext_tag, current_level]
		if grid_info_label:
			grid_info_label.text = "%dx%d Grid (%d Positions)  •  %d Targets  •  %.2fs Flash" % [
				dim, dim, dim * dim, int(current_trial_spec.get("target_count", 3)), float(current_trial_spec.get("presentation_duration", 1.0))
			]
		if progress_bar:
			progress_bar.max_value = float(_planned_formal_trials)
			progress_bar.value = float(_formal_completed_count)

	_update_budget_display()


func _update_budget_display() -> void:
	if not budget_label:
		return
	if current_phase == Phase.PRACTICE or current_phase == Phase.PRACTICE_TRANSITION:
		var rem := maxf(0.0, PRACTICE_BUDGET_SEC - _phase_elapsed_sec)
		budget_label.text = "0:%02d" % int(ceilf(rem))
	else:
		var mins := int(_formal_duration_sec) / 60
		var secs := int(_formal_duration_sec) % 60
		budget_label.text = "%d:%02d" % [mins, secs]


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _stop_trial_timers() -> void:
	for t in [_iti_timer, _presentation_timer, _retention_timer, _response_timer, _feedback_timer, _transition_timer]:
		if t:
			t.stop()


func _on_pause_pressed() -> void:
	if current_phase == Phase.COMPLETED:
		return
	_is_paused = true
	_paused_by_utility = false
	AssessmentManager.pause_assessment_timer()
	_stop_trial_timers()
	if pause_modal:
		pause_modal.visible = true
	if resume_btn:
		resume_btn.grab_focus()


func _on_resume_pressed() -> void:
	if not _is_paused:
		return
	_is_paused = false
	_paused_by_utility = false
	if pause_modal:
		pause_modal.visible = false
	AssessmentManager.resume_assessment_timer()
	_resume_after_pause()


func _on_utility_opened() -> void:
	if _is_paused or current_phase == Phase.COMPLETED:
		return
	_is_paused = true
	_paused_by_utility = true
	AssessmentManager.pause_assessment_timer()
	_stop_trial_timers()


func _on_utility_closed() -> void:
	if not _paused_by_utility:
		return
	_is_paused = false
	_paused_by_utility = false
	AssessmentManager.resume_assessment_timer()
	_resume_after_pause()


func _resume_after_pause() -> void:
	if current_phase == Phase.PRACTICE_TRANSITION:
		_transition_timer.start(0.4)
		return
	match current_stage:
		TrialStage.ITI:
			_iti_timer.start(0.35)
		TrialStage.PRESENT:
			_presentation_timer.start(0.6)
		TrialStage.RETENTION:
			_retention_timer.start(PerceptionSpanConfig.RETENTION_INTERVAL)
		TrialStage.RECALL:
			_response_timer.start(float(current_trial_spec.get("response_window", 10.0)))
		TrialStage.FEEDBACK:
			_feedback_timer.start(0.25)
		_:
			_start_iti_for_next_trial()
