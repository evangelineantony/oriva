
# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_02_contrast_game.gd
# Description: Active Gameplay Controller for Module 2: Contrast Sensitivity (4-AFC)
#              Phase 2: Practice (3 unscored trials) -> transition notice ->
#              Phase 3: Adaptive 2-down / 1-up Formal Contrast Sensitivity Test -> Results.
# ==============================================================================
extends Control

enum Phase {
	PRACTICE,
	PRACTICE_TRANSITION,
	FORMAL_TEST,
	COMPLETED
}

const FEEDBACK_HOLD_SEC := 0.45
const PRACTICE_TRANSITION_SEC := 1.4

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var back_btn: Button = %BackBtn
@onready var phase_badge_lbl: Label = %PhaseBadgeLabel
@onready var budget_label: Label = %BudgetLabel
@onready var timer_label: Label = %TimerLabel
@onready var pause_btn: Button = %PauseBtn
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")

@onready var trial_counter_label: Label = %TrialCounterLabel
@onready var progress_bar: ProgressBar = %PhaseProgressBar
@onready var feedback_label: Label = %FeedbackLabel

@onready var diamond_field: Control = %DiamondField
@onready var target_btn: ContrastCircleButton = %TargetBtn
@onready var distractor_0: ContrastCircleButton = %DistractorBtn0
@onready var distractor_1: ContrastCircleButton = %DistractorBtn1
@onready var distractor_2: ContrastCircleButton = %DistractorBtn2

@onready var transition_modal: PanelContainer = %TransitionModal
@onready var pause_modal: PanelContainer = %PauseModal
@onready var resume_btn: Button = %ResumeBtn
@onready var pause_exit_btn: Button = %PauseExitBtn

var current_phase: Phase = Phase.PRACTICE
var _rng := RandomNumberGenerator.new()

# Practice (isolated)
var _practice_completed: int = 0
var _practice_log: Array[Dictionary] = []

# Formal adaptive staircase
var _formal_log: Array[Dictionary] = []
var _formal_correct_count: int = 0
var _step_index: int = Module2ContrastConfig.INITIAL_FORMAL_STEP
var _consecutive_correct: int = 0
var _last_staircase_dir: int = 0 # +1 harder (lower contrast), -1 easier (higher contrast)
var _reversals_delta: Array[float] = []
var _smallest_correct_delta: float = -1.0
var _smallest_correct_pct: float = -1.0
var _best_correct_log_cs: float = 0.0
var _formal_duration_sec: float = 0.0
var _phase_elapsed_sec: float = 0.0

# Trial & Diamond layout state
var _current_spec: Dictionary = {}
var _target_slot: int = 0
var _last_target_slot: int = -1
var _slot_order: Array[int] = [0, 1, 2, 3]
var _trial_start_msec: int = 0
var _trial_locked: bool = false
var _is_paused: bool = false
var _paused_by_utility: bool = false
var _pending_next_after_pause: bool = false

var _feedback_timer: Timer
var _transition_timer: Timer
var _utility: ModuleUtilityControls


func _ready() -> void:
	AssessmentManager.set_current_module(1)
	_rng.randomize()

	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	_setup_timers()
	_connect_signals()
	_update_timer_display()

	if transition_modal:
		transition_modal.visible = false
	if pause_modal:
		pause_modal.visible = false

	_utility = ModuleUtilityControls.new()
	_utility.setup(self, bluetooth_btn, help_btn, "CONTRAST SENSITIVITY HELP", "Touch the circle containing the concentric-ring pattern.")
	_utility.overlay_opened.connect(_on_utility_opened)
	_utility.overlay_closed.connect(_on_utility_closed)

	_begin_practice_phase()
	call_deferred("_layout_diamond")


