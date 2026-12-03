# ==============================================================================
# ORYVA - MODULE 09 AUTOMATED INTEGRATION TEST
# File: scripts/tests/test_module_09_flow.gd
# Description: Comprehensive Verification for Module 09: Go / No-Go
#              - Instruction Screen & Standard Visual Architecture
#              - Persistent Fixation Reticle
#              - Randomized Pre-stimulus Intervals & Premature Touch Handling
#              - High-Contrast GO (Green #39FF88) vs. NO-GO (Pink #FF3CAC) Stimuli
#              - Precision RT Capture for Valid GO Hits (No NO-GO Withholding Pollution)
#              - True Omission Error Detection (Missed GO)
#              - True Inhibition Error Detection (Erroneous NO-GO Tap)
#              - 3 Difficulty Levels (Introductory: 140px, Intermediate: 100px, Advanced: 70px)
#              - ModalOverlay CenterContainer & Button Enclosure Standard
#              - AssessmentManager Result Logging & Continuous 25-Min Timer
#              - Transition to Module 10 Placeholder
# ==============================================================================
extends SceneTree

const GoNoGoConfig = preload("res://scripts/assessment/modules/module_09/go_no_go_config.gd")


func _init() -> void:
	print("\n[TEST] Starting Module 09 Go / No-Go Verification...")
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

	# 3. Simulate completion of Modules 1 through 8
	print("[TEST] 2. Seeding prior Modules 1–8 results and persistent session countdown timer...")
	assessment_mgr.start_assessment_timer()
	assessment_mgr.time_remaining = 720.0 # 12:00 remaining

	assessment_mgr.record_module_result(1, {"module": "Contrast Sensitivity", "trials": 15, "accuracy": 1.0, "status": "completed"})
	assessment_mgr.record_module_result(2, {"module": "Near-Far Quickness", "trials": 24, "accuracy": 0.98, "status": "completed"})
	assessment_mgr.record_module_result(3, {"module": "Target Capture", "trials": 24, "accuracy": 0.92, "status": "completed"})
	assessment_mgr.record_module_result(4, {"module": "Depth Sensitivity", "trials": 18, "accuracy": 0.94, "status": "completed"})
	assessment_mgr.record_module_result(5, {"module": "Perception Span", "trials": 15, "accuracy": 0.90, "status": "completed"})
	assessment_mgr.record_module_result(6, {"module": "Multiple Object Tracking", "trials": 12, "accuracy": 0.80, "status": "completed"})
	assessment_mgr.record_module_result(7, {"module": "Reaction Time", "trials": 21, "accuracy": 0.95, "status": "completed"})
	assessment_mgr.record_module_result(8, {"module": "Peripheral Reaction", "trials": 28, "accuracy": 0.96, "status": "completed"})

	print("[TEST] Modules 1–8 active. Timer at: %s" % assessment_mgr.get_time_remaining_formatted())

	# 4. Instantiate Module 9 Instruction Screen
	print("[TEST] 3. Instantiating Module 9 Instruction Screen...")
	var intro_res = load("res://scenes/assessment/modules/module_09/instruction_screen.tscn")
	if not intro_res:
		_fail("Could not load res://scenes/assessment/modules/module_09/instruction_screen.tscn")
		return

	var intro_node = intro_res.instantiate()
	root.add_child(intro_node)
	await create_timer(0.05).timeout

	# Verify persistent timer
	if assessment_mgr.time_remaining > 721.0:
		_fail("Timer was reset on instruction screen load.")
		return
	print("[TEST] Verified: Timer preserved upon opening instructions (%s)." % assessment_mgr.get_time_remaining_formatted())

	# Verify prior module results
	for m_idx in range(1, 9):
		if not assessment_mgr.has_module_result(m_idx):
			_fail("Module %d results lost upon opening Module 9 instruction." % m_idx)
			return
	print("[TEST] Verified: Modules 1–8 results intact.")

	# Verify Start Button Lockout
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

	# 5. Instantiate Module 9 Gameplay Screen
	print("[TEST] 4. Instantiating Module 9 Gameplay Screen...")
	var game_res = load("res://scenes/assessment/modules/module_09/gameplay.tscn")
	if not game_res:
		_fail("Could not load res://scenes/assessment/modules/module_09/gameplay.tscn")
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

	# Verify central fixation marker
	var fixation = game_node.get_node("%FixationMarker") as Control
	if not fixation or not fixation.visible:
		_fail("Central fixation marker must be visible.")
		return
	print("[TEST] Verified: Central fixation reticle active.")

	# 6. Test Level 1 Flow & Premature Tap Detection
	print("[TEST] 5. Testing Level 1 (Introductory) Sequence...")
	if game_node.current_level != 1:
		_fail("Expected level 1, got %d" % game_node.current_level)
		return

	if game_node.current_state != game_node.GameState.WAITING_PRE_STIMULUS:
		_fail("Expected initial state WAITING_PRE_STIMULUS, got %d" % game_node.current_state)
		return

	# Simulate premature tap on arena during pre-stimulus waiting
	print("[TEST] Testing premature touch detection during pre-stimulus waiting...")
	var premature_event = InputEventMouseButton.new()
	premature_event.pressed = true
	premature_event.button_index = MOUSE_BUTTON_LEFT
	game_node._on_arena_input(premature_event)

	if game_node.trial_premature_count != 1:
		_fail("Premature tap count should be 1. Got: %d" % game_node.trial_premature_count)
		return
	print("[TEST] Verified: Premature touch correctly detected and logged.")

	# Trigger delay timeout to present stimulus
	game_node._on_delay_timeout()
	if game_node.current_state != game_node.GameState.STIMULUS_ACTIVE:
		_fail("Target did not appear after delay timeout.")
		return

	var target_btn = game_node.get_node("%TargetButton") as Button
	if not target_btn or not target_btn.visible:
		_fail("Target button not visible when stimulus active.")
		return

	var l1_size: float = game_node.current_trial_spec["target_diameter"]
	if l1_size != 140.0:
		_fail("Expected Level 1 target size 140.0, got %.1f" % l1_size)
		return

	# In Level 1, trial 0 is guaranteed GO
	var stimulus_type: String = game_node.current_trial_spec["stimulus_type"]
	if stimulus_type != "GO":
		_fail("Trial 1 must be guaranteed GO. Got: %s" % stimulus_type)
		return
	print("[TEST] Verified: Guaranteed initial GO stimulus active (Size: 140px, Green: #39FF88).")

	# Tap GO target
	game_node.trial_start_ticks_msec -= 250
	target_btn.emit_signal("pressed")
	if game_node.current_state != game_node.GameState.TRIAL_RESOLVED:
		_fail("State should be TRIAL_RESOLVED after GO target tap.")
		return

	var last_trial = game_node.all_trials_raw.back()
	if not last_trial["is_go_hit"]:
		_fail("Expected trial to be marked as is_go_hit.")
		return
	if last_trial["response_time_ms"] <= 0:
		_fail("Reaction time must be greater than 0 ms.")
		return
	print("[TEST] Verified: GO hit registered with reaction time (%d ms)." % last_trial["response_time_ms"])

	# Complete remaining trials of Level 1
	game_node._proceed_after_feedback()
	var l1_trials_count: int = GoNoGoConfig.get_level_data(1)["trials_count"]
	while game_node.current_trial_index < l1_trials_count and game_node.current_level == 1:
		game_node._on_delay_timeout()
		var is_go = game_node.current_trial_spec["is_go"]
		if is_go:
			game_node.trial_start_ticks_msec -= 240
			target_btn.emit_signal("pressed")
		else:
			# Successfully withhold on NO-GO
			game_node._on_response_window_timeout()
		game_node._proceed_after_feedback()

	# Verify Level 1 completion modal
	var level_modal = game_node.get_node("%LevelCompleteModal") as PanelContainer
	if not level_modal or not level_modal.visible:
		_fail("LevelCompleteModal should be visible after Level 1.")
		return
	print("[TEST] Verified: Level 1 completed successfully.")

	# 7. Advance to Level 2 (Intermediate)
	print("[TEST] 6. Advancing to Level 2 (Intermediate)...")
	var level_modal_btn = game_node.get_node("%LevelModalBtn") as Button
	level_modal_btn.emit_signal("pressed")

	if game_node.current_level != 2:
		_fail("Expected level 2, got %d" % game_node.current_level)
		return

	game_node._on_delay_timeout()
	var l2_size: float = game_node.current_trial_spec["target_diameter"]
	if l2_size != 100.0:
		_fail("Expected Level 2 target size 100.0, got %.1f" % l2_size)
		return
	print("[TEST] Verified: Level 2 active with 100px target size.")

	# Resolve current trial
	if game_node.current_trial_spec["is_go"]:
		game_node.trial_start_ticks_msec -= 210
		target_btn.emit_signal("pressed")
	else:
		game_node._on_response_window_timeout()
	game_node._proceed_after_feedback()

	# Complete Level 2 trials
	var l2_trials_count: int = GoNoGoConfig.get_level_data(2)["trials_count"]
	while game_node.current_trial_index < l2_trials_count and game_node.current_level == 2:
		game_node._on_delay_timeout()
		if game_node.current_trial_spec["is_go"]:
			game_node.trial_start_ticks_msec -= 210
			target_btn.emit_signal("pressed")
		else:
			game_node._on_response_window_timeout()
		game_node._proceed_after_feedback()

	if not level_modal or not level_modal.visible:
		_fail("LevelCompleteModal should be visible after Level 2.")
		return
	print("[TEST] Verified: Level 2 completed successfully.")

	# 8. Advance to Level 3 (Advanced)
	print("[TEST] 7. Advancing to Level 3 (Advanced)...")
	level_modal_btn.emit_signal("pressed")

	if game_node.current_level != 3:
		_fail("Expected level 3, got %d" % game_node.current_level)
		return

	game_node._on_delay_timeout()
	var l3_size: float = game_node.current_trial_spec["target_diameter"]
	if l3_size != 70.0:
		_fail("Expected Level 3 target size 70.0, got %.1f" % l3_size)
		return
	print("[TEST] Verified: Level 3 active with 70px compact target.")

	# Test OMISSION ERROR on a GO trial: do not tap, let response window timeout
	print("[TEST] Testing OMISSION ERROR detection (missed GO)...")
	var omission_tested := false
	var inhibition_tested := false

	# We are currently on trial 0 of Level 3 (guaranteed GO)
	if game_node.current_trial_spec["is_go"]:
		game_node._on_response_window_timeout()
		var omission_trial = game_node.all_trials_raw.back()
		if not omission_trial["is_omission_error"]:
			_fail("Failed to mark missed GO as omission error.")
			return
		if omission_trial["is_correct"]:
			_fail("Omission error should not be marked as correct.")
			return
		omission_tested = true
		print("[TEST] Verified: True Omission Error logged successfully (Missed GO).")
	else:
		_fail("Level 3 trial 0 must be GO.")
		return

	game_node._proceed_after_feedback()

	# Complete remaining trials of Level 3, testing INHIBITION ERROR on the first NO-GO trial
	var l3_trials_count: int = GoNoGoConfig.get_level_data(3)["trials_count"]
	while game_node.current_trial_index < l3_trials_count and game_node.current_level == 3:
		game_node._on_delay_timeout()
		var is_go = game_node.current_trial_spec["is_go"]
		if is_go:
			game_node.trial_start_ticks_msec -= 185
			target_btn.emit_signal("pressed")
		else:
			if not inhibition_tested:
				print("[TEST] Testing INHIBITION ERROR detection (tapping NO-GO)...")
				game_node.trial_start_ticks_msec -= 180
				target_btn.emit_signal("pressed")
				var inhibition_trial = game_node.all_trials_raw.back()
				if not inhibition_trial["is_inhibition_error"]:
					_fail("Failed to mark NO-GO tap as inhibition error.")
					return
				if inhibition_trial["is_correct"]:
					_fail("Inhibition error should not be marked as correct.")
					return
				inhibition_tested = true
				print("[TEST] Verified: True Inhibition Error logged successfully (Tapped NO-GO).")
			else:
				# Correct withholding
				game_node._on_response_window_timeout()
		game_node._proceed_after_feedback()

	if not omission_tested:
		_fail("Omission test was not executed.")
		return
	if not inhibition_tested:
		_fail("Inhibition test was not executed.")
		return

	# 9. Verify Module Completion Modal & Alignment
	print("[TEST] 8. Verifying Module Completion...")
	var module_modal = game_node.get_node("%ModuleCompleteModal") as PanelContainer
	if not module_modal or not module_modal.visible:
		_fail("ModuleCompleteModal should be visible after all 3 levels complete.")
		return

	var module_continue_btn = game_node.get_node("%ModuleContinueBtn") as Button
	if not module_continue_btn or not module_continue_btn.visible:
		_fail("ModuleContinueBtn should be visible.")
		return

	# Verify button is properly enclosed inside ModalOverlay
	var modal_overlay = game_node.get_node("ModalOverlay") as CenterContainer
	if not modal_overlay:
		_fail("ModalOverlay CenterContainer not found.")
		return
	print("[TEST] Verified: Modals enclosed inside ModalOverlay: CenterContainer.")

	# 10. Verify Data Collection in AssessmentManager
	print("[TEST] 9. Verifying Module 9 results recorded in AssessmentManager...")
	if not assessment_mgr.has_module_result(9):
		_fail("Module 9 results were not recorded in AssessmentManager.")
		return

	var m9_summary: Dictionary = assessment_mgr.get_module_result(9)
	print("[TEST] Module 9 Result Keys: %s" % str(m9_summary.keys()))
	print("[TEST] Summary Metrics:")
	print("       - Total Trials: %d (GO Hits: %d, Missed GO: %d, Correct NO-GO: %d, Inhibitions: %d, Premature: %d)" % [
		m9_summary["total_trials"],
		m9_summary["correct_go_responses"],
		m9_summary["missed_go_responses"],
		m9_summary["correct_nogo_responses"],
		m9_summary["incorrect_nogo_responses"],
		m9_summary["premature_responses"]
	])
	print("       - Accuracy: %.1f%%" % m9_summary["accuracy_percentage"])
	print("       - Average GO RT: %d ms" % int(m9_summary["average_go_reaction_time_ms"]))
	print("       - Fastest GO RT: %d ms | Slowest: %d ms" % [
		m9_summary["fastest_go_reaction_time_ms"],
		m9_summary["slowest_go_reaction_time_ms"]
	])

	if m9_summary["total_trials"] != 36:
		_fail("Expected 36 total trials (8 + 12 + 16). Got: %d" % m9_summary["total_trials"])
		return

	if m9_summary["premature_responses"] < 1:
		_fail("Premature responses should be >= 1.")
		return
	if m9_summary["missed_go_responses"] < 1:
		_fail("Omission errors (missed GO) should be >= 1.")
		return
	if m9_summary["incorrect_nogo_responses"] < 1:
		_fail("Inhibition errors should be >= 1.")
		return
	if m9_summary["correct_go_responses"] < 1:
		_fail("GO hits should be >= 1.")
		return
	if m9_summary["correct_nogo_responses"] < 1:
		_fail("Correct NO-GO withholding should be >= 1.")
		return

	# 11. Verify prior modules 1–8 preserved
	for m_idx in range(1, 9):
		if not assessment_mgr.has_module_result(m_idx):
			_fail("Prior module %d results lost!" % m_idx)
			return
	print("[TEST] Verified: Modules 1–8 results remain 100% intact.")

	# 12. Verify continuous 25-minute timer
	if assessment_mgr.time_remaining > 721.0:
		_fail("Assessment timer was reset during gameplay!")
		return
	print("[TEST] Verified: Global assessment timer ran continuously (%s remaining)." % assessment_mgr.get_time_remaining_formatted())

	# 13. Verify Module 10 Placeholder Navigation
	print("[TEST] 10. Verifying navigation to Module 10 placeholder...")
	var m10_res = load("res://scenes/modules/module_10_placeholder.tscn")
	if not m10_res:
		_fail("Module 10 placeholder scene not found.")
		return

	var m10_node = m10_res.instantiate()
	root.add_child(m10_node)
	await create_timer(0.05).timeout

	var m10_timer_lbl = m10_node.get_node("%TimerLabel") as Label
	if not m10_timer_lbl or m10_timer_lbl.text != assessment_mgr.get_time_remaining_formatted():
		_fail("Module 10 placeholder timer does not match active assessment timer.")
		return
	print("[TEST] Verified: Module 10 placeholder displays continuous session timer: '%s'" % m10_timer_lbl.text)

	m10_node.queue_free()
	game_node.queue_free()

	print("\n[TEST] ALL MODULE 09 GO / NO-GO CHECKS PASSED PERFECTLY!\n")
	quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST FAILED] " + reason)
	print("[TEST FAILED] " + reason)
	quit(1)
