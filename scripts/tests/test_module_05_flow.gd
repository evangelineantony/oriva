# ==============================================================================
# ORYVA - MODULE 05 AUTOMATED INTEGRATION TEST
# File: scripts/tests/test_module_05_flow.gd
# Description: Validates Module 05 (Perception Span) Instruction Screen,
#              Gameplay Execution, Matrix Presentation (3x3 and 4x4),
#              Retention Phase, Recall Selection & Submit, Touch/Mouse Input,
#              Scoring (Hits, False Alarms, Omissions, RT), Levels 1-3 Progression,
#              Data Collection, Preservation of Modules 1-4, Continuous 25-Minute Timer & Module 6
# ==============================================================================
extends SceneTree


func _init() -> void:
	print("\n[TEST] Starting Module 05 Perception Span Verification...")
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

	# 3. Setup prior Module 1, 2, 3, and 4 results & timer
	print("[TEST] 2. Setting up prior Module 1, 2, 3, and 4 results & session timer...")
	assessment_mgr.start_assessment_timer()
	# Simulate 240 seconds elapsed across modules 1, 2, 3 & 4
	assessment_mgr.time_remaining -= 240.0
	var timer_at_m5_start: float = assessment_mgr.time_remaining

	var m1_data := { "module": "Contrast Sensitivity", "trials": 15, "accuracy": 1.0, "status": "completed" }
	var m2_data := { "module": "Near-Far Quickness", "trials": 9, "accuracy": 0.98, "status": "completed" }
	var m3_data := { "module": "Target Capture", "trials": 24, "accuracy": 0.92, "status": "completed" }
	var m4_data := { "module": "Depth Sensitivity", "trials": 18, "accuracy": 0.94, "status": "completed" }
	assessment_mgr.record_module_result(1, m1_data)
	assessment_mgr.record_module_result(2, m2_data)
	assessment_mgr.record_module_result(3, m3_data)
	assessment_mgr.record_module_result(4, m4_data)

	if not assessment_mgr.has_module_result(1) or not assessment_mgr.has_module_result(2) or not assessment_mgr.has_module_result(3) or not assessment_mgr.has_module_result(4):
		_fail("Failed to setup prior module results.")
		return

	print("[TEST] Modules 1, 2, 3 & 4 active. Timer at: %s" % assessment_mgr.get_time_remaining_formatted())

	# 4. Instantiate Module 5 Instruction Screen
	print("[TEST] 3. Instantiating Module 5 Instruction Screen...")
	var intro_res = load("res://scenes/assessment/modules/module_05/instruction_screen.tscn")
	if not intro_res:
		_fail("Could not load res://scenes/assessment/modules/module_05/instruction_screen.tscn")
		return

	var intro_node = intro_res.instantiate()
	root.add_child(intro_node)
	await create_timer(0.05).timeout

	# Verify timer was not reset
	if assessment_mgr.time_remaining > timer_at_m5_start + 1.0:
		_fail("Assessment timer was reset upon opening Module 5 instruction screen!")
		return
	print("[TEST] Verified: Timer preserved upon opening instructions (%s)." % assessment_mgr.get_time_remaining_formatted())

	# Verify prior module results preserved
	if not assessment_mgr.has_module_result(1) or not assessment_mgr.has_module_result(2) or not assessment_mgr.has_module_result(3) or not assessment_mgr.has_module_result(4):
		_fail("Prior module results were lost!")
		return
	print("[TEST] Verified: Modules 1, 2, 3 & 4 results intact.")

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

	# 5. Instantiate Module 5 Gameplay Screen
	print("[TEST] 4. Instantiating Module 5 Gameplay Screen...")
	var game_res = load("res://scenes/assessment/modules/module_05/gameplay.tscn")
	if not game_res:
		_fail("Could not load res://scenes/assessment/modules/module_05/gameplay.tscn")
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

	var matrix_grid = game_node.get_node("%MatrixGrid") as GridContainer
	var submit_btn = game_node.get_node("%SubmitBtn") as Button
	var submit_container = game_node.get_node("%SubmitContainer") as Control
	var level_lbl = game_node.get_node("%LevelLabel") as Label
	var trials_lbl = game_node.get_node("%TrialsLabel") as Label
	var cue_lbl = game_node.get_node("%CueLabel") as Label

	if not matrix_grid or not submit_btn or not submit_container or not level_lbl or not trials_lbl or not cue_lbl:
		_fail("Essential gameplay UI nodes missing.")
		return

	# 6. Test Level 1 (Introductory) Stimulus Presentation, Retention, and Recall
	print("[TEST] 5. Testing Level 1 (Introductory) Stimulus Presentation & Matrix Grid...")
	# Trigger ITI timeout to immediately present stimulus
	game_node._on_iti_timeout()
	await create_timer(0.02).timeout

	if matrix_grid.get_child_count() != 9:
		_fail("Level 1 should present 3x3 (9 cells) matrix. Found: %d" % matrix_grid.get_child_count())
		return

	var spec_t0 = game_node.current_trial_spec
	var target_indices: Array = spec_t0["target_indices"]
	print("[TEST] Trial 1: Grid %dx%d | Targets: %s (Count: %d)" % [
		spec_t0["grid_dimension"],
		spec_t0["grid_dimension"],
		str(target_indices),
		spec_t0["target_count"]
	])

	if target_indices.size() != 3:
		_fail("Level 1 should have exactly 3 targets. Found: %d" % target_indices.size())
		return

	# Verify input is locked during presentation
	for child in matrix_grid.get_children():
		var cell = child as Button
		if cell.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			_fail("Cell buttons must have MOUSE_FILTER_IGNORE during stimulus presentation!")
			return
	print("[TEST] Verified: Inputs locked during stimulus presentation.")

	# Advance to Retention phase (blank interval)
	print("[TEST] 6. Testing Retention phase (blank grid interval)...")
	game_node._on_presentation_timeout()
	await create_timer(0.02).timeout

	if game_node.current_state != game_node.GameState.RETENTION_BLANK:
		_fail("State should be RETENTION_BLANK after presentation timeout.")
		return
	print("[TEST] Verified: Retention blank phase active.")

	# Advance to Recall active phase
	print("[TEST] 7. Testing Recall phase & Touch/Mouse cell selection...")
	game_node._on_retention_timeout()
	await create_timer(0.02).timeout

	if game_node.current_state != game_node.GameState.RECALL_ACTIVE:
		_fail("State should be RECALL_ACTIVE after retention timeout.")
		return
	if not submit_container.visible or submit_btn.disabled:
		_fail("SUBMIT button should be visible and enabled during Recall phase.")
		return
	print("[TEST] Verified: SUBMIT button visible and enabled.")

	# Test selection toggle on cell
	var test_cell_0 = matrix_grid.get_node("Cell_0") as Button
	test_cell_0.pressed.emit()
	if not game_node.selected_cell_indices.has(0):
		_fail("Tapping Cell_0 should add it to selected_cell_indices.")
		return
	# Tap again to deselect
	test_cell_0.pressed.emit()
	if game_node.selected_cell_indices.has(0):
		_fail("Tapping Cell_0 a second time should deselect it.")
		return
	print("[TEST] Verified: Cell selection toggle operates correctly.")

	# Select all correct target indices
	for tgt in target_indices:
		var tgt_cell = matrix_grid.get_node("Cell_%d" % tgt) as Button
		tgt_cell.pressed.emit()

	if game_node.selected_cell_indices.size() != 3:
		_fail("Should have 3 selected cells. Found: %d" % game_node.selected_cell_indices.size())
		return

	# Submit response
	await create_timer(0.05).timeout
	submit_btn.pressed.emit()
	await create_timer(0.02).timeout

	if game_node.all_trials_raw.is_empty():
		_fail("Submission was not recorded in all_trials_raw.")
		return

	var trial_1_record = game_node.all_trials_raw[0]
	if trial_1_record["correct_count"] != 3 or trial_1_record["incorrect_count"] != 0 or trial_1_record["omitted_count"] != 0:
		_fail("Trial 1 perfect recall evaluation failed: %s" % str(trial_1_record))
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

	# Test duplicate submit lockout
	var count_before = game_node.all_trials_raw.size()
	submit_btn.pressed.emit()
	if game_node.all_trials_raw.size() != count_before:
		_fail("Duplicate submit must be locked out!")
		return
	print("[TEST] Verified: Duplicate SUBMIT prevented.")

	# Complete remaining trials in Level 1
	print("[TEST] 8. Completing remaining Level 1 trials...")
	while game_node.current_level == 1 and game_node.current_state != game_node.GameState.LEVEL_COMPLETED:
		match game_node.current_state:
			game_node.GameState.FIXATION_ITI:
				game_node._on_iti_timeout()
			game_node.GameState.PRESENTATION_STIMULUS:
				game_node._on_presentation_timeout()
			game_node.GameState.RETENTION_BLANK:
				game_node._on_retention_timeout()
			game_node.GameState.RECALL_ACTIVE:
				await create_timer(0.01).timeout
				var cur_targets = game_node.current_trial_spec["target_indices"]
				for t_idx in cur_targets:
					var b = matrix_grid.get_node_or_null("Cell_%d" % t_idx) as Button
					if b:
						b.pressed.emit()
				submit_btn.pressed.emit()
			game_node.GameState.TRIAL_RESOLVED:
				await create_timer(0.55).timeout
		await create_timer(0.02).timeout

	if game_node.current_state != game_node.GameState.LEVEL_COMPLETED:
		_fail("Level 1 should reach LEVEL_COMPLETED state.")
		return
	print("[TEST] Verified: Level 1 completed. Modal visible: %s" % str(game_node.level_modal.visible))

	# 9. Advance to Level 2 (Intermediate)
	print("[TEST] 9. Advancing to Level 2 (Intermediate)...")
	var level_modal_btn = game_node.get_node("%LevelModalBtn") as Button
	level_modal_btn.pressed.emit()
	await create_timer(0.05).timeout

	if game_node.current_level != 2:
		_fail("Current level should now be 2.")
		return
	print("[TEST] Verified: Level 2 active.")

	# Check Level 2 grid config (4x4, 4 targets)
	if game_node.current_state == game_node.GameState.FIXATION_ITI:
		game_node._on_iti_timeout()
	await create_timer(0.02).timeout

	if matrix_grid.get_child_count() != 16:
		_fail("Level 2 should present 4x4 (16 cells) matrix. Found: %d" % matrix_grid.get_child_count())
		return
	if game_node.current_trial_spec["target_count"] != 4:
		_fail("Level 2 target count should be 4. Found: %d" % game_node.current_trial_spec["target_count"])
		return
	print("[TEST] Verified: Level 2 uses 4x4 (16 cells) matrix with 4 targets.")

	# Complete Level 2 trials
	while game_node.current_level == 2 and game_node.current_state != game_node.GameState.LEVEL_COMPLETED:
		match game_node.current_state:
			game_node.GameState.FIXATION_ITI:
				game_node._on_iti_timeout()
			game_node.GameState.PRESENTATION_STIMULUS:
				game_node._on_presentation_timeout()
			game_node.GameState.RETENTION_BLANK:
				game_node._on_retention_timeout()
			game_node.GameState.RECALL_ACTIVE:
				await create_timer(0.01).timeout
				var cur_targets = game_node.current_trial_spec["target_indices"]
				for t_idx in cur_targets:
					var b = matrix_grid.get_node_or_null("Cell_%d" % t_idx) as Button
					if b:
						b.pressed.emit()
				submit_btn.pressed.emit()
			game_node.GameState.TRIAL_RESOLVED:
				await create_timer(0.55).timeout
		await create_timer(0.02).timeout

	if game_node.current_state != game_node.GameState.LEVEL_COMPLETED:
		_fail("Level 2 should reach LEVEL_COMPLETED state.")
		return
	print("[TEST] Verified: Level 2 completed.")

	# 10. Advance to Level 3 (Advanced)
	print("[TEST] 10. Advancing to Level 3 (Advanced)...")
	level_modal_btn.pressed.emit()
	await create_timer(0.05).timeout

	if game_node.current_level != 3:
		_fail("Current level should now be 3.")
		return
	print("[TEST] Verified: Level 3 active.")

	# Check Level 3 grid config (4x4, 5 targets)
	if game_node.current_state == game_node.GameState.FIXATION_ITI:
		game_node._on_iti_timeout()
	await create_timer(0.02).timeout

	if matrix_grid.get_child_count() != 16:
		_fail("Level 3 should present 4x4 (16 cells) matrix. Found: %d" % matrix_grid.get_child_count())
		return
	if game_node.current_trial_spec["target_count"] != 5:
		_fail("Level 3 target count should be 5. Found: %d" % game_node.current_trial_spec["target_count"])
		return
	print("[TEST] Verified: Level 3 uses 4x4 (16 cells) matrix with 5 targets.")

	# In Level 3 Trial 1: Test wrong target selection & omission calculation
	game_node._on_presentation_timeout()
	game_node._on_retention_timeout()
	await create_timer(0.02).timeout

	var l3_targets: Array = game_node.current_trial_spec["target_indices"]
	# Select only 1 correct target
	var correct_b = matrix_grid.get_node_or_null("Cell_%d" % l3_targets[0]) as Button
	if correct_b:
		correct_b.pressed.emit()

	# Select 1 wrong cell (not in l3_targets)
	var wrong_cell_idx := -1
	for idx in range(16):
		if not l3_targets.has(idx):
			wrong_cell_idx = idx
			break
	var wrong_b = matrix_grid.get_node_or_null("Cell_%d" % wrong_cell_idx) as Button
	if wrong_b:
		wrong_b.pressed.emit()

	submit_btn.pressed.emit()
	await create_timer(0.02).timeout

	var l3_trial_rec = game_node.all_trials_raw.back()
	if l3_trial_rec["correct_count"] != 1:
		_fail("Should have 1 correct item. Found: %d" % l3_trial_rec["correct_count"])
		return
	if l3_trial_rec["incorrect_count"] != 1:
		_fail("Should have 1 incorrect item. Found: %d" % l3_trial_rec["incorrect_count"])
		return
	if l3_trial_rec["omitted_count"] != 4:
		_fail("Should have 4 omitted items (5 targets - 1 correct). Found: %d" % l3_trial_rec["omitted_count"])
		return
	print("[TEST] Verified: Scoring accurately tracked hits (1), false alarms (1), and omissions (4).")

	# In Level 3 Trial 2: Test response window timeout
	await create_timer(0.55).timeout
	await create_timer(0.02).timeout

	if game_node.current_state == game_node.GameState.FIXATION_ITI:
		game_node._on_iti_timeout()
	game_node._on_presentation_timeout()
	game_node._on_retention_timeout()
	await create_timer(0.02).timeout

	game_node._on_response_window_timeout()
	await create_timer(0.02).timeout

	var timeout_rec = game_node.all_trials_raw.back()
	if not timeout_rec["is_timeout"]:
		_fail("Response timeout should set is_timeout flag to true.")
		return
	if timeout_rec["omitted_count"] != 5:
		_fail("Timeout with no selection should mark all 5 targets as omitted.")
		return
	print("[TEST] Verified: Response timeout correctly handled and logged.")

	# Complete remaining Level 3 trials
	await create_timer(0.55).timeout
	while game_node.current_level == 3 and game_node.current_state != game_node.GameState.MODULE_COMPLETED:
		match game_node.current_state:
			game_node.GameState.FIXATION_ITI:
				game_node._on_iti_timeout()
			game_node.GameState.PRESENTATION_STIMULUS:
				game_node._on_presentation_timeout()
			game_node.GameState.RETENTION_BLANK:
				game_node._on_retention_timeout()
			game_node.GameState.RECALL_ACTIVE:
				await create_timer(0.01).timeout
				var cur_targets = game_node.current_trial_spec["target_indices"]
				for t_idx in cur_targets:
					var b = matrix_grid.get_node_or_null("Cell_%d" % t_idx) as Button
					if b:
						b.pressed.emit()
				submit_btn.pressed.emit()
			game_node.GameState.TRIAL_RESOLVED:
				await create_timer(0.55).timeout
		await create_timer(0.02).timeout

	if game_node.current_state != game_node.GameState.MODULE_COMPLETED:
		_fail("Module 5 should reach MODULE_COMPLETED state.")
		return
	print("[TEST] Verified: Module 5 completed across all 3 levels.")

	# 11. Verify Module 5 Results in AssessmentManager
	print("[TEST] 11. Verifying Module 5 results in AssessmentManager...")
	if not assessment_mgr.has_module_result(5):
		_fail("Module 5 results were not saved in AssessmentManager!")
		return

	var m5_results = assessment_mgr.get_module_result(5)
	print("[TEST] Module 5 Result Keys: %s" % str(m5_results.keys()))

	if m5_results["module_id"] != 5:
		_fail("module_id should be 5.")
		return
	if m5_results["status"] != "completed":
		_fail("status should be 'completed'.")
		return

	print("[TEST] Summary Metrics:")
	print("       - Total Trials: %d (Targets: %d, Recalled: %d, Errors: %d, Omitted: %d)" % [
		m5_results["total_trials"],
		m5_results["total_target_items"],
		m5_results["correct_recalled"],
		m5_results["incorrect_recalled"],
		m5_results["omitted_items"]
	])
	print("       - Accuracy: %.1f%%" % m5_results["accuracy_percentage"])
	print("       - Average RT: %d ms" % int(m5_results["average_response_time_ms"]))

	# 12. Verify Modules 1, 2, 3, & 4 results remain 100% intact
	if not assessment_mgr.has_module_result(1) or not assessment_mgr.has_module_result(2) or not assessment_mgr.has_module_result(3) or not assessment_mgr.has_module_result(4):
		_fail("Modules 1, 2, 3, or 4 results were overwritten or lost!")
		return
	print("[TEST] Verified: Modules 1, 2, 3, & 4 results remain 100% intact.")

	# 13. Verify Global Timer Continuity
	if assessment_mgr.time_remaining > timer_at_m5_start + 1.0:
		_fail("Assessment timer was reset during Module 5 execution!")
		return
	print("[TEST] Verified: Global assessment timer ran continuously (%s remaining)." % assessment_mgr.get_time_remaining_formatted())

	# 14. Verify Navigation to Module 6 Placeholder
	print("[TEST] 12. Verifying navigation to Module 6 Placeholder...")
	var m6_res = load("res://scenes/modules/module_06_placeholder.tscn")
	if not m6_res:
		_fail("Module 6 placeholder scene does not exist.")
		return

	var m6_node = m6_res.instantiate()
	root.add_child(m6_node)
	await create_timer(0.05).timeout

	var m6_timer_lbl = m6_node.get_node("%TimerLabel") as Label
	if not m6_timer_lbl or m6_timer_lbl.text != assessment_mgr.get_time_remaining_formatted():
		_fail("Module 6 placeholder timer does not match active AssessmentManager timer.")
		return
	print("[TEST] Verified: Module 6 placeholder displays continuous session timer: '%s'" % m6_timer_lbl.text)

	m6_node.queue_free()
	game_node.queue_free()

	print("\n[TEST] ALL MODULE 05 PERCEPTION SPAN VERIFICATION CHECKS PASSED PERFECTLY!\n")
	quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST FAILED] " + reason)
	print("[TEST FAILED] " + reason)
	quit(1)

