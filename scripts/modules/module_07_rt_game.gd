# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_07_rt_game.gd
# Description: Active Gameplay Controller for Module 7: Reaction Time
#              Phase 2: 3 unscored practice trials -> transition notice ->
#              Phase 3: 3 formal timed trials (Two-Ring Hold -> Random Wait ->
#              Red Stimulus Onset -> Lift & Replace onto RED ring) -> Results.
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
	HOLD_PROMPT,
	ARMED_WAITING,
	STIMULUS_ACTIVE,
	FEEDBACK
}

const PRACTICE_TRIAL_COUNT := 3
const FORMAL_TRIAL_COUNT := 3
const PRACTICE_BUDGET_SEC := 25.0
const RESPONSE_WINDOW_SEC := 1.45
const PRACTICE_TRANSITION_SEC := 1.4
const FEEDBACK_HOLD_SEC := 0.55

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var back_btn: Button = %BackBtn
@onready var phase_badge_lbl: Label = %PhaseBadgeLabel
@onready var budget_label: Label = %BudgetLabel
@onready var timer_label: Label = %TimerLabel
@onready var pause_btn: Button = %PauseBtn
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")

@onready var trial_counter_label: Label = %TrialCounterLabel
@onready var rt_info_label: Label = %RtInfoLabel
@onready var progress_bar: ProgressBar = %PhaseProgressBar
@onready var cue_prompt_label: Label = %CuePromptLabel
@onready var left_ring: OrivaRtRing = %LeftRing
@onready var right_ring: OrivaRtRing = %RightRing
@onready var feedback_label: Label = %FeedbackLabel

@onready var transition_modal: PanelContainer = %TransitionModal
@onready var pause_modal: PanelContainer = %PauseModal
@onready var resume_btn: Button = %ResumeBtn
@onready var pause_exit_btn: Button = %PauseExitBtn

var current_phase: Phase = Phase.PRACTICE
var current_stage: TrialStage = TrialStage.IDLE
var _rng := RandomNumberGenerator.new()

# Practice (excluded from formal score)
var _practice_completed: int = 0
var _practice_log: Array[Dictionary] = []

# Formal 3-trial metrics
var _formal_completed: int = 0
var _formal_log: Array[Dictionary] = []
var _formal_early_lifts: int = 0
var _formal_wrong_taps: int = 0
var _formal_missed_timeouts: int = 0
var _formal_duration_sec: float = 0.0
var _phase_elapsed_sec: float = 0.0

# Active trial state
var _held_ring: int = -1
var _target_ring: int = -1
var _lifted_after_onset: bool = false
var _stimulus_onset_msec: int = 0
var _lift_rt_ms: float = 0.0
var _prev_delay: float = -1.0
var _current_delay: float = 1.8
var _is_paused: bool = false
var _paused_by_utility: bool = false

var _delay_timer: Timer
var _response_timer: Timer
var _feedback_timer: Timer
var _transition_timer: Timer
var _utility: ModuleUtilityControls


func _ready() -> void:
	AssessmentManager.set_current_module(6)
	_rng.randomize()

	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	left_ring.ring_index = 0
	right_ring.ring_index = 1
	_setup_timers()
	_connect_signals()
	_update_timer_display()

	_utility = ModuleUtilityControls.new()
	_utility.setup(
		self,
		bluetooth_btn,
		help_btn,
		"REACTION TIME HELP",
		"Press and HOLD either ring to arm the trial. Do not release early. Once the opposite ring turns Sriracha Red, lift your finger cleanly and tap the red ring."
	)
	_utility.overlay_opened.connect(_on_utility_opened)
	_utility.overlay_closed.connect(_on_utility_closed)

	if not AssessmentManager.is_timer_active():
		AssessmentManager.start_assessment_timer()

	call_deferred("_begin_practice_phase")


