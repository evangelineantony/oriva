# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_06/gameplay.gd
# Description: Gameplay Controller for Module 06: Multiple Object Tracking
# Standard: ORYVA Global Gameplay Design Standard (Pure Black #000000, Geometric Neon Matrix)
# ==============================================================================
extends Control

# State Machine
enum GameState {
	INITIALIZING,
	FIXATION_ITI,
	TARGET_HIGHLIGHT,
	REVERT_BEFORE_MOTION,
	DYNAMIC_TRACKING,
	SELECTION_ACTIVE,
	TRIAL_RESOLVED,
	LEVEL_COMPLETED,
	MODULE_COMPLETED,
	SESSION_EXPIRED
}

# Object Data Representation
class MOTObjectItem:
	var id: int
	var node: Control
	var button: Button
	var is_target: bool = false
	var position: Vector2 = Vector2.ZERO
	var velocity: Vector2 = Vector2.ZERO
	var wander_angle: float = 0.0
	var is_selected: bool = false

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
@onready var objects_container: Control = %ObjectsContainer
@onready var confirm_container: Control = %ConfirmContainer
@onready var confirm_btn: Button = %ConfirmBtn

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

var tracked_objects: Array[MOTObjectItem] = []
var selected_object_indices: Array[int] = []

# Cumulative Data Collection
var all_trials_raw: Array[Dictionary] = []
var level_summaries: Dictionary = {}

# RNG for trajectory wander & placement
var rng: RandomNumberGenerator

# Timers
var _iti_timer: Timer
var _highlight_timer: Timer
var _pre_motion_timer: Timer
var _tracking_timer: Timer
var _response_window_timer: Timer


func _ready() -> void:
	rng = RandomNumberGenerator.new()
	rng.randomize()

	_setup_timers()
	_update_timer_display()
	_connect_signals()

	# Set module index to Module 6 (0-indexed: 5)
	AssessmentManager.set_current_module(5)
	if not AssessmentManager.is_timer_active():
		AssessmentManager.start_assessment_timer()

	_start_level(1)


func _setup_timers() -> void:
	_iti_timer = Timer.new()
	_iti_timer.one_shot = true
	_iti_timer.timeout.connect(_on_iti_timeout)
	add_child(_iti_timer)

	_highlight_timer = Timer.new()
	_highlight_timer.one_shot = true
	_highlight_timer.timeout.connect(_on_highlight_timeout)
	add_child(_highlight_timer)

	_pre_motion_timer = Timer.new()
	_pre_motion_timer.one_shot = true
	_pre_motion_timer.timeout.connect(_on_pre_motion_timeout)
	add_child(_pre_motion_timer)

	_tracking_timer = Timer.new()
	_tracking_timer.one_shot = true
	_tracking_timer.timeout.connect(_on_tracking_timeout)
	add_child(_tracking_timer)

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
	if confirm_btn:
		confirm_btn.pressed.connect(_on_confirm_pressed)
	if level_modal_btn:
		level_modal_btn.pressed.connect(_on_proceed_next_level_pressed)
	if module_continue_btn:
		module_continue_btn.pressed.connect(_on_continue_to_module_7_pressed)


func _on_assessment_timer_tick(_remaining_seconds: float) -> void:
	_update_timer_display()


func _on_assessment_timer_expired() -> void:
	current_state = GameState.SESSION_EXPIRED
	_iti_timer.stop()
	_highlight_timer.stop()
	_pre_motion_timer.stop()
	_tracking_timer.stop()
	_response_window_timer.stop()
	_lock_all_inputs()
	if cue_label:
		cue_label.text = "Session time expired."
	SceneManager.goto_welcome()


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


# ==============================================================================
# PHYSICS & DYNAMIC OBJECT SIMULATION
# ==============================================================================