func _setup_timers() -> void:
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
	if diamond_field:
		diamond_field.resized.connect(_layout_diamond)
	if back_btn:
		back_btn.pressed.connect(_on_exit_pressed)
	if pause_btn:
		pause_btn.pressed.connect(_on_pause_pressed)
	if resume_btn:
		resume_btn.pressed.connect(_on_resume_pressed)
	if pause_exit_btn:
		pause_exit_btn.pressed.connect(_on_exit_pressed)

	if target_btn:
		target_btn.pressed.connect(_on_circle_selected.bind(target_btn))
	for d_btn in _get_distractors():
		d_btn.pressed.connect(_on_circle_selected.bind(d_btn))


func _get_distractors() -> Array[ContrastCircleButton]:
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
	for d in _get_distractors():
		all.append(d)
	return all


func _process(delta: float) -> void:
	if _is_paused or current_phase == Phase.COMPLETED:
		return
	_phase_elapsed_sec += delta
	if current_phase == Phase.FORMAL_TEST:
		_formal_duration_sec += delta
	_update_budget_display()


func _begin_practice_phase() -> void:
	current_phase = Phase.PRACTICE
	_practice_completed = 0
	_practice_log.clear()
	_phase_elapsed_sec = 0.0
	_last_target_slot = -1
	_present_next_trial()


func _begin_formal_phase() -> void:
	current_phase = Phase.FORMAL_TEST
	_formal_log.clear()
	_formal_correct_count = 0
	_step_index = Module2ContrastConfig.INITIAL_FORMAL_STEP
	_consecutive_correct = 0
	_last_staircase_dir = 0
	_reversals_delta.clear()
	_smallest_correct_delta = -1.0
	_smallest_correct_pct = -1.0
	_best_correct_log_cs = 0.0
	_formal_duration_sec = 0.0
	_phase_elapsed_sec = 0.0
	_last_target_slot = -1

	if transition_modal:
		transition_modal.visible = false
	if diamond_field:
		diamond_field.visible = true
	_present_next_trial()


func _present_next_trial() -> void:
	_trial_locked = false
	_pending_next_after_pause = false

	_target_slot = Module2ContrastConfig.pick_target_slot(_rng, _last_target_slot)
	_last_target_slot = _target_slot

	var dist_slots: Array[int] = []
	for s in range(4):
		if s != _target_slot:
			dist_slots.append(s)
	_slot_order = [_target_slot, dist_slots[0], dist_slots[1], dist_slots[2]]

	var delta_val := Module2ContrastConfig.PRACTICE_CONTRAST_DELTA
	var dist_delta_val := Module2ContrastConfig.PRACTICE_DISTRACTOR_DELTA
	if current_phase == Phase.PRACTICE:
		_current_spec = {
			"step_index": -1,
			"difficulty_level": 0,
			"delta": Module2ContrastConfig.PRACTICE_CONTRAST_DELTA,
			"distractor_delta": Module2ContrastConfig.PRACTICE_DISTRACTOR_DELTA,
			"michelson_pct": (Module2ContrastConfig.PRACTICE_CONTRAST_DELTA / Module2ContrastConfig.BASE_DISC_LUMINANCE) * 100.0,
			"log_cs": 0.09
		}
	else:
		_current_spec = Module2ContrastConfig.get_step_spec(_step_index)
		delta_val = float(_current_spec["delta"])
		dist_delta_val = float(_current_spec["distractor_delta"])

	if target_btn:
		target_btn.configure_stimulus(true, Module2ContrastConfig.BASE_DISC_LUMINANCE, delta_val)
	for d_btn in _get_distractors():
		d_btn.configure_stimulus(false, Module2ContrastConfig.BASE_DISC_LUMINANCE, dist_delta_val)

	_layout_diamond()
	_update_phase_header()
	_set_feedback("", Module2ContrastConfig.COLOR_JUNIPER_INK)
	_trial_start_msec = Time.get_ticks_msec()


