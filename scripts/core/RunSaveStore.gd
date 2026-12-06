class_name RunSaveStore
extends RefCounted

## 本地生涯纪录、零数值局外里程碑成就、危险 0-5 解锁与图鉴持久化模块

const DANGER_DEFS: Array[Dictionary] = [
	{"level": 0, "name": "D0 标准裂隙", "desc": "标准 10 波体验：第 6 波起出现精英，第 5/10 波轮换四阵营霸主。"},
	{"level": 1, "name": "D1 裂隙涌动", "desc": "第 4 波起提前刷新精英怪，敌方生命 +15%、伤害 +15%。"},
	{"level": 2, "name": "D2 词缀觉醒", "desc": "精英怪概率携带双词缀，敌方弹幕速度 +12%。"},
	{"level": 3, "name": "D3 霸主狂怒", "desc": "Boss 生命 +25%，全体敌人生命 +12%、移速 +8%。"},
	{"level": 4, "name": "D4 猩红侵蚀", "desc": "波间回复降至 20%，敌方伤害 +12%、商店基础刷新 +2 灵珠。"},
	{"level": 5, "name": "D5 终焉裂隙", "desc": "第 10 波终战直面双终阶霸主，敌人全面强化，通关授予皇冠徽章！"},
]

const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": "first_clear", "title": "裂隙征服者", "desc": "任意主将首次通关第 10 波主线", "reward_text": "解锁史诗神器【霸主征印】与危险 1"},
	{"id": "perfect_dodger", "title": "瞬步大师", "desc": "单局累计触发 5 次精准闪避", "reward_text": "解锁史诗神器【镜影残羽】"},
	{"id": "ult_master", "title": "裂隙解放", "desc": "单局释放 3 次主将裂隙大招", "reward_text": "解锁史诗神器【裂隙催化剂】"},
	{"id": "mythic_forger", "title": "神话铸造者", "desc": "单局将任意法术突破至 5★ 神话", "reward_text": "解锁史诗神器【星冕冠环】"},
	{"id": "synergy_6", "title": "阵营宗师", "desc": "单局激活任意阵营 6 阶终极羁绊", "reward_text": "生涯荣誉里程碑"},
	{"id": "endless_15", "title": "双霸主猎手", "desc": "在裂隙无尽模式中击败第 15 波双霸主", "reward_text": "生涯荣誉里程碑"},
	{"id": "clear_lyonar", "title": "圣光凯旋", "desc": "使用圣光统帅通关主线", "reward_text": "阿杰恩胜利印记"},
	{"id": "clear_songhai", "title": "影刃归鞘", "desc": "使用疾风影刃通关主线", "reward_text": "凯莱奥斯胜利印记"},
	{"id": "clear_abyssian", "title": "深渊加冕", "desc": "使用暗影织网通关主线", "reward_text": "莉莉丝胜利印记"},
	{"id": "clear_vanar", "title": "凛冬永驻", "desc": "使用极寒行者通关主线", "reward_text": "菲丝胜利印记"},
	{"id": "danger_3_clear", "title": "狂怒克星", "desc": "通关危险等级 D3 或以上", "reward_text": "高难征服印记"},
	{"id": "danger_5_clear", "title": "终焉主宰", "desc": "通关最高危险等级 D5 终焉裂隙", "reward_text": "全主将荣耀皇冠"},
]

var best_wave: int = 0
var best_kills: int = 0
var clears: int = 0
var unlocked_danger: int = 0
var hero_best_danger: Dictionary = {}
var achievements: Array[String] = []
var seen_bosses: Array[String] = []

var wave10_cleared_this_run: bool = false
var last_run_new_record: bool = false
var newly_unlocked_this_run: Array[String] = []