func _setup_timers() -> void:
	_delay_timer = Timer.new()
	_delay_timer.one_shot = true
	_delay_timer.timeout.connect(_on_delay_timeout)
	add_child(_delay_timer)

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
	left_ring.ring_pressed.connect(_on_ring_pressed)
	left_ring.ring_released.connect(_on_ring_released)
	right_ring.ring_pressed.connect(_on_ring_pressed)
	right_ring.ring_released.connect(_on_ring_released)
	if back_btn:
		back_btn.pressed.connect(func(): SceneManager.goto_module_7_instruction())
	if pause_btn:
		pause_btn.pressed.connect(_on_pause_pressed)
	if resume_btn:
		resume_btn.pressed.connect(_on_resume_pressed)
	if pause_exit_btn:
		pause_exit_btn.pressed.connect(func(): SceneManager.goto_module_7_instruction())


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
	_formal_completed = 0
	_formal_log.clear()
	_formal_early_lifts = 0
	_formal_wrong_taps = 0
	_formal_missed_timeouts = 0
	_formal_duration_sec = 0.0
	_phase_elapsed_sec = 0.0
	_prev_delay = -1.0

	if transition_modal:
		transition_modal.visible = false
	_arm_next_trial()


func _begin_formal_phase() -> void:
	current_phase = Phase.FORMAL_TEST
	_formal_completed = 0
	_formal_log.clear()
	_formal_early_lifts = 0
	_formal_wrong_taps = 0
	_formal_missed_timeouts = 0
	_formal_duration_sec = 0.0
	_phase_elapsed_sec = 0.0
	_prev_delay = -1.0

	if transition_modal:
		transition_modal.visible = false
	_arm_next_trial()


func _arm_next_trial() -> void:
	_stop_trial_timers()
	current_stage = TrialStage.HOLD_PROMPT
	_held_ring = -1
	_target_ring = -1
	_lifted_after_onset = false
	_lift_rt_ms = 0.0
	left_ring.is_pointer_down = false
	right_ring.is_pointer_down = false
	left_ring.set_ring_state(OrivaRtRing.RingState.IDLE, "LEFT RING")
	right_ring.set_ring_state(OrivaRtRing.RingState.IDLE, "RIGHT RING")

	if feedback_label:
		feedback_label.text = ""
	if cue_prompt_label:
		cue_prompt_label.text = "Touch & HOLD either ring to start trial"
	_update_hud()


func _pick_unpredictable_delay() -> float:
	var min_d := 1.00 if current_phase == Phase.PRACTICE else 1.15
	var max_d := 2.25 if current_phase == Phase.PRACTICE else 4.35
	var d := _rng.randf_range(min_d, max_d)
	for _i in range(12):
		if _prev_delay < 0.0 or absf(d - _prev_delay) >= 0.55:
			break
		d = _rng.randf_range(min_d, max_d)
	_prev_delay = d
	return d


func _get_ring(idx: int) -> OrivaRtRing:
	return left_ring if idx == 0 else right_ring


func _on_ring_pressed(idx: int) -> void:
	if _is_paused or (current_phase != Phase.PRACTICE and current_phase != Phase.FORMAL_TEST):
		return

	if current_stage == TrialStage.HOLD_PROMPT:
		_held_ring = idx
		_target_ring = 1 - idx
		_lifted_after_onset = false
		current_stage = TrialStage.ARMED_WAITING
		_get_ring(_held_ring).set_ring_state(OrivaRtRing.RingState.HOLDING, "HOLDING")
		_get_ring(_target_ring).set_ring_state(OrivaRtRing.RingState.IDLE, "WATCH FOR RED")
		if cue_prompt_label:
			cue_prompt_label.text = "Keep holding steadily — wait for the opposite ring to turn RED..."
		_current_delay = _pick_unpredictable_delay()
		_delay_timer.start(_current_delay)
	elif current_stage == TrialStage.STIMULUS_ACTIVE:
		if not _lifted_after_onset and idx == _held_ring:
			return
		_response_timer.stop()
		var rt_ms := float(Time.get_ticks_msec() - _stimulus_onset_msec)
		var is_valid_hit := (idx == _target_ring and _lifted_after_onset)
		if is_valid_hit:
			_record_trial_outcome(true, false, rt_ms, "HIT")
		else:
			_record_trial_outcome(false, false, rt_ms, "INCORRECT_RING")


