extends RefCounted

## K2 dev-tooling — the shared assertion sink for headless suites.
##
## Before this file every suite carried its own copy of `var passed`, `var failed`,
## `func check(...)`. That is fine for counting but it cannot answer the two questions that
## actually cost debugging time:
##   * did the *engine* report anything while this check ran? (see qa/support/k2_log_capture.gd)
##   * which check produced which error, and in what order?
##
## `TestKit` keeps the familiar API (`kit.check(cond, name, detail)` prints the same
## `[PASS]`/`[FAIL]` lines `qa/run_tests.sh` greps for, so the runner keeps working untouched)
## and adds:
##   * engine-error capture with per-check attribution (`new_errors()`),
##   * soft assertions (`expect`) that record but never abort,
##   * `check_no_engine_errors()` — one line that turns engine noise into a red test,
##   * a JSON/console summary for `reports/`.
##
## Migration is optional and incremental: a suite can adopt TestKit for one section, or just
## wrap its existing behaviour with `kit.attach_engine_capture()` and call
## `kit.check_no_engine_errors()` at the end.
##
## Usage:
##     var kit := TestKit.new("test_lan_discovery")
##     kit.start()                       # installs the logger sink
##     kit.check(x == 1, "x_is_one")
##     ... run the system under test ...
##     kit.check_no_engine_errors("host_room_produced_no_engine_errors")
##     kit.finish()                      # prints summary, restores the logger, returns exit code
##     quit(kit.exit_code())
##
## In an `extends SceneTree` suite keep using `await` freely — TestKit holds no state that the
## frame loop can invalidate.

const LogCapture := preload("res://qa/support/k2_log_capture.gd")

## Noisy but harmless engine messages that would otherwise fail every run. Keep this list
## short and justified — each entry is a bug that was tolerated, not a bug that was fixed.
const DEFAULT_IGNORES: Array[String] = [
	# Cold-cache font import: documented transient in documentation/TESTING.md §2.1.
	"Vazirmatn",
	"Estedad",
	# ObjectDB leaks from a `--script` SceneTree that `quit()`s while autoloads are alive are a
	# known Godot shutdown artifact, not a game bug (tests/test_project_integrity.gd documents it).
	"ObjectDB instances were leaked",
	"resources still in use at exit",
]

var suite_name := ""
var passed := 0
var failed := 0
## Every check in order: {name, ok, detail, errors: [..]}. `reports/` and agents read this.
var results: Array[Dictionary] = []
var _capture: LogCapture = null
var _started := false
var _errors_at_last_check := 0
var _ignore: Array[String] = []


func _init(name: String = "suite") -> void:
	suite_name = name


# ---------------------------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------------------------

## Installs engine-error capture. `ignore` replaces the default ignore list when provided.
func start(ignore: Array = []) -> void:
	_ignore = []
	for item in (DEFAULT_IGNORES if ignore.is_empty() else ignore):
		_ignore.append(str(item))
	var packed := PackedStringArray()
	for s in _ignore:
		packed.append(str(s))
	_capture = LogCapture.new()
	_capture.install(packed)
	# Errors raised before `start()` (autoload `_ready`, scene import) are not this suite's
	# fault; take a baseline so only errors produced by the checks below are counted.
	_capture.clear()
	_errors_at_last_check = 0
	_started = true


## Prints the machine-greppable summary line, detaches the logger and returns the exit code
## (0 green / 1 red). `qa/run_tests.sh` and CI call sites use the return value.
func finish(label: String = "") -> int:
	var tag := label if label != "" else suite_name.to_upper()
	var errs := error_count()
	print("=== %s: %d passed, %d failed (engine errors: %d) ===" % [tag, passed, failed, errs])
	if _capture != null:
		var report: String = str(_capture.report(12))
		if report != "":
			print(report)
		_capture.uninstall()
		_capture = null
	_started = false
	return exit_code()


func exit_code() -> int:
	return 1 if (failed > 0 or error_count() > 0) else 0


# ---------------------------------------------------------------------------------------------
# Assertions (API-compatible with the inline `check()` every suite already has)
# ---------------------------------------------------------------------------------------------