func _layout_diamond() -> void:
	if not diamond_field:
		return
	var field_size := diamond_field.size
	if field_size.x <= 10.0 or field_size.y <= 10.0:
		field_size = Vector2(1800.0, 860.0)

	var center := field_size * 0.5
	var dx := clampf(field_size.x * 0.20, 240.0, 360.0)
	var dy := clampf(field_size.y * 0.27, 190.0, 250.0)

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
		btn.size = btn.custom_minimum_size
		btn.position = slot_centers[slot_idx] - (btn.size * 0.5)


func _on_circle_selected(btn: ContrastCircleButton) -> void:
	if _trial_locked or _is_paused:
		return
	if current_phase != Phase.PRACTICE and current_phase != Phase.FORMAL_TEST:
		return

	_trial_locked = true
	var rt_ms := maxi(0, Time.get_ticks_msec() - _trial_start_msec)
	var is_correct := (btn == target_btn)
	var selected_idx := _get_all_circles().find(btn)
	var selected_slot := _slot_order[selected_idx] if selected_idx >= 0 else -1

	if is_correct:
		btn.set_feedback(ContrastCircleButton.FeedbackState.CORRECT)
		_set_feedback("Correct", Module2ContrastConfig.COLOR_JUNIPER_INK)
	else:
		btn.set_feedback(ContrastCircleButton.FeedbackState.INCORRECT)
		if target_btn:
			target_btn.set_feedback(ContrastCircleButton.FeedbackState.CORRECT)
		_set_feedback("Incorrect", Module2ContrastConfig.COLOR_SRIRACHA_RED)

	if current_phase == Phase.PRACTICE:
		_practice_completed += 1
		_practice_log.append({
			"trial_number": _practice_completed,
			"target_slot": _target_slot,
			"selected_slot": selected_slot,
			"is_correct": is_correct,
			"response_time_ms": rt_ms
		})
	else:
		_record_formal_trial(selected_slot, is_correct, rt_ms)

	_pending_next_after_pause = true
	_feedback_timer.start(FEEDBACK_HOLD_SEC)


func _record_formal_trial(selected_slot: int, is_correct: bool, rt_ms: int) -> void:
	var delta_val: float = float(_current_spec["delta"])
	var pct_val: float = float(_current_spec["michelson_pct"])
	var log_cs_val: float = float(_current_spec["log_cs"])
	var prev_step := _step_index
	var reversal_hit := false

	if is_correct:
		_formal_correct_count += 1
		if _smallest_correct_delta < 0.0 or delta_val < _smallest_correct_delta:
			_smallest_correct_delta = delta_val
			_smallest_correct_pct = pct_val
		_best_correct_log_cs = maxf(_best_correct_log_cs, log_cs_val)

		_consecutive_correct += 1
		if _consecutive_correct >= 2:
			_consecutive_correct = 0
			if _last_staircase_dir == -1:
				_reversals_delta.append(delta_val)
				reversal_hit = true
			_last_staircase_dir = 1
			_step_index = mini(Module2ContrastConfig.CONTRAST_STEPS.size() - 1, _step_index + 1)
	else:
		_consecutive_correct = 0
		if _last_staircase_dir == 1:
			_reversals_delta.append(delta_val)
			reversal_hit = true
		_last_staircase_dir = -1
		_step_index = maxi(0, _step_index - 1)

	_formal_log.append({
		"trial_number": _formal_log.size() + 1,
		"difficulty_level": int(_current_spec["difficulty_level"]),
		"step_index": prev_step,
		"contrast_delta": delta_val,
		"distractor_delta": float(_current_spec.get("distractor_delta", 0.0)),
		"contrast_michelson_pct": pct_val,
		"log_cs": log_cs_val,
		"target_slot": _target_slot,
		"selected_slot": selected_slot,
		"is_correct": is_correct,
		"response_time_ms": rt_ms,
		"is_reversal": reversal_hit
	})


func _on_feedback_timeout() -> void:
	if _is_paused:
		return
	_advance_trial()