func _process(delta: float) -> void:
	if current_state != GameState.DYNAMIC_TRACKING:
		return

	var speed: float = float(current_trial_spec.get("speed", 200.0))
	var radius: float = MultipleObjectTrackingConfig.OBJECT_RADIUS
	var arena_sz: Vector2 = arena_area.size if arena_area and arena_area.size.x > 0.0 else Vector2(1920.0, 968.0)
	var min_x: float = MultipleObjectTrackingConfig.ARENA_X_MIN + radius
	var max_x: float = min(MultipleObjectTrackingConfig.ARENA_X_MAX, arena_sz.x - MultipleObjectTrackingConfig.ARENA_X_MIN) - radius
	var min_y: float = MultipleObjectTrackingConfig.ARENA_Y_MIN + radius
	var max_y: float = min(MultipleObjectTrackingConfig.ARENA_Y_MAX, arena_sz.y - 95.0) - radius

	for i in range(tracked_objects.size()):
		var obj := tracked_objects[i]

		# Gentle trajectory wander steering
		obj.wander_angle += rng.randf_range(-2.4, 2.4) * delta
		var steer := Vector2(cos(obj.wander_angle), sin(obj.wander_angle)) * 0.40
		obj.velocity = (obj.velocity.normalized() + steer).normalized() * speed
		obj.position += obj.velocity * delta

		# Arena boundary deflection
		if obj.position.x <= min_x:
			obj.position.x = min_x
			obj.velocity.x = abs(obj.velocity.x)
		elif obj.position.x >= max_x:
			obj.position.x = max_x
			obj.velocity.x = -abs(obj.velocity.x)

		if obj.position.y <= min_y:
			obj.position.y = min_y
			obj.velocity.y = abs(obj.velocity.y)
		elif obj.position.y >= max_y:
			obj.position.y = max_y
			obj.velocity.y = -abs(obj.velocity.y)

		# Soft elastic deflection between objects
		for j in range(i + 1, tracked_objects.size()):
			var other := tracked_objects[j]
			var dist_sq := obj.position.distance_squared_to(other.position)
			var min_dist := radius * 2.0
			if dist_sq < min_dist * min_dist and dist_sq > 0.001:
				var dist := sqrt(dist_sq)
				var normal := (obj.position - other.position) / dist
				var overlap := min_dist - dist

				obj.position += normal * (overlap * 0.5)
				other.position -= normal * (overlap * 0.5)

				var v1_proj := obj.velocity.dot(normal)
				var v2_proj := other.velocity.dot(normal)
				if v1_proj < 0.0:
					obj.velocity += normal * (-2.0 * v1_proj)
				if v2_proj > 0.0:
					other.velocity -= normal * (2.0 * v2_proj)

				obj.velocity = obj.velocity.normalized() * speed
				other.velocity = other.velocity.normalized() * speed

		# Update visual position
		if is_instance_valid(obj.node):
			obj.node.position = obj.position - Vector2(radius, radius)


# ==============================================================================
# LEVEL & TRIAL MANAGEMENT
# ==============================================================================

func _start_level(level_idx: int) -> void:
	current_level = level_idx
	current_trial_index = 0

	var lvl_data := MultipleObjectTrackingConfig.get_level_data(current_level)
	if level_label:
		level_label.text = "LEVEL %d OF 3  •  %s" % [current_level, lvl_data["name"]]

	if level_modal:
		level_modal.visible = false
	if module_modal:
		module_modal.visible = false

	_start_next_trial_sequence()


func _start_next_trial_sequence() -> void:
	var lvl_data := MultipleObjectTrackingConfig.get_level_data(current_level)
	if current_trial_index >= lvl_data["trials_count"]:
		_finish_current_level()
		return

	current_trial_spec = MultipleObjectTrackingConfig.get_trial_spec(
		current_level,
		current_trial_index,
		rng
	)

	if trials_label:
		trials_label.text = "TRIAL %d OF %d" % [
			current_trial_spec["trial_number"],
			current_trial_spec["total_trials"]
		]

	_clear_objects()
	_show_confirm_button(false)
	_start_fixation_iti()


func _start_fixation_iti() -> void:
	current_state = GameState.FIXATION_ITI
	_show_fixation(true)
	if cue_label:
		cue_label.text = "Focus on the center reticle..."

	_iti_timer.start(current_trial_spec["inter_trial_interval"])


