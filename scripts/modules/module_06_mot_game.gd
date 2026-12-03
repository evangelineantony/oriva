# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_06_mot_game.gd
# Description: Active Gameplay Controller for Module 6: Multiple Object Tracking
#              Phase 2: 3 unscored practice trials -> transition notice ->
#              Phase 3: Adaptive 6-Level MOT (6->14 spheres, 2->5 targets, fast curved weaves)
#              using a 2-trial evaluation window -> Results.
# ==============================================================================
extends Control

enum Phase {
	PRACTICE,
	PRACTICE_TRANSITION,
	FORMAL_TEST,
	LEVEL_MODAL,
	COMPLETED
}

enum TrialStage {
	IDLE,
	ITI,
	HIGHLIGHT,
	MOTION,
	RECALL,
	FEEDBACK
}

const PRACTICE_TRIAL_COUNT := 3
const PRACTICE_BUDGET_SEC := 25.0
const PRACTICE_TRANSITION_SEC := 1.4
const FEEDBACK_HOLD_PRACTICE := 0.55
const FEEDBACK_HOLD_FORMAL := 0.42
const FORMAL_TRIAL_COUNT := 14
const ADAPT_WINDOW_SIZE := 2
const ADAPT_UP_ACCURACY := 0.85
const ADAPT_DOWN_ACCURACY := 0.55

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var back_btn: Button = %BackBtn
@onready var phase_badge_lbl: Label = %PhaseBadgeLabel
@onready var budget_label: Label = %BudgetLabel
@onready var timer_label: Label = %TimerLabel
@onready var pause_btn: Button = %PauseBtn
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")

@onready var trial_counter_label: Label = %TrialCounterLabel
@onready var mot_info_label: Label = %MotInfoLabel
@onready var progress_bar: ProgressBar = %PhaseProgressBar
@onready var cue_prompt_label: Label = %CuePromptLabel

@onready var mot_arena: Control = %MotArena
@onready var confirm_btn: Button = %ConfirmBtn
@onready var feedback_label: Label = %FeedbackLabel

@onready var transition_modal: PanelContainer = %TransitionModal
@onready var level_modal: PanelContainer = %LevelModal
@onready var level_modal_title: Label = %LevelModalTitle
@onready var level_modal_stats: Label = %LevelModalStats
@onready var level_modal_btn: Button = %LevelModalBtn
@onready var pause_modal: PanelContainer = %PauseModal
@onready var resume_btn: Button = %ResumeBtn
@onready var pause_exit_btn: Button = %PauseExitBtn

var current_phase: Phase = Phase.PRACTICE
var current_stage: TrialStage = TrialStage.IDLE
var _rng := RandomNumberGenerator.new()

# Practice (isolated)
var _practice_completed: int = 0
var _practice_log: Array[Dictionary] = []

# Formal adaptive progression (1..6 over 2-trial evaluation windows)
var current_level: int = 1
var peak_level_reached: int = 1
var current_trial_idx: int = 0
var current_trial_spec: Dictionary = {}
var _formal_total_trials_planned: int = FORMAL_TRIAL_COUNT
var _formal_completed_count: int = 0
var _formal_log: Array[Dictionary] = []
var _adapt_window_log: Array[Dictionary] = []
var level_summaries: Dictionary = {}
var _formal_duration_sec: float = 0.0
var _phase_elapsed_sec: float = 0.0

# Active trial objects
var _balls: Array[OrivaMotBall] = []
var _selected_indices: Array[int] = []
var _motion_elapsed: float = 0.0
var _recall_start_msec: int = 0
var _is_paused: bool = false
var _paused_by_utility: bool = false

var _iti_timer: Timer
var _highlight_timer: Timer
var _motion_timer: Timer
var _response_timer: Timer
var _feedback_timer: Timer
var _transition_timer: Timer
var _utility: ModuleUtilityControls