func _advance_trial() -> void:
	_pending_next_after_pause = false
	if current_phase == Phase.PRACTICE:
		if _practice_completed >= Module2ContrastConfig.PRACTICE_TRIAL_COUNT:
			_enter_practice_transition()
		else:
			_present_next_trial()
	elif current_phase == Phase.FORMAL_TEST:
		if _should_finish_formal():
			_finish_formal_test()
		else:
			_present_next_trial()


func _should_finish_formal() -> bool:
	var n := _formal_log.size()
	if n >= Module2ContrastConfig.MAX_FORMAL_TRIALS:
		return true
	if n >= Module2ContrastConfig.MIN_FORMAL_TRIALS and _reversals_delta.size() >= Module2ContrastConfig.REVERSALS_TARGET:
		return true
	return false


func _enter_practice_transition() -> void:
	current_phase = Phase.PRACTICE_TRANSITION
	_trial_locked = true
	if diamond_field:
		diamond_field.visible = false
	if transition_modal:
		transition_modal.visible = true
	_transition_timer.start(PRACTICE_TRANSITION_SEC)


func _on_transition_timeout() -> void:
	if _is_paused or current_phase != Phase.PRACTICE_TRANSITION:
		return
	_begin_formal_phase()


func _finish_formal_test() -> void:
	current_phase = Phase.COMPLETED
	_trial_locked = true

	var total_formal := maxi(1, _formal_log.size())
	var acc_pct := (float(_formal_correct_count) / float(total_formal)) * 100.0
	var avg_rt := 0.0
	for rec in _formal_log:
		avg_rt += float(rec.get("response_time_ms", 0))
	avg_rt /= float(total_formal)

	var threshold_delta: float = float(_current_spec.get("delta", 0.165))
	if not _reversals_delta.is_empty():
		var sum_rev := 0.0
		var start_idx := maxi(0, _reversals_delta.size() - 4)
		for i in range(start_idx, _reversals_delta.size()):
			sum_rev += _reversals_delta[i]
		threshold_delta = sum_rev / float(_reversals_delta.size() - start_idx)

	var threshold_pct := (threshold_delta / Module2ContrastConfig.BASE_DISC_LUMINANCE) * 100.0
	var log_cs_thresh := log(100.0 / maxf(1.0, threshold_pct)) / log(10.0)
	var max_d: float = float(Module2ContrastConfig.CONTRAST_STEPS[0]["delta"])
	var min_d: float = float(Module2ContrastConfig.CONTRAST_STEPS[Module2ContrastConfig.CONTRAST_STEPS.size() - 1]["delta"])
	var contrast_score := clampf(((log(max_d) - log(clampf(threshold_delta, min_d, max_d))) / (log(max_d) - log(min_d))) * 100.0, 0.0, 100.0)

	AssessmentManager.record_module_result(2, {
		"module_id": 2,
		"module_name": "CONTRAST SENSITIVITY",
		"measurement_note": "ORIVA project measurement (unvalidated adaptive contrast staircase prototype)",
		"trials": total_formal,
		"practice_trials_excluded": _practice_log.size(),
		"correct": _formal_correct_count,
		"accuracy": float(_formal_correct_count) / float(total_formal),
		"accuracy_percentage": acc_pct,
		"contrast_score_oriva": contrast_score,
		"contrast_threshold": log_cs_thresh,
		"threshold_delta": threshold_delta,
		"threshold_michelson_pct": threshold_pct,
		"smallest_correct_delta": _smallest_correct_delta,
		"smallest_correct_michelson_pct": _smallest_correct_pct,
		"reversals_count": _reversals_delta.size(),
		"average_reaction_time_ms": avg_rt,
		"formal_duration_sec": _formal_duration_sec,
		"levels_completed": 3,
		"status": "completed",
		"trial_log": _formal_log.duplicate(true)
	})

	SceneManager.goto_module_2_results()