## Hard-ish assertion: records the result and prints `[PASS]` / `[FAIL]`, like the existing
## per-suite `check()`. It never aborts the suite — that matches current behaviour and keeps
## one broken expectation from hiding the other 99 checks.
## `expected_fail = true` is for the self-test of this harness: the check is *supposed* to be
## red. It consumes the captured errors, prints `[FAIL-EXPECTED]` (a marker run_tests.sh does
## not count as a failure, unlike `[FAIL]`) and leaves `failed` untouched.
func check(cond: bool, name: String, detail: String = "", expected_fail: bool = false) -> bool:
	var new_errs := new_errors()
	var ok := cond and new_errs.is_empty()
	var entry := {"name": name, "ok": ok, "detail": detail, "errors": new_errs}
	results.append(entry)
	if ok:
		passed += 1
		print("  [PASS] %s %s" % [name, detail])
	elif expected_fail:
		print("  [FAIL-EXPECTED] %s %s" % [name, detail])
	else:
		failed += 1
		var why := detail
		if not cond:
			why = (detail + " ") if detail != "" else ""
		else:
			why = "engine error during check: " + str(new_errs[0].get("code", ""))
		# `printerr`, not `push_error`: the harness must never inject its own error into the
		# engine stream it is watching (`Logger` would record it and attribute it to the *next*
		# assertion). The runner greps stdout+stderr, so [FAIL] is still seen by run_tests.sh.
		printerr("  [FAIL] %s %s" % [name, why])
	return ok


## Soft variant: records without counting as a failure and without printing a PASS line.
## Use while probing an unknown subsystem where an expectation is a guess, not a contract.
func expect(cond: bool, name: String, detail: String = "") -> bool:
	results.append({"name": name, "ok": cond, "detail": detail, "errors": [], "soft": true})
	print("  [INFO] %s %s%s" % [name, "✓" if cond else "✗", (" " + detail) if detail != "" else ""])
	return cond


## Fails the suite if the engine emitted *any* error since the previous assertion.
## This is the cheapest way to turn "the scene spams errors but every check is green" into a
## red run. Call it at section boundaries, not after every line.
func check_no_engine_errors(name: String = "no_engine_errors") -> bool:
	var new_errs := new_errors()
	if new_errs.is_empty():
		return check(true, name)
	printerr("  [FAIL] %s engine_errors=%d first=%s" % [name, new_errs.size(), new_errs[0].get("code", "")])
	results.append({"name": name, "ok": false, "detail": "engine_errors=%d" % new_errs.size(), "errors": new_errs})
	failed += 1
	return false


## Asserts that no captured error mentions `needle` — narrower than the global check and the
## right tool for a regression test of one fixed bug ("garage no longer reports is_inside_tree").
func check_no_error_matching(needle: String, name: String = "") -> bool:
	var label := name if name != "" else "no_error_matching_" + needle.validate_filename()
	if _capture == null:
		return check(true, label, "(no capture)")
	return check(not _capture.has_error_matching(needle), label, "(needle='%s')" % needle)


# ---------------------------------------------------------------------------------------------
# Reading state
# ---------------------------------------------------------------------------------------------

## Engine errors captured since the previous assertion was recorded.
func new_errors() -> Array[Dictionary]:
	if _capture == null:
		return []
	var all: Array[Dictionary] = _capture.errors()
	var out: Array[Dictionary] = []
	for i in range(_errors_at_last_check, all.size()):
		out.append(all[i])
	_errors_at_last_check = all.size()
	return out


func error_count() -> int:
	return _capture.error_count() if _capture != null else 0


func warning_count() -> int:
	return _capture.warning_count() if _capture != null else 0


## Every captured error, deduplicated by message (the "same error 900×" view).
func distinct_errors() -> Array[String]:
	if _capture == null:
		return []
	return _capture.distinct_errors()


## Raw capture object (for a suite that wants `messages()` or a custom report).
func capture() -> LogCapture:
	return _capture


# ---------------------------------------------------------------------------------------------
# Reporting
# ---------------------------------------------------------------------------------------------

func save_report(path: String = "") -> void:
	var target := path
	if target == "":
		target = "res://reports/%s.json" % suite_name
	var payload := {
		"suite": suite_name,
		"passed": passed,
		"failed": failed,
		"engine_errors": error_count(),
		"engine_warnings": warning_count(),
		"checks": results,
		"distinct_errors": distinct_errors(),
	}
	var abs_path := target if target.begins_with("user://") or target.begins_with("/") else ProjectSettings.globalize_path(target)
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		push_warning("TestKit.save_report: cannot write " + abs_path)
		return
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()


## "18/20 checks, 2 failed, 0 engine errors" — one line for a hand-off message.
func summary() -> String:
	return "%d/%d checks, %d failed, %d engine errors" % [passed, passed + failed, failed, error_count()]