func _ready() -> void:
	AssessmentManager.set_current_module(5)
	_rng.randomize()

	_formal_total_trials_planned = FORMAL_TRIAL_COUNT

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
		"MULTIPLE OBJECT TRACKING HELP",
		"Watch the highlighted Sriracha Red target spheres, keep tracking them mentally after all spheres turn identical Juniper Velvet and move smoothly, then select the original targets and press Confirm."
	)
	_utility.overlay_opened.connect(_on_utility_opened)
	_utility.overlay_closed.connect(_on_utility_closed)

	if not AssessmentManager.is_timer_active():
		AssessmentManager.start_assessment_timer()

	call_deferred("_begin_practice_phase")


func _setup_timers() -> void:
	_iti_timer = Timer.new()
	_iti_timer.one_shot = true
	_iti_timer.timeout.connect(_on_iti_timeout)
	add_child(_iti_timer)

	_highlight_timer = Timer.new()
	_highlight_timer.one_shot = true
	_highlight_timer.timeout.connect(_on_highlight_timeout)
	add_child(_highlight_timer)

	_motion_timer = Timer.new()
	_motion_timer.one_shot = true
	_motion_timer.timeout.connect(_on_motion_timeout)
	add_child(_motion_timer)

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
		back_btn.pressed.connect(func(): SceneManager.goto_module_6_instruction())
	if confirm_btn:
		confirm_btn.pressed.connect(_on_confirm_pressed)
	if pause_btn:
		pause_btn.pressed.connect(_on_pause_pressed)
	if resume_btn:
		resume_btn.pressed.connect(_on_resume_pressed)
	if pause_exit_btn:
		pause_exit_btn.pressed.connect(func(): SceneManager.goto_module_6_instruction())
	if level_modal_btn:
		level_modal_btn.pressed.connect(_on_proceed_next_level_pressed)


func _process(delta: float) -> void:
	if _is_paused or current_phase == Phase.COMPLETED:
		return
	if current_phase == Phase.PRACTICE:
		_phase_elapsed_sec += delta
		_update_budget_display()
	elif current_phase == Phase.FORMAL_TEST:
		_formal_duration_sec += delta
		_update_budget_display()

	if current_stage == TrialStage.MOTION:
		_step_motion_physics(delta)


func _begin_practice_phase() -> void:
	current_phase = Phase.PRACTICE
	_practice_completed = 0
	_practice_log.clear()
	_formal_log.clear()
	_adapt_window_log.clear()
	level_summaries.clear()
	current_level = 1
	peak_level_reached = 1
	_formal_completed_count = 0
	_formal_duration_sec = 0.0
	_phase_elapsed_sec = 0.0

	if transition_modal:
		transition_modal.visible = false
	if level_modal:
		level_modal.visible = false
	_start_iti_for_next_trial()


func _begin_formal_phase() -> void:
	current_phase = Phase.FORMAL_TEST
	current_level = 1
	peak_level_reached = 1
	current_trial_idx = 0
	_formal_log.clear()
	_adapt_window_log.clear()
	level_summaries.clear()
	_formal_completed_count = 0
	_formal_duration_sec = 0.0
	_phase_elapsed_sec = 0.0

	if transition_modal:
		transition_modal.visible = false
	if level_modal:
		level_modal.visible = false
	_start_iti_for_next_trial()


func _start_iti_for_next_trial() -> void:
	_stop_trial_timers()
	_clear_balls()
	current_stage = TrialStage.ITI
	_selected_indices.clear()
	if confirm_btn:
		confirm_btn.visible = false
	if feedback_label:
		feedback_label.text = ""
	if cue_prompt_label:
		cue_prompt_label.text = "Prepare eyes — next tracking trial starting..."

	if current_phase == Phase.PRACTICE:
		current_trial_spec = _build_practice_trial_spec(_practice_completed)
	else:
		current_trial_spec = _build_formal_trial_spec(current_level, current_trial_idx)

	_update_hud()
	_iti_timer.start(float(current_trial_spec["inter_trial_interval"]))


func _build_practice_trial_spec(idx: int) -> Dictionary:
	var objs := 4 + idx
	var t_cnt := 1 if idx == 0 else 2
	var indices := range(objs)
	indices.shuffle()
	var targets: Array[int] = []
	for i in range(t_cnt):
		targets.append(int(indices[i]))
	targets.sort()
	return {
		"level": 0,
		"total_objects": objs,
		"target_count": t_cnt,
		"target_indices": targets,
		"speed": 145.0,
		"highlight_duration": 1.6,
		"tracking_duration": 2.4,
		"response_window": 12.0,
		"inter_trial_interval": 0.45
	}