func _update_phase_header() -> void:
	if current_phase == Phase.PRACTICE:
		if phase_badge_lbl:
			phase_badge_lbl.text = "PRACTICE"
		if trial_counter_label:
			trial_counter_label.text = "PRACTICE TRIAL %d OF %d" % [_practice_completed + 1, Module2ContrastConfig.PRACTICE_TRIAL_COUNT]
		if progress_bar:
			progress_bar.max_value = Module2ContrastConfig.PRACTICE_TRIAL_COUNT
			progress_bar.value = _practice_completed + 1
	elif current_phase == Phase.FORMAL_TEST:
		if phase_badge_lbl:
			phase_badge_lbl.text = "FORMAL TEST"
		if trial_counter_label:
			var lvl := int(_current_spec.get("difficulty_level", 1))
			trial_counter_label.text = "TRIAL %d  •  LEVEL %d OF %d" % [_formal_log.size() + 1, lvl, Module2ContrastConfig.CONTRAST_STEPS.size()]
		if progress_bar:
			progress_bar.max_value = Module2ContrastConfig.REVERSALS_TARGET
			progress_bar.value = mini(_reversals_delta.size(), Module2ContrastConfig.REVERSALS_TARGET)


func _update_budget_display() -> void:
	if not budget_label:
		return
	if current_phase == Phase.PRACTICE:
		var rem := maxf(0.0, Module2ContrastConfig.BUDGET_PRACTICE_SEC - _phase_elapsed_sec)
		budget_label.text = "0:%02d" % int(ceilf(rem))
	elif current_phase == Phase.FORMAL_TEST:
		var rem := Module2ContrastConfig.BUDGET_FORMAL_SEC - _formal_duration_sec
		if rem >= 0.0:
			var s := int(ceilf(rem))
			budget_label.text = "%d:%02d" % [s / 60, s % 60]
		else:
			var over := int(ceilf(absf(rem)))
			budget_label.text = "+%d:%02d" % [over / 60, over % 60]


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _set_feedback(msg: String, col: Color) -> void:
	if feedback_label:
		feedback_label.text = msg
		feedback_label.add_theme_color_override("font_color", col)


func _on_pause_pressed() -> void:
	if current_phase == Phase.COMPLETED:
		return
	if _is_paused:
		_on_resume_pressed()
		return
	_is_paused = true
	_feedback_timer.stop()
	_transition_timer.stop()
	AssessmentManager.pause_assessment_timer()
	if diamond_field:
		diamond_field.visible = false
	if pause_modal:
		pause_modal.visible = true
	if resume_btn:
		resume_btn.grab_focus()


func _on_resume_pressed() -> void:
	if not _is_paused or current_phase == Phase.COMPLETED:
		return
	_is_paused = false
	if pause_modal:
		pause_modal.visible = false
	AssessmentManager.resume_assessment_timer()

	if current_phase == Phase.PRACTICE_TRANSITION:
		_begin_formal_phase()
	elif _pending_next_after_pause:
		if diamond_field:
			diamond_field.visible = true
		_advance_trial()
	else:
		if diamond_field:
			diamond_field.visible = true
		_trial_start_msec = Time.get_ticks_msec()


func _on_utility_opened() -> void:
	if _is_paused or current_phase == Phase.COMPLETED:
		_paused_by_utility = false
		return
	_paused_by_utility = true
	_is_paused = true
	_feedback_timer.stop()
	_transition_timer.stop()
	AssessmentManager.pause_assessment_timer()
	if diamond_field:
		diamond_field.visible = false


func _on_utility_closed() -> void:
	if not _paused_by_utility:
		return
	_paused_by_utility = false
	_on_resume_pressed()


func _on_exit_pressed() -> void:
	_is_paused = false
	_feedback_timer.stop()
	_transition_timer.stop()
	SceneManager.goto_module_2_instruction()
