# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_01_contrast_game.gd
# Description: Gameplay Controller for Module 1: Contrast Sensitivity (4-AFC)
#              Displays 4 equal circular patches in a balanced diamond layout;
#              only one patch contains a calibrated concentric-ring pattern.
# ==============================================================================
extends Control

const LEVEL_NAMES := {
	1: "INTRODUCTORY",
	2: "INTERMEDIATE",
	3: "ADVANCED"
}

# Equal-mean-luminance calibrated contrast steps around BASE_DISC_LUMINANCE (0.24)
# Sorted from clearest suprathreshold modulation (0) to threshold sensitivity (9)
const BASE_DISC_LUMINANCE := 0.24
const CONTRAST_STEPS: Array[Dictionary] = [
	{"delta": 0.200, "michelson": 0.833, "log_cs": 0.08},
	{"delta": 0.155, "michelson": 0.646, "log_cs": 0.19},
	{"delta": 0.120, "michelson": 0.500, "log_cs": 0.30},
	{"delta": 0.092, "michelson": 0.383, "log_cs": 0.42},
	{"delta": 0.070, "michelson": 0.292, "log_cs": 0.53},
	{"delta": 0.052, "michelson": 0.217, "log_cs": 0.66},
	{"delta": 0.038, "michelson": 0.158, "log_cs": 0.80},
	{"delta": 0.028, "michelson": 0.117, "log_cs": 0.93},
	{"delta": 0.020, "michelson": 0.083, "log_cs": 1.08},
	{"delta": 0.014, "michelson": 0.058, "log_cs": 1.24}
]

const TOTAL_LEVELS := 3
const TRIALS_PER_LEVEL := 5
const FEEDBACK_DURATION_SEC := 0.45

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var timer_label: Label = %TimerLabel
@onready var pause_btn: Button = %PauseBtn
@onready var back_btn: Button = %BackBtn
@onready var exit_btn: Button = %ExitBtn

@onready var level_label: Label = %LevelLabel
@onready var trials_label: Label = %TrialsLabel
@onready var status_banner: Label = %StatusBanner

@onready var diamond_field: Control = %DiamondField
@onready var target_btn: ContrastCircleButton = %TargetBtn
@onready var distractor_0: ContrastCircleButton = %DistractorBtn0
@onready var distractor_1: ContrastCircleButton = %DistractorBtn1
@onready var distractor_2: ContrastCircleButton = %DistractorBtn2

@onready var pause_modal: PanelContainer = %PauseModal
@onready var resume_btn: Button = %ResumeBtn
@onready var pause_exit_btn: Button = %PauseExitBtn

@onready var module_complete_modal: PanelContainer = %ModuleCompleteModal
@onready var module_modal_summary: Label = %ModuleModalSummary
@onready var continue_btn: Button = %ContinueBtn

var current_level: int = 1
var trials_completed_in_level: int = 0
var _contrast_step_index: int = 0
var _consecutive_correct: int = 0
var _consecutive_errors: int = 0

var _target_slot: int = 0
var _last_target_slot: int = -1
var _slot_order: Array[int] = [0, 1, 2, 3]

var _rng := RandomNumberGenerator.new()
var _trial_locked: bool = false
var _is_paused: bool = false
var _is_completed: bool = false
var _is_expired: bool = false
var _trial_start_msec: int = 0

var _feedback_timer: Timer
var _trial_log: Array[Dictionary] = []
var _correct_count: int = 0
var _best_log_cs: float = 0.08
var _pending_advance_after_feedback: bool = false


func _ready() -> void:
	AssessmentManager.set_current_module(0)
	_rng.randomize()

	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	_setup_feedback_timer()
	_connect_signals()
	_update_timer_display()

	if pause_modal:
		pause_modal.visible = false
	if module_complete_modal:
		module_complete_modal.visible = false

	_setup_trial()
	call_deferred("_layout_diamond")


func _setup_feedback_timer() -> void:
	_feedback_timer = Timer.new()
	_feedback_timer.one_shot = true
	_feedback_timer.timeout.connect(_on_feedback_timeout)
	add_child(_feedback_timer)


func _connect_signals() -> void:
	AssessmentManager.timer_tick.connect(_on_timer_tick)
	AssessmentManager.timer_expired.connect(_on_timer_expired)

	if diamond_field:
		diamond_field.resized.connect(_layout_diamond)

	if target_btn:
		target_btn.pressed.connect(_on_circle_selected.bind(target_btn))
	for d_btn in _get_distractor_buttons():
		d_btn.pressed.connect(_on_circle_selected.bind(d_btn))

	if pause_btn:
		pause_btn.pressed.connect(_on_pause_pressed)
	if resume_btn:
		resume_btn.pressed.connect(_on_resume_pressed)
	if pause_exit_btn:
		pause_exit_btn.pressed.connect(_on_exit_pressed)
	if back_btn:
		back_btn.pressed.connect(_on_exit_pressed)
	if exit_btn:
		exit_btn.pressed.connect(_on_exit_pressed)
	if continue_btn:
		continue_btn.pressed.connect(_on_continue_pressed)