func _build_formal_trial_spec(level: int, trial_idx: int) -> Dictionary:
	var spec := MultipleObjectTrackingConfig.get_trial_spec(level, trial_idx, _rng)
	return spec


func _on_iti_timeout() -> void:
	_spawn_trial_balls()
	current_stage = TrialStage.HIGHLIGHT
	var t_cnt := int(current_trial_spec["target_count"])
	if cue_prompt_label:
		cue_prompt_label.text = "MEMORIZE — Watch the %d Sriracha Red target object%s" % [t_cnt, "s" if t_cnt > 1 else ""]
	_highlight_timer.start(float(current_trial_spec["highlight_duration"]))


func _spawn_trial_balls() -> void:
	_clear_balls()
	if not mot_arena:
		return

	var arena_sz := mot_arena.size if mot_arena.size.x > 100.0 else Vector2(1600.0, 620.0)
	var total_objs := int(current_trial_spec["total_objects"])
	var size_factor := 0.055 if total_objs <= 8 else (0.050 if total_objs <= 11 else 0.045)
	var radius := clampf(minf(arena_sz.x, arena_sz.y) * size_factor, 27.0, 42.0)
	var min_spacing := radius * (3.0 if total_objs <= 10 else 2.65)
	var margin := radius + 14.0

	var speed := float(current_trial_spec.get("speed", 180.0)) * clampf(arena_sz.x / 1600.0, 0.85, 1.35)
	var target_indices: Array = current_trial_spec["target_indices"]

	var positions: Array[Vector2] = []
	for _i in range(total_objs):
		var chosen := Vector2(arena_sz.x * 0.5, arena_sz.y * 0.5)
		var best_dist := -1.0
		for _a in range(180):
			var cand := Vector2(
				_rng.randf_range(margin, maxf(margin + 20.0, arena_sz.x - margin)),
				_rng.randf_range(margin, maxf(margin + 20.0, arena_sz.y - margin))
			)
			var d_min := INF
			for p in positions:
				d_min = minf(d_min, cand.distance_to(p))
			if d_min >= min_spacing:
				chosen = cand
				break
			elif d_min > best_dist:
				best_dist = d_min
				chosen = cand
		positions.append(chosen)

	for i in range(total_objs):
		var b := OrivaMotBall.new()
		b.name = "MotBall_%d" % i
		b.ball_index = i
		b.is_designated_target = (i in target_indices)
		b.disabled = true
		var ang := _rng.randf_range(0.0, TAU)
		b.velocity = Vector2(cos(ang), sin(ang)) * speed
		b.turn_phase = _rng.randf_range(0.0, TAU)
		b.turn_freq = _rng.randf_range(1.3, 2.5)
		b.pressed.connect(_on_ball_pressed.bind(b))
		mot_arena.add_child(b)
		b.set_sphere_radius(radius)
		b.set_center_pos(positions[i])
		b.set_visual_state(OrivaMotBall.BallVisualState.HIGHLIGHTED if b.is_designated_target else OrivaMotBall.BallVisualState.NEUTRAL)
		_balls.append(b)


func _on_highlight_timeout() -> void:
	current_stage = TrialStage.MOTION
	_motion_elapsed = 0.0
	for b in _balls:
		b.disabled = true
		b.set_visual_state(OrivaMotBall.BallVisualState.NEUTRAL)
	if cue_prompt_label:
		cue_prompt_label.text = "TRACK — Keep eyes on the %d original objects" % int(current_trial_spec["target_count"])
	_motion_timer.start(float(current_trial_spec["tracking_duration"]))


