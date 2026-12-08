extends RefCounted

## K2 dev-tooling — in-engine error/warning capture (Godot 4.4+ `OS.add_logger`).
##
## Why this exists: `qa/run_tests.sh` decides pass/fail by grepping stdout for `[FAIL]`,
## `SCRIPT ERROR` and the process exit code. Nothing inside the engine can see the errors the
## engine itself emits — so a suite could print 100 green checks while the scene underneath
## spammed `ERROR: Condition "!is_inside_tree()" is true` on every frame and still be "ok".
## This helper installs a `Logger` subclass, keeps every engine error/warning in memory with
## its GDScript backtrace (file:line of the *user* frame, not of `push_error`), and can dump
## them as JSON so a CI log or an agent can read the first real frame of a failure.
##
## Verified on 4.7.2: `Logger` is a scriptable base class; `OS.add_logger()` installs it; the
## callbacks fire for `push_error`, `push_warning`, engine-level `ERR_*` reports and unhandled
## runtime errors. `_log_error()` receives `script_backtraces`, whose first non-empty frame is
## the GDScript location that raised (backtrace frame 0 is the logger callback itself).
##
## Usage (any SceneTree suite or qa/ probe):
##     var log := K2LogCapture.new()
##     log.install()
##     ... exercise the game ...
##     log.uninstall()                       # always, or the next run inherits the sink
##     print(log.summary_line())             # "errors=0 warnings=2"
##     check(log.error_count() == 0, "no_engine_errors", log.first_error_location())
##
## The class is deliberately dependency-free (no autoload, no `class_name` global) so a
## headless `--script` run can use it before the project's autoloads exist.

class _Sink:
	extends Logger

	var errors: Array[Dictionary] = []
	var messages: Array[String] = []
	## Optional filter: when non-empty, only messages containing one of these survive
	## (used to ignore known-benign noise such as the cold-cache font warning).
	var ignore_substrings: PackedStringArray = PackedStringArray()

	func _log_error(
		function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]
	) -> void:
		for needle in ignore_substrings:
			if needle != "" and (code.contains(needle) or rationale.contains(needle)):
				return
		var bt_file := ""
		var bt_line := 0
		var bt_function := ""
		var frames := 0
		for bt in script_backtraces:
			if bt == null:
				continue
			frames += bt.get_frame_count()
			for i in range(bt.get_frame_count()):
				var f := bt.get_frame_file(i)
				# Frame 0 of the first backtrace is this logger; skip it and any engine file.
				if f.begins_with("res://qa/support/") or f == "":
					continue
				if bt_file == "":
					bt_file = f
					bt_line = bt.get_frame_line(i)
					bt_function = bt.get_frame_function(i)
		errors.append({
			"error": error_type == 0,  # ERROR_TYPE_ERROR = 0, WARNING = 1
			"code": code,
			"engine_file": file,
			"engine_line": line,
			"script_file": bt_file,
			"script_line": bt_line,
			"script_function": bt_function,
			"frames": frames,
		})

	func _log_message(message: String, error: bool) -> void:
		if not error:
			messages.append(message)


var _sink: _Sink = null
var _installed := false


# ---------------------------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------------------------

## Installs the sink. Safe to call twice; the second call is a no-op.
func install(ignore_substrings: PackedStringArray = PackedStringArray()) -> void:
	if _installed:
		return
	_sink = _Sink.new()
	_sink.ignore_substrings = ignore_substrings
	OS.add_logger(_sink)
	_installed = true


## Removes the sink. Call this before `quit()` in any harness, otherwise a following run in the
## same process (rare) keeps accumulating into a freed object.
func uninstall() -> void:
	if not _installed:
		return
	OS.remove_logger(_sink)
	_sink = null
	_installed = false


func is_installed() -> bool:
	return _installed


# ---------------------------------------------------------------------------------------------
# Reading the capture
# ---------------------------------------------------------------------------------------------

## All captured engine errors (`error_type == 0`), newest last.
func errors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _sink == null:
		return out
	for e in _sink.errors:
		if e["error"]:
			out.append(e)
	return out


