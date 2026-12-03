# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_01_clarity_game.gd
# Description: Active Gameplay Controller for Module 1: Visual Clarity
#              Runs Phase B (3 Practice Trials, unscored) -> transition notice ->
#              Phase C (Adaptive 2-down / 1-up Formal Landolt C Test) -> Results.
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
@onready var timer_label: Label = %TimerLabel
@onready var phase_badge_lbl: Label = %PhaseBadgeLabel
@onready var progress_bar: ProgressBar = %PhaseProgressBar
@onready var budget_label: Label = %BudgetLabel
@onready var pause_btn: Button = %PauseBtn
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")

@onready var feedback_label: Label = %FeedbackLabel
@onready var trial_counter_label: Label = %TrialCounterLabel
@onready var landolt_symbol: LandoltSymbol = %LandoltSymbol

@onready var btn_up: Button = %BtnUp
@onready var btn_left: Button = %BtnLeft
@onready var btn_right: Button = %BtnRight
@onready var btn_down: Button = %BtnDown

@onready var transition_modal: PanelContainer = %TransitionModal
@onready var pause_modal: PanelContainer = %PauseModal
@onready var resume_btn: Button = %ResumeBtn
@onready var pause_exit_btn: Button = %PauseExitBtn

var current_phase: Phase = Phase.PRACTICE
var _rng := RandomNumberGenerator.new()

# Practice tracking (kept strictly separate from formal scoring)
var _practice_completed: int = 0
var _practice_log: Array[Dictionary] = []

# Formal adaptive staircase tracking
var _formal_log: Array[Dictionary] = []
var _formal_correct_count: int = 0
var _step_index: int = Module1ClarityConfig.INITIAL_FORMAL_STEP
var _consecutive_correct: int = 0
var _last_staircase_dir: int = 0 # +1 harder (smaller), -1 easier (larger)
var _reversals: Array[float] = []
var _smallest_correct_diameter_px: float = -1.0
var _formal_duration_sec: float = 0.0
var _phase_elapsed_sec: float = 0.0

# Trial state
var _current_spec: Dictionary = {}
var _current_orientation: String = "UP"
var _prev_orientation: String = ""
var _orientation_streak: int = 0
var _trial_start_msec: int = 0
var _trial_locked: bool = false
var _is_paused: bool = false
var _pending_next_after_pause: bool = false

var _feedback_timer: Timer
var _transition_timer: Timer
var _utility: ModuleUtilityControls
var _paused_by_utility: bool = false

var _pad_normal: StyleBoxFlat
var _pad_hover: StyleBoxFlat
var _pad_correct: StyleBoxFlat
var _pad_incorrect: StyleBoxFlat


func _ready() -> void:
	AssessmentManager.set_current_module(0)
	_rng.randomize()

	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	_build_pad_styles()
	_setup_timers()
	_connect_signals()
	_utility = ModuleUtilityControls.new()
	_utility.setup(self, bluetooth_btn, help_btn, "VISUAL CLARITY HELP", "Tap the button matching the direction of the gap in the Landolt C ring.")
	_utility.overlay_opened.connect(_on_utility_opened)
	_utility.overlay_closed.connect(_on_utility_closed)
	_update_timer_display()

	if transition_modal:
		transition_modal.visible = false
	if pause_modal:
		pause_modal.visible = false

	_begin_practice_phase()


func _build_pad_styles() -> void:
	_pad_normal = StyleBoxFlat.new()
	_pad_normal.bg_color = Color(0.207843, 0.282353, 0.239216, 1) # Juniper Velvet #35483D
	_pad_normal.border_color = Color(0.141176, 0.196078, 0.164706, 1)
	_pad_normal.set_border_width_all(2)
	_pad_normal.set_corner_radius_all(2)
	_pad_normal.shadow_size = 0

	_pad_hover = _pad_normal.duplicate()
	_pad_hover.bg_color = Color(0.85098, 0.294118, 0.207843, 1) # Sriracha Red #D94B35
	_pad_hover.border_color = Color(0.713725, 0.223529, 0.14902, 1)

	_pad_correct = _pad_normal.duplicate()
	_pad_correct.bg_color = Color(0.152941, 0.215686, 0.180392, 1)
	_pad_correct.border_color = Color(0.945098, 0.898039, 0.807843, 1)

	_pad_incorrect = _pad_normal.duplicate()
	_pad_incorrect.bg_color = Color(0.85098, 0.294118, 0.207843, 1)
	_pad_incorrect.border_color = Color(0.58, 0.14, 0.10, 1)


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
	if back_btn:
		back_btn.pressed.connect(_on_exit_pressed)
	if pause_btn:
		pause_btn.pressed.connect(_on_pause_pressed)
	if resume_btn:
		resume_btn.pressed.connect(_on_resume_pressed)
	if pause_exit_btn:
		pause_exit_btn.pressed.connect(_on_exit_pressed)

	if btn_up:
		btn_up.pressed.connect(_on_direction_pressed.bind(Module1ClarityConfig.ORIENTATION_UP, btn_up))
	if btn_left:
		btn_left.pressed.connect(_on_direction_pressed.bind(Module1ClarityConfig.ORIENTATION_LEFT, btn_left))
	if btn_right:
		btn_right.pressed.connect(_on_direction_pressed.bind(Module1ClarityConfig.ORIENTATION_RIGHT, btn_right))
	if btn_down:
		btn_down.pressed.connect(_on_direction_pressed.bind(Module1ClarityConfig.ORIENTATION_DOWN, btn_down))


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
	_prev_orientation = ""
	_orientation_streak = 0
	_present_next_trial()


