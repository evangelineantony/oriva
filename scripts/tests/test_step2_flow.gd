# ==============================================================================
# ORYVA - STEP 2 AUTOMATED INTEGRATION TEST
# File: scripts/tests/test_step2_flow.gd
# Description: Validates Login -> Welcome Screen flow, participant info & navigation
# ==============================================================================
extends SceneTree


func _init() -> void:
	print("\n[TEST] Starting Step 2 Integration Verification...")
	call_deferred("_run_tests")


func _run_tests() -> void:
	# 1. Verify Autoloads
	if not root.has_node("AuthManager"):
		_fail("AuthManager autoload not found.")
		return
	if not root.has_node("SceneManager"):
		_fail("SceneManager autoload not found.")
		return

	var auth = root.get_node("AuthManager")
	var scene_mgr = root.get_node("SceneManager")

	# 2. Test Login Authentication
	print("[TEST] 1. Performing async login with demo account 'clinician'...")
	auth.login_async("clinician", "vision123")
	var user_data = await auth.login_succeeded

	if not auth.is_logged_in():
		_fail("AuthManager reports not logged in after login_succeeded signal.")
		return

	var current_user: Dictionary = auth.get_current_user()
	print("[TEST] Logged in as: %s (%s)" % [current_user.get("full_name"), current_user.get("role")])
	if current_user.get("full_name") != "Marcus Reid, MS, CSCS":
		_fail("Expected full_name 'Marcus Reid, MS, CSCS', got: '%s'" % current_user.get("full_name"))
		return

	# 3. Instantiate Welcome Screen
	print("[TEST] 2. Instantiating welcome_screen.tscn...")
	var welcome_scene_res = load("res://scenes/dashboard/welcome_screen.tscn")
	if not welcome_scene_res:
		_fail("Could not load res://scenes/dashboard/welcome_screen.tscn")
		return

	var welcome_node = welcome_scene_res.instantiate()
	root.add_child(welcome_node)
	await create_timer(0.1).timeout

	# 4. Verify Welcome Screen Content
	var name_label = welcome_node.get_node("%ParticipantNameLabel")
	var detail_label = welcome_node.get_node("%ParticipantDetailLabel")
	var begin_btn = welcome_node.get_node("%BeginAssessmentBtn")

	if not name_label or not detail_label or not begin_btn:
		_fail("Required unique node references not found in welcome_screen.")
		return

	print("[TEST] Participant Name Label: '%s'" % name_label.text)
	print("[TEST] Participant Detail Label: '%s'" % detail_label.text)

	if name_label.text != "Marcus Reid, MS, CSCS":
		_fail("Welcome screen did not display logged-in participant's full name.")
		return

	if not detail_label.text.contains("Visual Performance Specialist"):
		_fail("Welcome screen did not display participant role.")
		return

	if begin_btn.disabled:
		_fail("Begin Assessment button should be enabled initially.")
		return

	# 5. Verify Begin Assessment Interaction & Accidental Double-Tap Prevention
	print("[TEST] 3. Testing Begin Assessment button click...")
	begin_btn.pressed.emit()
	if not begin_btn.disabled:
		_fail("Begin Assessment button should be disabled immediately after click to prevent multiple taps.")
		return

	print("[TEST] Button state transitioned to disabled ('%s')." % begin_btn.text)

	# 6. Verify Target Scene Exists
	if not ResourceLoader.exists("res://scenes/assessment/assessment_intro.tscn"):
		_fail("Target assessment intro scene does not exist.")
		return

	welcome_node.queue_free()
	print("[TEST] ALL STEP 2 VERIFICATION CHECKS PASSED SUCCESSFULLY!\n")
	quit(0)


func _fail(reason: String) -> void:
	push_error("[TEST FAILED] " + reason)
	print("[TEST FAILED] " + reason)
	quit(1)

