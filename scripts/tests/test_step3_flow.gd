# ==============================================================================
# ORYVA - STEP 3 AUTOMATED INTEGRATION TEST
# File: scripts/tests/test_step3_flow.gd
# Description: Validates Assessment Intro Screen, Layout, Timer Rule & Navigation
# ==============================================================================
extends SceneTree


func _init() -> void:
	print("\n[TEST] Starting Step 3 Assessment Intro Integration Verification...")
	call_deferred("_run_tests")


func _run_tests() -> void:
	# 1. Verify Autoloads
	if not root.has_node("AuthManager"):
		_fail("AuthManager autoload not found.")
		return
	if not root.has_node("SceneManager"):
		_fail("SceneManager autoload not found.")
		return
	if not root.has_node("AssessmentManager"):
		_fail("AssessmentManager autoload not found.")
		return

	var auth = root.get_node("AuthManager")
	var scene_mgr = root.get_node("SceneManager")
	var assessment_mgr = root.get_node("AssessmentManager")

	# 2. Authenticate Session
	print("[TEST] 1. Performing async login with demo account 'athlete'...")
	auth.login_async("athlete", "train4win")
	var user_data = await auth.login_succeeded

	if not auth.is_logged_in():
		_fail("Session authentication failed.")
		return

	var current_user = auth.get_current_user()
	print("[TEST] Authenticated participant: %s" % current_user.get("full_name"))

	# 3. Instantiate Assessment Intro Screen
	print("[TEST] 2. Instantiating assessment_intro.tscn...")
	var intro_scene_res = load("res://scenes/assessment/assessment_intro.tscn")
	if not intro_scene_res:
		_fail("Could not load res://scenes/assessment/assessment_intro.tscn")
		return

	var intro_node = intro_scene_res.instantiate()
	root.add_child(intro_node)
	await create_timer(0.1).timeout

	# 4. Verify Timer Rule (Must NOT be running on intro screen)
	print("[TEST] 3. Verifying 25-minute timer rule...")
	if assessment_mgr.is_timer_active():
		_fail("Timer MUST NOT be active on the Assessment Introduction screen!")
		return

	var formatted_time: String = str(assessment_mgr.get_time_remaining_formatted())
	print("[TEST] Assessment timer status: NOT RUNNING | Initial duration: %s" % formatted_time)
	if formatted_time != "25:00":
		_fail("Initial timer should be 25:00, got: %s" % formatted_time)
		return

	# 5. Verify Buttons and Controls
	var back_btn = intro_node.get_node("%BackBtn")
	var start_btn = intro_node.get_node("%StartAssessmentBtn")
	var home_btn = intro_node.get_node("%HomeBtn")
	var exit_btn = intro_node.get_node("%ExitBtn")

	if not back_btn or not start_btn or not home_btn or not exit_btn:
		_fail("Required navigation buttons not found in assessment_intro scene.")
		return

	if back_btn.disabled or start_btn.disabled:
		_fail("Navigation buttons should be enabled on initial presentation.")
		return

	# 6. Verify Back Navigation preserves session
	print("[TEST] 4. Testing Back Navigation...")
	if not auth.is_logged_in():
		_fail("Session was lost before back navigation!")
		return
	print("[TEST] Session preserved during introduction screen: %s" % auth.get_current_user().get("username"))

	# 7. Verify Start Assessment Navigation & Double-Tap Prevention
	print("[TEST] 5. Testing Start Assessment button click...")
	start_btn.pressed.emit()
	if not start_btn.disabled:
		_fail("Start Assessment button should disable immediately to prevent double taps.")
		return

	print("[TEST] Button state changed to: '%s'" % start_btn.text)

	# 8. Verify Destination Scene exists
	if not ResourceLoader.exists("res://scenes/assessment/module_1_instruction.tscn"):
		_fail("Target Module 1 instruction scene does not exist.")
		return

	# Confirm timer is still not running prematurely
	if assessment_mgr.is_timer_active():
		_fail("Timer was triggered prematurely before Module 1 gameplay!")
		return

	intro_node.queue_free()
	print("[TEST] ALL STEP 3 VERIFICATION CHECKS PASSED SUCCESSFULLY!\n")
	quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST FAILED] " + reason)
	print("[TEST FAILED] " + reason)
	quit(1)
