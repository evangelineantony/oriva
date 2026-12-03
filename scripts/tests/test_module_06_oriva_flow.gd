# ==============================================================================
# ORYVA - MODULE 6 MULTIPLE OBJECT TRACKING (ORIVA 60:30:10 4-STAGE) TEST
# File: scripts/tests/test_module_06_oriva_flow.gd
# ==============================================================================
extends SceneTree


func _init() -> void:
	print("\n[TEST] Starting ORIVA Module 6 (Multiple Object Tracking) 4-Stage Verification...")
	call_deferred("_run_tests")


func _run_tests() -> void:
	var auth = root.get_node_or_null("AuthManager")
	var assessment_mgr = root.get_node_or_null("AssessmentManager")
	var sm = root.get_node_or_null("SceneManager")
	if not auth or not assessment_mgr or not sm:
		_fail("Autoload singletons missing.")
		return

	if sm.MODULE_6_INSTRUCTION_PATH != "res://scenes/modules/module_06_mot_intro.tscn" \
		or sm.MODULE_6_DEMO_PATH != "res://scenes/modules/module_06_mot_demo.tscn" \
		or sm.MODULE_6_GAMEPLAY_PATH != "res://scenes/modules/module_06_mot_game.tscn" \
		or sm.MODULE_6_RESULTS_PATH != "res://scenes/modules/module_06_mot_results.tscn":
		_fail("SceneManager MODULE_6_* paths mismatch.")
		return

	assessment_mgr.reset_assessment()
	auth.login_async("clinician", "vision123")
	await auth.login_succeeded
	assessment_mgr.start_assessment_timer()
	assessment_mgr.record_module_result(5, {"module_id": 5, "module_name": "PERCEPTION SPAN", "status": "completed"})

	# 1. Intro + Demo
	var intro := (load(sm.MODULE_6_INSTRUCTION_PATH) as PackedScene).instantiate()
	root.add_child(intro)
	await create_timer(0.05).timeout
	if (intro.get_node("%ModuleHeading") as Label).text != "MULTIPLE OBJECT TRACKING":
		_fail("Module 6 heading mismatch.")
		return
	intro.queue_free()

	var demo := (load(sm.MODULE_6_DEMO_PATH) as PackedScene).instantiate()
	root.add_child(demo)
	await create_timer(0.4).timeout
	demo.queue_free()

	# 2. Gameplay: 3 Practice -> Transition -> 14 Adaptive Formal Trials (Window size 2, Levels 1..6)
	var game_node := (load(sm.MODULE_6_GAMEPLAY_PATH) as PackedScene).instantiate()
	root.add_child(game_node)
	await create_timer(0.06).timeout

	var confirm_btn := game_node.get_node("%ConfirmBtn") as Button

	# Practice: verify initial real motion renders smoothly on Trial 1 then accelerate subsequent delays
	var safety := 0
	while game_node.current_phase == game_node.Phase.PRACTICE and safety < 800:
		safety += 1
		if game_node.current_stage == game_node.TrialStage.HIGHLIGHT and game_node._practice_completed >= 1:
			if game_node._highlight_timer.time_left > 0.08:
				game_node._highlight_timer.start(0.06)
		elif game_node.current_stage == game_node.TrialStage.MOTION and game_node._practice_completed >= 1:
			if game_node._motion_timer.time_left > 0.10:
				game_node._motion_timer.start(0.08)
		elif game_node.current_stage == game_node.TrialStage.RECALL:
			for b in game_node._balls:
				if b.is_designated_target:
					b.pressed.emit()
			confirm_btn.pressed.emit()
		await create_timer(0.05).timeout

	var tw := 0
	while game_node.current_phase != game_node.Phase.FORMAL_TEST and tw < 80:
		await create_timer(0.05).timeout
		tw += 1
	if game_node.current_phase != game_node.Phase.FORMAL_TEST or not game_node._formal_log.is_empty():
		_fail("Practice contaminated _formal_log.")
		return

	# Formal: hit all targets cleanly across trials 1..12 to verify adaptive escalation L1 -> L6 (14 objs / 5 targets),
	# then inject misses on trials 13..14 to verify adaptive step-down & accurate error logging!
	var injected_wrong := false
	var seen_levels := {}
	var formal_safety := 0
	while not assessment_mgr.has_module_result(6) and formal_safety < 2400:
		formal_safety += 1
		if game_node.current_stage == game_node.TrialStage.HIGHLIGHT and game_node._formal_completed_count >= 1:
			if game_node._highlight_timer.time_left > 0.08:
				game_node._highlight_timer.start(0.06)
		elif game_node.current_stage == game_node.TrialStage.MOTION and game_node._formal_completed_count >= 1:
			if game_node._motion_timer.time_left > 0.10:
				game_node._motion_timer.start(0.08)
		elif game_node.current_stage == game_node.TrialStage.RECALL:
			seen_levels[int(game_node.current_level)] = true
			var exp_objs := int(game_node.current_trial_spec["total_objects"])
			if game_node._balls.size() != exp_objs:
				_fail("Expected %d spheres spawned in MOT formal trial, got %d." % [exp_objs, game_node._balls.size()])
				return
			# Verify all spheres are neutral at start of recall!
			for b in game_node._balls:
				if b.visual_state != OrivaMotBall.BallVisualState.NEUTRAL:
					_fail("Objects must look neutral until selected in Recall.")
					return
			var targets := []
			var decoys := []
			for b in game_node._balls:
				if b.is_designated_target:
					targets.append(b)
				else:
					decoys.append(b)
			if int(game_node._formal_completed_count) >= 12 and not injected_wrong and decoys.size() > 0:
				injected_wrong = true
				for k in range(1, targets.size()):
					targets[k].pressed.emit()
				decoys[0].pressed.emit()
			else:
				for b in targets:
					b.pressed.emit()
			confirm_btn.pressed.emit()
		await create_timer(0.04).timeout

	if not assessment_mgr.has_module_result(6):
		_fail("Module 6 result was never recorded.")
		return

	var res: Dictionary = assessment_mgr.get_module_result(6)
	if str(res.get("module_name", "")) != "MULTIPLE OBJECT TRACKING" or int(res.get("total_trials", 0)) != 14:
		_fail("Unexpected Module 6 summary: " + str(res))
		return
	if int(res.get("difficulty_level_reached", 0)) != 6 or int(res.get("max_possible_level", 0)) != 6:
		_fail("Expected adaptive escalation to Peak Level 6 / 6, got: " + str(res))
		return
	if not seen_levels.has(1) or not seen_levels.has(4) or not seen_levels.has(6):
		_fail("Did not adapt across Levels 1..6: " + str(seen_levels))
		return
	if int(res.get("incorrect_selected", 0)) != 1 or int(res.get("omitted_targets", 0)) != 1:
		_fail("Expected 1 false alarm & 1 omission, got: " + str(res))
		return
	if int(res.get("practice_trials_excluded", 0)) != 3 or not assessment_mgr.has_module_result(5):
		_fail("Practice exclusion or Module 5 preservation failed.")
		return

	if is_instance_valid(game_node):
		game_node.queue_free()

	# 3. Results screen check
	var res_node := (load(sm.MODULE_6_RESULTS_PATH) as PackedScene).instantiate()
	root.add_child(res_node)
	await create_timer(0.05).timeout
	if not (res_node.get_node("%LevelValue") as Label).text.contains("Peak Level 6 / 6"):
		_fail("Module 6 Results did not show Peak Level 6 / 6.")
		return

	res_node.queue_free()
	assessment_mgr.reset_assessment()
	print("[TEST] ALL ORIVA MODULE 6 MULTIPLE OBJECT TRACKING CHECKS PASSED!\n")
	quit(0)


func _fail(reason: String) -> void:
	printerr("[TEST FAIL] ", reason)
	quit(1)
