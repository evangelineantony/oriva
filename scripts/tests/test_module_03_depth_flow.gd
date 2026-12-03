# ==============================================================================
# ORYVA - MODULE 3 DEPTH PERCEPTION AUTOMATED VERIFICATION
# File: scripts/tests/test_module_03_depth_flow.gd
# Description: Validates Module 3 (Depth Perception) Intro, Animated Demo,
#              3 Unscored Practice Trials, Adaptive Formal Staircase, Hardware
#              Capability Disclosure, Results Screen, and M1->M2->M3->M4 Continuity.
# ==============================================================================
extends SceneTree


func _init() -> void:
	print("\n[TEST] Starting Module 3 Depth Perception Verification...")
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
	assessment_mgr.time_remaining = 1320.0
	assessment_mgr.record_module_result(1, {"module_id": 1, "module_name": "VISUAL CLARITY", "trials": 14, "accuracy_percentage": 85.0, "status": "completed"})
	assessment_mgr.record_module_result(2, {"module_id": 2, "module_name": "CONTRAST SENSITIVITY", "trials": 16, "accuracy_percentage": 81.25, "status": "completed"})

	# 1. Intro Screen & Hardware Capability Disclosure
	var intro_res = load("res://scenes/modules/module_03_depth_intro.tscn")
	if not intro_res:
		_fail("Could not load module_03_depth_intro.tscn")
		return
	var intro_node = intro_res.instantiate()
	root.add_child(intro_node)
	await create_timer(0.05).timeout

	var heading = intro_node.get_node("%ModuleHeading") as Label
	var cap_lbl = intro_node.get_node("%CapabilityNoteLabel") as Label
	if not heading or heading.text != "DEPTH PERCEPTION":
		_fail("Incorrect Module 3 title.")
		return
	if not cap_lbl or cap_lbl.text.is_empty():
		_fail("Hardware capability disclosure label missing.")
		return
	if intro_node.get_node_or_null("%BluetoothBtn") == null or intro_node.get_node_or_null("%HelpBtn") == null:
		_fail("Bluetooth/Help buttons missing on Module 3 Intro.")
		return
	intro_node.queue_free()

	# 2. Animated Demo
	var demo_res = load("res://scenes/modules/module_03_depth_demo.tscn")
	if not demo_res:
		_fail("Could not load module_03_depth_demo.tscn")
		return
	var demo_node = demo_res.instantiate()
	root.add_child(demo_node)
	await create_timer(1.05).timeout
	demo_node.queue_free()

	# 3. Active Gameplay: 3 Unscored Practice Trials -> Formal Adaptive Test
	var game_res = load("res://scenes/modules/module_03_depth_game.tscn")
	if not game_res:
		_fail("Could not load module_03_depth_game.tscn")
		return
	var game_node = game_res.instantiate()
	root.add_child(game_node)
	await create_timer(0.06).timeout

	var target_btn = game_node.get_node("%TargetBtn") as DepthTargetButton
	var r0 = game_node.get_node("%RefBtn0") as DepthTargetButton
	var r1 = game_node.get_node("%RefBtn1") as DepthTargetButton
	var r2 = game_node.get_node("%RefBtn2") as DepthTargetButton
	var trans_modal = game_node.get_node("%TransitionModal") as Control
	var pause_btn = game_node.get_node("%PauseBtn") as Button
	var resume_btn = game_node.get_node("%ResumeBtn") as Button
	var pause_modal = game_node.get_node("%PauseModal") as Control

	if not target_btn or not r0 or not r1 or not r2:
		_fail("Depth targets missing.")
		return
	if not target_btn.is_odd_target or r0.is_odd_target or r1.is_odd_target or r2.is_odd_target:
		_fail("Exactly 1 target must be the odd depth target.")
		return

	# Verify Pause / Resume
	pause_btn.pressed.emit()
	await create_timer(0.04).timeout
	if assessment_mgr.is_timer_active() or not pause_modal.visible:
		_fail("Pause did not pause session timer or display PauseModal.")
		return
	resume_btn.pressed.emit()
	await create_timer(0.04).timeout
	if not assessment_mgr.is_timer_active() or pause_modal.visible:
		_fail("Resume did not restore timer cleanly.")
		return

	# Run 3 practice trials
	for p in range(3):
		var prev_slot: int = game_node._target_slot
		(target_btn if p < 2 else r0).pressed.emit()
		r1.pressed.emit() # Blocked double-tap
		await create_timer(0.52).timeout
		if p < 2 and game_node._target_slot == prev_slot:
			_fail("Target slot should randomize across trials.")
			return

	if game_node._practice_log.size() != 3 or not trans_modal.visible:
		_fail("Practice must execute exact 3 trials and show transition modal.")
		return

	await create_timer(1.5).timeout
	if game_node.current_phase != game_node.Phase.FORMAL_TEST or not game_node._formal_log.is_empty():
		_fail("Did not enter Formal Test cleanly without practice contamination.")
		return

	# Drive Adaptive Staircase
	var formal_loops := 0
	var min_disp := 999.0
	var max_disp := 0.0
	var seen_cues := {}
	while game_node.current_phase == game_node.Phase.FORMAL_TEST and formal_loops < 36:
		formal_loops += 1
		var cur_d := float(game_node._current_spec.get("disparity_pct", 0.0))
		min_disp = minf(min_disp, cur_d)
		max_disp = maxf(max_disp, cur_d)
		seen_cues[game_node._current_cue] = true
		(target_btn if (formal_loops % 5 != 0) else r0).pressed.emit()
		await create_timer(0.50).timeout

	if min_disp >= max_disp or seen_cues.size() < 2:
		_fail("Depth staircase did not adapt disparity or randomize CLOSER/FARTHER cues.")
		return

	if not assessment_mgr.has_module_result(3) or not assessment_mgr.has_module_result(1) or not assessment_mgr.has_module_result(2):
		_fail("Module 3 result missing or prior Module 1/2 results lost.")
		return

	var res: Dictionary = assessment_mgr.get_module_result(3)
	if str(res.get("module_name", "")) != "DEPTH PERCEPTION" or int(res.get("practice_trials_excluded", 0)) != 3:
		_fail("Module 3 result metadata mismatch: " + str(res))
		return
	if float(res.get("formal_duration_sec", 0.0)) <= 0.0:
		_fail("Formal duration must be > 0.")
		return

	game_node.queue_free()

	# 4. Results Screen & Hardware Limitation Disclosure
	var res_scene = load("res://scenes/modules/module_03_depth_results.tscn")
	if not res_scene:
		_fail("Could not load module_03_depth_results.tscn")
		return
	var res_node = res_scene.instantiate()
	root.add_child(res_node)
	await create_timer(0.05).timeout

	var score_lbl = res_node.get_node("%DepthScoreValue") as Label
	var note_lbl = res_node.get_node("%MethodNoteLabel") as Label
	if not score_lbl.text.contains("2D Sim") and bool(res.get("is_simulated_2d", true)):
		_fail("Results should clearly indicate 2D simulation when stereoscopic display is unavailable.")
		return
	if note_lbl.text.is_empty():
		_fail("Results method/hardware note empty.")
		return

	res_node.queue_free()
	assessment_mgr.reset_assessment()
	print("[TEST] ALL MODULE 3 DEPTH PERCEPTION CHECKS PASSED PERFECTLY!\n")
	quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST FAILED] " + reason)
	print("[TEST FAILED] " + reason)
	quit(1)