## All captured engine warnings.
func warnings() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _sink == null:
		return out
	for e in _sink.errors:
		if not e["error"]:
			out.append(e)
	return out


func error_count() -> int:
	return errors().size()


func warning_count() -> int:
	return warnings().size()


## Every captured `print()`/`printerr()` line, in order. Useful when a probe script is itself
## the system under test and its stdout cannot be grepped reliably.
func messages() -> Array[String]:
	return _sink.messages.duplicate() if _sink != null else []


func clear() -> void:
	if _sink != null:
		_sink.errors.clear()
		_sink.messages.clear()


## "errors=0 warnings=2" — one line, safe for a test detail argument.
func summary_line() -> String:
	return "errors=%d warnings=%d" % [error_count(), warning_count()]


## First error as "file:line (function)", or "none".
func first_error_location() -> String:
	var errs := errors()
	if errs.is_empty():
		return "none"
	return "%s:%d (%s)" % [errs[0]["script_file"], errs[0]["script_line"], errs[0]["script_function"]]


## First error message text, or "".
func first_error_code() -> String:
	var errs := errors()
	return str(errs[0]["code"]) if not errs.is_empty() else ""


## True when any error came from `needle` (a res:// path or a substring of the message).
## This is how a suite asserts "the code path I fixed no longer reports anything", instead of
## asserting on a global count that unrelated warnings would break.
func has_error_matching(needle: String) -> bool:
	for e in errors():
		if str(e["code"]).contains(needle) or str(e["script_file"]).contains(needle):
			return true
	return false


# ---------------------------------------------------------------------------------------------
# Reporting
# ---------------------------------------------------------------------------------------------

## Multi-line human-readable dump (first `limit` entries each way) for stdout.
func report(limit := 20) -> String:
	var lines: Array[String] = []
	var errs := errors()
	var warns := warnings()
	lines.append("engine errors: %d   engine warnings: %d" % [errs.size(), warns.size()])
	for i in range(mini(limit, errs.size())):
		lines.append("  E " + _format_entry(errs[i]))
	for i in range(mini(limit, warns.size())):
		lines.append("  W " + _format_entry(warns[i]))
	if errs.size() > limit:
		lines.append("  … %d more errors" % (errs.size() - limit))
	return "\n".join(lines)


## Machine-readable payload for `reports/*.json` (CI artifact / agent consumption).
func to_dict() -> Dictionary:
	return {
		"error_count": error_count(),
		"warning_count": warning_count(),
		"errors": errors(),
		"warnings": warnings(),
	}


## Writes the capture to an absolute or res:// path. Returns OK / an Error.
func save_json(path: String) -> Error:
	var target := path if path.begins_with("user://") or path.begins_with("/") else ProjectSettings.globalize_path(path)
	var f := FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.close()
	return OK


## Convenience: returns a compact multi-line string naming every error once (deduplicated by
## message text) — the fastest way to see "the same error 900 times" for what it is.
func distinct_errors() -> Array[String]:
	var seen := {}
	var out: Array[String] = []
	for e in errors():
		var key := str(e["code"])
		if seen.has(key):
			seen[key] += 1
			continue
		seen[key] = 1
		out.append("%s  @ %s:%d" % [key, e["script_file"], e["script_line"]])
	for i in range(out.size()):
		var key := out[i].split("  @ ")[0]
		if int(seen.get(key, 1)) > 1:
			out[i] += "  (×%d)" % int(seen[key])
	return out


## Renders one captured dictionary as "ERROR <message>  @ file:line (function)".
func _format_entry(e: Dictionary) -> String:
	var kind := "ERROR" if e["error"] else "WARNING"
	var where := str(e["engine_file"]) + ":" + str(e["engine_line"])
	if str(e["script_file"]) != "":
		where = str(e["script_file"]) + ":" + str(e["script_line"]) + " (" + str(e["script_function"]) + ")"
	return "%s %s  @ %s" % [kind, e["code"], where]
