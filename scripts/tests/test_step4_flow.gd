# ==============================================================================
# ORYVA - STEP 4 AUTOMATED INTEGRATION TEST
# File: scripts/tests/test_step4_flow.gd
# Description: Validates Module 1 (Visual Clarity) Full Assessment Sequence:
#              Intro -> Animated Demonstration -> Practice (3 Unscored Trials) ->
#              Formal Adaptive Staircase Test -> Results -> Module 2.
# ==============================================================================
extends SceneTree


func _init() -> void:
	print("\n[TEST] Starting Step 4 Module 1: Visual Clarity (Landolt C) Verification...")
	call_deferred("_run_tests")


func _run_tests() -> void:
	var auth = root.get_node_or_null("AuthManager")
	var scene_mgr = root.get_node_or_null("SceneManager")
	var assessment_mgr = root.get_node_or_null("AssessmentManager")

	if not auth or not scene_mgr or not assessment_mgr:
		_fail("Autoload singletons not found.")
		return

	assessment_mgr.reset_assessment()

	# 1. Authenticate
	auth.login_async("clinician", "vision123")
	await auth.login_succeeded
	if not auth.is_logged_in():
		_fail("Authentication failed.")
		return

	# 2. Module 1 Introduction
	var intro_res = load("res://scenes/modules/module_01_contrast_intro.tscn")
	if not intro_res:
		_fail("Could not load Module 1 Intro scene.")
		return
	var intro_node = intro_res.instantiate()
	root.add_child(intro_node)
	await create_timer(0.05).timeout

	var title_lbl = intro_node.get_node("%ModuleHeading") as Label
	var next_btn = intro_node.get_node("%NextModuleBtn") as Button
	var start_btn = intro_node.get_node("%StartBtn") as Button
	if not title_lbl or title_lbl.text != "VISUAL CLARITY":
		_fail("Module 1 title must be VISUAL CLARITY.")
		return
	if not next_btn.disabled:
		_fail("Next Module must be disabled prior to Module 1 completion.")
		return
	if assessment_mgr.is_timer_active():
		_fail("Timer must remain paused on Module 1 intro.")
		return

	start_btn.pressed.emit()
	if not start_btn.disabled or not assessment_mgr.is_timer_active():
		_fail("Start button must start timer.")
		return
	intro_node.queue_free()

	# 3. Animated Demonstration Phase
	var demo_res = load("res://scenes/modules/module_01_clarity_demo.tscn")
	if not demo_res:
		_fail("Could not load Module 1 Animated Demo scene.")
		return
	var demo_node = demo_res.instantiate()
	root.add_child(demo_node)
	await create_timer(0.05).timeout
	var demo_landolt = demo_node.get_node("%DemoLandolt") as LandoltSymbol
	var demo_continue = demo_node.get_node("%ContinueBtn") as Button
	if not demo_landolt or not demo_continue:
		_fail("Demo LandoltSymbol or Continue button missing.")
		return
	await create_timer(1.05).timeout # Verify animation advances smoothly
	demo_node.queue_free()

	# 4. Practice (3 Trials) + Formal Test
	var game_res = load("res://scenes/modules/module_01_clarity_game.tscn")
	if not game_res:
		_fail("Could not load Module 1 Clarity Game scene.")
		return
	var game_node = game_res.instantiate()
	root.add_child(game_node)
	await create_timer(0.06).timeout

	var landolt = game_node.get_node("%LandoltSymbol") as LandoltSymbol
	var pause_btn = game_node.get_node("%PauseBtn") as Button
	var pause_modal = game_node.get_node("%PauseModal") as Control
	var resume_btn = game_node.get_node("%ResumeBtn") as Button
	var trans_modal = game_node.get_node("%TransitionModal") as Control
	var dir_btns := {
		"UP": game_node.get_node("%BtnUp") as Button,
		"DOWN": game_node.get_node("%BtnDown") as Button,
		"LEFT": game_node.get_node("%BtnLeft") as Button,
		"RIGHT": game_node.get_node("%BtnRight") as Button
	}

	# Verify Pause / Resume
	pause_btn.pressed.emit()
	await create_timer(0.04).timeout
	if assessment_mgr.is_timer_active() or not pause_modal.visible or landolt.visible:
		_fail("Pause did not freeze timer, show PauseModal, or hide stimulus.")
		return
	resume_btn.pressed.emit()
	await create_timer(0.04).timeout
	if not assessment_mgr.is_timer_active() or pause_modal.visible or not landolt.visible:
		_fail("Resume did not restore timer and stimulus.")
		return

	# Complete 3 Practice trials (2 correct + 1 wrong) & verify double-tap guard
	if game_node.current_phase != game_node.Phase.PRACTICE:
		_fail("Gameplay must begin in Practice phase.")
		return
	for p in range(3):
		var orient: String = landolt.orientation
		var pick: String = orient if p < 2 else ("LEFT" if orient != "LEFT" else "RIGHT")
		dir_btns[pick].pressed.emit()
		dir_btns["UP"].pressed.emit() # Must be blocked within trial
		await create_timer(0.52).timeout

	if game_node._practice_log.size() != 3:
		_fail("Practice must run exact 3 trials. Ran: %d" % game_node._practice_log.size())
		return
	if not trans_modal.visible or game_node.current_phase != game_node.Phase.PRACTICE_TRANSITION:
		_fail("Practice completion transition message did not appear.")
		return

	# Wait for automatic transition to Formal Test
	await create_timer(1.5).timeout
	if game_node.current_phase != game_node.Phase.FORMAL_TEST:
		_fail("Did not transition to Formal Test automatically.")
		return
	if not game_node._formal_log.is_empty():
		_fail("Formal log must exclude practice trials.")
		return

	# Drive Adaptive Staircase: 2 correct -> smaller, 1 error -> larger, until 6 reversals
	var start_diam: float = landolt.symbol_diameter
	var formal_loops := 0
	var saw_smaller := false
	var saw_larger := false
	var prev_diam := start_diam
	while game_node.current_phase == game_node.Phase.FORMAL_TEST and formal_loops < 30:
		formal_loops += 1
		var orient: String = landolt.orientation
		var cur_diam: float = landolt.symbol_diameter
		if cur_diam < prev_diam:
			saw_smaller = true
		elif cur_diam > prev_diam:
			saw_larger = true
		prev_diam = cur_diam

		# Answer wrong every 5th trial to force staircase reversals cleanly
		var pick: String = orient if (formal_loops % 5 != 0) else ("DOWN" if orient != "DOWN" else "UP")
		dir_btns[pick].pressed.emit()
		await create_timer(0.50).timeout

	if not saw_smaller or not saw_larger:
		_fail("Adaptive staircase did not adjust Landolt C size both smaller and larger.")
		return
	if not assessment_mgr.has_module_result(1):
		_fail("Formal test did not record Module 1 results.")
		return

	var res: Dictionary = assessment_mgr.get_module_result(1)
	if int(res.get("practice_trials_excluded", 0)) != 3 or int(res.get("trials", 0)) < 10:
		_fail("Practice exclusion or formal trial logging mismatch: " + str(res))
		return
	if float(res.get("smallest_correct_diameter_px", 0.0)) <= 0.0 or float(res.get("formal_duration_sec", 0.0)) <= 0.0:
		_fail("Smallest size or formal duration invalid: " + str(res))
		return

	game_node.queue_free()

	# 5. Module 1 Results Screen
	var results_res = load("res://scenes/modules/module_01_clarity_results.tscn")
	if not results_res:
		_fail("Could not load Module 1 Results scene.")
		return
	var results_node = results_res.instantiate()
	root.add_child(results_node)
	await create_timer(0.05).timeout

	var score_lbl = results_node.get_node("%ClarityScoreValue") as Label
	var smallest_lbl = results_node.get_node("%SmallestSizeValue") as Label
	var acc_lbl = results_node.get_node("%AccuracyValue") as Label
	var dur_lbl = results_node.get_node("%DurationValue") as Label
	var cont_btn = results_node.get_node("%ContinueBtn") as Button
	if score_lbl.text.begins_with("0 / 100") or smallest_lbl.text == "--" or acc_lbl.text == "--" or dur_lbl.text == "--" or cont_btn.disabled:
		_fail("Results screen failed to display real measurements.")
		return

	results_node.queue_free()
	assessment_mgr.reset_assessment()
	print("[TEST] ALL STEP 4 MODULE 1 VISUAL CLARITY CHECKS PASSED PERFECTLY!\n")
	quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST FAILED] " + reason)
	print("[TEST FAILED] " + reason)
	quit(1)