func _begin_formal_phase() -> void:
	current_phase = Phase.FORMAL_TEST
	_formal_log.clear()
	_formal_correct_count = 0
	_step_index = Module1ClarityConfig.INITIAL_FORMAL_STEP
	_consecutive_correct = 0
	_last_staircase_dir = 0
	_reversals.clear()
	_smallest_correct_diameter_px = -1.0
	_formal_duration_sec = 0.0
	_phase_elapsed_sec = 0.0
	_prev_orientation = ""
	_orientation_streak = 0

	if transition_modal:
		transition_modal.visible = false
	_set_pad_enabled(true)
	_present_next_trial()


func _present_next_trial() -> void:
	_trial_locked = false
	_pending_next_after_pause = false
	_reset_pad_styles()

	var orient := Module1ClarityConfig.pick_random_orientation(_rng, _prev_orientation, _orientation_streak)
	if orient == _prev_orientation:
		_orientation_streak += 1
	else:
		_orientation_streak = 1
	_prev_orientation = orient
	_current_orientation = orient

	if current_phase == Phase.PRACTICE:
		_current_spec = Module1ClarityConfig.get_practice_spec()
	else:
		_current_spec = Module1ClarityConfig.get_step_spec(_step_index)

	var diam: float = float(_current_spec["diameter_px"])
	if landolt_symbol:
		landolt_symbol.visible = true
		landolt_symbol.symbol_diameter = diam
		landolt_symbol.stroke_width = float(_current_spec["stroke_px"])
		landolt_symbol.gap_size = float(_current_spec["gap_px"])
		landolt_symbol.orientation = _current_orientation
		landolt_symbol.symbol_color = Module1ClarityConfig.COLOR_OPTOTYPE
		landolt_symbol.queue_redraw()

	_set_pad_enabled(true)
	_update_phase_header()
	_set_feedback("", Module1ClarityConfig.COLOR_JUNIPER_INK)
	_trial_start_msec = Time.get_ticks_msec()


func _on_direction_pressed(selected_dir: String, pressed_btn: Button) -> void:
	if _trial_locked or _is_paused:
		return
	if current_phase != Phase.PRACTICE and current_phase != Phase.FORMAL_TEST:
		return

	# Prevent multiple selections during one trial
	_trial_locked = true
	var rt_ms := maxi(0, Time.get_ticks_msec() - _trial_start_msec)
	var is_correct := (selected_dir == _current_orientation)

	_apply_pad_feedback(pressed_btn, is_correct)
	if is_correct:
		_set_feedback("Correct", Module1ClarityConfig.COLOR_JUNIPER_INK)
	else:
		_set_feedback("Incorrect — gap faced %s" % _current_orientation, Module1ClarityConfig.COLOR_SRIRACHA_RED)

	if current_phase == Phase.PRACTICE:
		_practice_completed += 1
		_practice_log.append({
			"trial_number": _practice_completed,
			"orientation": _current_orientation,
			"selected": selected_dir,
			"is_correct": is_correct,
			"response_time_ms": rt_ms
		})
	else:
		_record_formal_trial(selected_dir, is_correct, rt_ms)

	_pending_next_after_pause = true
	_feedback_timer.start(FEEDBACK_HOLD_SEC)


