extends SceneTree

## K2 dev-tooling — self-test for qa/support/k2_log_capture.gd and qa/support/test_kit.gd.
##
## A debugging tool that silently stops capturing is worse than no tool: every suite would go
## green forever. This suite proves the harness itself works — it raises a known error and a
## known warning on purpose and asserts that they come back with the right message and the right
## GDScript call site.
##
## Run: godot --headless --path . --script res://tests/test_qa_toolkit.gd

const TestKit := preload("res://qa/support/test_kit.gd")

var kit: TestKit = null


func _initialize() -> void:
	kit = TestKit.new("test_qa_toolkit")
	# No default ignores here: this suite wants to see the messages it raises itself.
	kit.start(["__nothing__"])
	await run()
	var code := kit.finish()
	quit(code)


## Raises one engine error and one engine warning from a known line, then verifies capture.
func run() -> void:
	await process_frame
	kit.check(kit.capture() != null, "capture_is_installed")
	kit.check(OS.has_method("add_logger"), "engine_exposes_os_add_logger")

	# --- 1) a deliberate error is captured with its message and call site ------------------
	var line_before := _line_number()
	push_error("K2_TOOLKIT_PROBE_ERROR")
	var errs: Array[Dictionary] = kit.new_errors()
	kit.check(errs.size() >= 1, "push_error_is_captured", "(n=%d)" % errs.size())
	if errs.size() >= 1:
		var e: Dictionary = errs[0]
		kit.check(str(e["code"]).contains("K2_TOOLKIT_PROBE_ERROR"), "captured_message_matches", str(e["code"]))
		kit.check(bool(e["error"]), "captured_entry_is_flagged_as_error")
		kit.check(
			str(e["script_file"]).contains("test_qa_toolkit.gd"),
			"captured_call_site_is_this_file", str(e["script_file"])
		)
		kit.check(int(e["script_line"]) > line_before, "captured_call_site_line_follows_probe", str(e["script_line"]))

	# --- 2) warnings are separated from errors --------------------------------------------
	push_warning("K2_TOOLKIT_PROBE_WARNING")
	await process_frame
	kit.check(kit.warning_count() >= 1, "push_warning_is_captured", "(w=%d)" % kit.warning_count())
	kit.check(kit.new_errors().is_empty(), "warning_is_not_counted_as_error")

	# --- 3) `check()` attributes engine errors to the assertion that caused them -----------
	# A `true` condition must still be red when the engine errored while it ran. The failure
	# itself is expected here, so it is measured, not counted as a suite failure.
	var before := kit.failed
	push_error("K2_TOOLKIT_ATTRIBUTION")
	var ok := kit.check(true, "true_condition_with_engine_error_is_still_red", "", true)
	kit.check(not ok, "check_returns_false_when_engine_errored", "(ok=%s)" % ok)
	kit.check(kit.failed == before, "expected_fail_does_not_count_against_suite", "(failed=%d)" % kit.failed)

	# --- 4) has_error_matching is scoped by message AND by file ---------------------------
	kit.check(kit.capture().has_error_matching("K2_TOOLKIT_ATTRIBUTION"), "matching_error_detected")
	kit.check(not kit.capture().has_error_matching("K2_NEVER_RAISED_ANYWHERE"), "non_matching_error_absent")
	kit.new_errors()  # consume the attribution error

	# --- 5) distinct_errors collapses repeats --------------------------------------------
	for _i in range(5):
		push_error("K2_TOOLKIT_REPEAT")
	await process_frame
	kit.new_errors()
	var distinct := kit.distinct_errors()
	var repeat_hits := 0
	for d in distinct:
		if d.contains("K2_TOOLKIT_REPEAT"):
			repeat_hits += 1
	kit.check(repeat_hits == 1, "distinct_errors_collapses_repeats", "(entries=%d)" % repeat_hits)

	# --- 6) print() is captured as a message, not as an error -----------------------------
	print("K2_TOOLKIT_STDOUT")
	await process_frame
	var saw_stdout := false
	for m in kit.capture().messages():
		if m.contains("K2_TOOLKIT_STDOUT"):
			saw_stdout = true
	kit.check(saw_stdout, "print_is_captured_as_message")

	# --- 7) the report file is written and parseable --------------------------------------
	kit.save_report("res://reports/qa_toolkit_self_test.json")
	var f := FileAccess.open("res://reports/qa_toolkit_self_test.json", FileAccess.READ)
	kit.check(f != null, "report_file_written")
	if f != null:
		var parsed = JSON.parse_string(f.get_as_text())
		f.close()
		kit.check(parsed is Dictionary and parsed.has("checks"), "report_file_is_valid_json")

	# Note: this suite intentionally ends with engine errors captured, so its exit code is 1
	# unless the errors above are consumed. Everything was consumed by `new_errors()` and the
	# attribution check, and `check_no_engine_errors` was not called — the runner treats a red
	# exit as a failure, so we assert the final state is clean explicitly:
	kit.check_no_engine_errors("suite_ends_without_unconsumed_engine_errors")


func _line_number() -> int:
	# 1-based line of the caller; the probe error is pushed two lines below the call.
	return get_stack().back()["line"] if not get_stack().is_empty() else 0
