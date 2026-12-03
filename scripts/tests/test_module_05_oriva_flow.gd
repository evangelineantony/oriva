# ==============================================================================
# ORYVA - MODULE 5 PERCEPTION SPAN (3x3 -> 9x9 + 7 BASE + 2 EXTRA TRIALS) TEST
# File: scripts/tests/test_module_05_oriva_flow.gd
# ==============================================================================
extends SceneTree


func _init() -> void:
	print("\n[TEST] Starting ORIVA Module 5 (Perception Span 3x3->9x9 & 7+2 Trials) Verification...")
	call_deferred("_run_tests")


func _run_tests() -> void:
	var auth = root.get_node_or_null("AuthManager")
	var assessment_mgr = root.get_node_or_null("AssessmentManager")
	var sm = root.get_node_or_null("SceneManager")
	if not auth or not assessment_mgr or not sm:
		_fail("Autoload singletons missing.")
		return

	assessment_mgr.reset_assessment()
	auth.login_async("clinician", "vision123")
	await auth.login_succeeded
	if not auth.is_logged_in():
		_fail("Authentication failed.")
		return

	assessment_mgr.start_assessment_timer()

	# 1. Verify Intro & Demo
	var intro_scene := load(sm.MODULE_5_INSTRUCTION_PATH) as PackedScene
	var intro_node := intro_scene.instantiate()
	root.add_child(intro_node)
	await create_timer(0.05).timeout
	if (intro_node.get_node("%ModuleHeading") as Label).text != "PERCEPTION SPAN":
		_fail("Incorrect Module 5 title.")
		return
	intro_node.queue_free()

	# 2. Active Gameplay: 3 Practice Trials -> Formal 7 Base Trials (perfect recall expands 3x3->9x9!)
	#    + hold slower on Trial 7 & Trial 8 to trigger +2 additional trials (total 9 formal trials!)
	var game_scene := load(sm.MODULE_5_GAMEPLAY_PATH) as PackedScene
	var game_node := game_scene.instantiate()
	root.add_child(game_node)
	await create_timer(0.06).timeout

	var submit_btn := game_node.get_node("%SubmitBtn") as Button

	# Drive 3 Practice trials (fast-forwarding after Trial 1 so test completes rapidly)
	var ps := 0
	while game_node.current_phase == game_node.Phase.PRACTICE and ps < 400:
		ps += 1
		if game_node._practice_completed >= 1:
			if game_node.current_stage == game_node.TrialStage.PRESENT and game_node._presentation_timer.time_left > 0.06:
				game_node._presentation_timer.start(0.05)
			elif game_node.current_stage == game_node.TrialStage.RETENTION and game_node._retention_timer.time_left > 0.06:
				game_node._retention_timer.start(0.05)
		if game_node.current_stage == game_node.TrialStage.RECALL:
			for idx in game_node.current_trial_spec["target_indices"]:
				game_node._cell_buttons[int(idx)].pressed.emit()
			submit_btn.pressed.emit()
		await create_timer(0.04).timeout

	var tw := 0
	while game_node.current_phase != game_node.Phase.FORMAL_TEST and tw < 80:
		await create_timer(0.05).timeout
		tw += 1
	if game_node.current_phase != game_node.Phase.FORMAL_TEST or not game_node._formal_log.is_empty():
		_fail("Practice contaminated _formal_log.")
		return

	# Drive Formal trials: fast on Trials 1-6, intentionally slower (~120ms vs ~20ms) on Trial 7 & Trial 8
	# so slower-than-mean triggers +2 extension trials (Trial 8 & Trial 9)!
	var fs := 0
	var seen_dims := {}
	var delayed_trial := -1
	while not assessment_mgr.has_module_result(5) and fs < 1400:
		fs += 1
		if game_node._formal_completed_count >= 1:
			if game_node.current_stage == game_node.TrialStage.PRESENT and game_node._presentation_timer.time_left > 0.06:
				game_node._presentation_timer.start(0.05)
			elif game_node.current_stage == game_node.TrialStage.RETENTION and game_node._retention_timer.time_left > 0.06:
				game_node._retention_timer.start(0.05)
		if game_node.current_stage == game_node.TrialStage.RECALL:
			var cur_trial_num := int(game_node._formal_completed_count) + 1
			seen_dims[int(game_node.current_trial_spec["grid_dimension"])] = true
			if cur_trial_num >= 7 and cur_trial_num <= 8 and delayed_trial != cur_trial_num:
				delayed_trial = cur_trial_num
				await create_timer(0.16).timeout
				if not is_instance_valid(game_node) or assessment_mgr.has_module_result(5):
					break
			if game_node.current_stage == game_node.TrialStage.RECALL:
				for idx in game_node.current_trial_spec["target_indices"]:
					game_node._cell_buttons[int(idx)].pressed.emit()
				submit_btn.pressed.emit()
		await create_timer(0.03).timeout

	if not assessment_mgr.has_module_result(5):
		_fail("Module 5 result never recorded.")
		return

	var res: Dictionary = assessment_mgr.get_module_result(5)
	if int(res.get("base_trials", 0)) != 7 or int(res.get("additional_trials_added", 0)) != 2 or int(res.get("total_trials", 0)) != 9:
		_fail("Expected 7 base + 2 additional = 9 trials, got: " + str(res))
		return
	if int(res.get("peak_level_reached", 0)) != 7 or int(res.get("peak_grid_dimension", 0)) != 9 or int(res.get("peak_possible_positions", 0)) != 81:
		_fail("Expected expansion to Level 7 (9x9 = 81 positions), got: " + str(res))
		return
	if not seen_dims.has(3) or not seen_dims.has(6) or not seen_dims.has(9):
		_fail("Did not expand across intermediate and 9x9 grids: " + str(seen_dims))
		return
	if int(res.get("practice_trials_excluded", 0)) != 3:
		_fail("Practice exclusion count mismatch.")
		return

	if is_instance_valid(game_node):
		game_node.queue_free()

	# 3. Results screen check
	var res_scene := load(sm.MODULE_5_RESULTS_PATH) as PackedScene
	var res_node := res_scene.instantiate()
	root.add_child(res_node)
	await create_timer(0.05).timeout
	var span_lbl := res_node.get_node("%LevelBreakdownValue") as Label
	if not span_lbl.text.contains("9x9 = 81 pos"):
		_fail("Module 5 Results did not show 9x9=81 span reach: " + span_lbl.text)
		return

	res_node.queue_free()
	assessment_mgr.reset_assessment()
	print("[TEST] ALL ORIVA MODULE 5 PERCEPTION SPAN (9x9 + 7+2) CHECKS PASSED!\n")
	quit(0)


func _fail(reason: String) -> void:
	printerr("[TEST FAIL] ", reason)
	quit(1)
