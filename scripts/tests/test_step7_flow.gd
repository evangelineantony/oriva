# ==============================================================================
# ORYVA - STEP 7 AUTOMATED INTEGRATION TEST
# File: scripts/tests/test_step7_flow.gd
# Description: Validates Module 2 (Contrast Sensitivity) Complete Phase Sequence:
#              Animated Demo -> Practice (3 unscored) -> Adaptive Formal Test ->
#              Results Screen & Module 1 Result Preservation.
# ==============================================================================
extends SceneTree


func _init() -> void:
	print("\n[TEST] Starting Step 7 Module 2: Contrast Sensitivity Gameplay Verification...")
	call_deferred("_run_tests")


func _run_tests() -> void:
	var auth = root.get_node_or_null("AuthManager")
	var assessment_mgr = root.get_node_or_null("AssessmentManager")
	if not auth or not assessment_mgr:
		_fail("Autoload singletons missing.")
		return

	assessment_mgr.reset_assessment()
	auth.login_async("athlete", "train4win")
	await auth.login_succeeded
	if not auth.is_logged_in():
		_fail("Authentication failed.")
		return

	assessment_mgr.start_assessment_timer()
	assessment_mgr.time_remaining = 1400.0
	assessment_mgr.record_module_result(1, {
		"module_id": 1,
		"module_name": "VISUAL CLARITY",
		"trials": 16,
		"accuracy_percentage": 87.5,
		"status": "completed"
	})

	# 1. Animated Demo scene
	var demo_res = load("res://scenes/modules/module_02_contrast_demo.tscn")
	if not demo_res:
		_fail("Could not load module_02_contrast_demo.tscn")
		return
	var demo_node = demo_res.instantiate()
	root.add_child(demo_node)
	await create_timer(1.05).timeout
	demo_node.queue_free()

	# 2. Practice (3 Trials) + Formal Adaptive Test
	var game_res = load("res://scenes/modules/module_02_contrast_game.tscn")
	if not game_res:
		_fail("Could not load module_02_contrast_game.tscn")
		return
	var game_node = game_res.instantiate()
	root.add_child(game_node)
	await create_timer(0.06).timeout

	var target_btn = game_node.get_node("%TargetBtn") as ContrastCircleButton
	var d0 = game_node.get_node("%DistractorBtn0") as ContrastCircleButton
	var d1 = game_node.get_node("%DistractorBtn1") as ContrastCircleButton
	var d2 = game_node.get_node("%DistractorBtn2") as ContrastCircleButton
	var trans_modal = game_node.get_node("%TransitionModal") as Control
	var bt_btn = game_node.get_node("%BluetoothBtn") as Button
	var help_btn = game_node.get_node("%HelpBtn") as Button

	if not target_btn or not d0 or not d1 or not d2 or not bt_btn or not help_btn:
		_fail("4-AFC circles or utility buttons missing.")
		return
	if not target_btn.is_target_pattern or d0.is_target_pattern or d1.is_target_pattern or d2.is_target_pattern:
		_fail("Exactly 1 circle must carry concentric pattern.")
		return

	# Complete 3 Practice trials
	for p in range(3):
		var prev_slot: int = game_node._target_slot
		(target_btn if p < 2 else d0).pressed.emit()
		d1.pressed.emit() # Double-tap blocked
		await create_timer(0.52).timeout
		if p < 2 and game_node._target_slot == prev_slot:
			_fail("Target slot must move between practice trials.")
			return

	if game_node._practice_log.size() != 3 or not trans_modal.visible:
		_fail("Practice must execute 3 trials and show transition notice.")
		return

	await create_timer(1.5).timeout
	if game_node.current_phase != game_node.Phase.FORMAL_TEST or not game_node._formal_log.is_empty():
		_fail("Did not enter Formal Test cleanly without practice contamination.")
		return

	# Drive adaptive staircase until 6 reversals complete
	var formal_loops := 0
	var min_delta := 1.0
	var max_delta := 0.0
	while game_node.current_phase == game_node.Phase.FORMAL_TEST and formal_loops < 30:
		formal_loops += 1
		var cur_d: float = target_btn.ring_contrast_delta
		min_delta = minf(min_delta, cur_d)
		max_delta = maxf(max_delta, cur_d)
		(target_btn if (formal_loops % 5 != 0) else d0).pressed.emit()
		await create_timer(0.50).timeout

	if min_delta >= max_delta:
		_fail("Contrast staircase did not adapt contrast levels.")
		return
	if not assessment_mgr.has_module_result(2) or not assessment_mgr.has_module_result(1):
		_fail("Module 2 result missing or Module 1 result overwritten.")
		return

	var res: Dictionary = assessment_mgr.get_module_result(2)
	if int(res.get("practice_trials_excluded", 0)) != 3 or int(res.get("trials", 0)) < 10:
		_fail("Practice exclusion or formal count invalid: " + str(res))
		return

	game_node.queue_free()

	# 3. Module 2 Results Screen
	var res_scene = load("res://scenes/modules/module_02_contrast_results.tscn")
	if not res_scene:
		_fail("Could not load module_02_contrast_results.tscn")
		return
	var res_node = res_scene.instantiate()
	root.add_child(res_node)
	await create_timer(0.05).timeout

	if (res_node.get_node("%ContrastScoreValue") as Label).text.begins_with("0 / 100"):
		_fail("Module 2 results screen failed to show score.")
		return
	res_node.queue_free()

	assessment_mgr.reset_assessment()
	print("[TEST] ALL STEP 7 CONTRAST SENSITIVITY CHECKS PASSED PERFECTLY!\n")
	quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST FAILED] " + reason)
	print("[TEST FAILED] " + reason)
	quit(1)
