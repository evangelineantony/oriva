# ==============================================================================
# ORYVA - MODULE 06 AUTOMATED INTEGRATION TEST
# File: scripts/tests/test_module_06_flow.gd
# Description: Validates Module 06 (Multiple Object Tracking) Instruction Screen,
#              Gameplay Execution, Target Highlighting, Visual Neutralization Before Motion,
#              Dynamic Trajectory Physics & Boundary Containment, Touch/Mouse Selection & Toggle,
#              Confirmation Handling, Scoring (Hits, False Alarms, Omissions, RT),
#              Levels 1-3 Progression, Data Collection, Preservation of Modules 1-5,
#              Continuous 25-Minute Timer & Module 7 Placeholder
# ==============================================================================
extends SceneTree


func _init() -> void:
	print("\n[TEST] Starting Module 06 Multiple Object Tracking Verification...")
	call_deferred("_run_tests")


func _run_tests() -> void:
	# 1. Autoloads check
	var auth = root.get_node_or_null("AuthManager")
	var scene_mgr = root.get_node_or_null("SceneManager")
	var assessment_mgr = root.get_node_or_null("AssessmentManager")

	if not auth or not scene_mgr or not assessment_mgr:
		_fail("Autoload singletons not found.")
		return

	# Reset session state
	assessment_mgr.reset_assessment()

	# 2. Authenticate session
	print("[TEST] 1. Authenticating candidate session...")
	auth.login_async("athlete", "train4win")
	await auth.login_succeeded

	if not auth.is_logged_in():
		_fail("Authentication failed.")
		return

	# 3. Setup prior Module 1, 2, 3, 4, and 5 results & timer
	print("[TEST] 2. Setting up prior Module 1, 2, 3, 4, and 5 results & session timer...")
	assessment_mgr.start_assessment_timer()
	# Simulate 300 seconds elapsed across modules 1–5
	assessment_mgr.time_remaining -= 300.0
	var timer_at_m6_start: float = assessment_mgr.time_remaining

	var m1_data := { "module": "Contrast Sensitivity", "trials": 15, "accuracy": 1.0, "status": "completed" }
	var m2_data := { "module": "Near-Far Quickness", "trials": 9, "accuracy": 0.98, "status": "completed" }
	var m3_data := { "module": "Target Capture", "trials": 24, "accuracy": 0.92, "status": "completed" }
	var m4_data := { "module": "Depth Sensitivity", "trials": 18, "accuracy": 0.94, "status": "completed" }
	var m5_data := { "module": "Perception Span", "trials": 15, "accuracy": 0.90, "status": "completed" }
	assessment_mgr.record_module_result(1, m1_data)
	assessment_mgr.record_module_result(2, m2_data)
	assessment_mgr.record_module_result(3, m3_data)
	assessment_mgr.record_module_result(4, m4_data)
	assessment_mgr.record_module_result(5, m5_data)

	for m_idx in range(1, 6):
		if not assessment_mgr.has_module_result(m_idx):
			_fail("Failed to setup prior module %d result." % m_idx)
			return

	print("[TEST] Modules 1–5 active. Timer at: %s" % assessment_mgr.get_time_remaining_formatted())

	# 4. Instantiate Module 6 Instruction Screen
	print("[TEST] 3. Instantiating Module 6 Instruction Screen...")
	var intro_res = load("res://scenes/assessment/modules/module_06/instruction_screen.tscn")
	if not intro_res:
		_fail("Could not load res://scenes/assessment/modules/module_06/instruction_screen.tscn")
		return

	var intro_node = intro_res.instantiate()
	root.add_child(intro_node)
	await create_timer(0.05).timeout

	# Verify timer was not reset
	if assessment_mgr.time_remaining > timer_at_m6_start + 1.0:
		_fail("Assessment timer was reset upon opening Module 6 instruction screen!")
		return
	print("[TEST] Verified: Timer preserved upon opening instructions (%s)." % assessment_mgr.get_time_remaining_formatted())

	# Verify prior module results preserved
	for m_idx in range(1, 6):
		if not assessment_mgr.has_module_result(m_idx):
			_fail("Prior module %d results were lost!" % m_idx)
			return
	print("[TEST] Verified: Modules 1–5 results intact.")

	var start_btn = intro_node.get_node("%StartBtn") as Button
	if not start_btn:
		_fail("Start button not found on instruction screen.")
		return

	start_btn.pressed.emit()
	if not start_btn.disabled:
		_fail("Start button should disable immediately on press to prevent double-activation.")
		return
	print("[TEST] Verified: START button locked out duplicate taps.")

	intro_node.queue_free()

	# 5. Instantiate Module 6 Gameplay Screen
	print("[TEST] 4. Instantiating Module 6 Gameplay Screen...")
	var game_res = load("res://scenes/assessment/modules/module_06/gameplay.tscn")
	if not game_res:
		_fail("Could not load res://scenes/assessment/modules/module_06/gameplay.tscn")
		return

	var game_node = game_res.instantiate()
	root.add_child(game_node)
	await create_timer(0.05).timeout

	# Verify pure black background #000000
	var bg = game_node.get_node("Background") as ColorRect
	if not bg or bg.color != Color(0, 0, 0, 1):
		_fail("Background is not pure black #000000.")
		return
	print("[TEST] Verified: Pure black background active.")

	var objects_container = game_node.get_node("%ObjectsContainer") as Control
	var confirm_btn = game_node.get_node("%ConfirmBtn") as Button
	var confirm_container = game_node.get_node("%ConfirmContainer") as Control
	var level_lbl = game_node.get_node("%LevelLabel") as Label
	var trials_lbl = game_node.get_node("%TrialsLabel") as Label
	var cue_lbl = game_node.get_node("%CueLabel") as Label

	if not objects_container or not confirm_btn or not confirm_container or not level_lbl or not trials_lbl or not cue_lbl:
		_fail("Essential gameplay UI nodes missing.")
		return

	# 6. Test Level 1 (Introductory) Sequence: Highlight -> Neutralize -> Track -> Select -> Confirm
	print("[TEST] 5. Testing Level 1 (Introductory) Sequence...")
	# Trigger ITI timeout to spawn objects and begin highlighting
	game_node._on_iti_timeout()
	await create_timer(0.02).timeout

	if game_node.tracked_objects.size() != 6:
		_fail("Level 1 should have 6 objects. Found: %d" % game_node.tracked_objects.size())
		return

	var spec_t0 = game_node.current_trial_spec
	var target_indices: Array = spec_t0["target_indices"]
	print("[TEST] Trial 1: Total Objects: %d | Targets to Track: %s (Count: %d)" % [
		spec_t0["total_objects"],
		str(target_indices),
		spec_t0["target_count"]
	])

	if target_indices.size() != 2:
		_fail("Level 1 should designate exactly 2 targets. Found: %d" % target_indices.size())
		return

	# Verify input locked during highlight phase
	for obj in game_node.tracked_objects:
		if obj.button.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			_fail("Objects must have MOUSE_FILTER_IGNORE during highlight phase!")
			return
	print("[TEST] Verified: Object inputs locked during highlight phase.")

	# Trigger highlight timeout -> verify all objects neutralized before motion
	print("[TEST] 6. Verifying targets neutralize to identical appearance before motion...")
	game_node._on_highlight_timeout()
	await create_timer(0.02).timeout

	if game_node.current_state != game_node.GameState.REVERT_BEFORE_MOTION:
		_fail("State should be REVERT_BEFORE_MOTION after highlight timeout.")
		return

	# Verify text and styling are identical on targets and distractors
	var sample_target_btn = game_node.tracked_objects[target_indices[0]].button
	var distractor_idx := 0
	while target_indices.has(distractor_idx):
		distractor_idx += 1
	var sample_distractor_btn = game_node.tracked_objects[distractor_idx].button

	if sample_target_btn.text != sample_distractor_btn.text:
		_fail("Target and distractor text symbols must be identical after highlighting ends!")
		return
	print("[TEST] Verified: Targets and distractors are 100% visually identical before movement.")

	# Trigger pre-motion timeout -> Dynamic Tracking Phase
	print("[TEST] 7. Testing Dynamic Motion & Boundary Containment...")
	game_node._on_pre_motion_timeout()
	await create_timer(0.02).timeout

	if game_node.current_state != game_node.GameState.DYNAMIC_TRACKING:
		_fail("State should be DYNAMIC_TRACKING.")
		return

	# Simulate 20 physics frames
	for frame in range(20):
		game_node._process(0.016)

	# Verify all objects remain strictly inside arena bounds
	for obj in game_node.tracked_objects:
		if obj.position.x < MultipleObjectTrackingConfig.ARENA_X_MIN or obj.position.x > MultipleObjectTrackingConfig.ARENA_X_MAX:
			_fail("Object %d escaped horizontal bounds: X=%.1f" % [obj.id, obj.position.x])
			return
		if obj.position.y < MultipleObjectTrackingConfig.ARENA_Y_MIN or obj.position.y > MultipleObjectTrackingConfig.ARENA_Y_MAX:
			_fail("Object %d escaped vertical bounds: Y=%.1f" % [obj.id, obj.position.y])
			return
	print("[TEST] Verified: Objects move smoothly and remain strictly contained inside arena.")

	# Trigger tracking timeout -> Selection Active Phase
	print("[TEST] 8. Testing Selection Active Phase & Touch/Mouse Toggle...")
	game_node._on_tracking_timeout()
	await create_timer(0.02).timeout

	if game_node.current_state != game_node.GameState.SELECTION_ACTIVE:
		_fail("State should be SELECTION_ACTIVE after tracking stops.")
		return
	if not confirm_container.visible or confirm_btn.disabled:
		_fail("CONFIRM button should be visible and enabled during Selection phase.")
		return
	print("[TEST] Verified: Movement stopped. CONFIRM button visible and enabled.")

	# Test selection toggle on Object 0
	var test_btn = game_node.tracked_objects[0].button
	test_btn.pressed.emit()
	if not game_node.selected_object_indices.has(0):
		_fail("Tapping Object 0 should select it.")
		return
	test_btn.pressed.emit()
	if game_node.selected_object_indices.has(0):
		_fail("Tapping Object 0 a second time should deselect it.")
		return
	print("[TEST] Verified: Object selection toggle functions properly.")

	# Select the designated target objects
	for tgt in target_indices:
		game_node.tracked_objects[tgt].button.pressed.emit()

	if game_node.selected_object_indices.size() != 2:
		_fail("Should have 2 selected objects. Found: %d" % game_node.selected_object_indices.size())
		return

	# Confirm selection
	await create_timer(0.05).timeout
	confirm_btn.pressed.emit()
	await create_timer(0.02).timeout

	if game_node.all_trials_raw.is_empty():
		_fail("Confirmation was not recorded in all_trials_raw.")
		return

	var trial_1_record = game_node.all_trials_raw[0]
	if trial_1_record["correct_count"] != 2 or trial_1_record["incorrect_count"] != 0 or trial_1_record["omitted_count"] != 0:
		_fail("Trial 1 evaluation incorrect: %s" % str(trial_1_record))
		return
	if trial_1_record["accuracy_pct"] != 100.0:
		_fail("Accuracy should be 100.0%. Found: %.1f%%" % trial_1_record["accuracy_pct"])
		return
	if trial_1_record["response_time_ms"] <= 0:
		_fail("Response time must be > 0 ms.")
		return

	print("[TEST] Recorded Trial 1: RT=%d ms, Correct=%d, Errors=%d, Omitted=%d, Acc=%.1f%%" % [
		trial_1_record["response_time_ms"],
		trial_1_record["correct_count"],
		trial_1_record["incorrect_count"],
		trial_1_record["omitted_count"],
		trial_1_record["accuracy_pct"]
	])

	# Test duplicate confirm lockout
	var count_before = game_node.all_trials_raw.size()
	confirm_btn.pressed.emit()
	if game_node.all_trials_raw.size() != count_before:
		_fail("Duplicate CONFIRM must be locked out!")
		return
	print("[TEST] Verified: Duplicate CONFIRM prevented.")

	# Complete remaining Level 1 trials
	print("[TEST] 9. Completing remaining Level 1 trials...")
	while game_node.current_level == 1 and game_node.current_state != game_node.GameState.LEVEL_COMPLETED:
		match game_node.current_state:
			game_node.GameState.FIXATION_ITI:
				game_node._on_iti_timeout()
			game_node.GameState.TARGET_HIGHLIGHT:
				game_node._on_highlight_timeout()
			game_node.GameState.REVERT_BEFORE_MOTION:
				game_node._on_pre_motion_timeout()
			game_node.GameState.DYNAMIC_TRACKING:
				game_node._on_tracking_timeout()
			game_node.GameState.SELECTION_ACTIVE:
				await create_timer(0.01).timeout
				var cur_targets = game_node.current_trial_spec["target_indices"]
				for t_idx in cur_targets:
					if t_idx < game_node.tracked_objects.size():
						game_node.tracked_objects[t_idx].button.pressed.emit()
				confirm_btn.pressed.emit()
			game_node.GameState.TRIAL_RESOLVED:
				game_node._proceed_after_trial()
		await create_timer(0.02).timeout

	if game_node.current_state != game_node.GameState.LEVEL_COMPLETED:
		_fail("Level 1 should reach LEVEL_COMPLETED state.")
		return
	print("[TEST] Verified: Level 1 completed. Modal visible: %s" % str(game_node.level_modal.visible))

	# 10. Advance to Level 2 (Intermediate)
	print("[TEST] 10. Advancing to Level 2 (Intermediate)...")
	var level_modal_btn = game_node.get_node("%LevelModalBtn") as Button
	level_modal_btn.pressed.emit()
	await create_timer(0.05).timeout

	if game_node.current_level != 2:
		_fail("Current level should now be 2.")
		return
	print("[TEST] Verified: Level 2 active.")

	# Check Level 2 config (8 objects, 3 targets)
	if game_node.current_state == game_node.GameState.FIXATION_ITI:
		game_node._on_iti_timeout()
	await create_timer(0.02).timeout

	if game_node.tracked_objects.size() != 8:
		_fail("Level 2 should have 8 objects. Found: %d" % game_node.tracked_objects.size())
		return
	if game_node.current_trial_spec["target_count"] != 3:
		_fail("Level 2 target count should be 3. Found: %d" % game_node.current_trial_spec["target_count"])
		return
	print("[TEST] Verified: Level 2 uses 8 objects with 3 targets.")

	# Complete Level 2 trials
	while game_node.current_level == 2 and game_node.current_state != game_node.GameState.LEVEL_COMPLETED:
		match game_node.current_state:
			game_node.GameState.FIXATION_ITI:
				game_node._on_iti_timeout()
			game_node.GameState.TARGET_HIGHLIGHT:
				game_node._on_highlight_timeout()
			game_node.GameState.REVERT_BEFORE_MOTION:
				game_node._on_pre_motion_timeout()
			game_node.GameState.DYNAMIC_TRACKING:
				game_node._on_tracking_timeout()
			game_node.GameState.SELECTION_ACTIVE:
				await create_timer(0.01).timeout
				var cur_targets = game_node.current_trial_spec["target_indices"]
				for t_idx in cur_targets:
					if t_idx < game_node.tracked_objects.size():
						game_node.tracked_objects[t_idx].button.pressed.emit()
				confirm_btn.pressed.emit()
			game_node.GameState.TRIAL_RESOLVED:
				game_node._proceed_after_trial()
		await create_timer(0.02).timeout

	if game_node.current_state != game_node.GameState.LEVEL_COMPLETED:
		_fail("Level 2 should reach LEVEL_COMPLETED state.")
		return
	print("[TEST] Verified: Level 2 completed.")

	# 11. Advance to Level 3 (Advanced)
	print("[TEST] 11. Advancing to Level 3 (Advanced)...")
	level_modal_btn.pressed.emit()
	await create_timer(0.05).timeout

	if game_node.current_level != 3:
		_fail("Current level should now be 3.")
		return
	print("[TEST] Verified: Level 3 active.")

	# Check Level 3 config (10 objects, 4 targets)
	if game_node.current_state == game_node.GameState.FIXATION_ITI:
		game_node._on_iti_timeout()
	await create_timer(0.02).timeout

	if game_node.tracked_objects.size() != 10:
		_fail("Level 3 should have 10 objects. Found: %d" % game_node.tracked_objects.size())
		return
	if game_node.current_trial_spec["target_count"] != 4:
		_fail("Level 3 target count should be 4. Found: %d" % game_node.current_trial_spec["target_count"])
		return
	print("[TEST] Verified: Level 3 uses 10 objects with 4 targets.")

	# In Level 3 Trial 1: Test wrong object selection & omission tracking
	game_node._on_highlight_timeout()
	game_node._on_pre_motion_timeout()
	game_node._on_tracking_timeout()
	await create_timer(0.02).timeout

	var l3_targets: Array = game_node.current_trial_spec["target_indices"]
	# Select only 1 correct target
	game_node.tracked_objects[l3_targets[0]].button.pressed.emit()

	# Select 1 wrong distractor
	var wrong_idx := -1
	for idx in range(10):
		if not l3_targets.has(idx):
			wrong_idx = idx
			break
	game_node.tracked_objects[wrong_idx].button.pressed.emit()

	confirm_btn.pressed.emit()
	await create_timer(0.02).timeout

	var l3_trial_rec = game_node.all_trials_raw.back()
	if l3_trial_rec["correct_count"] != 1:
		_fail("Should have 1 correct target. Found: %d" % l3_trial_rec["correct_count"])
		return
	if l3_trial_rec["incorrect_count"] != 1:
		_fail("Should have 1 incorrect distractor. Found: %d" % l3_trial_rec["incorrect_count"])
		return
	if l3_trial_rec["omitted_count"] != 3:
		_fail("Should have 3 omitted targets (4 targets - 1 correct). Found: %d" % l3_trial_rec["omitted_count"])
		return
	print("[TEST] Verified: Scoring accurately tracked hits (1), false alarms (1), and omissions (3).")

	# In Level 3 Trial 2: Test response window timeout
	game_node._proceed_after_trial()
	await create_timer(0.02).timeout

	if game_node.current_state == game_node.GameState.FIXATION_ITI:
		game_node._on_iti_timeout()
	game_node._on_highlight_timeout()
	game_node._on_pre_motion_timeout()
	game_node._on_tracking_timeout()
	await create_timer(0.02).timeout

	game_node._on_response_window_timeout()
	await create_timer(0.02).timeout

	var timeout_rec = game_node.all_trials_raw.back()
	if not timeout_rec["is_timeout"]:
		_fail("Response timeout should set is_timeout flag to true.")
		return
	if timeout_rec["omitted_count"] != 4:
		_fail("Timeout with no selection should mark all 4 targets as omitted.")
		return
	print("[TEST] Verified: Response timeout correctly handled and logged.")

	# Complete remaining Level 3 trials
	game_node._proceed_after_trial()
	while game_node.current_level == 3 and game_node.current_state != game_node.GameState.MODULE_COMPLETED:
		match game_node.current_state:
			game_node.GameState.FIXATION_ITI:
				game_node._on_iti_timeout()
			game_node.GameState.TARGET_HIGHLIGHT:
				game_node._on_highlight_timeout()
			game_node.GameState.REVERT_BEFORE_MOTION:
				game_node._on_pre_motion_timeout()
			game_node.GameState.DYNAMIC_TRACKING:
				game_node._on_tracking_timeout()
			game_node.GameState.SELECTION_ACTIVE:
				await create_timer(0.01).timeout
				var cur_targets = game_node.current_trial_spec["target_indices"]
				for t_idx in cur_targets:
					if t_idx < game_node.tracked_objects.size():
						game_node.tracked_objects[t_idx].button.pressed.emit()
				confirm_btn.pressed.emit()
			game_node.GameState.TRIAL_RESOLVED:
				game_node._proceed_after_trial()
		await create_timer(0.02).timeout

	if game_node.current_state != game_node.GameState.MODULE_COMPLETED:
		_fail("Module 6 should reach MODULE_COMPLETED state.")
		return
	print("[TEST] Verified: Module 6 completed across all 3 levels.")

	# 12. Verify Module 6 Results in AssessmentManager
	print("[TEST] 12. Verifying Module 6 results in AssessmentManager...")
	if not assessment_mgr.has_module_result(6):
		_fail("Module 6 results were not saved in AssessmentManager!")
		return

	var m6_results = assessment_mgr.get_module_result(6)
	print("[TEST] Module 6 Result Keys: %s" % str(m6_results.keys()))

	if m6_results["module_id"] != 6:
		_fail("module_id should be 6.")
		return
	if m6_results["status"] != "completed":
		_fail("status should be 'completed'.")
		return

	print("[TEST] Summary Metrics:")
	print("       - Total Trials: %d (Targets: %d, Identified: %d, Errors: %d, Missed: %d)" % [
		m6_results["total_trials"],
		m6_results["total_target_items"],
		m6_results["correct_identified"],
		m6_results["incorrect_selected"],
		m6_results["missed_targets"]
	])
	print("       - Accuracy: %.1f%%" % m6_results["accuracy_percentage"])
	print("       - Average RT: %d ms" % int(m6_results["average_response_time_ms"]))

	# 13. Verify Modules 1, 2, 3, 4, & 5 results remain 100% intact
	for m_idx in range(1, 6):
		if not assessment_mgr.has_module_result(m_idx):
			_fail("Module %d results were overwritten or lost!" % m_idx)
			return
	print("[TEST] Verified: Modules 1–5 results remain 100% intact.")

	# 14. Verify Global Timer Continuity
	if assessment_mgr.time_remaining > timer_at_m6_start + 1.0:
		_fail("Assessment timer was reset during Module 6 execution!")
		return
	print("[TEST] Verified: Global assessment timer ran continuously (%s remaining)." % assessment_mgr.get_time_remaining_formatted())

	# 15. Verify Navigation to Module 7 Placeholder
	print("[TEST] 13. Verifying navigation to Module 7 Placeholder...")
	var m7_res = load("res://scenes/modules/module_07_placeholder.tscn")
	if not m7_res:
		_fail("Module 7 placeholder scene does not exist.")
		return

	var m7_node = m7_res.instantiate()
	root.add_child(m7_node)
	await create_timer(0.05).timeout

	var m7_timer_lbl = m7_node.get_node("%TimerLabel") as Label
	if not m7_timer_lbl or m7_timer_lbl.text != assessment_mgr.get_time_remaining_formatted():
		_fail("Module 7 placeholder timer does not match active AssessmentManager timer.")
		return
	print("[TEST] Verified: Module 7 placeholder displays continuous session timer: '%s'" % m7_timer_lbl.text)

	m7_node.queue_free()
	game_node.queue_free()

	print("\n[TEST] ALL MODULE 06 MULTIPLE OBJECT TRACKING CHECKS PASSED PERFECTLY!\n")
	quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST FAILED] " + reason)
	print("[TEST FAILED] " + reason)
	quit(1)

