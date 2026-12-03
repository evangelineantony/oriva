# ==============================================================================
# ORYVA - MODULE 7 REACTION TIME (TWO-RING LIFT & REPLACE, ORIVA) TEST
# File: scripts/tests/test_module_07_oriva_flow.gd
# ==============================================================================
extends SceneTree


func _init() -> void:
	print("\n[TEST] Starting ORIVA Module 7 (Reaction Time Two-Ring Lift & Replace) Verification...")
	call_deferred("_run_tests")


func _run_tests() -> void:
	var auth = root.get_node_or_null("AuthManager")
	var assessment_mgr = root.get_node_or_null("AssessmentManager")
	var sm = root.get_node_or_null("SceneManager")
	if not auth or not assessment_mgr or not sm:
		_fail("Autoload singletons missing.")
		return

	if sm.MODULE_7_INSTRUCTION_PATH != "res://scenes/modules/module_07_rt_intro.tscn" \
		or sm.MODULE_7_DEMO_PATH != "res://scenes/modules/module_07_rt_demo.tscn" \
		or sm.MODULE_7_GAMEPLAY_PATH != "res://scenes/modules/module_07_rt_game.tscn" \
		or sm.MODULE_7_RESULTS_PATH != "res://scenes/modules/module_07_rt_results.tscn":
		_fail("SceneManager MODULE_7_* paths mismatch.")
		return

	assessment_mgr.reset_assessment()
	auth.login_async("clinician", "vision123")
	await auth.login_succeeded
	assessment_mgr.start_assessment_timer()
	assessment_mgr.record_module_result(6, {"module_id": 6, "module_name": "MULTIPLE OBJECT TRACKING", "status": "completed"})

	# 1. Intro & Demo
	var intro := (load(sm.MODULE_7_INSTRUCTION_PATH) as PackedScene).instantiate()
	root.add_child(intro)
	await create_timer(0.05).timeout
	if (intro.get_node("%ModuleHeading") as Label).text != "REACTION TIME":
		_fail("Module 7 heading mismatch.")
		return
	intro.queue_free()

	var demo := (load(sm.MODULE_7_DEMO_PATH) as PackedScene).instantiate()
	root.add_child(demo)
	await create_timer(0.4).timeout
	demo.queue_free()

	# 2. Gameplay: 3 Practice Trials -> Transition -> Early Lift Check -> 3 Formal Trials
	var game_node := (load(sm.MODULE_7_GAMEPLAY_PATH) as PackedScene).instantiate()
	root.add_child(game_node)
	await create_timer(0.06).timeout

	var left_ring: OrivaRtRing = game_node.get_node("%LeftRing")
	var right_ring: OrivaRtRing = game_node.get_node("%RightRing")

	# Execute 3 Practice Trials cleanly
	for p in range(3):
		var w := 0
		while game_node.current_stage != game_node.TrialStage.HOLD_PROMPT and w < 60:
			await create_timer(0.04).timeout
			w += 1
		if game_node.current_stage != game_node.TrialStage.HOLD_PROMPT:
			_fail("Practice trial %d did not reach HOLD_PROMPT." % (p + 1))
			return
		var hold_r := left_ring if (p % 2 == 0) else right_ring
		var targ_r := right_ring if (p % 2 == 0) else left_ring
		hold_r.ring_pressed.emit(hold_r.ring_index)
		while game_node.current_stage == game_node.TrialStage.ARMED_WAITING:
			await create_timer(0.05).timeout
		if game_node.current_stage != game_node.TrialStage.STIMULUS_ACTIVE:
			_fail("Stimulus did not become active in practice %d." % (p + 1))
			return
		await create_timer(0.06).timeout
		hold_r.ring_released.emit(hold_r.ring_index)
		targ_r.ring_pressed.emit(targ_r.ring_index)

	var tw := 0
	while game_node.current_phase != game_node.Phase.FORMAL_TEST and tw < 80:
		await create_timer(0.05).timeout
		tw += 1
	if game_node.current_phase != game_node.Phase.FORMAL_TEST or not game_node._formal_log.is_empty():
		_fail("Practice trials contaminated formal metrics.")
		return

	# Verify Early Lift detection before Stimulus turns Red!
	left_ring.ring_pressed.emit(0)
	await create_timer(0.15).timeout
	left_ring.ring_released.emit(0)
	if int(game_node._formal_early_lifts) != 1:
		_fail("Premature release was not counted as an early lift.")
		return

	# Complete 3 Formal Trials
	var safety := 0
	var delays := []
	while not assessment_mgr.has_module_result(7) and safety < 800:
		safety += 1
		if game_node.current_stage == game_node.TrialStage.HOLD_PROMPT:
			var hold_idx := int(game_node._formal_completed) % 2
			var hold_r := left_ring if hold_idx == 0 else right_ring
			hold_r.ring_pressed.emit(hold_idx)
			delays.append(game_node._current_delay)
		elif game_node.current_stage == game_node.TrialStage.STIMULUS_ACTIVE:
			var hold_r := left_ring if game_node._held_ring == 0 else right_ring
			var targ_r := left_ring if game_node._target_ring == 0 else right_ring
			await create_timer(0.08 + float(game_node._formal_completed) * 0.04).timeout
			if not is_instance_valid(game_node) or assessment_mgr.has_module_result(7):
				break
			hold_r.ring_released.emit(hold_r.ring_index)
			targ_r.ring_pressed.emit(targ_r.ring_index)
		await create_timer(0.04).timeout

	if not assessment_mgr.has_module_result(7):
		_fail("Module 7 result never recorded.")
		return

	var res: Dictionary = assessment_mgr.get_module_result(7)
	if str(res.get("module_name", "")) != "REACTION TIME" or int(res.get("total_trials", 0)) != 3 or int(res.get("valid_responses", 0)) != 3:
		_fail("Expected 3 valid formal RT trials, got: " + str(res))
		return
	if float(res.get("trial_1_rt_ms", -1.0)) <= 0.0 or float(res.get("trial_2_rt_ms", -1.0)) <= 0.0 or float(res.get("trial_3_rt_ms", -1.0)) <= 0.0:
		_fail("All 3 formal trial RTs must be positive measured numbers: " + str(res))
		return
	if int(res.get("early_lifts", 0)) != 1 or int(res.get("practice_trials_excluded", 0)) != 3:
		_fail("Early lift or practice exclusion mismatch: " + str(res))
		return
	if not assessment_mgr.has_module_result(6):
		_fail("Prior Module 6 result lost.")
		return

	if is_instance_valid(game_node):
		game_node.queue_free()

	# 3. Results screen check
	var res_node := (load(sm.MODULE_7_RESULTS_PATH) as PackedScene).instantiate()
	root.add_child(res_node)
	await create_timer(0.05).timeout
	var t1_lbl := res_node.get_node("%Trial1Value") as Label
	var err_lbl := res_node.get_node("%ErrorsValue") as Label
	if not t1_lbl.text.contains("ms") or not err_lbl.text.contains("1 total"):
		_fail("Module 7 Results UI did not display trial RTs / error count: t1='%s' err='%s'" % [t1_lbl.text, err_lbl.text])
		return

	res_node.queue_free()
	assessment_mgr.reset_assessment()
	print("[TEST] ALL ORIVA MODULE 7 REACTION TIME CHECKS PASSED!\n")
	quit(0)


func _fail(reason: String) -> void:
	printerr("[TEST FAIL] ", reason)
	quit(1)