func _on_ring_released(idx: int) -> void:
	if _is_paused or (current_phase != Phase.PRACTICE and current_phase != Phase.FORMAL_TEST):
		return

	if current_stage == TrialStage.ARMED_WAITING and idx == _held_ring:
		_delay_timer.stop()
		current_stage = TrialStage.FEEDBACK
		if current_phase == Phase.FORMAL_TEST:
			_formal_early_lifts += 1
		_get_ring(_held_ring).set_ring_state(OrivaRtRing.RingState.FEEDBACK_ERROR, "EARLY LIFT")
		_get_ring(_target_ring).set_ring_state(OrivaRtRing.RingState.IDLE, "WAIT FOR RED")
		if cue_prompt_label:
			cue_prompt_label.text = "Released too early! Hold until a ring turns RED."
		if feedback_label:
			feedback_label.text = "Premature lift — re-arming trial"
		_update_hud()
		_feedback_timer.start(FEEDBACK_HOLD_SEC)
	elif current_stage == TrialStage.STIMULUS_ACTIVE and idx == _held_ring:
		_lifted_after_onset = true
		_lift_rt_ms = float(Time.get_ticks_msec() - _stimulus_onset_msec)
		_get_ring(_held_ring).set_ring_state(OrivaRtRing.RingState.IDLE, "LIFTED")


func _on_delay_timeout() -> void:
	if current_stage != TrialStage.ARMED_WAITING or _is_paused:
		return
	current_stage = TrialStage.STIMULUS_ACTIVE
	_lifted_after_onset = false
	_stimulus_onset_msec = Time.get_ticks_msec()
	_get_ring(_target_ring).set_ring_state(OrivaRtRing.RingState.STIMULUS_RED, "TAP RED NOW")
	if cue_prompt_label:
		cue_prompt_label.text = "RED STIMULUS — Lift finger and tap the RED ring!"
	_response_timer.start(RESPONSE_WINDOW_SEC)


func _on_response_timeout() -> void:
	if current_stage != TrialStage.STIMULUS_ACTIVE or _is_paused:
		return
	_record_trial_outcome(false, true, RESPONSE_WINDOW_SEC * 1000.0, "MISS_TIMEOUT")


func _record_trial_outcome(is_valid_hit: bool, is_missed: bool, rt_ms: float, outcome: String) -> void:
	current_stage = TrialStage.FEEDBACK
	_response_timer.stop()

	if is_valid_hit:
		_get_ring(_target_ring).set_ring_state(OrivaRtRing.RingState.FEEDBACK_HIT, "RECORDED")
	else:
		_get_ring(_target_ring).set_ring_state(OrivaRtRing.RingState.FEEDBACK_ERROR, "MISSED" if is_missed else "WRONG RING")

	if current_phase == Phase.PRACTICE:
		_practice_completed += 1
		_practice_log.append({
			"trial": _practice_completed,
			"is_valid_hit": is_valid_hit,
			"is_missed": is_missed,
			"outcome": outcome,
			"rt_ms": rt_ms
		})
		if feedback_label:
			feedback_label.text = "Practice Response: %d ms" % int(roundf(rt_ms)) if is_valid_hit else ("Missed (Time Limit)" if is_missed else "Tap the RED stimulus ring")
		_feedback_timer.start(FEEDBACK_HOLD_SEC)
	else:
		_formal_completed += 1
		if not is_valid_hit:
			if is_missed:
				_formal_missed_timeouts += 1
			else:
				_formal_wrong_taps += 1

		_formal_log.append({
			"trial": _formal_completed,
			"delay_seconds": _current_delay,
			"held_ring": _held_ring,
			"target_ring": _target_ring,
			"is_valid_hit": is_valid_hit,
			"is_missed": is_missed,
			"outcome": outcome,
			"lift_rt_ms": _lift_rt_ms,
			"response_time_ms": rt_ms
		})
		if feedback_label:
			feedback_label.text = "Trial %d Reaction Time: %d ms" % [_formal_completed, int(roundf(rt_ms))] if is_valid_hit else ("Trial %d: Missed (Timeout)" % _formal_completed if is_missed else "Trial %d: Wrong Ring" % _formal_completed)
		_feedback_timer.start(FEEDBACK_HOLD_SEC)

	_update_hud()


func _on_feedback_timeout() -> void:
	if current_phase == Phase.PRACTICE:
		if _practice_completed >= PRACTICE_TRIAL_COUNT:
			_enter_practice_transition()
		else:
			_arm_next_trial()
		return

	if current_phase == Phase.FORMAL_TEST:
		if _formal_completed < FORMAL_TRIAL_COUNT:
			_arm_next_trial()
		else:
			_finish_formal_assessment()