func _step_motion_physics(delta: float) -> void:
	if not mot_arena or _balls.is_empty():
		return
	_motion_elapsed += delta
	var sz := mot_arena.size
	if sz.x <= 40.0 or sz.y <= 40.0:
		return

	var base_speed := float(current_trial_spec.get("speed", 180.0)) * clampf(sz.x / 1600.0, 0.85, 1.35)
	var curve_gain := float(current_trial_spec.get("curvature_gain", 1.35))
	var min_sep := _balls[0].sphere_radius * 2.18

	for b in _balls:
		# Smooth multi-harmonic unpredictable curvature + subtle speed modulation
		var harmonic := sin(_motion_elapsed * b.turn_freq + b.turn_phase) * 0.90 + cos(_motion_elapsed * b.turn_freq * 1.47 - b.turn_phase * 0.63) * 0.65
		var angular_drift := harmonic * curve_gain * 0.72 + _rng.randf_range(-0.42, 0.42) * curve_gain
		var mod_speed := base_speed * (1.0 + 0.10 * sin(_motion_elapsed * 1.35 + b.turn_phase))
		b.velocity = b.velocity.rotated(angular_drift * delta).normalized() * mod_speed
		var next_p := b.center_pos + b.velocity * delta
		var r := b.sphere_radius + 8.0
		if next_p.x < r:
			next_p.x = r
			b.velocity.x = absf(b.velocity.x)
			b.velocity = b.velocity.rotated(_rng.randf_range(-0.14, 0.14))
		elif next_p.x > sz.x - r:
			next_p.x = sz.x - r
			b.velocity.x = -absf(b.velocity.x)
			b.velocity = b.velocity.rotated(_rng.randf_range(-0.14, 0.14))
		if next_p.y < r:
			next_p.y = r
			b.velocity.y = absf(b.velocity.y)
			b.velocity = b.velocity.rotated(_rng.randf_range(-0.14, 0.14))
		elif next_p.y > sz.y - r:
			next_p.y = sz.y - r
			b.velocity.y = -absf(b.velocity.y)
			b.velocity = b.velocity.rotated(_rng.randf_range(-0.14, 0.14))
		b.set_center_pos(next_p)

	# Pairwise elastic deflection to keep objects distinguishable during crossings
	for i in range(_balls.size()):
		for j in range(i + 1, _balls.size()):
			var bi := _balls[i]
			var bj := _balls[j]
			var diff := bj.center_pos - bi.center_pos
			var dist := diff.length()
			if dist > 0.001 and dist < min_sep:
				var n := diff / dist
				var push := (min_sep - dist) * 0.5
				bi.set_center_pos(bi.center_pos - n * push)
				bj.set_center_pos(bj.center_pos + n * push)
				bi.velocity = bi.velocity.bounce(n).normalized() * base_speed
				bj.velocity = bj.velocity.bounce(-n).normalized() * base_speed


func _on_motion_timeout() -> void:
	current_stage = TrialStage.RECALL
	_selected_indices.clear()
	for b in _balls:
		b.disabled = false
		b.set_visual_state(OrivaMotBall.BallVisualState.NEUTRAL)

	if confirm_btn:
		confirm_btn.visible = true
		confirm_btn.disabled = false
	_update_recall_prompt()
	_recall_start_msec = Time.get_ticks_msec()
	_response_timer.start(float(current_trial_spec["response_window"]))


func _on_ball_pressed(ball: OrivaMotBall) -> void:
	if current_stage != TrialStage.RECALL or _is_paused:
		return
	var idx := ball.ball_index
	if idx in _selected_indices:
		_selected_indices.erase(idx)
		ball.set_visual_state(OrivaMotBall.BallVisualState.NEUTRAL)
	else:
		_selected_indices.append(idx)
		ball.set_visual_state(OrivaMotBall.BallVisualState.SELECTED)
	_update_recall_prompt()


func _update_recall_prompt() -> void:
	if cue_prompt_label:
		var t_cnt := int(current_trial_spec["target_count"])
		cue_prompt_label.text = "IDENTIFY — Tap the %d tracked objects and press Confirm  (Selected: %d / %d)" % [
			t_cnt, _selected_indices.size(), t_cnt
		]