func _on_iti_timeout() -> void:
	if current_state != GameState.FIXATION_ITI or current_state == GameState.SESSION_EXPIRED:
		return

	_show_fixation(false)
	_start_target_highlight_phase()


func _show_fixation(visible_flag: bool) -> void:
	if fixation_marker:
		fixation_marker.visible = visible_flag


func _start_target_highlight_phase() -> void:
	current_state = GameState.TARGET_HIGHLIGHT
	has_submitted_this_trial = false
	selected_object_indices.clear()

	_spawn_objects()

	# Highlight designated target objects
	var target_indices: Array = current_trial_spec["target_indices"]
	for idx in target_indices:
		if idx >= 0 and idx < tracked_objects.size():
			_set_object_visual_state(tracked_objects[idx], "highlight")

	if cue_label:
		cue_label.text = "Remember the highlighted target objects..."

	_highlight_timer.start(current_trial_spec["highlight_duration"])


func _on_highlight_timeout() -> void:
	if current_state != GameState.TARGET_HIGHLIGHT or current_state == GameState.SESSION_EXPIRED:
		return

	# Transition to brief identical state before motion starts
	current_state = GameState.REVERT_BEFORE_MOTION

	# Revert ALL objects to identical appearance
	for obj in tracked_objects:
		_set_object_visual_state(obj, "neutral")

	if cue_label:
		cue_label.text = "All objects now identical. Prepare to track..."

	_pre_motion_timer.start(0.40)


func _on_pre_motion_timeout() -> void:
	if current_state != GameState.REVERT_BEFORE_MOTION or current_state == GameState.SESSION_EXPIRED:
		return

	# Transition to Dynamic Motion Phase
	current_state = GameState.DYNAMIC_TRACKING

	if cue_label:
		cue_label.text = "Track the designated targets as they move..."

	_tracking_timer.start(current_trial_spec["tracking_duration"])


func _on_tracking_timeout() -> void:
	if current_state != GameState.DYNAMIC_TRACKING or current_state == GameState.SESSION_EXPIRED:
		return

	# Stop movement and transition to Selection Phase
	current_state = GameState.SELECTION_ACTIVE
	recall_start_ticks_msec = Time.get_ticks_msec()

	# Enable touch/mouse selection on all objects
	for obj in tracked_objects:
		if is_instance_valid(obj.button):
			obj.button.mouse_filter = Control.MOUSE_FILTER_STOP

	_show_confirm_button(true)

	if cue_label:
		cue_label.text = "Movement stopped. Tap the tracked objects, then press CONFIRM."

	_response_window_timer.start(current_trial_spec["response_window"])


# ==============================================================================
# OBJECT CREATION & STYLING
# ==============================================================================

func _spawn_objects() -> void:
	_clear_objects()

	var positions: Array = current_trial_spec["initial_positions"]
	var velocities: Array = current_trial_spec["initial_velocities"]
	var target_indices: Array = current_trial_spec["target_indices"]
	var total_objs: int = current_trial_spec["total_objects"]
	var radius: float = MultipleObjectTrackingConfig.OBJECT_RADIUS
	var diameter: float = radius * 2.0

	for i in range(total_objs):
		var item := MOTObjectItem.new()
		item.id = i
		item.is_target = target_indices.has(i)
		item.position = positions[i]
		item.velocity = velocities[i]
		item.wander_angle = rng.randf_range(0.0, TAU)

		# Root Control node for positioning
		var obj_root := Control.new()
		obj_root.name = "MOTObject_%d" % i
		obj_root.custom_minimum_size = Vector2(diameter, diameter)
		obj_root.size = Vector2(diameter, diameter)
		obj_root.position = item.position - Vector2(radius, radius)
		obj_root.mouse_filter = Control.MOUSE_FILTER_IGNORE

		# Interactive circular button
		var btn := Button.new()
		btn.name = "Btn"
		btn.custom_minimum_size = Vector2(diameter, diameter)
		btn.size = Vector2(diameter, diameter)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_filter = Control.MOUSE_FILTER_IGNORE # Locked during motion/presentation

		btn.pressed.connect(_on_object_pressed.bind(i))

		obj_root.add_child(btn)
		objects_container.add_child(obj_root)

		item.node = obj_root
		item.button = btn
		_set_object_visual_state(item, "neutral")

		tracked_objects.append(item)