func _enter_practice_transition() -> void:
	current_phase = Phase.PRACTICE_TRANSITION
	current_stage = TrialStage.IDLE
	_stop_trial_timers()
	left_ring.visible = false
	right_ring.visible = false
	if feedback_label:
		feedback_label.text = ""
	if cue_prompt_label:
		cue_prompt_label.text = ""
	if transition_modal:
		transition_modal.visible = true
	_update_hud()
	_transition_timer.start(PRACTICE_TRANSITION_SEC)


func _on_transition_timeout() -> void:
	left_ring.visible = true
	right_ring.visible = true
	_begin_formal_phase()


func _finish_formal_assessment() -> void:
	current_phase = Phase.COMPLETED
	_stop_trial_timers()

	var trial_rts: Array[float] = [-1.0, -1.0, -1.0]
	var valid_sum := 0.0
	var valid_cnt := 0
	for i in range(mini(_formal_log.size(), FORMAL_TRIAL_COUNT)):
		var entry := _formal_log[i]
		if bool(entry["is_valid_hit"]):
			var r := float(entry["response_time_ms"])
			trial_rts[i] = r
			valid_sum += r
			valid_cnt += 1

	var avg_rt := (valid_sum / float(valid_cnt)) if valid_cnt > 0 else 0.0
	var total_errors := _formal_early_lifts + _formal_wrong_taps + _formal_missed_timeouts

	var summary := {
		"module_id": 7,
		"module_name": "REACTION TIME",
		"session_id": AuthManager.get_current_session_id(),
		"timestamp": Time.get_datetime_string_from_system(),
		"status": "completed",
		"total_trials": FORMAL_TRIAL_COUNT,
		"valid_responses": valid_cnt,
		"trial_1_rt_ms": trial_rts[0],
		"trial_2_rt_ms": trial_rts[1],
		"trial_3_rt_ms": trial_rts[2],
		"average_reaction_time_ms": avg_rt,
		"early_lifts": _formal_early_lifts,
		"wrong_ring_taps": _formal_wrong_taps,
		"missed_responses": _formal_missed_timeouts,
		"incorrect_responses": _formal_early_lifts + _formal_wrong_taps,
		"total_errors_and_misses": total_errors,
		"formal_duration_sec": _formal_duration_sec,
		"practice_trials_excluded": PRACTICE_TRIAL_COUNT,
		"trial_log": _formal_log.duplicate(true)
	}

	AssessmentManager.record_module_result(7, summary)
	SceneManager.goto_module_7_results()


func _update_hud() -> void:
	if phase_badge_lbl:
		if current_phase == Phase.PRACTICE or current_phase == Phase.PRACTICE_TRANSITION:
			phase_badge_lbl.text = "PRACTICE"
		else:
			phase_badge_lbl.text = "FORMAL TEST"

	if current_phase == Phase.PRACTICE:
		if trial_counter_label:
			trial_counter_label.text = "Practice Trial %d of %d" % [mini(_practice_completed + 1, PRACTICE_TRIAL_COUNT), PRACTICE_TRIAL_COUNT]
		if rt_info_label:
			rt_info_label.text = "Two-Ring Lift & Replace  •  Unscored"
		if progress_bar:
			progress_bar.max_value = PRACTICE_TRIAL_COUNT
			progress_bar.value = _practice_completed
	elif current_phase == Phase.FORMAL_TEST:
		if trial_counter_label:
			trial_counter_label.text = "Formal Trial %d of %d" % [mini(_formal_completed + 1, FORMAL_TRIAL_COUNT), FORMAL_TRIAL_COUNT]
		if rt_info_label:
			rt_info_label.text = "Hold -> Wait -> Lift & Tap Red  •  Errors/Misses: %d" % (_formal_early_lifts + _formal_wrong_taps + _formal_missed_timeouts)
		if progress_bar:
			progress_bar.max_value = FORMAL_TRIAL_COUNT
			progress_bar.value = _formal_completed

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
	for t in [_delay_timer, _response_timer, _feedback_timer, _transition_timer]:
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
	_arm_next_trial()
