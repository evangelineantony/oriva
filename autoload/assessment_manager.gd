# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: autoload/assessment_manager.gd
# Description: Central Assessment State & Persistent 25-Minute Timer Manager
# ==============================================================================
extends Node

signal timer_started(total_duration_sec: float)
signal timer_tick(time_remaining_sec: float)
signal timer_expired()
signal module_started(module_index: int, level: int)
signal module_completed(module_index: int, level: int, score: Dictionary)
signal assessment_reset()

const TOTAL_ASSESSMENT_DURATION_SECONDS := 1500.0 # 25 minutes * 60 seconds
const TOTAL_MODULES := 10
const LEVELS_PER_MODULE := 3
const PROFILE_STORAGE_PREFIX := "user://oriva_athlete_profile_"

var time_remaining: float = TOTAL_ASSESSMENT_DURATION_SECONDS
var is_timer_running: bool = false
var is_assessment_active: bool = false

var current_module_index: int = 0
var current_level: int = 1
var assessment_results: Dictionary = {}
var athlete_profile: Dictionary = {}
var _draft_profiles_by_session: Dictionary = {}
var _saved_profiles_by_session: Dictionary = {}

# Test Mode Session Isolation
var is_test_mode: bool = false
var real_session_backup: Dictionary = {}
var test_results: Dictionary = {}

var _last_emitted_second: int = -1


func _process(delta: float) -> void:
	if not is_timer_running:
		return

	time_remaining = maxf(0.0, time_remaining - delta)
	var current_sec := int(ceilf(time_remaining))
	if current_sec != _last_emitted_second:
		_last_emitted_second = current_sec
		timer_tick.emit(time_remaining)

	if time_remaining <= 0.0:
		is_timer_running = false
		push_warning("[AssessmentManager] Assessment timer expired after 25 minutes.")
		timer_expired.emit()


## Starts the persistent 25-minute countdown.
## MUST ONLY be called when gameplay starts (e.g. in Module 1), NEVER during intro screens.
func start_assessment_timer() -> void:
	if is_timer_running:
		return

	is_timer_running = true
	is_assessment_active = true
	_last_emitted_second = int(ceilf(time_remaining))
	print("[AssessmentManager] 25-Minute persistent assessment countdown started.")
	timer_started.emit(TOTAL_ASSESSMENT_DURATION_SECONDS)


func pause_assessment_timer() -> void:
	if not is_timer_running:
		return
	is_timer_running = false
	print("[AssessmentManager] Assessment timer paused at %s." % get_time_remaining_formatted())


func resume_assessment_timer() -> void:
	if is_timer_running or time_remaining <= 0.0 or not is_assessment_active:
		return
	is_timer_running = true
	print("[AssessmentManager] Assessment timer resumed at %s." % get_time_remaining_formatted())


## Resets the entire assessment session state and restores the full 25 minutes.
func reset_assessment() -> void:
	is_timer_running = false
	is_assessment_active = false
	time_remaining = TOTAL_ASSESSMENT_DURATION_SECONDS
	current_module_index = 0
	current_level = 1
	assessment_results.clear()
	_last_emitted_second = -1
	print("[AssessmentManager] Assessment session state reset to initial (25:00).")
	assessment_reset.emit()


## Enters developer isolated test mode, backing up normal candidate session data
func enter_test_mode() -> void:
	if not is_test_mode:
		is_test_mode = true
		real_session_backup = {
			"results": assessment_results.duplicate(true),
			"time_remaining": time_remaining,
			"is_timer_running": is_timer_running,
			"is_assessment_active": is_assessment_active,
			"current_module_index": current_module_index,
			"current_level": current_level
		}
		test_results.clear()
		print("[AssessmentManager] Test Mode entered: Candidate data isolated & protected.")


## Exits developer isolated test mode, restoring original candidate session data
func exit_test_mode() -> void:
	if is_test_mode:
		is_test_mode = false
		if not real_session_backup.is_empty():
			assessment_results = real_session_backup.get("results", {}).duplicate(true)
			time_remaining = real_session_backup.get("time_remaining", TOTAL_ASSESSMENT_DURATION_SECONDS)
			is_timer_running = real_session_backup.get("is_timer_running", false)
			is_assessment_active = real_session_backup.get("is_assessment_active", false)
			current_module_index = real_session_backup.get("current_module_index", 0)
			current_level = real_session_backup.get("current_level", 1)
			real_session_backup.clear()
		test_results.clear()
		print("[AssessmentManager] Test Mode exited: Candidate assessment data restored.")