func _set_object_visual_state(item: MOTObjectItem, state_name: String) -> void:
	if not is_instance_valid(item.button):
		return

	var radius: float = MultipleObjectTrackingConfig.OBJECT_RADIUS
	var style := StyleBoxFlat.new()
	style.corner_radius_top_left = int(radius)
	style.corner_radius_top_right = int(radius)
	style.corner_radius_bottom_right = int(radius)
	style.corner_radius_bottom_left = int(radius)
	style.shadow_size = 0 # STRICT NO GLOW / ZERO SHADOW

	match state_name:
		"highlight":
			style.bg_color = Color(0.02, 0.14, 0.22, 1.0)
			style.border_width_left = 4
			style.border_width_top = 4
			style.border_width_right = 4
			style.border_width_bottom = 4
			style.border_color = MultipleObjectTrackingConfig.COLOR_HIGHLIGHT
			item.button.text = "●"
			item.button.add_theme_color_override("font_color", MultipleObjectTrackingConfig.COLOR_HIGHLIGHT)
			item.button.add_theme_font_size_override("font_size", 24)

		"neutral":
			style.bg_color = MultipleObjectTrackingConfig.COLOR_NEUTRAL_FILL
			style.border_width_left = 3
			style.border_width_top = 3
			style.border_width_right = 3
			style.border_width_bottom = 3
			style.border_color = MultipleObjectTrackingConfig.COLOR_NEUTRAL_BORDER
			item.button.text = "●"
			item.button.add_theme_color_override("font_color", MultipleObjectTrackingConfig.COLOR_NEUTRAL_CORE)
			item.button.add_theme_font_size_override("font_size", 20)

		"selected":
			style.bg_color = Color(0.04, 0.20, 0.12, 1.0)
			style.border_width_left = 4
			style.border_width_top = 4
			style.border_width_right = 4
			style.border_width_bottom = 4
			style.border_color = MultipleObjectTrackingConfig.COLOR_SELECTED
			item.button.text = "✓"
			item.button.add_theme_color_override("font_color", MultipleObjectTrackingConfig.COLOR_SELECTED)
			item.button.add_theme_font_size_override("font_size", 22)

		"feedback_correct":
			style.bg_color = MultipleObjectTrackingConfig.COLOR_SELECTED
			style.border_width_left = 4
			style.border_width_top = 4
			style.border_width_right = 4
			style.border_width_bottom = 4
			style.border_color = MultipleObjectTrackingConfig.COLOR_SELECTED
			item.button.text = "✓"
			item.button.add_theme_color_override("font_color", Color(0.02, 0.10, 0.05, 1.0))
			item.button.add_theme_font_size_override("font_size", 24)

		"feedback_incorrect":
			style.bg_color = MultipleObjectTrackingConfig.COLOR_ERROR
			style.border_width_left = 4
			style.border_width_top = 4
			style.border_width_right = 4
			style.border_width_bottom = 4
			style.border_color = MultipleObjectTrackingConfig.COLOR_ERROR
			item.button.text = "✕"
			item.button.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
			item.button.add_theme_font_size_override("font_size", 24)

		"feedback_missed":
			style.bg_color = Color(0.02, 0.08, 0.14, 1.0)
			style.border_width_left = 3
			style.border_width_top = 3
			style.border_width_right = 3
			style.border_width_bottom = 3
			style.border_color = MultipleObjectTrackingConfig.COLOR_MISSED
			item.button.text = "○"
			item.button.add_theme_color_override("font_color", MultipleObjectTrackingConfig.COLOR_HIGHLIGHT)
			item.button.add_theme_font_size_override("font_size", 26)

	item.button.add_theme_stylebox_override("normal", style)
	item.button.add_theme_stylebox_override("hover", style)
	item.button.add_theme_stylebox_override("pressed", style)
	item.button.add_theme_stylebox_override("disabled", style)


