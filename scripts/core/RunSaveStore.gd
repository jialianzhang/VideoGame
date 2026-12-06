class_name RunSaveStore
extends RefCounted

## 本地生涯纪录持久化模块（后续扩展局外天赋/图鉴解锁时可直接在此追加字段）

var best_wave: int = 0
var best_kills: int = 0
var clears: int = 0

var wave10_cleared_this_run: bool = false
var last_run_new_record: bool = false


func load_records() -> void:
	if not FileAccess.file_exists(GameConstants.RECORDS_PATH):
		return
	var raw := FileAccess.get_file_as_string(GameConstants.RECORDS_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		best_wave = int(parsed.get("best_wave", 0))
		best_kills = int(parsed.get("best_kills", 0))
		clears = int(parsed.get("clears", 0))


func save_records() -> void:
	var f := FileAccess.open(GameConstants.RECORDS_PATH, FileAccess.WRITE)
	if f == null:
		return
	var payload := {
		"best_wave": best_wave,
		"best_kills": best_kills,
		"clears": clears,
	}
	f.store_string(JSON.stringify(payload, "  "))
	f.close()


func reset_run_flags() -> void:
	wave10_cleared_this_run = false
	last_run_new_record = false


func record_run_progress(wave: int, kills: int, is_wave10_clear: bool = false) -> void:
	var changed := false
	if wave > best_wave:
		best_wave = wave
		last_run_new_record = true
		changed = true
	if kills > best_kills:
		best_kills = kills
		changed = true
	if is_wave10_clear and not wave10_cleared_this_run:
		wave10_cleared_this_run = true
		clears += 1
		changed = true
	if changed:
		save_records()