func _on_confirm_pressed() -> void:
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
	if confirm_btn:
		confirm_btn.visible = false

	var hits := 0
	var false_alarms := 0
	var omissions := 0
	var targets: Array = current_trial_spec["target_indices"]

	for b in _balls:
		b.disabled = true
		var in_sel := b.ball_index in _selected_indices
		if b.is_designated_target and in_sel:
			hits += 1
			b.set_visual_state(OrivaMotBall.BallVisualState.FEEDBACK_HIT)
		elif in_sel and not b.is_designated_target:
			false_alarms += 1
			b.set_visual_state(OrivaMotBall.BallVisualState.FEEDBACK_FALSE_ALARM)
		elif b.is_designated_target and not in_sel:
			omissions += 1
			b.set_visual_state(OrivaMotBall.BallVisualState.FEEDBACK_MISSED)
		else:
			b.set_visual_state(OrivaMotBall.BallVisualState.NEUTRAL)

	var target_cnt := targets.size()
	if current_phase == Phase.PRACTICE:
		_practice_completed += 1
		_practice_log.append({
			"trial": _practice_completed,
			"correct_count": hits,
			"incorrect_count": false_alarms,
			"omitted_count": omissions,
			"timed_out": timed_out,
			"rt_ms": rt_ms
		})
		if feedback_label:
			feedback_label.text = "Practice Tracked %d / %d!  (%d extra)" % [hits, target_cnt, false_alarms]
		_feedback_timer.start(FEEDBACK_HOLD_PRACTICE)
	else:
		_formal_completed_count += 1
		var lvl_used := current_level
		peak_level_reached = maxi(peak_level_reached, lvl_used)
		var entry := {
			"level": lvl_used,
			"trial": _formal_completed_count,
			"total_objects": int(current_trial_spec["total_objects"]),
			"total_targets": target_cnt,
			"correct_tracked": hits,
			"incorrect_selected": false_alarms,
			"omitted_targets": omissions,
			"timed_out": timed_out,
			"response_time_ms": rt_ms
		}
		_formal_log.append(entry)
		_adapt_window_log.append(entry)

		var adapt_note := ""
		if _adapt_window_log.size() >= ADAPT_WINDOW_SIZE:
			var win_targets := 0
			var win_hits := 0
			var win_fa := 0
			for w_item in _adapt_window_log:
				win_targets += int(w_item["total_targets"])
				win_hits += int(w_item["correct_tracked"])
				win_fa += int(w_item["incorrect_selected"])
			var win_acc := (float(win_hits) / float(win_targets)) if win_targets > 0 else 0.0
			_adapt_window_log.clear()
			if win_acc >= ADAPT_UP_ACCURACY and win_fa <= 1:
				if current_level < MultipleObjectTrackingConfig.MAX_LEVEL:
					current_level += 1
					peak_level_reached = maxi(peak_level_reached, current_level)
					var next_d := MultipleObjectTrackingConfig.get_level_data(current_level)
					adapt_note = "  •  Level Up → L%d (%d Obj / %d Targets)" % [current_level, int(next_d["total_objects"]), int(next_d["target_count"])]
				else:
					adapt_note = "  •  Peak L%d Maintained" % current_level
			elif win_acc < ADAPT_DOWN_ACCURACY or win_fa >= 3:
				if current_level > MultipleObjectTrackingConfig.MIN_LEVEL:
					current_level -= 1
					adapt_note = "  •  Adaptive Adjust → L%d" % current_level
				else:
					adapt_note = "  •  Baseline L1 Stabilized"

		if feedback_label:
			feedback_label.text = "Tracked %d / %d  •  %d Extra  (%d ms)%s" % [hits, target_cnt, false_alarms, int(roundf(rt_ms)), adapt_note]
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
		current_trial_idx += 1
		if _formal_completed_count < _formal_total_trials_planned:
			_start_iti_for_next_trial()
		else:
			_finish_formal_assessment()


func _enter_practice_transition() -> void:
	current_phase = Phase.PRACTICE_TRANSITION
	current_stage = TrialStage.IDLE
	_stop_trial_timers()
	_clear_balls()
	if confirm_btn:
		confirm_btn.visible = false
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