func _on_object_pressed(object_idx: int) -> void:
	if current_state != GameState.SELECTION_ACTIVE or has_submitted_this_trial:
		return

	if object_idx < 0 or object_idx >= tracked_objects.size():
		return

	var item := tracked_objects[object_idx]

	if selected_object_indices.has(object_idx):
		# Deselect
		selected_object_indices.erase(object_idx)
		item.is_selected = false
		_set_object_visual_state(item, "neutral")
	else:
		# Select
		selected_object_indices.append(object_idx)
		item.is_selected = true
		_set_object_visual_state(item, "selected")

	if cue_label:
		cue_label.text = "Selected: %d of %d target objects. Press CONFIRM when ready." % [
			selected_object_indices.size(),
			current_trial_spec["target_count"]
		]


func _show_confirm_button(show_flag: bool) -> void:
	if confirm_container:
		confirm_container.visible = show_flag
	if confirm_btn:
		confirm_btn.disabled = not show_flag


func _clear_objects() -> void:
	for obj in tracked_objects:
		if is_instance_valid(obj.node):
			obj.node.queue_free()
	tracked_objects.clear()
	selected_object_indices.clear()


func _lock_all_inputs() -> void:
	for obj in tracked_objects:
		if is_instance_valid(obj.button):
			obj.button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if confirm_btn:
		confirm_btn.disabled = true


# ==============================================================================
# SUBMISSION & PERFORMANCE EVALUATION
# ==============================================================================

func _on_confirm_pressed() -> void:
	if current_state != GameState.SELECTION_ACTIVE or has_submitted_this_trial:
		return

	has_submitted_this_trial = true
	_response_window_timer.stop()
	_lock_all_inputs()

	var rt_ms := Time.get_ticks_msec() - recall_start_ticks_msec
	_evaluate_trial_submission(rt_ms, false)


