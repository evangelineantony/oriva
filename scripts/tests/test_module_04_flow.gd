# ==============================================================================
# ORYVA - MODULE 04 AUTOMATED INTEGRATION TEST
# File: scripts/tests/test_module_04_flow.gd
# Description: Validates Module 04 (Depth Sensitivity) Instruction Screen,
#              Gameplay Execution, Comparison Target Presentation, Disparity Discrimination,
#              Touch/Mouse Input, Reaction Time Precision, Levels 1-3 Progression,
#              Data Collection, Preservation of Modules 1-3, Continuous 25-Minute Timer & Module 5
# ==============================================================================
extends SceneTree


func _init() -> void:
	print("\n[TEST] Starting Module 04 Depth Sensitivity Verification...")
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

	# 3. Setup prior Module 1, 2, and 3 results & timer
	print("[TEST] 2. Setting up prior Module 1, 2, and 3 results & session timer...")
	assessment_mgr.start_assessment_timer()
	# Simulate 180 seconds elapsed across modules 1, 2 & 3
	assessment_mgr.time_remaining -= 180.0
	var timer_at_m4_start: float = assessment_mgr.time_remaining

	var m1_data := { "module": "Contrast Sensitivity", "trials": 15, "accuracy": 1.0, "status": "completed" }
	var m2_data := { "module": "Near-Far Quickness", "trials": 9, "accuracy": 0.98, "status": "completed" }
	var m3_data := { "module": "Target Capture", "trials": 24, "accuracy": 0.92, "status": "completed" }
	assessment_mgr.record_module_result(1, m1_data)
	assessment_mgr.record_module_result(2, m2_data)
	assessment_mgr.record_module_result(3, m3_data)

	if not assessment_mgr.has_module_result(1) or not assessment_mgr.has_module_result(2) or not assessment_mgr.has_module_result(3):
		_fail("Failed to setup prior module results.")
		return

	print("[TEST] Modules 1, 2, & 3 active. Timer at: %s" % assessment_mgr.get_time_remaining_formatted())

	# 4. Instantiate Module 4 Instruction Screen
	print("[TEST] 3. Instantiating Module 4 Instruction Screen...")
	var intro_res = load("res://scenes/assessment/modules/module_04/instruction_screen.tscn")
	if not intro_res:
		_fail("Could not load res://scenes/assessment/modules/module_04/instruction_screen.tscn")
		return

	var intro_node = intro_res.instantiate()
	root.add_child(intro_node)
	await create_timer(0.05).timeout

	# Verify timer was not reset
	if assessment_mgr.time_remaining > timer_at_m4_start + 1.0:
		_fail("Assessment timer was reset upon opening Module 4 instruction screen!")
		return
	print("[TEST] Verified: Timer preserved upon opening instructions (%s)." % assessment_mgr.get_time_remaining_formatted())

	# Verify prior module results preserved
	if not assessment_mgr.has_module_result(1) or not assessment_mgr.has_module_result(2) or not assessment_mgr.has_module_result(3):
		_fail("Prior module results were lost!")
		return
	print("[TEST] Verified: Modules 1, 2 & 3 results intact.")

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

	# 5. Instantiate Module 4 Gameplay Screen
	print("[TEST] 4. Instantiating Module 4 Gameplay Screen...")
	var game_res = load("res://scenes/assessment/modules/module_04/gameplay.tscn")
	if not game_res:
		_fail("Could not load res://scenes/assessment/modules/module_04/gameplay.tscn")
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

	var targets_container = game_node.get_node("%TargetsContainer") as Control
	var level_lbl = game_node.get_node("%LevelLabel") as Label
	var trials_lbl = game_node.get_node("%TrialsLabel") as Label
	var cue_lbl = game_node.get_node("%CueLabel") as Label

	if not targets_container or not level_lbl or not trials_lbl or not cue_lbl:
		_fail("Essential gameplay UI nodes missing.")
		return

	# 6. Test Level 1 (Introductory) Target Spawning & Depth Discrimination
	print("[TEST] 5. Testing Level 1 (Introductory) Target Spawning & Disparity Discrimination...")
	# Trigger ITI timeout to immediately present stimulus
	game_node._on_iti_timeout()
	await create_timer(0.02).timeout

	if targets_container.get_child_count() != 3:
		_fail("Level 1 should present 3 comparison targets. Found: %d" % targets_container.get_child_count())
		return

	var spec_t0 = game_node.current_trial_spec
	var odd_idx: int = spec_t0["odd_target_index"]
	print("[TEST] Trial 1 Disparity: +%.1f%% | Odd Target Index: %d of %d" % [spec_t0["disparity_pct"], odd_idx, spec_t0["target_count"]])

	# Verify depth disparity difference
	var odd_btn = targets_container.get_node("Target_%d" % odd_idx) as Button
	if not odd_btn:
		_fail("Odd target button not found in targets container.")
		return

	print("[TEST] Odd Target Diameter: %.1f px (Standard: %.1f px)" % [odd_btn.size.x, DepthSensitivityConfig.BASE_TARGET_DIAMETER])
	if odd_btn.size.x <= DepthSensitivityConfig.BASE_TARGET_DIAMETER:
		_fail("Odd depth target should have a larger optic scale than standard target!")
		return

	# 7. Test Touch Selection on Correct Odd Depth Target
	print("[TEST] 6. Testing correct touch selection on odd depth target...")
	await create_timer(0.05).timeout
	odd_btn.pressed.emit()
	await create_timer(0.02).timeout

	if game_node.all_trials_raw.is_empty():
		_fail("Selection was not recorded in all_trials_raw.")
		return

	var trial_1_record = game_node.all_trials_raw[0]
	if not trial_1_record["is_correct"]:
		_fail("Selecting the odd depth target should be recorded as correct.")
		return
	if trial_1_record["response_time_ms"] <= 0:
		_fail("Response time must be > 0 ms.")
		return
	print("[TEST] Recorded Trial 1: RT=%d ms, correct=%s, selected_idx=%d" % [
		trial_1_record["response_time_ms"],
		str(trial_1_record["is_correct"]),
		trial_1_record["selected_index"]
	])

	# Test duplicate tap lockout
	var count_before = game_node.all_trials_raw.size()
	odd_btn.pressed.emit()
	if game_node.all_trials_raw.size() != count_before:
		_fail("Duplicate taps must be locked out during trial resolution!")
		return
	print("[TEST] Verified: Duplicate tap prevented.")

	# Complete remaining trials in Level 1
	print("[TEST] 7. Completing remaining Level 1 trials...")
	while game_node.current_level == 1 and game_node.current_state != game_node.GameState.LEVEL_COMPLETED:
		if game_node.current_state == game_node.GameState.FIXATION_ITI:
			game_node._on_iti_timeout()
		elif game_node.current_state == game_node.GameState.STIMULUS_ACTIVE:
			await create_timer(0.01).timeout
			var cur_odd = game_node.current_trial_spec["odd_target_index"]
			var b = targets_container.get_node_or_null("Target_%d" % cur_odd) as Button
			if b:
				b.pressed.emit()
		await create_timer(0.02).timeout

	if game_node.current_state != game_node.GameState.LEVEL_COMPLETED:
		_fail("Level 1 should reach LEVEL_COMPLETED state.")
		return
	print("[TEST] Verified: Level 1 completed. Modal visible: %s" % str(game_node.level_modal.visible))

	# 8. Advance to Level 2 (Intermediate)
	print("[TEST] 8. Advancing to Level 2 (Intermediate)...")
	var level_modal_btn = game_node.get_node("%LevelModalBtn") as Button
	level_modal_btn.pressed.emit()
	await create_timer(0.05).timeout

	if game_node.current_level != 2:
		_fail("Current level should now be 2.")
		return
	print("[TEST] Verified: Level 2 active.")

	# Complete Level 2 trials
	while game_node.current_level == 2 and game_node.current_state != game_node.GameState.LEVEL_COMPLETED:
		if game_node.current_state == game_node.GameState.FIXATION_ITI:
			game_node._on_iti_timeout()
		elif game_node.current_state == game_node.GameState.STIMULUS_ACTIVE:
			await create_timer(0.01).timeout
			var cur_odd = game_node.current_trial_spec["odd_target_index"]
			var b = targets_container.get_node_or_null("Target_%d" % cur_odd) as Button
			if b:
				b.pressed.emit()
		await create_timer(0.02).timeout

	if game_node.current_state != game_node.GameState.LEVEL_COMPLETED:
		_fail("Level 2 should reach LEVEL_COMPLETED state.")
		return
	print("[TEST] Verified: Level 2 completed.")

	# 9. Advance to Level 3 (Advanced)
	print("[TEST] 9. Advancing to Level 3 (Advanced)...")
	level_modal_btn.pressed.emit()
	await create_timer(0.05).timeout

	if game_node.current_level != 3:
		_fail("Current level should now be 3.")
		return
	print("[TEST] Verified: Level 3 active.")

	# In Level 3: Test wrong target touch & timeout
	# Trial 1: Touch wrong (standard) target
	game_node._on_iti_timeout()
	await create_timer(0.02).timeout
	var cur_odd_l3: int = game_node.current_trial_spec["odd_target_index"]
	var wrong_idx: int = (cur_odd_l3 + 1) % game_node.current_trial_spec["target_count"]
	var wrong_btn = targets_container.get_node_or_null("Target_%d" % wrong_idx) as Button
	if wrong_btn:
		wrong_btn.pressed.emit()
	await create_timer(0.14).timeout # Wait for feedback tween

	var wrong_rec = game_node.all_trials_raw.back()
	if wrong_rec["is_correct"] or wrong_rec["response_code"] != "wrong_target":
		_fail("Selecting a standard target should be recorded as incorrect.")
		return
	print("[TEST] Verified: Standard target touch recorded as incorrect.")

	# Trial 2: Response window timeout
	if game_node.current_state == game_node.GameState.FIXATION_ITI:
		game_node._on_iti_timeout()
	await create_timer(0.02).timeout
	game_node._on_response_window_timeout()
	await create_timer(0.05).timeout

	var missed_rec = game_node.all_trials_raw.back()
	if not missed_rec["is_missed"]:
		_fail("Response timeout should be recorded as missed.")
		return
	print("[TEST] Verified: Response timeout recorded as missed.")

	# Complete remaining Level 3 trials
	while game_node.current_level == 3 and game_node.current_state != game_node.GameState.MODULE_COMPLETED:
		if game_node.current_state == game_node.GameState.FIXATION_ITI:
			game_node._on_iti_timeout()
		elif game_node.current_state == game_node.GameState.STIMULUS_ACTIVE:
			await create_timer(0.01).timeout
			var cur_odd = game_node.current_trial_spec["odd_target_index"]
			var b = targets_container.get_node_or_null("Target_%d" % cur_odd) as Button
			if b:
				b.pressed.emit()
		await create_timer(0.02).timeout

	if game_node.current_state != game_node.GameState.MODULE_COMPLETED:
		_fail("Module 4 should reach MODULE_COMPLETED state.")
		return
	print("[TEST] Verified: Module 4 completed across all 3 levels.")

	# 10. Verify Module 4 Results in AssessmentManager
	print("[TEST] 10. Verifying Module 4 results in AssessmentManager...")
	if not assessment_mgr.has_module_result(4):
		_fail("Module 4 results were not saved in AssessmentManager!")
		return

	var m4_results = assessment_mgr.get_module_result(4)
	print("[TEST] Module 4 Result Keys: %s" % str(m4_results.keys()))

	if m4_results["module_id"] != 4:
		_fail("module_id should be 4.")
		return
	if m4_results["status"] != "completed":
		_fail("status should be 'completed'.")
		return

	print("[TEST] Summary Metrics:")
	print("       - Total Trials: %d (Correct: %d, Missed: %d, Incorrect: %d)" % [
		m4_results["total_trials"],
		m4_results["correct_responses"],
		m4_results["missed_responses"],
		m4_results["incorrect_responses"]
	])
	print("       - Accuracy: %.1f%%" % m4_results["accuracy_percentage"])
	print("       - Average RT: %d ms" % int(m4_results["average_response_time_ms"]))
	print("       - Fastest RT: %d ms | Slowest RT: %d ms" % [
		int(m4_results["fastest_response_time_ms"]),
		int(m4_results["slowest_response_time_ms"])
	])

	# 11. Verify Modules 1, 2, & 3 results remain 100% intact
	if not assessment_mgr.has_module_result(1) or not assessment_mgr.has_module_result(2) or not assessment_mgr.has_module_result(3):
		_fail("Modules 1, 2, or 3 results were overwritten or lost!")
		return
	print("[TEST] Verified: Modules 1, 2, & 3 results remain 100% intact.")

	# 12. Verify Global Timer Continuity
	if assessment_mgr.time_remaining > timer_at_m4_start + 1.0:
		_fail("Assessment timer was reset during Module 4 execution!")
		return
	print("[TEST] Verified: Global assessment timer ran continuously (%s remaining)." % assessment_mgr.get_time_remaining_formatted())

	# 13. Verify Navigation to Module 5 Placeholder
	print("[TEST] 11. Verifying navigation to Module 5 Placeholder...")
	var m5_res = load("res://scenes/modules/module_05_placeholder.tscn")
	if not m5_res:
		_fail("Module 5 placeholder scene does not exist.")
		return

	var m5_node = m5_res.instantiate()
	root.add_child(m5_node)
	await create_timer(0.05).timeout

	var m5_timer_lbl = m5_node.get_node("%TimerLabel") as Label
	if not m5_timer_lbl or m5_timer_lbl.text != assessment_mgr.get_time_remaining_formatted():
		_fail("Module 5 placeholder timer does not match active AssessmentManager timer.")
		return
	print("[TEST] Verified: Module 5 placeholder displays continuous session timer: '%s'" % m5_timer_lbl.text)

	m5_node.queue_free()
	game_node.queue_free()

	print("\n[TEST] ALL MODULE 04 DEPTH SENSITIVITY VERIFICATION CHECKS PASSED PERFECTLY!\n")
	quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST FAILED] " + reason)
	print("[TEST FAILED] " + reason)
	quit(1)