func _record_formal_trial(selected_dir: String, is_correct: bool, rt_ms: int) -> void:
	var diam: float = float(_current_spec["diameter_px"])
	var prev_step := _step_index
	var reversal_hit := false

	if is_correct:
		_formal_correct_count += 1
		if _smallest_correct_diameter_px < 0.0 or diam < _smallest_correct_diameter_px:
			_smallest_correct_diameter_px = diam
		_consecutive_correct += 1
		if _consecutive_correct >= 2:
			_consecutive_correct = 0
			if _last_staircase_dir == -1:
				_reversals.append(diam)
				reversal_hit = true
			_last_staircase_dir = 1
			_step_index = mini(Module1ClarityConfig.SIZE_STEPS_PX.size() - 1, _step_index + 1)
	else:
		_consecutive_correct = 0
		if _last_staircase_dir == 1:
			_reversals.append(diam)
			reversal_hit = true
		_last_staircase_dir = -1
		_step_index = maxi(0, _step_index - 1)

	_formal_log.append({
		"trial_number": _formal_log.size() + 1,
		"difficulty_level": int(_current_spec["difficulty_level"]),
		"step_index": prev_step,
		"symbol_diameter_px": diam,
		"gap_size_px": float(_current_spec["gap_px"]),
		"orientation": _current_orientation,
		"selected": selected_dir,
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
		if _practice_completed >= Module1ClarityConfig.PRACTICE_TRIAL_COUNT:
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
	if n >= Module1ClarityConfig.MAX_FORMAL_TRIALS:
		return true
	if n >= Module1ClarityConfig.MIN_FORMAL_TRIALS and _reversals.size() >= Module1ClarityConfig.REVERSALS_TARGET:
		return true
	return false


func _enter_practice_transition() -> void:
	current_phase = Phase.PRACTICE_TRANSITION
	_trial_locked = true
	_set_pad_enabled(false)
	if landolt_symbol:
		landolt_symbol.visible = false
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
	_set_pad_enabled(false)

	var total_formal := maxi(1, _formal_log.size())
	var acc_pct := (float(_formal_correct_count) / float(total_formal)) * 100.0
	var avg_rt := 0.0
	for rec in _formal_log:
		avg_rt += float(rec.get("response_time_ms", 0))
	avg_rt /= float(total_formal)

	# Threshold from reversal mean (or final diameter if ceiling hit with < 2 reversals)
	var threshold_px: float = float(_current_spec.get("diameter_px", 80.0))
	if not _reversals.is_empty():
		var sum_rev := 0.0
		var start_idx := maxi(0, _reversals.size() - 4)
		for i in range(start_idx, _reversals.size()):
			sum_rev += _reversals[i]
		threshold_px = sum_rev / float(_reversals.size() - start_idx)

	# Smallest reliably identified Landolt C (>=2 correct at that diameter, fallback to threshold or smallest correct)
	var correct_counts_by_diam: Dictionary = {}
	for rec in _formal_log:
		if bool(rec.get("is_correct", false)):
			var d_val := float(rec.get("symbol_diameter_px", 0.0))
			correct_counts_by_diam[d_val] = int(correct_counts_by_diam.get(d_val, 0)) + 1

	var smallest_reliable_px: float = -1.0
	for d_key in correct_counts_by_diam.keys():
		if int(correct_counts_by_diam[d_key]) >= 2:
			var d_f := float(d_key)
			if smallest_reliable_px < 0.0 or d_f < smallest_reliable_px:
				smallest_reliable_px = d_f
	if smallest_reliable_px < 0.0:
		smallest_reliable_px = _smallest_correct_diameter_px if _smallest_correct_diameter_px > 0.0 else threshold_px

	# Logarithmic visual-angle normalization across 5..140 px ORIVA staircase range
	var max_d: float = Module1ClarityConfig.SIZE_STEPS_PX[0]
	var min_d: float = Module1ClarityConfig.SIZE_STEPS_PX[Module1ClarityConfig.SIZE_STEPS_PX.size() - 1]
	var clarity_index := clampf(((log(max_d) - log(clampf(threshold_px, min_d, max_d))) / (log(max_d) - log(min_d))) * 100.0, 0.0, 100.0)
	var nominal_arcmin := Module1ClarityConfig.estimate_nominal_arcmin(smallest_reliable_px / 5.0)

	AssessmentManager.record_module_result(1, {
		"module_id": 1,
		"module_name": "VISUAL CLARITY",
		"measurement_note": "ORIVA project measurement (unvalidated adaptive staircase; arcmin nominal @ 55-in 1.5m)",
		"trials": total_formal,
		"practice_trials_excluded": _practice_log.size(),
		"correct": _formal_correct_count,
		"accuracy": float(_formal_correct_count) / float(total_formal),
		"accuracy_percentage": acc_pct,
		"clarity_score_oriva": clarity_index,
		"clarity_threshold_px": threshold_px,
		"smallest_correct_diameter_px": _smallest_correct_diameter_px,
		"smallest_reliable_diameter_px": smallest_reliable_px,
		"nominal_gap_arcmin": nominal_arcmin,
		"display_screen_size_px": [DisplayServer.screen_get_size(0).x, DisplayServer.screen_get_size(0).y],
		"reversals_count": _reversals.size(),
		"average_reaction_time_ms": avg_rt,
		"formal_duration_sec": _formal_duration_sec,
		"levels_completed": 3,
		"status": "completed",
		"trial_log": _formal_log.duplicate(true)
	})

	SceneManager.goto_module_1_results()


func _update_phase_header() -> void:
	if current_phase == Phase.PRACTICE:
		if phase_badge_lbl:
			phase_badge_lbl.text = "PRACTICE"
		if trial_counter_label:
			trial_counter_label.text = "PRACTICE TRIAL %d OF %d" % [_practice_completed + 1, Module1ClarityConfig.PRACTICE_TRIAL_COUNT]
		if progress_bar:
			progress_bar.max_value = Module1ClarityConfig.PRACTICE_TRIAL_COUNT
			progress_bar.value = _practice_completed + 1
	elif current_phase == Phase.FORMAL_TEST:
		if phase_badge_lbl:
			phase_badge_lbl.text = "FORMAL TEST"
		if trial_counter_label:
			var lvl := int(_current_spec.get("difficulty_level", 1))
			trial_counter_label.text = "TRIAL %d  •  LEVEL %d OF %d" % [_formal_log.size() + 1, lvl, Module1ClarityConfig.SIZE_STEPS_PX.size()]
		if progress_bar:
			progress_bar.max_value = Module1ClarityConfig.REVERSALS_TARGET
			progress_bar.value = mini(_reversals.size(), Module1ClarityConfig.REVERSALS_TARGET)


func _update_budget_display() -> void:
	if not budget_label:
		return
	if current_phase == Phase.PRACTICE:
		var rem := maxf(0.0, Module1ClarityConfig.BUDGET_PRACTICE_SEC - _phase_elapsed_sec)
		budget_label.text = "PRACTICE  0:%02d" % int(ceilf(rem))
	elif current_phase == Phase.FORMAL_TEST:
		var rem := Module1ClarityConfig.BUDGET_FORMAL_SEC - _formal_duration_sec
		if rem >= 0.0:
			var sec_total := int(ceilf(rem))
			budget_label.text = "TARGET  %d:%02d" % [sec_total / 60, sec_total % 60]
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


func _reset_pad_styles() -> void:
	for b in [btn_up, btn_left, btn_right, btn_down]:
		if not b:
			continue
		b.add_theme_stylebox_override("normal", _pad_normal)
		b.add_theme_stylebox_override("hover", _pad_hover)
		b.add_theme_stylebox_override("pressed", _pad_hover)
		b.add_theme_stylebox_override("focus", _pad_normal)
		b.add_theme_stylebox_override("disabled", _pad_normal)
		b.add_theme_color_override("font_color", Color(0.945098, 0.898039, 0.807843, 1))
		b.add_theme_color_override("font_hover_color", Color(0.980392, 0.956863, 0.909804, 1))
		b.add_theme_color_override("font_pressed_color", Color(0.980392, 0.956863, 0.909804, 1))
		b.add_theme_color_override("font_disabled_color", Color(0.945098, 0.898039, 0.807843, 0.55))


func _apply_pad_feedback(btn: Button, is_correct: bool) -> void:
	if not btn:
		return
	var sb := _pad_correct if is_correct else _pad_incorrect
	var fg := Color(0.980392, 0.956863, 0.909804, 1)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("disabled", sb)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_disabled_color", fg)


func _set_pad_enabled(enabled: bool) -> void:
	for b in [btn_up, btn_left, btn_right, btn_down]:
		if b:
			b.disabled = not enabled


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
	if landolt_symbol:
		landolt_symbol.visible = false
	_set_pad_enabled(false)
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
		_advance_trial()
	else:
		if landolt_symbol:
			landolt_symbol.visible = true
		_set_pad_enabled(true)
		_trial_start_msec = Time.get_ticks_msec()


func _on_exit_pressed() -> void:
	_is_paused = false
	_feedback_timer.stop()
	_transition_timer.stop()
	SceneManager.goto_module_1_instruction()


func _on_utility_opened() -> void:
	if _is_paused or current_phase == Phase.COMPLETED:
		_paused_by_utility = false
		return
	_paused_by_utility = true
	_is_paused = true
	_feedback_timer.stop()
	_transition_timer.stop()
	AssessmentManager.pause_assessment_timer()
	if landolt_symbol:
		landolt_symbol.visible = false
	_set_pad_enabled(false)


func _on_utility_closed() -> void:
	if not _paused_by_utility:
		return
	_paused_by_utility = false
	_on_resume_pressed()