func load_records() -> void:
	if not FileAccess.file_exists(GameConstants.RECORDS_PATH):
		return
	var raw := FileAccess.get_file_as_string(GameConstants.RECORDS_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		best_wave = int(parsed.get("best_wave", 0))
		best_kills = int(parsed.get("best_kills", 0))
		clears = int(parsed.get("clears", 0))
		unlocked_danger = clampi(int(parsed.get("unlocked_danger", 1 if clears > 0 else 0)), 0, 5)
		var hbd: Variant = parsed.get("hero_best_danger", {})
		if hbd is Dictionary:
			hero_best_danger = hbd.duplicate()
		achievements.clear()
		for a in parsed.get("achievements", []):
			achievements.append(str(a))
		seen_bosses.clear()
		for b in parsed.get("seen_bosses", []):
			seen_bosses.append(str(b))


func save_records() -> void:
	var f := FileAccess.open(GameConstants.RECORDS_PATH, FileAccess.WRITE)
	if f == null:
		return
	var payload := {
		"best_wave": best_wave,
		"best_kills": best_kills,
		"clears": clears,
		"unlocked_danger": unlocked_danger,
		"hero_best_danger": hero_best_danger,
		"achievements": achievements,
		"seen_bosses": seen_bosses,
	}
	f.store_string(JSON.stringify(payload, "  "))
	f.close()


func reset_run_flags() -> void:
	wave10_cleared_this_run = false
	last_run_new_record = false
	newly_unlocked_this_run.clear()


func has_achievement(ach_id: String) -> bool:
	return achievements.has(ach_id)


func unlock_achievement(ach_id: String) -> bool:
	if ach_id.is_empty() or achievements.has(ach_id):
		return false
	achievements.append(ach_id)
	newly_unlocked_this_run.append(ach_id)
	return true


func mark_boss_seen(boss_id: String) -> void:
	if boss_id.is_empty() or seen_bosses.has(boss_id):
		return
	seen_bosses.append(boss_id)
	save_records()


func is_item_unlocked(kind: String, item_id: String) -> bool:
	if kind == ShopOffer.KIND_ARTIFACT:
		var art := DataDB.get_artifact(item_id)
		var req := str(art.get("unlock_achievement", ""))
		if not req.is_empty():
			return has_achievement(req)
	return true


func get_hero_best_danger(hero_id: String) -> int:
	return int(hero_best_danger.get(hero_id, -1))


func get_achievement_title(ach_id: String) -> String:
	for a in ACHIEVEMENTS:
		if str(a["id"]) == ach_id:
			return "%s（%s）" % [a["title"], a["reward_text"]]
	return ach_id


func record_run_progress(
	wave: int,
	kills: int,
	is_wave10_clear: bool = false,
	hero_id: String = "",
	danger_level: int = 0,
	perfect_dodges: int = 0,
	ultimates_used: int = 0,
	has_mythic: bool = false,
	has_synergy_6: bool = false
) -> void:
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
		if danger_level + 1 > unlocked_danger and unlocked_danger < 5:
			unlocked_danger = mini(5, danger_level + 1)
		if not hero_id.is_empty():
			var prev_d := int(hero_best_danger.get(hero_id, -1))
			if danger_level > prev_d:
				hero_best_danger[hero_id] = danger_level
		if unlock_achievement("first_clear"):
			changed = true
		match hero_id:
			"lyonar_general":
				if unlock_achievement("clear_lyonar"):
					changed = true
			"songhai_general":
				if unlock_achievement("clear_songhai"):
					changed = true
			"abyssian_general":
				if unlock_achievement("clear_abyssian"):
					changed = true
			"vanar_general":
				if unlock_achievement("clear_vanar"):
					changed = true
		if danger_level >= 3 and unlock_achievement("danger_3_clear"):
			changed = true
		if danger_level >= 5 and unlock_achievement("danger_5_clear"):
			changed = true
		changed = true

	if perfect_dodges >= 5 and unlock_achievement("perfect_dodger"):
		changed = true
	if ultimates_used >= 3 and unlock_achievement("ult_master"):
		changed = true
	if has_mythic and unlock_achievement("mythic_forger"):
		changed = true
	if has_synergy_6 and unlock_achievement("synergy_6"):
		changed = true
	if wave >= 15 and unlock_achievement("endless_15"):
		changed = true

	if changed:
		save_records()
