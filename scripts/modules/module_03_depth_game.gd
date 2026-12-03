# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_03_depth_game.gd
# Description: Active Gameplay Controller for Module 3: Depth Perception (4-AFC)
#              Phase 2: 3 unscored practice trials -> transition notice ->
#              Phase 3: Adaptive 2-down / 1-up formal depth discrimination -> Results.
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
@onready var cue_prompt_label: Label = %CuePromptLabel
@onready var feedback_label: Label = %FeedbackLabel

@onready var depth_arena: Control = %DepthArena
@onready var target_btn: DepthTargetButton = %TargetBtn
@onready var ref_0: DepthTargetButton = %RefBtn0
@onready var ref_1: DepthTargetButton = %RefBtn1
@onready var ref_2: DepthTargetButton = %RefBtn2

@onready var transition_modal: PanelContainer = %TransitionModal
@onready var pause_modal: PanelContainer = %PauseModal
@onready var resume_btn: Button = %ResumeBtn
@onready var pause_exit_btn: Button = %PauseExitBtn

var current_phase: Phase = Phase.PRACTICE
var _rng := RandomNumberGenerator.new()
var _cap: Dictionary = {}

# Practice (isolated)
var _practice_completed: int = 0
var _practice_log: Array[Dictionary] = []

# Formal adaptive staircase
var _formal_log: Array[Dictionary] = []
var _formal_correct_count: int = 0
var _step_index: int = Module3DepthConfig.INITIAL_FORMAL_STEP
var _consecutive_correct: int = 0
var _last_staircase_dir: int = 0 # +1 harder (smaller disparity), -1 easier (larger disparity)
var _reversals_disp: Array[float] = []
var _smallest_correct_disparity_pct: float = -1.0
var _formal_duration_sec: float = 0.0
var _phase_elapsed_sec: float = 0.0

# Trial state
var _current_spec: Dictionary = {}
var _target_slot: int = 0
var _last_target_slot: int = -1
var _slot_order: Array[int] = [0, 1, 2, 3]
var _current_cue: String = Module3DepthConfig.CUE_CLOSER
var _prev_cue: String = ""
var _cue_streak: int = 0
var _current_base_diam_px: float = 156.0
var _trial_start_msec: int = 0
var _trial_locked: bool = false
var _is_paused: bool = false
var _paused_by_utility: bool = false
var _pending_next_after_pause: bool = false

var _feedback_timer: Timer
var _transition_timer: Timer
var _utility: ModuleUtilityControls


func _ready() -> void:
	AssessmentManager.set_current_module(2)
	_rng.randomize()
	_cap = Module3DepthConfig.detect_stereoscopic_capability()

	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	_setup_timers()
	_connect_signals()
	_update_timer_display()

	_utility = ModuleUtilityControls.new()
	_utility.setup(
		self,
		bluetooth_btn,
		help_btn,
		"DEPTH PERCEPTION HELP",
		"Inspect all four neutral targets and select the one that appears closer or farther according to the prompt.\n\n" + str(_cap.get("note", ""))
	)
	_utility.overlay_opened.connect(_on_utility_opened)
	_utility.overlay_closed.connect(_on_utility_closed)

	if not AssessmentManager.is_timer_active():
		AssessmentManager.start_assessment_timer()

	call_deferred("_begin_practice_phase")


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
	if depth_arena:
		depth_arena.resized.connect(_layout_targets)
	if back_btn:
		back_btn.pressed.connect(func(): SceneManager.goto_module_3_instruction())
	if pause_btn:
		pause_btn.pressed.connect(_on_pause_pressed)
	if resume_btn:
		resume_btn.pressed.connect(_on_resume_pressed)
	if pause_exit_btn:
		pause_exit_btn.pressed.connect(func(): SceneManager.goto_module_3_instruction())

	for btn in _get_all_targets():
		btn.pressed.connect(_on_target_selected.bind(btn))


func _get_refs() -> Array[DepthTargetButton]:
	return [ref_0, ref_1, ref_2]


func _get_all_targets() -> Array[DepthTargetButton]:
	return [target_btn, ref_0, ref_1, ref_2]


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
	_phase_elapsed_sec = 0.0
	_last_target_slot = -1
	_prev_cue = ""
	_cue_streak = 0
	_present_next_trial()


func _begin_formal_phase() -> void:
	current_phase = Phase.FORMAL_TEST
	_formal_log.clear()
	_formal_correct_count = 0
	_step_index = Module3DepthConfig.INITIAL_FORMAL_STEP
	_consecutive_correct = 0
	_last_staircase_dir = 0
	_reversals_disp.clear()
	_smallest_correct_disparity_pct = -1.0
	_formal_duration_sec = 0.0
	_phase_elapsed_sec = 0.0
	_last_target_slot = -1
	_prev_cue = ""
	_cue_streak = 0

	if transition_modal:
		transition_modal.visible = false
	if depth_arena:
		depth_arena.visible = true
	_present_next_trial()


