# ==============================================================================
# ORYVA - MODULE 4 NEAR-FAR QUICKNESS (11 LEVELS + 2-FAILURE STOP) TEST
# File: scripts/tests/test_module_04_oriva_flow.gd
# ==============================================================================
extends SceneTree


func _init() -> void:
	print("\n[TEST] Starting ORIVA Module 4 (Near-Far Quickness - 11 Levels) Verification...")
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
	assessment_mgr.record_module_result(3, {"module_id": 3, "module_name": "DEPTH PERCEPTION", "status": "completed"})

	# 1. Config & Difficulty Curve Validation across all 11 levels
	var prev_win := 99.0
	var prev_far := 999.0
	for lvl in range(1, 12):
		var c := OrivaNearFarConfig.get_level_data(lvl)
		if float(c["response_window"]) >= prev_win:
			_fail("Response window must progressively decrease at level %d." % lvl)
			return
		if float(c["far_tile_px"]) > prev_far:
			_fail("Far target size must not grow easier at level %d." % lvl)
			return
		prev_win = float(c["response_window"])
		prev_far = float(c["far_tile_px"])

	# 2. Intro & Demo Check
	var intro_scene := load(sm.MODULE_4_INSTRUCTION_PATH) as PackedScene
	var intro_node := intro_scene.instantiate()
	root.add_child(intro_node)
	await create_timer(0.05).timeout
	var heading := intro_node.get_node("%ModuleHeading") as Label
	if not heading or heading.text != "NEAR-FAR QUICKNESS":
		_fail("Module 4 Intro title must be NEAR-FAR QUICKNESS.")
		return
	intro_node.queue_free()

	var demo_scene := load(sm.MODULE_4_DEMO_PATH) as PackedScene
	var demo_node := demo_scene.instantiate()
	root.add_child(demo_node)
	await create_timer(0.3).timeout
	demo_node.queue_free()

	# 3. Gameplay Pass A: Verify 3 practice trials + Level 1 pass + 2 consecutive failures at Level 2 stops assessment!
	var game_scene := load(sm.MODULE_4_GAMEPLAY_PATH) as PackedScene
	var game_node := game_scene.instantiate()
	root.add_child(game_node)
	await create_timer(0.06).timeout

	# Drive 3 practice switches
	for p in range(3):
		var w := 0
		while not game_node._switch_active and w < 60:
			await create_timer(0.04).timeout
			w += 1
		if not game_node._switch_active:
			_fail("Practice switch %d did not activate." % (p + 1))
			return
		var sp: Dictionary = game_node._active_switch_spec
		var arr: Array = game_node._far_buttons if str(sp["plane"]) == "FAR" else game_node._near_buttons
		arr[int(sp["slot_index"])].pressed.emit()

	var tw := 0
	while game_node.current_phase != game_node.Phase.FORMAL_TEST and tw < 80:
		await create_timer(0.05).timeout
		tw += 1
	if game_node.current_phase != game_node.Phase.FORMAL_TEST or not game_node._formal_log.is_empty():
		_fail("Practice trials must not contaminate _formal_log.")
		return

	var lvl_modal_btn := game_node.get_node("%LevelModalBtn") as Button
	var loops := 0
	while not assessment_mgr.has_module_result(4) and loops < 800:
		loops += 1
		if game_node.current_phase == game_node.Phase.LEVEL_MODAL:
			lvl_modal_btn.pressed.emit()
		elif game_node._switch_active and not game_node._switch_locked:
			var sp: Dictionary = game_node._active_switch_spec
			var plane := str(sp["plane"])
			var slot := int(sp["slot_index"])
			var arr: Array = game_node._far_buttons if plane == "FAR" else game_node._near_buttons
			if game_node.current_level == 1:
				# Pass Level 1 accurately
				arr[slot].pressed.emit()
			else:
				# Trigger intentional wrong target at Level 2 (fails Attempt 1 & Attempt 2 consecutively -> stops!)
				var wrong_slot := (slot + 1) % arr.size()
				arr[wrong_slot].pressed.emit()
		await create_timer(0.03).timeout

	if not assessment_mgr.has_module_result(4):
		_fail("Module 4 failed to stop & save after 2 consecutive failures at Level 2.")
		return

	var res: Dictionary = assessment_mgr.get_module_result(4)
	if str(res.get("module_name", "")) != "NEAR-FAR QUICKNESS":
		_fail("Unexpected module_name: " + str(res))
		return
	if int(res.get("highest_completed_level", -1)) != 1:
		_fail("Expected highest_completed_level == 1 after stopping at L2, got: " + str(res))
		return
	if int(res.get("practice_trials_excluded", 0)) != 3 or int(res.get("incorrect_responses", 0)) < 2:
		_fail("Expected practice_trials_excluded=3 and recorded errors: " + str(res))
		return
	if not str(res.get("stopping_reason", "")).contains("Level 2"):
		_fail("Stopping reason did not report 2 consecutive failures at Level 2: " + str(res))
		return

	if is_instance_valid(game_node):
		game_node.queue_free()

	# 4. Results UI check
	var res_scene := load(sm.MODULE_4_RESULTS_PATH) as PackedScene
	var res_node := res_scene.instantiate()
	root.add_child(res_node)
	await create_timer(0.05).timeout
	var hi_lbl := res_node.get_node("%HighestLevelValue") as Label
	if not hi_lbl.text.contains("Level 1 / 11"):
		_fail("Module 4 Results UI did not display Highest Completed Level cleanly: " + hi_lbl.text)
		return

	res_node.queue_free()
	assessment_mgr.reset_assessment()
	print("[TEST] ALL ORIVA MODULE 4 NEAR-FAR QUICKNESS CHECKS PASSED!\n")
	quit(0)


func _fail(reason: String) -> void:
	printerr("[TEST FAIL] ", reason)
	quit(1)
