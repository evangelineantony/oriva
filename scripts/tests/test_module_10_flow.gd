# ==============================================================================
# ORYVA - MODULE 10 AUTOMATED INTEGRATION TEST
# File: scripts/tests/test_module_10_flow.gd
# Description: Comprehensive Verification for:
#              1. Module 6 CONFIRM Button Alignment & Usable Boundary Isolation
#              2. Temporary Developer Module Switcher & Data Isolation
#              3. Module 10 Visual Clarity Instruction Screen
#              4. Landolt C Stimulus Orientations (UP, RIGHT, DOWN, LEFT) & 3 Levels
#              5. Touch / Mouse Response Pad Interaction & Scoring Calculations
#              6. Module 10 Completion Modal & FINISH ASSESSMENT Transition
#              7. Overall Assessment Results Screen Battery Scorecard
#              8. Continuous Global 25-Min Timer Integration & Finalization
# ==============================================================================
extends SceneTree

const VisualClarityConfig = preload("res://scripts/assessment/modules/module_10/visual_clarity_config.gd")


func _init() -> void:
	print("\n[TEST] Starting Final Assessment: Module 10 Visual Clarity & Global Alignment Verification...")
	call_deferred("_run_tests")


func _run_tests() -> void:
	# 1. Autoloads Verification
	var auth = root.get_node_or_null("AuthManager")
	var scene_mgr = root.get_node_or_null("SceneManager")
	var assessment_mgr = root.get_node_or_null("AssessmentManager")

	if not auth or not scene_mgr or not assessment_mgr:
		_fail("Required autoload singletons not found.")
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

	# 3. VERIFY PART B: Module 6 CONFIRM Button Alignment & Arena Clearance
	print("[TEST] 2. Verifying Module 6 CONFIRM button layout and arena boundary clearance...")
	var m6_scene = load("res://scenes/assessment/modules/module_06/gameplay.tscn")
	if not m6_scene:
		_fail("Could not load res://scenes/assessment/modules/module_06/gameplay.tscn")
		return

	var m6_node = m6_scene.instantiate()
	root.add_child(m6_node)
	await create_timer(0.05).timeout

	var confirm_container = m6_node.get_node("%ConfirmContainer") as Control
	if not confirm_container:
		_fail("ConfirmContainer not found in Module 6.")
		return

	if confirm_container.offset_bottom >= 0.0:
		_fail("ConfirmContainer offset_bottom must be negative for safe bottom margin. Got: %.1f" % confirm_container.offset_bottom)
		return

	var m6_arena = m6_node.get_node("%ArenaArea") as Control
	if m6_arena.offset_bottom >= 0.0:
		_fail("ArenaArea offset_bottom must reserve clearance for the confirmation bar. Got: %.1f" % m6_arena.offset_bottom)
		return

	var confirm_btn = m6_node.get_node("%ConfirmBtn") as Button
	if not confirm_btn or not is_instance_valid(confirm_btn):
		_fail("ConfirmBtn not found inside ConfirmContainer.")
		return

	print("[TEST] Verified: Module 6 ConfirmContainer has safe bottom clearance (offset_bottom=%.0f, arena_offset_bottom=%.0f)." % [
		confirm_container.offset_bottom,
		m6_arena.offset_bottom
	])
	m6_node.queue_free()
	await create_timer(0.05).timeout

	# 4. VERIFY PART C: Developer Module Switcher & Session Isolation
	print("[TEST] 3. Verifying Module Switcher and Session Data Isolation...")
	if not AppConstants.ENABLE_MODULE_TEST_MODE:
		_fail("ENABLE_MODULE_TEST_MODE should be true during development/testing.")
		return

	# Seed candidate real results
	assessment_mgr.start_assessment_timer()
	assessment_mgr.time_remaining = 600.0 # 10:00 remaining
	assessment_mgr.record_module_result(1, {"module": "Contrast Sensitivity", "score": 100})
	assessment_mgr.record_module_result(2, {"module": "Near-Far Quickness", "score": 98})

	# Enter Test Mode
	assessment_mgr.enter_test_mode()
	if not assessment_mgr.is_test_mode:
		_fail("Failed to enter test mode.")
		return

	# Record test result in test mode
	assessment_mgr.record_module_result(1, {"module": "TEST_CONTRAST", "score": 0})
	if assessment_mgr.get_module_result(1)["module"] != "TEST_CONTRAST":
		_fail("Test result was not recorded in test mode dictionary.")
		return

	# Exit Test Mode & verify original candidate data restored
	assessment_mgr.exit_test_mode()
	if assessment_mgr.is_test_mode:
		_fail("Failed to exit test mode.")
		return

	var restored_m1 = assessment_mgr.get_module_result(1)
	if restored_m1["module"] != "Contrast Sensitivity" or restored_m1["score"] != 100:
		_fail("Candidate real session data was corrupted during test mode!")
		return
	print("[TEST] Verified: Module Switcher isolated test data safely without corrupting real candidate session.")

	# 5. Seed prior Modules 1 through 9 results for complete assessment
	print("[TEST] 4. Seeding complete prior Modules 1–9 results...")
	assessment_mgr.record_module_result(3, {"module": "Target Capture", "trials": 24, "accuracy_percentage": 92.0})
	assessment_mgr.record_module_result(4, {"module": "Depth Sensitivity", "trials": 18, "accuracy_percentage": 94.0})
	assessment_mgr.record_module_result(5, {"module": "Perception Span", "trials": 15, "accuracy_percentage": 90.0})
	assessment_mgr.record_module_result(6, {"module": "Multiple Object Tracking", "trials": 12, "accuracy_percentage": 82.0})
	assessment_mgr.record_module_result(7, {"module": "Reaction Time", "trials": 21, "accuracy_percentage": 95.0, "average_reaction_time_ms": 220})
	assessment_mgr.record_module_result(8, {"module": "Peripheral Reaction", "trials": 28, "accuracy_percentage": 96.0, "average_reaction_time_ms": 235})
	assessment_mgr.record_module_result(9, {"module": "Go / No-Go", "trials": 36, "accuracy_percentage": 94.4, "average_go_reaction_time_ms": 206})

	# 6. VERIFY PART D: Module 10 Instruction Screen
	print("[TEST] 5. Instantiating Module 10 Instruction Screen...")
	var intro_res = load("res://scenes/assessment/modules/module_10/instruction_screen.tscn")
	if not intro_res:
		_fail("Could not load res://scenes/assessment/modules/module_10/instruction_screen.tscn")
		return

	var intro_node = intro_res.instantiate()
	root.add_child(intro_node)
	await create_timer(0.05).timeout

	# Check persistent timer
	if assessment_mgr.time_remaining > 601.0:
		_fail("Timer was reset upon opening Module 10 instructions.")
		return
	print("[TEST] Verified: Timer preserved upon opening instructions (%s)." % assessment_mgr.get_time_remaining_formatted())

	# Start button debounce lockout
	var start_btn = intro_node.get_node("%StartBtn") as Button
	if not start_btn:
		_fail("StartBtn not found in instruction screen.")
		return

	start_btn.emit_signal("pressed")
	if not start_btn.disabled:
		_fail("Start button should be disabled after tap.")
		return
	print("[TEST] Verified: START button locked out duplicate taps.")

	intro_node.queue_free()
	await create_timer(0.05).timeout

	# 7. VERIFY PART D & E: Module 10 Gameplay Screen
	print("[TEST] 6. Instantiating Module 10 Gameplay Screen...")
	var game_res = load("res://scenes/assessment/modules/module_10/gameplay.tscn")
	if not game_res:
		_fail("Could not load res://scenes/assessment/modules/module_10/gameplay.tscn")
		return

	var game_node = game_res.instantiate()
	root.add_child(game_node)
	await create_timer(0.05).timeout

	# Verify ORIVA Nugent Cream arena background wash (translucent over blurred photo)
	var arena_bg = game_node.get_node("%ArenaBg") as ColorRect
	if not arena_bg or abs(arena_bg.color.r - 0.945098) > 0.02 or abs(arena_bg.color.g - 0.898039) > 0.02 or abs(arena_bg.color.b - 0.807843) > 0.02 or arena_bg.color.a < 0.5:
		_fail("Arena background is not ORIVA Nugent Cream #F1E5CE.")
		return
	print("[TEST] Verified: ORIVA Nugent Cream background active (#F1E5CE).")

	# Verify Landolt Symbol node
	var landolt_sym = game_node.get_node("%LandoltSymbol") as Control
	if not landolt_sym:
		_fail("LandoltSymbol node not found.")
		return

	# Verify Response Pad buttons
	var btn_up = game_node.get_node("%BtnUp") as Button
	var btn_left = game_node.get_node("%BtnLeft") as Button
	var btn_down = game_node.get_node("%BtnDown") as Button
	var btn_right = game_node.get_node("%BtnRight") as Button

	if not btn_up or not btn_left or not btn_down or not btn_right:
		_fail("Directional response pad buttons missing.")
		return
	print("[TEST] Verified: 4-Direction response pad buttons active (UP, LEFT, DOWN, RIGHT).")

	# 8. Test Level 1 (Introductory: 160px diameter)
	print("[TEST] 7. Testing Level 1 (Introductory: 160px diameter)...")
	if game_node.current_level != 1:
		_fail("Expected level 1, got %d" % game_node.current_level)
		return

	# Advance delay timer to present stimulus
	game_node._on_delay_timeout()
	if game_node.current_state != game_node.GameState.STIMULUS_ACTIVE:
		_fail("Stimulus did not activate after delay.")
		return

	var l1_diam: float = game_node.current_trial_spec["symbol_diameter"]
	if l1_diam != 160.0:
		_fail("Expected Level 1 symbol diameter 160.0, got %.1f" % l1_diam)
		return

	var target_dir: String = game_node.current_trial_spec["orientation"]
	print("[TEST] Target Landolt C Orientation: %s (Diameter: %.0fpx)" % [target_dir, l1_diam])

	# Select correct direction with simulated RT
	game_node.trial_start_ticks_msec -= 260
	match target_dir:
		"UP":
			btn_up.emit_signal("pressed")
		"LEFT":
			btn_left.emit_signal("pressed")
		"DOWN":
			btn_down.emit_signal("pressed")
		"RIGHT":
			btn_right.emit_signal("pressed")

	if game_node.current_state != game_node.GameState.TRIAL_RESOLVED:
		_fail("State should be TRIAL_RESOLVED after response selection.")
		return

	var last_rec = game_node.all_trials_raw.back()
	if not last_rec["is_correct"]:
		_fail("Expected correct response for matching orientation.")
		return
	if last_rec["response_time_ms"] <= 0:
		_fail("Response time must be > 0 ms.")
		return
	print("[TEST] Verified: Correct orientation detected with RT: %d ms." % last_rec["response_time_ms"])

	game_node._proceed_after_feedback()

	# Complete Level 1 trials, testing timeout omission on trial 2
	var l1_trials_cnt: int = VisualClarityConfig.get_level_data(1)["trials_count"]
	var tested_timeout := false

	while game_node.current_trial_index < l1_trials_cnt and game_node.current_level == 1:
		game_node._on_delay_timeout()
		if not tested_timeout:
			print("[TEST] Testing response window timeout handling (omission)...")
			game_node._on_response_window_timeout()
			var timeout_rec = game_node.all_trials_raw.back()
			if not timeout_rec["is_timeout"] or timeout_rec["is_correct"]:
				_fail("Timeout trial should be marked is_timeout=true and is_correct=false.")
				return
			tested_timeout = true
			print("[TEST] Verified: Response timeout logged as omission error.")
		else:
			var dir_cur = game_node.current_trial_spec["orientation"]
			game_node.trial_start_ticks_msec -= 250
			match dir_cur:
				"UP": btn_up.emit_signal("pressed")
				"LEFT": btn_left.emit_signal("pressed")
				"DOWN": btn_down.emit_signal("pressed")
				"RIGHT": btn_right.emit_signal("pressed")
		game_node._proceed_after_feedback()

	# Verify Level 1 completion modal
	var level_modal = game_node.get_node("%LevelCompleteModal") as PanelContainer
	if not level_modal or not level_modal.visible:
		_fail("LevelCompleteModal should be visible after Level 1.")
		return
	print("[TEST] Verified: Level 1 completed successfully.")

	# 9. Advance to Level 2 (Intermediate: 90px diameter)
	print("[TEST] 8. Advancing to Level 2 (Intermediate: 90px diameter)...")
	var level_modal_btn = game_node.get_node("%LevelModalBtn") as Button
	level_modal_btn.emit_signal("pressed")

	if game_node.current_level != 2:
		_fail("Expected level 2, got %d" % game_node.current_level)
		return

	game_node._on_delay_timeout()
	var l2_diam: float = game_node.current_trial_spec["symbol_diameter"]
	if l2_diam != 90.0:
		_fail("Expected Level 2 symbol diameter 90.0, got %.1f" % l2_diam)
		return
	print("[TEST] Verified: Level 2 active with 90px Landolt C ring.")

	# Respond to current trial
	game_node.trial_start_ticks_msec -= 220
	var l2_dir = game_node.current_trial_spec["orientation"]
	match l2_dir:
		"UP": btn_up.emit_signal("pressed")
		"LEFT": btn_left.emit_signal("pressed")
		"DOWN": btn_down.emit_signal("pressed")
		"RIGHT": btn_right.emit_signal("pressed")
	game_node._proceed_after_feedback()

	# Complete Level 2 trials
	var l2_trials_cnt: int = VisualClarityConfig.get_level_data(2)["trials_count"]
	while game_node.current_trial_index < l2_trials_cnt and game_node.current_level == 2:
		game_node._on_delay_timeout()
		var d = game_node.current_trial_spec["orientation"]
		game_node.trial_start_ticks_msec -= 210
		match d:
			"UP": btn_up.emit_signal("pressed")
			"LEFT": btn_left.emit_signal("pressed")
			"DOWN": btn_down.emit_signal("pressed")
			"RIGHT": btn_right.emit_signal("pressed")
		game_node._proceed_after_feedback()

	if not level_modal or not level_modal.visible:
		_fail("LevelCompleteModal should be visible after Level 2.")
		return
	print("[TEST] Verified: Level 2 completed successfully.")

	# 10. Advance to Level 3 (Advanced: 48px diameter)
	print("[TEST] 9. Advancing to Level 3 (Advanced: 48px compact diameter)...")
	level_modal_btn.emit_signal("pressed")

	if game_node.current_level != 3:
		_fail("Expected level 3, got %d" % game_node.current_level)
		return

	game_node._on_delay_timeout()
	var l3_diam: float = game_node.current_trial_spec["symbol_diameter"]
	if l3_diam != 48.0:
		_fail("Expected Level 3 symbol diameter 48.0, got %.1f" % l3_diam)
		return
	print("[TEST] Verified: Level 3 active with 48px compact Landolt C ring.")

	# Test INCORRECT selection error
	print("[TEST] Testing incorrect response handling...")
	var l3_target_dir = game_node.current_trial_spec["orientation"]
	# Select wrong direction deliberately
	var wrong_dir = "DOWN" if l3_target_dir != "DOWN" else "UP"
	game_node.trial_start_ticks_msec -= 190
	match wrong_dir:
		"UP": btn_up.emit_signal("pressed")
		"LEFT": btn_left.emit_signal("pressed")
		"DOWN": btn_down.emit_signal("pressed")
		"RIGHT": btn_right.emit_signal("pressed")

	var wrong_rec = game_node.all_trials_raw.back()
	if wrong_rec["is_correct"]:
		_fail("Mismatched selection should be logged as incorrect.")
		return
	print("[TEST] Verified: Incorrect discrimination logged accurately.")

	game_node._proceed_after_feedback()

	# Complete Level 3 trials
	var l3_trials_cnt: int = VisualClarityConfig.get_level_data(3)["trials_count"]
	while game_node.current_trial_index < l3_trials_cnt and game_node.current_level == 3:
		game_node._on_delay_timeout()
		var d = game_node.current_trial_spec["orientation"]
		game_node.trial_start_ticks_msec -= 185
		match d:
			"UP": btn_up.emit_signal("pressed")
			"LEFT": btn_left.emit_signal("pressed")
			"DOWN": btn_down.emit_signal("pressed")
			"RIGHT": btn_right.emit_signal("pressed")
		game_node._proceed_after_feedback()

	# 11. Verify Module 10 Completion Modal & FINISH ASSESSMENT
	print("[TEST] 10. Verifying Module 10 Completion Modal...")
	var module_modal = game_node.get_node("%ModuleCompleteModal") as PanelContainer
	if not module_modal or not module_modal.visible:
		_fail("ModuleCompleteModal should be visible after all 3 levels complete.")
		return

	var module_finish_btn = game_node.get_node("%ModuleFinishBtn") as Button
	if not module_finish_btn or not module_finish_btn.visible:
		_fail("ModuleFinishBtn should be visible.")
		return

	# Verify data recorded in AssessmentManager
	if not assessment_mgr.has_module_result(10):
		_fail("Module 10 results were not recorded in AssessmentManager.")
		return

	var m10_summary = assessment_mgr.get_module_result(10)
	print("[TEST] Module 10 Result Keys: %s" % str(m10_summary.keys()))
	print("[TEST] Summary Metrics:")
	print("       - Total Trials: %d (Correct: %d, Incorrect: %d)" % [
		m10_summary["total_trials"],
		m10_summary["correct_responses"],
		m10_summary["incorrect_responses"]
	])
	print("       - Accuracy: %.1f%%" % m10_summary["accuracy_percentage"])
	print("       - Average RT: %d ms (Best: %d ms)" % [
		int(m10_summary["average_reaction_time_ms"]),
		m10_summary["fastest_reaction_time_ms"]
	])
	print("       - Performance by Size: %s" % str(m10_summary["accuracy_by_size"]))

	if m10_summary["total_trials"] != 24: # 6 + 8 + 10 = 24 total trials
		_fail("Expected 24 total trials. Got: %d" % m10_summary["total_trials"])
		return

	# Verify all 10 modules are present in AssessmentManager
	for m_idx in range(1, 11):
		if not assessment_mgr.has_module_result(m_idx):
			_fail("Module %d result missing from completed assessment battery!" % m_idx)
			return
	print("[TEST] Verified: All 10 modules recorded in AssessmentManager!")

	# Press FINISH ASSESSMENT button
	print("[TEST] 11. Pressing FINISH ASSESSMENT button...")
	module_finish_btn.emit_signal("pressed")

	if assessment_mgr.is_timer_running:
		_fail("Assessment timer should be stopped upon finishing assessment.")
		return
	print("[TEST] Verified: Global 25-minute assessment countdown stopped on completion.")

	game_node.queue_free()
	await create_timer(0.05).timeout

	# 12. VERIFY OVERALL ASSESSMENT RESULTS SCREEN
	print("[TEST] 12. Instantiating Overall Assessment Results Screen...")
	var results_res = load("res://scenes/assessment/assessment_results.tscn")
	if not results_res:
		_fail("Could not load res://scenes/assessment/assessment_results.tscn")
		return

	var results_node = results_res.instantiate()
	root.add_child(results_node)
	await create_timer(0.05).timeout

	var overall_acc_lbl = results_node.get_node("%OverallAccuracyLabel") as Label
	if not overall_acc_lbl or overall_acc_lbl.text.is_empty():
		_fail("OverallAccuracyLabel not populated.")
		return
	print("[TEST] Overall Results Screen: %s" % overall_acc_lbl.text)

	var scorecard_grid = results_node.get_node("%ScorecardContainer") as Container
	if not scorecard_grid or scorecard_grid.get_child_count() != 10:
		_fail("Expected 10 scorecard module panels. Found: %d" % scorecard_grid.get_child_count())
		return
	print("[TEST] Verified: Scorecard displays cards for all 10 assessment modules.")

	var return_dash_btn = results_node.get_node("%ReturnDashboardBtn") as Button
	if not return_dash_btn or not return_dash_btn.visible:
		_fail("ReturnDashboardBtn not found or not visible.")
		return
	print("[TEST] Verified: RETURN TO DASHBOARD button visible and active.")

	results_node.queue_free()

	print("\n[TEST] ALL FINAL ASSESSMENT & MODULE 10 CHECKS PASSED PERFECTLY!\n")
	quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST FAILED] " + reason)
	print("[TEST FAILED] " + reason)
	quit(1)