func _get_distractor_buttons() -> Array[ContrastCircleButton]:
	var arr: Array[ContrastCircleButton] = []
	if distractor_0:
		arr.append(distractor_0)
	if distractor_1:
		arr.append(distractor_1)
	if distractor_2:
		arr.append(distractor_2)
	return arr


func _get_all_circles() -> Array[ContrastCircleButton]:
	var all: Array[ContrastCircleButton] = []
	if target_btn:
		all.append(target_btn)
	for d in _get_distractor_buttons():
		all.append(d)
	return all


func _setup_trial() -> void:
	_trial_locked = false
	_pending_advance_after_feedback = false

	# Choose new diamond position excluding previous trial's slot
	var candidates: Array[int] = []
	for s in range(4):
		if s != _last_target_slot:
			candidates.append(s)
	_target_slot = candidates[_rng.randi_range(0, candidates.size() - 1)]
	_last_target_slot = _target_slot

	var distractors: Array[int] = []
	for s in range(4):
		if s != _target_slot:
			distractors.append(s)
	_slot_order = [_target_slot, distractors[0], distractors[1], distractors[2]]

	var step_cfg := CONTRAST_STEPS[clampi(_contrast_step_index, 0, CONTRAST_STEPS.size() - 1)]
	var delta_val: float = float(step_cfg["delta"])

	if target_btn:
		target_btn.configure_stimulus(true, BASE_DISC_LUMINANCE, delta_val)
	for d_btn in _get_distractor_buttons():
		d_btn.configure_stimulus(false, BASE_DISC_LUMINANCE, delta_val)

	_layout_diamond()
	_update_hud("Select the circle with concentric rings.", Color(0.207843, 0.282353, 0.239216, 1))
	_trial_start_msec = Time.get_ticks_msec()


func _layout_diamond() -> void:
	if not diamond_field:
		return
	var field_size := diamond_field.size
	if field_size.x <= 10.0 or field_size.y <= 10.0:
		field_size = Vector2(1776.0, 868.0)

	var center := field_size * 0.5
	var dx := clampf(field_size.x * 0.21, 220.0, 340.0)
	var dy := clampf(field_size.y * 0.27, 175.0, 235.0)

	var slot_centers: Array[Vector2] = [
		Vector2(center.x, center.y - dy), # 0: Top
		Vector2(center.x + dx, center.y), # 1: Right
		Vector2(center.x, center.y + dy), # 2: Bottom
		Vector2(center.x - dx, center.y)  # 3: Left
	]

	var circles := _get_all_circles()
	for i in range(mini(circles.size(), _slot_order.size())):
		var btn := circles[i]
		var slot_idx := _slot_order[i]
		var half := btn.custom_minimum_size * 0.5
		btn.size = btn.custom_minimum_size
		btn.position = slot_centers[slot_idx] - half


func _update_hud(banner_text: String, banner_color: Color) -> void:
	var lvl_name: String = str(LEVEL_NAMES.get(current_level, "INTRODUCTORY"))
	if level_label:
		level_label.text = "LEVEL %d OF %d  •  %s" % [current_level, TOTAL_LEVELS, lvl_name]
	if trials_label:
		trials_label.text = "TRIAL %d OF %d" % [
			mini(trials_completed_in_level + 1, TRIALS_PER_LEVEL),
			TRIALS_PER_LEVEL
		]
	if status_banner:
		status_banner.text = banner_text
		status_banner.add_theme_color_override("font_color", banner_color)


func _on_circle_selected(btn: ContrastCircleButton) -> void:
	if _trial_locked or _is_paused or _is_completed or _is_expired:
		return

	# Prevent accidental double-tap / multiple selections within the same trial
	_trial_locked = true

	var rt_ms := maxi(0, Time.get_ticks_msec() - _trial_start_msec)
	var is_correct: bool = (btn == target_btn)
	var selected_idx := _get_all_circles().find(btn)
	var selected_slot := _slot_order[selected_idx] if selected_idx >= 0 else -1

	var step_cfg := CONTRAST_STEPS[clampi(_contrast_step_index, 0, CONTRAST_STEPS.size() - 1)]
	_trial_log.append({
		"trial_number": _trial_log.size() + 1,
		"level": current_level,
		"target_slot": _target_slot,
		"selected_slot": selected_slot,
		"is_correct": is_correct,
		"response_time_ms": rt_ms,
		"contrast_step": _contrast_step_index,
		"contrast_delta": float(step_cfg["delta"]),
		"log_cs": float(step_cfg["log_cs"])
	})

	if is_correct:
		_correct_count += 1
		_best_log_cs = maxf(_best_log_cs, float(step_cfg["log_cs"]))
		btn.set_feedback(ContrastCircleButton.FeedbackState.CORRECT)
		_update_hud("Correct — concentric pattern identified.", Color(0.141176, 0.196078, 0.164706, 1))
	else:
		btn.set_feedback(ContrastCircleButton.FeedbackState.INCORRECT)
		if target_btn:
			target_btn.set_feedback(ContrastCircleButton.FeedbackState.CORRECT)
		_update_hud("Incorrect — pattern was at the highlighted circle.", Color(0.85098, 0.294118, 0.207843, 1))

	_apply_staircase_step(is_correct)
	trials_completed_in_level += 1
	_pending_advance_after_feedback = true
	_feedback_timer.start(FEEDBACK_DURATION_SEC)