func _finish_current_level() -> void:
	_stop_trial_timers()
	_clear_balls()
	current_stage = TrialStage.IDLE

	var lvl_trials: Array[Dictionary] = []
	for t in _formal_log:
		if int(t["level"]) == current_level:
			lvl_trials.append(t)

	var total_t := 0
	var hits := 0
	var fa := 0
	var rt_sum := 0.0
	for t in lvl_trials:
		total_t += int(t["total_targets"])
		hits += int(t["correct_tracked"])
		fa += int(t["incorrect_selected"])
		rt_sum += float(t["response_time_ms"])

	var acc := (float(hits) / float(total_t) * 100.0) if total_t > 0 else 0.0
	var avg_rt := (rt_sum / float(lvl_trials.size())) if not lvl_trials.is_empty() else 0.0

	level_summaries[current_level] = {
		"level": current_level,
		"name": str(MultipleObjectTrackingConfig.get_level_data(current_level)["name"]),
		"trials": lvl_trials.size(),
		"total_targets": total_t,
		"correct_tracked": hits,
		"incorrect_selected": fa,
		"accuracy_pct": acc,
		"avg_rt_ms": avg_rt
	}

	if current_level < 3:
		current_phase = Phase.LEVEL_MODAL
		var next_lvl := current_level + 1
		var next_data := MultipleObjectTrackingConfig.get_level_data(next_lvl)
		if level_modal_title:
			level_modal_title.text = "LEVEL %d COMPLETED" % current_level
		if level_modal_stats:
			level_modal_stats.text = "Tracking Accuracy: %.1f%% (%d/%d targets)  •  Avg RT: %d ms\nNext: Level %d (%d Objects, %d Targets, %d px/s)" % [
				acc, hits, total_t, int(roundf(avg_rt)),
				next_lvl, int(next_data["total_objects"]), int(next_data["target_count"]), int(next_data["speed_pixels_sec"])
			]
		if level_modal_btn:
			level_modal_btn.text = "PROCEED TO LEVEL %d" % next_lvl
			level_modal_btn.grab_focus()
		if level_modal:
			level_modal.visible = true
	else:
		_finish_formal_assessment()


func _on_proceed_next_level_pressed() -> void:
	if current_phase != Phase.LEVEL_MODAL:
		return
	if level_modal:
		level_modal.visible = false
	current_level += 1
	current_trial_idx = 0
	current_phase = Phase.FORMAL_TEST
	_start_iti_for_next_trial()


func _finish_formal_assessment() -> void:
	current_phase = Phase.COMPLETED
	_stop_trial_timers()
	_clear_balls()

	level_summaries.clear()
	var total_trials := _formal_log.size()
	var total_targets := 0
	var total_hits := 0
	var total_fa := 0
	var total_om := 0
	var total_rt := 0.0
	for t in _formal_log:
		total_targets += int(t["total_targets"])
		total_hits += int(t["correct_tracked"])
		total_fa += int(t["incorrect_selected"])
		total_om += int(t["omitted_targets"])
		total_rt += float(t["response_time_ms"])
		var t_lvl := int(t["level"])
		if not level_summaries.has(t_lvl):
			var l_data := MultipleObjectTrackingConfig.get_level_data(t_lvl)
			level_summaries[t_lvl] = {
				"level": t_lvl,
				"name": str(l_data["name"]),
				"trials": 0,
				"total_targets": 0,
				"correct_tracked": 0,
				"incorrect_selected": 0,
				"accuracy_pct": 0.0,
				"avg_rt_ms": 0.0,
				"_rt_sum": 0.0
			}
		var ls: Dictionary = level_summaries[t_lvl]
		ls["trials"] = int(ls["trials"]) + 1
		ls["total_targets"] = int(ls["total_targets"]) + int(t["total_targets"])
		ls["correct_tracked"] = int(ls["correct_tracked"]) + int(t["correct_tracked"])
		ls["incorrect_selected"] = int(ls["incorrect_selected"]) + int(t["incorrect_selected"])
		ls["_rt_sum"] = float(ls["_rt_sum"]) + float(t["response_time_ms"])

	for lvl_key in level_summaries.keys():
		var ls: Dictionary = level_summaries[lvl_key]
		var lt := int(ls["total_targets"])
		var lh := int(ls["correct_tracked"])
		var n := int(ls["trials"])
		ls["accuracy_pct"] = (float(lh) / float(lt) * 100.0) if lt > 0 else 0.0
		ls["avg_rt_ms"] = (float(ls["_rt_sum"]) / float(n)) if n > 0 else 0.0
		ls.erase("_rt_sum")

	var acc_pct := (float(total_hits) / float(total_targets) * 100.0) if total_targets > 0 else 0.0
	var avg_rt := (total_rt / float(total_trials)) if total_trials > 0 else 0.0

	var summary := {
		"module_id": 6,
		"module_name": "MULTIPLE OBJECT TRACKING",
		"session_id": AuthManager.get_current_session_id(),
		"timestamp": Time.get_datetime_string_from_system(),
		"status": "completed",
		"difficulty_level_reached": peak_level_reached,
		"final_level": current_level,
		"max_possible_level": MultipleObjectTrackingConfig.MAX_LEVEL,
		"total_trials": total_trials,
		"total_target_items": total_targets,
		"correct_tracked": total_hits,
		"incorrect_selected": total_fa,
		"omitted_targets": total_om,
		"accuracy_percentage": acc_pct,
		"average_response_time_ms": avg_rt,
		"formal_duration_sec": _formal_duration_sec,
		"practice_trials_excluded": PRACTICE_TRIAL_COUNT,
		"level_summaries": level_summaries.duplicate(true),
		"trial_log": _formal_log.duplicate(true)
	}

	AssessmentManager.record_module_result(6, summary)
	SceneManager.goto_module_6_results()


