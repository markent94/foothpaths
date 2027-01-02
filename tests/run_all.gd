extends SceneTree
## Runs every part of the rule checks and every scripted play, as many at a time as the computer has cores, and sums them
## up. Run from the project folder:
##   godot --headless --path . -s tests/run_all.gd
## What each part prints and the screenshots of the plays end up in tests/out.

const Checks := preload("res://tests/test_world.gd")
const Plays := preload("res://tests/play.gd")
const OUT := "res://tests/out/"
const LIMIT := 200.0  # seconds that a part may take
const WINDOW: Array[String] = ["--fixed-fps", "30", "--disable-vsync", "--resolution", "1280x720", "--position", "6000,200"]  # out of sight

var _running := {}  # process id -> [log file, when it started]
var _passed := 0
var _failed := 0


func _initialize() -> void:
	var waiting: Array[Array] = []  # [script, part]; the plays take longest, so they go first
	for part in Plays.PARTS:
		waiting.append(["play", part])
	for part in Checks.PARTS:
		waiting.append(["test_world", part])
	while not waiting.is_empty() or not _running.is_empty():
		while not waiting.is_empty() and _running.size() < OS.get_processor_count():
			_start(waiting.pop_front())
		OS.delay_msec(100)
		for pid: int in _running.keys():
			_look_at(pid)
	print("%d checks passed in %d parts, %d plays, %d problems" % [_passed, Checks.PARTS.size(), Plays.PARTS.size(), _failed])
	quit(1 if _failed > 0 else 0)


func _start(what: Array) -> void:
	var log_file := ProjectSettings.globalize_path(OUT) + "%s_%s.txt" % what
	var args: Array[String] = ["--path", ProjectSettings.globalize_path("res://"), "--log-file", log_file]
	args.append_array(WINDOW if what[0] == "play" else ["--headless"])
	args.append_array(["-s", "res://tests/%s.gd" % what[0], "--", what[1]])
	_running[OS.create_process(OS.get_executable_path(), args)] = [log_file, Time.get_ticks_msec()]


# Reads what a part has printed, once it is done.
func _look_at(pid: int) -> void:
	var took: float = (Time.get_ticks_msec() - _running[pid][1]) / 1000.0
	var too_long: bool = OS.is_process_running(pid) and took > LIMIT
	if too_long:
		OS.kill(pid)
	elif OS.is_process_running(pid):
		return
	var log_file: String = _running[pid][0]
	_running.erase(pid)
	var problems := PackedStringArray()
	if too_long:
		problems.append("took too long")
	elif OS.get_process_exit_code(pid) != 0:
		problems.append("exit code %d" % OS.get_process_exit_code(pid))
	for line in FileAccess.get_file_as_string(log_file).split("\n"):
		if line.contains("ERROR") or line.begins_with("FAILED"):
			problems.append(line)
		elif line.contains(" passed, "):
			_passed += line.get_slice(" ", 0).to_int()
	_failed += problems.size()
	print("%s: %s, %.0f s" % [log_file.get_file().get_basename(), "fine" if problems.is_empty() else "PROBLEMS", took])
	for problem in problems:
		print("    ", problem)