func _on_response_window_timeout() -> void:
	if current_state != GameState.SELECTION_ACTIVE or has_submitted_this_trial:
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

	# Evaluate selected objects
	for sel in selected_object_indices:
		if target_indices.has(sel):
			correct_count += 1
			if sel < tracked_objects.size():
				_set_object_visual_state(tracked_objects[sel], "feedback_correct")
		else:
			incorrect_count += 1
			if sel < tracked_objects.size():
				_set_object_visual_state(tracked_objects[sel], "feedback_incorrect")

	# Evaluate omitted targets
	for tgt in target_indices:
		if not selected_object_indices.has(tgt):
			omitted_count += 1
			if tgt < tracked_objects.size():
				_set_object_visual_state(tracked_objects[tgt], "feedback_missed")

	var total_target_items: int = current_trial_spec["target_count"]
	var accuracy_pct: float = (float(correct_count) / float(total_target_items) * 100.0) if total_target_items > 0 else 0.0

	var trial_record := {
		"session_id": AuthManager.get_current_session_id(),
		"module_id": 6,
		"level": current_level,
		"trial_index": current_trial_index,
		"trial_number": current_trial_index + 1,
		"total_objects": current_trial_spec["total_objects"],
		"target_count": total_target_items,
		"tracking_duration_s": current_trial_spec["tracking_duration"],
		"target_indices": target_indices.duplicate(),
		"selected_indices": selected_object_indices.duplicate(),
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
			cue_label.text = "Selection window expired."
		else:
			cue_label.text = "Identified: %d/%d targets (%d error, %d missed)." % [
				correct_count, total_target_items, incorrect_count, omitted_count
			]

	# Feedback display before next trial
	get_tree().create_timer(1.20).timeout.connect(_proceed_after_trial)


func _proceed_after_trial() -> void:
	_clear_objects()
	_show_confirm_button(false)
	current_trial_index += 1
	_start_next_trial_sequence()


# ==============================================================================
# LEVEL & MODULE COMPLETION
# ==============================================================================

func _finish_current_level() -> void:
	current_state = GameState.LEVEL_COMPLETED
	_clear_objects()
	_show_confirm_button(false)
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
		total_targets += t["target_count"]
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

	if current_level >= 3:
		_finish_full_module()
	else:
		_show_level_complete_modal(level_summaries[current_level])


func _show_level_complete_modal(summary: Dictionary) -> void:
	if level_modal_title:
		level_modal_title.text = "LEVEL %d COMPLETED" % current_level

	if level_modal_stats:
		var txt := "Tracking Accuracy: %.1f%%  •  Average Reaction Time: %d ms\n" % [
			summary["accuracy_pct"],
			int(summary["avg_rt_ms"])
		]
		txt += "Targets Tracked: %d of %d  |  Errors: %d  |  Missed: %d\n" % [
			summary["correct"],
			summary["total_targets"],
			summary["incorrect"],
			summary["omitted"]
		]
		var next_lvl_data := MultipleObjectTrackingConfig.get_level_data(current_level + 1)
		txt += "\nNext Level: %s (%s)" % [next_lvl_data["name"], next_lvl_data["description"]]
		level_modal_stats.text = txt

	if level_modal_btn:
		level_modal_btn.text = "PROCEED TO LEVEL %d" % (current_level + 1)

	if level_modal:
		level_modal.visible = true


func _on_proceed_next_level_pressed() -> void:
	if current_level < 3:
		_start_level(current_level + 1)


func _finish_full_module() -> void:
	current_state = GameState.MODULE_COMPLETED
	var full_summary: Dictionary = _calculate_full_module_metrics()

	# Save results to central AssessmentManager
	AssessmentManager.record_module_result(6, full_summary)

	_show_module_complete_modal(full_summary)


func _calculate_full_module_metrics() -> Dictionary:
	var total_trials: int = all_trials_raw.size()
	var total_target_items: int = 0
	var total_correct_recalled: int = 0
	var total_incorrect_recalled: int = 0
	var total_omitted_items: int = 0
	var total_rt: float = 0.0

	for t in all_trials_raw:
		total_target_items += t["target_count"]
		total_correct_recalled += t["correct_count"]
		total_incorrect_recalled += t["incorrect_count"]
		total_omitted_items += t["omitted_count"]
		total_rt += t["response_time_ms"]

	var accuracy_pct: float = (float(total_correct_recalled) / float(total_target_items) * 100.0) if total_target_items > 0 else 0.0
	var avg_rt: float = (total_rt / float(total_trials)) if total_trials > 0 else 0.0

	return {
		"module_id": 6,
		"module_name": "MULTIPLE OBJECT TRACKING",
		"session_id": AuthManager.get_current_session_id(),
		"timestamp": Time.get_datetime_string_from_system(),
		"status": "completed",
		"total_trials": total_trials,
		"total_target_items": total_target_items,
		"correct_identified": total_correct_recalled,
		"incorrect_selected": total_incorrect_recalled,
		"missed_targets": total_omitted_items,
		"accuracy_percentage": accuracy_pct,
		"average_response_time_ms": avg_rt,
		"level_summaries": level_summaries.duplicate(),
		"trial_log": all_trials_raw.duplicate()
	}


func _show_module_complete_modal(summary: Dictionary) -> void:
	if level_modal:
		level_modal.visible = false

	if module_modal_summary:
		var txt := "Overall Tracking Accuracy: %.1f%%  •  Average Reaction Time: %d ms\n\n" % [
			summary["accuracy_percentage"],
			int(summary["average_response_time_ms"])
		]
		txt += "Targets Tracked: %d of %d  |  Errors: %d  |  Missed: %d\n" % [
			summary["correct_identified"],
			summary["total_target_items"],
			summary["incorrect_selected"],
			summary["missed_targets"]
		]
		txt += "\nAll 3 levels completed successfully. Results saved to participant session."
		module_modal_summary.text = txt

	if module_modal:
		module_modal.visible = true


func _on_continue_to_module_7_pressed() -> void:
	SceneManager.goto_module_7()


func _on_exit_requested() -> void:
	_iti_timer.stop()
	_highlight_timer.stop()
	_pre_motion_timer.stop()
	_tracking_timer.stop()
	_response_window_timer.stop()
	_clear_objects()
	SceneManager.goto_module_6_instruction()