func _clear_balls() -> void:
	for b in _balls:
		if is_instance_valid(b):
			b.queue_free()
	_balls.clear()


func _update_hud() -> void:
	if phase_badge_lbl:
		if current_phase == Phase.PRACTICE or current_phase == Phase.PRACTICE_TRANSITION:
			phase_badge_lbl.text = "PRACTICE"
		else:
			phase_badge_lbl.text = "FORMAL TEST"

	if current_phase == Phase.PRACTICE:
		if trial_counter_label:
			trial_counter_label.text = "Practice Trial %d of %d" % [mini(_practice_completed + 1, PRACTICE_TRIAL_COUNT), PRACTICE_TRIAL_COUNT]
		if mot_info_label:
			mot_info_label.text = "%d Objects  •  %d Target(s)  •  Unscored" % [
				int(current_trial_spec.get("total_objects", 4)),
				int(current_trial_spec.get("target_count", 1))
			]
		if progress_bar:
			progress_bar.max_value = PRACTICE_TRIAL_COUNT
			progress_bar.value = _practice_completed
	elif current_phase == Phase.FORMAL_TEST:
		var lvl_data := MultipleObjectTrackingConfig.get_level_data(current_level)
		if trial_counter_label:
			trial_counter_label.text = "Adaptive Level %d / %d (%s)  •  Trial %d of %d" % [
				current_level, MultipleObjectTrackingConfig.MAX_LEVEL, str(lvl_data["name"]).capitalize(),
				mini(_formal_completed_count + 1, _formal_total_trials_planned), _formal_total_trials_planned
			]
		if mot_info_label:
			mot_info_label.text = "%d Objects  •  Track %d  •  %d px/s" % [
				int(lvl_data["total_objects"]), int(lvl_data["target_count"]), int(lvl_data["speed_pixels_sec"])
			]
		if progress_bar:
			progress_bar.max_value = float(_formal_total_trials_planned)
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
	for t in [_iti_timer, _highlight_timer, _motion_timer, _response_timer, _feedback_timer, _transition_timer]:
		if t:
			t.stop()


func _on_pause_pressed() -> void:
	if current_phase == Phase.COMPLETED or current_phase == Phase.LEVEL_MODAL:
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
	if _is_paused or current_phase == Phase.COMPLETED or current_phase == Phase.LEVEL_MODAL:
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
		TrialStage.HIGHLIGHT:
			_highlight_timer.start(0.8)
		TrialStage.MOTION:
			var rem := maxf(0.5, float(current_trial_spec.get("tracking_duration", 4.0)) - _motion_elapsed)
			_motion_timer.start(rem)
		TrialStage.RECALL:
			_response_timer.start(float(current_trial_spec.get("response_window", 10.0)))
		TrialStage.FEEDBACK:
			_feedback_timer.start(0.25)
		_:
			_start_iti_for_next_trial()