func _present_next_trial() -> void:
	_trial_locked = false
	_pending_next_after_pause = false

	_target_slot = Module3DepthConfig.pick_target_slot(_rng, _last_target_slot)
	_last_target_slot = _target_slot

	_current_cue = Module3DepthConfig.pick_depth_cue(_rng, _prev_cue, _cue_streak)
	if _current_cue == _prev_cue:
		_cue_streak += 1
	else:
		_cue_streak = 1
	_prev_cue = _current_cue

	_current_base_diam_px = Module3DepthConfig.pick_reference_diameter(_rng)

	var ref_slots: Array[int] = []
	for s in range(4):
		if s != _target_slot:
			ref_slots.append(s)
	_slot_order = [_target_slot, ref_slots[0], ref_slots[1], ref_slots[2]]

	var disp_pct := Module3DepthConfig.PRACTICE_DISPARITY_PCT
	if current_phase == Phase.PRACTICE:
		_current_spec = {
			"step_index": -1,
			"difficulty_level": 0,
			"disparity_pct": Module3DepthConfig.PRACTICE_DISPARITY_PCT
		}
	else:
		_current_spec = Module3DepthConfig.get_step_spec(_step_index)
		disp_pct = float(_current_spec["disparity_pct"])

	var stereo_mode: int = int(_cap.get("mode", Module3DepthConfig.DepthDisplayMode.SIMULATED_2D_PICTORIAL))
	if target_btn:
		target_btn.configure_target(true, _current_cue, _current_base_diam_px, disp_pct, stereo_mode)
	for r_btn in _get_refs():
		r_btn.configure_target(false, "REF", _current_base_diam_px, disp_pct, stereo_mode)

	_layout_targets()
	_update_phase_header()
	if cue_prompt_label:
		cue_prompt_label.text = "Select the target that appears %s." % _current_cue
	_set_feedback("", Module3DepthConfig.COLOR_JUNIPER_INK)
	_trial_start_msec = Time.get_ticks_msec()


func _layout_targets() -> void:
	if not depth_arena:
		return
	var field_size := depth_arena.size
	if field_size.x <= 10.0 or field_size.y <= 10.0:
		field_size = Vector2(1800.0, 820.0)

	# Clean balanced 4-column horizontal presentation for direct apparent-depth comparison
	var cy := field_size.y * 0.48
	var span_x := clampf(field_size.x * 0.68, 720.0, 1280.0)
	var start_x := (field_size.x - span_x) * 0.5
	var step_x := span_x / 3.0

	var targets := _get_all_targets()
	for i in range(mini(targets.size(), _slot_order.size())):
		var btn := targets[i]
		var slot_idx := _slot_order[i]
		btn.size = btn.custom_minimum_size
		var cx := start_x + (float(slot_idx) * step_x)
		btn.position = Vector2(cx, cy) - (btn.size * 0.5)