## Stores result data for a specific completed assessment module
func record_module_result(module_id: int, result_data: Dictionary) -> void:
	if is_test_mode:
		test_results[module_id] = result_data.duplicate()
		print("[AssessmentManager] [TEST MODE] Recorded isolated test result for Module %d: %s" % [module_id, str(result_data)])
		return
	assessment_results[module_id] = result_data.duplicate()
	print("[AssessmentManager] Recorded results for Module %d: %s" % [module_id, str(result_data)])


func get_module_result(module_id: int) -> Dictionary:
	if is_test_mode:
		return test_results.get(module_id, {}).duplicate()
	return assessment_results.get(module_id, {}).duplicate()


func has_module_result(module_id: int) -> bool:
	if is_test_mode:
		return test_results.has(module_id)
	return assessment_results.has(module_id)


## Finalizes the entire 10-module assessment battery and stops the 25-minute timer
func complete_assessment() -> void:
	is_timer_running = false
	is_assessment_active = false
	print("[AssessmentManager] Assessment battery fully completed with %d modules. Final timer: %s." % [
		assessment_results.size(),
		get_time_remaining_formatted()
	])


func set_current_module(module_id: int) -> void:
	current_module_index = module_id
	current_level = 1


## Formats the remaining time as MM:SS (e.g., "25:00", "14:32").
func get_time_remaining_formatted() -> String:
	var total_sec := int(ceilf(time_remaining))
	var minutes := total_sec / 60
	var seconds := total_sec % 60
	return "%02d:%02d" % [minutes, seconds]


func is_timer_active() -> bool:
	return is_timer_running


func get_progress_info() -> Dictionary:
	return {
		"current_module": current_module_index + 1,
		"total_modules": TOTAL_MODULES,
		"current_level": current_level,
		"levels_per_module": LEVELS_PER_MODULE,
		"time_remaining_sec": time_remaining,
		"time_formatted": get_time_remaining_formatted(),
		"is_running": is_timer_running
	}


func _sanitize_session_key(session_id: String) -> String:
	var out := ""
	for i in range(session_id.length()):
		var ch := session_id[i]
		if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-":
			out += ch
		else:
			out += "_"
	return out if not out.is_empty() else "offline_session"


## Preserves in-progress profile input across BACK navigation without persisting invalid drafts.
func set_draft_athlete_profile(session_id: String, profile: Dictionary) -> void:
	_draft_profiles_by_session[session_id] = profile.duplicate(true)


func get_draft_athlete_profile(session_id: String) -> Dictionary:
	if _draft_profiles_by_session.has(session_id):
		return (_draft_profiles_by_session[session_id] as Dictionary).duplicate(true)
	if _saved_profiles_by_session.has(session_id):
		return (_saved_profiles_by_session[session_id] as Dictionary).duplicate(true)
	return {}


## Stores validated athlete demographic profile in AssessmentManager and user:// persistent storage.
func save_athlete_profile(profile: Dictionary, session_id: String = "") -> void:
	var sid := session_id if not session_id.is_empty() else AuthManager.get_current_session_id()
	var record := profile.duplicate(true)
	record["session_id"] = sid
	record["saved_at"] = Time.get_datetime_string_from_system()
	athlete_profile = record.duplicate(true)
	_saved_profiles_by_session[sid] = record.duplicate(true)
	_draft_profiles_by_session[sid] = record.duplicate(true)

	var path := PROFILE_STORAGE_PREFIX + _sanitize_session_key(sid) + ".json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(record, "  "))
		file.close()
		print("[AssessmentManager] Saved athlete profile for '%s' to %s." % [sid, path])
	else:
		push_warning("[AssessmentManager] Unable to persist athlete profile to %s." % path)


func get_athlete_profile(session_id: String = "") -> Dictionary:
	var sid := session_id if not session_id.is_empty() else AuthManager.get_current_session_id()
	if _saved_profiles_by_session.has(sid):
		return (_saved_profiles_by_session[sid] as Dictionary).duplicate(true)
	var path := PROFILE_STORAGE_PREFIX + _sanitize_session_key(sid) + ".json"
	if FileAccess.file_exists(path):
		var file := FileAccess.open(path, FileAccess.READ)
		if file:
			var parsed = JSON.parse_string(file.get_as_text())
			file.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				_saved_profiles_by_session[sid] = parsed.duplicate(true)
				return (parsed as Dictionary).duplicate(true)
	return {}


func clear_athlete_profile_draft(session_id: String = "") -> void:
	var sid := session_id if not session_id.is_empty() else AuthManager.get_current_session_id()
	_draft_profiles_by_session.erase(sid)

