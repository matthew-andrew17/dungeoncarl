extends RefCounted
## Runs a child Godot process and fails it on any engine/script error, a timeout, a bad exit code,
## or missing expected output. Used by tools/dev.gd (and therefore CI).
##
## Why: a smoke test that "passes" while printing ERROR lines hides real bugs, and a parse error in
## the main scene makes Godot idle forever instead of exiting. Script and parse errors kill the
## child immediately.
##
## Loaded with preload() (no class_name) so it works before the class cache exists.

## Any line containing one of these is an error.
const ERROR_MARKERS: Array[String] = ["SCRIPT ERROR", "Parse Error", "USER ERROR", "ERROR:"]
## These end the run at once (the engine would otherwise keep running with a broken script).
const FATAL_MARKERS: Array[String] = ["SCRIPT ERROR", "Parse Error", "Failed to load script"]
## Known harmless noise (audio devices on desktop machines; headless uses a dummy driver).
## Headless exit tears the renderer down before the TextServer, so text RIDs created by real UI
## widgets log "leaked at exit" ERROR lines at shutdown even with perfect cleanup; a run's own
## result line and exit code decide pass/fail.
const IGNORED_MARKERS: Array[String] = ["WASAPI", "audio_driver", "AudioDriver", "leaked at exit",
	"resources still in use at exit"]
const POLL_MSEC := 20

var label := ""
var exit_code := -1
var errors: PackedStringArray = []
var output := ""
var failure := ""
var elapsed := 0.0


## args go to the child Godot (the project path is added automatically). expect is an optional
## regex that must appear in the output. Returns true on success.
func run(p_label: String, args: PackedStringArray, timeout_sec: float, expect: String = "", verbose: bool = false) -> bool:
	label = p_label
	var child_args := PackedStringArray(["--path", ProjectSettings.globalize_path("res://")])
	child_args.append_array(args)
	var start := Time.get_ticks_msec()
	print("[check] %s: godot %s" % [label, " ".join(args)])
	var info := OS.execute_with_pipe(OS.get_executable_path(), child_args, false)
	if info.is_empty():
		return _fail("could not start Godot")
	var pid: int = info.pid
	var pipes: Array[FileAccess] = [info.stdio, info.stderr]
	var partial := ["", ""]
	var killed := false
	while true:
		for i in pipes.size():
			var chunk := pipes[i].get_buffer(65536)
			if chunk.is_empty():
				continue
			partial[i] += chunk.get_string_from_utf8()
			var lines: PackedStringArray = partial[i].split("\n")
			partial[i] = lines[lines.size() - 1]
			for j in lines.size() - 1:
				if _scan_line(lines[j], verbose) and not killed:
					OS.kill(pid)
					killed = true
		elapsed = (Time.get_ticks_msec() - start) / 1000.0
		if not OS.is_process_running(pid):
			break
		if elapsed > timeout_sec:
			OS.kill(pid)
			_drain(pipes, partial, verbose)
			return _fail("timed out after %.0fs" % timeout_sec)
		OS.delay_msec(POLL_MSEC)
	_drain(pipes, partial, verbose)
	exit_code = OS.get_process_exit_code(pid)
	if killed:
		return _fail("fatal script error")
	if not errors.is_empty():
		return _fail("%d error line(s) in output" % errors.size())
	if exit_code != 0:
		return _fail("exit code %d" % exit_code)
	if expect != "":
		var re := RegEx.create_from_string(expect)
		if re.search(output) == null:
			return _fail("expected output matching /%s/ not found" % expect)
	print("[check] PASS %s (%.1fs)" % [label, elapsed])
	return true


func _drain(pipes: Array[FileAccess], partial: Array, verbose: bool) -> void:
	for i in pipes.size():
		var chunk := pipes[i].get_buffer(1 << 20)
		var text: String = partial[i] + chunk.get_string_from_utf8()
		for line in text.split("\n"):
			if line != "":
				_scan_line(line, verbose)
		partial[i] = ""


## Records the line; returns true if it is fatal.
func _scan_line(line: String, verbose: bool) -> bool:
	output += line + "\n"
	if verbose or line.begins_with("[") or line.contains("FAIL") or line.contains(" tests, "):
		print("    " + line)
	for ignored in IGNORED_MARKERS:
		if line.contains(ignored):
			return false
	for marker in ERROR_MARKERS:
		if line.contains(marker):
			errors.append(line)
			if not verbose:
				print("    " + line)
			for fatal in FATAL_MARKERS:
				if line.contains(fatal):
					return true
			return false
	return false


func _fail(reason: String) -> bool:
	failure = reason
	print("[check] FAIL %s: %s (%.1fs)" % [label, reason, elapsed])
	for e in errors.slice(0, 10):
		print("    > " + e)
	return false