func _on_target_selected(btn: DepthTargetButton) -> void:
	if _trial_locked or _is_paused:
		return
	if current_phase != Phase.PRACTICE and current_phase != Phase.FORMAL_TEST:
		return

	_trial_locked = true
	var rt_ms := maxi(0, Time.get_ticks_msec() - _trial_start_msec)
	var is_correct := (btn == target_btn)
	var selected_idx := _get_all_targets().find(btn)
	var selected_slot := _slot_order[selected_idx] if selected_idx >= 0 else -1

	if is_correct:
		btn.set_feedback(DepthTargetButton.FeedbackState.CORRECT)
		_set_feedback("Correct", Module3DepthConfig.COLOR_JUNIPER_INK)
	else:
		btn.set_feedback(DepthTargetButton.FeedbackState.INCORRECT)
		if target_btn:
			target_btn.set_feedback(DepthTargetButton.FeedbackState.CORRECT)
		_set_feedback("Incorrect", Module3DepthConfig.COLOR_SRIRACHA_RED)

	if current_phase == Phase.PRACTICE:
		_practice_completed += 1
		_practice_log.append({
			"trial_number": _practice_completed,
			"cue": _current_cue,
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
	var disp_pct: float = float(_current_spec["disparity_pct"])
	var prev_step := _step_index
	var reversal_hit := false

	if is_correct:
		_formal_correct_count += 1
		if _smallest_correct_disparity_pct < 0.0 or disp_pct < _smallest_correct_disparity_pct:
			_smallest_correct_disparity_pct = disp_pct

		_consecutive_correct += 1
		if _consecutive_correct >= 2:
			_consecutive_correct = 0
			if _last_staircase_dir == -1:
				_reversals_disp.append(disp_pct)
				reversal_hit = true
			_last_staircase_dir = 1
			_step_index = mini(Module3DepthConfig.DEPTH_STEPS.size() - 1, _step_index + 1)
	else:
		_consecutive_correct = 0
		if _last_staircase_dir == 1:
			_reversals_disp.append(disp_pct)
			reversal_hit = true
		_last_staircase_dir = -1
		_step_index = maxi(0, _step_index - 1)

	_formal_log.append({
		"trial_number": _formal_log.size() + 1,
		"difficulty_level": int(_current_spec["difficulty_level"]),
		"step_index": prev_step,
		"cue": _current_cue,
		"reference_diameter_px": _current_base_diam_px,
		"disparity_pct": disp_pct,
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
		if _practice_completed >= Module3DepthConfig.PRACTICE_TRIAL_COUNT:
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
	if n >= Module3DepthConfig.MAX_FORMAL_TRIALS:
		return true
	if n >= Module3DepthConfig.MIN_FORMAL_TRIALS and _reversals_disp.size() >= Module3DepthConfig.REVERSALS_TARGET:
		return true
	return false


func _enter_practice_transition() -> void:
	current_phase = Phase.PRACTICE_TRANSITION
	_trial_locked = true
	if depth_arena:
		depth_arena.visible = false
	if cue_prompt_label:
		cue_prompt_label.text = ""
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

	var threshold_disp_pct: float = float(_current_spec.get("disparity_pct", 20.0))
	if not _reversals_disp.is_empty():
		var sum_rev := 0.0
		var start_idx := maxi(0, _reversals_disp.size() - 4)
		for i in range(start_idx, _reversals_disp.size()):
			sum_rev += _reversals_disp[i]
		threshold_disp_pct = sum_rev / float(_reversals_disp.size() - start_idx)

	var max_d: float = float(Module3DepthConfig.DEPTH_STEPS[0]["disparity_pct"])
	var min_d: float = float(Module3DepthConfig.DEPTH_STEPS[Module3DepthConfig.DEPTH_STEPS.size() - 1]["disparity_pct"])
	var depth_score := clampf(((log(max_d) - log(clampf(threshold_disp_pct, min_d, max_d))) / (log(max_d) - log(min_d))) * 100.0, 0.0, 100.0)
	var stereo_supported: bool = bool(_cap.get("supported", false))

	AssessmentManager.record_module_result(3, {
		"module_id": 3,
		"module_name": "DEPTH PERCEPTION",
		"stereoscopic_available": stereo_supported,
		"is_simulated_2d": not stereo_supported,
		"display_mode": "CALIBRATED_STEREOSCOPIC" if stereo_supported else "SIMULATED_2D_PICTORIAL",
		"hardware_limitation_note": str(_cap.get("note", "")),
		"measurement_note": "Simulated 2D pictorial depth exercise (no stereoscopic hardware)" if not stereo_supported else "ORIVA calibrated stereoscopic measurement",
		"trials": total_formal,
		"practice_trials_excluded": _practice_log.size(),
		"correct": _formal_correct_count,
		"accuracy": float(_formal_correct_count) / float(total_formal),
		"accuracy_percentage": acc_pct,
		"depth_score_oriva": depth_score,
		"depth_threshold_pct": threshold_disp_pct,
		"smallest_correct_disparity_pct": _smallest_correct_disparity_pct,
		"reversals_count": _reversals_disp.size(),
		"average_reaction_time_ms": avg_rt,
		"formal_duration_sec": _formal_duration_sec,
		"levels_completed": 3,
		"status": "completed",
		"trial_log": _formal_log.duplicate(true)
	})

	SceneManager.goto_module_3_results()


func _update_phase_header() -> void:
	if current_phase == Phase.PRACTICE:
		if phase_badge_lbl:
			phase_badge_lbl.text = "PRACTICE"
		if trial_counter_label:
			trial_counter_label.text = "PRACTICE TRIAL %d OF %d" % [_practice_completed + 1, Module3DepthConfig.PRACTICE_TRIAL_COUNT]
		if progress_bar:
			progress_bar.max_value = Module3DepthConfig.PRACTICE_TRIAL_COUNT
			progress_bar.value = _practice_completed + 1
	elif current_phase == Phase.FORMAL_TEST:
		if phase_badge_lbl:
			phase_badge_lbl.text = "FORMAL TEST"
		if trial_counter_label:
			var lvl := int(_current_spec.get("difficulty_level", 1))
			trial_counter_label.text = "TRIAL %d  •  LEVEL %d OF %d" % [_formal_log.size() + 1, lvl, Module3DepthConfig.DEPTH_STEPS.size()]
		if progress_bar:
			progress_bar.max_value = Module3DepthConfig.REVERSALS_TARGET
			progress_bar.value = mini(_reversals_disp.size(), Module3DepthConfig.REVERSALS_TARGET)


func _update_budget_display() -> void:
	if not budget_label:
		return
	if current_phase == Phase.PRACTICE:
		var rem := maxf(0.0, Module3DepthConfig.BUDGET_PRACTICE_SEC - _phase_elapsed_sec)
		budget_label.text = "0:%02d" % int(ceilf(rem))
	elif current_phase == Phase.FORMAL_TEST:
		var rem := Module3DepthConfig.BUDGET_FORMAL_SEC - _formal_duration_sec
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
	if depth_arena:
		depth_arena.visible = false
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
		if depth_arena:
			depth_arena.visible = true
		_advance_trial()
	else:
		if depth_arena:
			depth_arena.visible = true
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
	if depth_arena:
		depth_arena.visible = false


func _on_utility_closed() -> void:
	if not _paused_by_utility:
		return
	_paused_by_utility = false
	_on_resume_pressed()