func _apply_staircase_step(was_correct: bool) -> void:
	var min_step := 0
	var max_step := 9
	match current_level:
		1:
			min_step = 0
			max_step = 4
		2:
			min_step = 2
			max_step = 7
		3:
			min_step = 4
			max_step = 9

	if was_correct:
		_consecutive_errors = 0
		_consecutive_correct += 1
		_contrast_step_index = mini(max_step, _contrast_step_index + 1)
	else:
		_consecutive_correct = 0
		_consecutive_errors += 1
		if _consecutive_errors >= 2:
			# Repeated errors: ease contrast difficulty cleanly within bounds
			_contrast_step_index = maxi(min_step, _contrast_step_index - 1)


func _on_feedback_timeout() -> void:
	if _is_paused or _is_expired or _is_completed:
		return
	_advance_after_trial()


func _advance_after_trial() -> void:
	_pending_advance_after_feedback = false
	if trials_completed_in_level >= TRIALS_PER_LEVEL:
		if current_level < TOTAL_LEVELS:
			current_level += 1
			trials_completed_in_level = 0
			# Step up into the new level's starting threshold unless recovering from repeated errors
			if _consecutive_errors < 2:
				if current_level == 2:
					_contrast_step_index = maxi(_contrast_step_index, 3)
				elif current_level == 3:
					_contrast_step_index = maxi(_contrast_step_index, 6)
			_setup_trial()
		else:
			_complete_module()
	else:
		_setup_trial()


func _complete_module() -> void:
	_is_completed = true
	_trial_locked = true

	var total_trials := maxi(1, _trial_log.size())
	var acc_pct := (float(_correct_count) / float(total_trials)) * 100.0
	var avg_rt := 0.0
	for rec in _trial_log:
		avg_rt += float(rec.get("response_time_ms", 0))
	avg_rt /= float(total_trials)

	_update_hud("Module 1 complete — all levels finished.", Color(0.141176, 0.196078, 0.164706, 1))

	if module_modal_summary:
		module_modal_summary.text = "Accuracy: %.0f%% (%d / %d)  •  Threshold: %.2f logCS\nAll 3 levels completed. Results saved to participant session." % [
			acc_pct, _correct_count, total_trials, _best_log_cs
		]

	AssessmentManager.record_module_result(1, {
		"module_id": 1,
		"module_name": "CONTRAST SENSITIVITY",
		"trials": total_trials,
		"correct": _correct_count,
		"accuracy": float(_correct_count) / float(total_trials),
		"accuracy_percentage": acc_pct,
		"contrast_threshold": _best_log_cs,
		"average_reaction_time_ms": avg_rt,
		"levels_completed": TOTAL_LEVELS,
		"status": "completed",
		"trial_log": _trial_log.duplicate(true)
	})

	if module_complete_modal:
		module_complete_modal.visible = true
	if continue_btn:
		continue_btn.visible = true
		continue_btn.grab_focus()


func _on_pause_pressed() -> void:
	if _is_completed or _is_expired:
		return
	if _is_paused:
		_on_resume_pressed()
		return

	_is_paused = true
	_feedback_timer.stop()
	AssessmentManager.pause_assessment_timer()
	if diamond_field:
		diamond_field.visible = false
	if pause_modal:
		pause_modal.visible = true
	if resume_btn:
		resume_btn.grab_focus()


func _on_resume_pressed() -> void:
	if not _is_paused or _is_completed or _is_expired:
		return
	_is_paused = false
	if pause_modal:
		pause_modal.visible = false
	if diamond_field:
		diamond_field.visible = true
	AssessmentManager.resume_assessment_timer()

	if _pending_advance_after_feedback:
		_advance_after_trial()
	else:
		_trial_start_msec = Time.get_ticks_msec()


func _on_timer_tick(_remaining_seconds: float) -> void:
	_update_timer_display()


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_timer_expired() -> void:
	_is_expired = true
	_trial_locked = true
	_feedback_timer.stop()
	_update_hud("Assessment session time elapsed (25:00).", Color(0.85098, 0.294118, 0.207843, 1))
	for btn in _get_all_circles():
		btn.disabled = true


func _on_exit_pressed() -> void:
	if _is_paused:
		_is_paused = false
	_feedback_timer.stop()
	SceneManager.goto_module_1_instruction()


func _on_continue_pressed() -> void:
	SceneManager.goto_module_2_instruction()
