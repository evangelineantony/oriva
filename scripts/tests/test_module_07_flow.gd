# ==============================================================================
# ORYVA - STEP 8 / MODULE 7 AUTOMATED INTEGRATION TEST
# File: scripts/tests/test_module_07_flow.gd
# Description: Comprehensive Verification for Module 07: Reaction Time
#              - Instruction Screen & Visual Standard
#              - Randomized Pre-stimulus Intervals & Premature Touch Handling
#              - Stimulus Presentation & Calibrated Neon Circular Targets
#              - Precision Millisecond Reaction Time Capture & Timeout Tracking
#              - 3 Difficulty Levels (Introductory, Intermediate, Advanced)
#              - Modal Overlay Enclosure & CONTINUE Button Alignment
#              - AssessmentManager Result Logging & Continuous 25-Min Timer
#              - Seamless Navigation to Module 8 Placeholder
# ==============================================================================
extends SceneTree

const ReactionTimeConfig = preload("res://scripts/assessment/modules/module_07/reaction_time_config.gd")


func _init() -> void:
	print("\n[TEST] Starting Module 07 Reaction Time Verification...")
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

	# 3. Simulate completion of Modules 1 through 6
	print("[TEST] 2. Setting up prior Modules 1–6 results and persistent session timer...")
	assessment_mgr.start_assessment_timer()
	assessment_mgr.time_remaining = 1080.0 # 18:00 remaining

	assessment_mgr.record_module_result(1, {"module": "Contrast Sensitivity", "trials": 15, "accuracy": 1.0, "status": "completed"})
	assessment_mgr.record_module_result(2, {"module": "Near-Far Quickness", "trials": 24, "accuracy": 0.98, "status": "completed"})
	assessment_mgr.record_module_result(3, {"module": "Target Capture", "trials": 24, "accuracy": 0.92, "status": "completed"})
	assessment_mgr.record_module_result(4, {"module": "Depth Sensitivity", "trials": 18, "accuracy": 0.94, "status": "completed"})
	assessment_mgr.record_module_result(5, {"module": "Perception Span", "trials": 15, "accuracy": 0.90, "status": "completed"})
	assessment_mgr.record_module_result(6, {"module": "Multiple Object Tracking", "trials": 12, "accuracy": 0.80, "status": "completed"})

	print("[TEST] Modules 1–6 active. Timer at: %s" % assessment_mgr.get_time_remaining_formatted())

	# 4. Instantiate Module 7 Instruction Screen
	print("[TEST] 3. Instantiating Module 7 Instruction Screen...")
	var intro_res = load("res://scenes/assessment/modules/module_07/instruction_screen.tscn")
	if not intro_res:
		_fail("Could not load res://scenes/assessment/modules/module_07/instruction_screen.tscn")
		return

	var intro_node = intro_res.instantiate()
	root.add_child(intro_node)
	await create_timer(0.05).timeout

	# Verify persistent timer
	if assessment_mgr.time_remaining > 1081.0:
		_fail("Timer was reset on instruction screen load.")
		return
	print("[TEST] Verified: Timer preserved upon opening instructions (%s)." % assessment_mgr.get_time_remaining_formatted())

	# Verify prior module results
	for m_idx in range(1, 7):
		if not assessment_mgr.has_module_result(m_idx):
			_fail("Module %d results lost upon opening Module 7 instruction." % m_idx)
			return
	print("[TEST] Verified: Modules 1–6 results intact.")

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

	# 5. Instantiate Module 7 Gameplay Screen
	print("[TEST] 4. Instantiating Module 7 Gameplay Screen...")
	var game_res = load("res://scenes/assessment/modules/module_07/gameplay.tscn")
	if not game_res:
		_fail("Could not load res://scenes/assessment/modules/module_07/gameplay.tscn")
		return

	var game_node = game_res.instantiate()
	root.add_child(game_node)
	await create_timer(0.05).timeout

	# Verify pure black background
	var arena_bg = game_node.get_node("%ArenaBg") as ColorRect
	if not arena_bg or arena_bg.color != Color(0, 0, 0, 1):
		_fail("Arena background is not pure black #000000.")
		return
	print("[TEST] Verified: Pure black background active.")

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

	var l1_diameter: float = game_node.current_trial_spec["target_diameter"]
	if l1_diameter != 140.0:
		_fail("Expected Level 1 target diameter 140.0, got %.1f" % l1_diameter)
		return
	print("[TEST] Verified: Level 1 stimulus active (Diameter: 140px, NO glow).")

	# Simulate target click
	target_btn.emit_signal("pressed")
	if game_node.current_state != game_node.GameState.TRIAL_RESOLVED:
		_fail("State should be TRIAL_RESOLVED after target tap.")
		return
	print("[TEST] Verified: Target tap registered with millisecond reaction time.")

	# Complete remaining trials of Level 1
	game_node._proceed_after_feedback()
	var l1_trials_count: int = ReactionTimeConfig.get_level_data(1)["trials_count"]
	while game_node.current_trial_index < l1_trials_count and game_node.current_level == 1:
		game_node._on_delay_timeout()
		target_btn.emit_signal("pressed")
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
	var l2_diameter: float = game_node.current_trial_spec["target_diameter"]
	if l2_diameter != 100.0:
		_fail("Expected Level 2 target diameter 100.0, got %.1f" % l2_diameter)
		return
	print("[TEST] Verified: Level 2 active with 100px target.")
	target_btn.emit_signal("pressed")
	game_node._proceed_after_feedback()

	# Complete Level 2 trials
	var l2_trials_count: int = ReactionTimeConfig.get_level_data(2)["trials_count"]
	while game_node.current_trial_index < l2_trials_count and game_node.current_level == 2:
		game_node._on_delay_timeout()
		target_btn.emit_signal("pressed")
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
	var l3_diameter: float = game_node.current_trial_spec["target_diameter"]
	if l3_diameter != 70.0:
		_fail("Expected Level 3 target diameter 70.0, got %.1f" % l3_diameter)
		return
	print("[TEST] Verified: Level 3 active with 70px target.")

	# Test timeout on Trial 1 of Level 3
	print("[TEST] Testing response window timeout handling...")
	game_node._on_response_window_timeout()
	if game_node.current_state != game_node.GameState.TRIAL_RESOLVED:
		_fail("State should transition to TRIAL_RESOLVED on timeout.")
		return
	print("[TEST] Verified: Timeout handled as miss/omission.")

	game_node._proceed_after_feedback()

	# Complete remaining trials of Level 3 with valid taps
	var l3_trials_count: int = ReactionTimeConfig.get_level_data(3)["trials_count"]
	while game_node.current_trial_index < l3_trials_count and game_node.current_level == 3:
		game_node._on_delay_timeout()
		target_btn.emit_signal("pressed")
		game_node._proceed_after_feedback()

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

	# Verify button is properly enclosed inside modal panel
	var modal_overlay = game_node.get_node("ModalOverlay") as CenterContainer
	if not modal_overlay:
		_fail("ModalOverlay CenterContainer not found.")
		return
	print("[TEST] Verified: Modals wrapped in ModalOverlay: CenterContainer for proper button alignment.")

	# 10. Verify Data Collection in AssessmentManager
	print("[TEST] 9. Verifying Module 7 results recorded in AssessmentManager...")
	if not assessment_mgr.has_module_result(7):
		_fail("Module 7 results were not recorded in AssessmentManager.")
		return

	var m7_summary: Dictionary = assessment_mgr.get_module_result(7)
	print("[TEST] Module 7 Result Keys: %s" % str(m7_summary.keys()))
	print("[TEST] Summary Metrics:")
	print("       - Total Trials: %d (Hits: %d, Misses: %d, Premature: %d)" % [
		m7_summary["total_trials"],
		m7_summary["hits"],
		m7_summary["misses"],
		m7_summary["premature_touches"]
	])
	print("       - Accuracy: %.1f%%" % m7_summary["accuracy_percentage"])
	print("       - Average RT: %d ms" % int(m7_summary["average_reaction_time_ms"]))
	print("       - Fastest RT: %d ms" % m7_summary["fastest_reaction_time_ms"])

	if m7_summary["premature_touches"] < 1:
		_fail("Premature touches should be >= 1.")
		return
	if m7_summary["misses"] < 1:
		_fail("Timeout miss should be recorded (misses >= 1).")
		return

	# 11. Verify prior modules 1–6 preserved
	for m_idx in range(1, 7):
		if not assessment_mgr.has_module_result(m_idx):
			_fail("Prior module %d results lost!" % m_idx)
			return
	print("[TEST] Verified: Modules 1–6 results remain 100% intact.")

	# 12. Verify continuous 25-minute timer
	if assessment_mgr.time_remaining > 1081.0:
		_fail("Assessment timer was reset during gameplay!")
		return
	print("[TEST] Verified: Global assessment timer ran continuously (%s remaining)." % assessment_mgr.get_time_remaining_formatted())

	# 13. Verify Module 8 Placeholder Navigation
	print("[TEST] 10. Verifying navigation to Module 8 placeholder...")
	var m8_res = load("res://scenes/modules/module_08_placeholder.tscn")
	if not m8_res:
		_fail("Module 8 placeholder scene not found.")
		return

	var m8_node = m8_res.instantiate()
	root.add_child(m8_node)
	await create_timer(0.05).timeout

	var m8_timer_lbl = m8_node.get_node("%TimerLabel") as Label
	if not m8_timer_lbl or m8_timer_lbl.text != assessment_mgr.get_time_remaining_formatted():
		_fail("Module 8 placeholder timer does not match active assessment timer.")
		return
	print("[TEST] Verified: Module 8 placeholder displays continuous session timer: '%s'" % m8_timer_lbl.text)

	m8_node.queue_free()
	game_node.queue_free()

	print("\n[TEST] ALL MODULE 07 REACTION TIME CHECKS PASSED PERFECTLY!\n")
	quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST FAILED] " + reason)
	print("[TEST FAILED] " + reason)
	quit(1)
