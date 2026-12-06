extends Node

## 全局静态配表数据库（加载 data/*.json 并提供只读查询与无尽波次生成）

const PATH_HEROES := "res://data/heroes.json"
const PATH_SPELLS := "res://data/spells.json"
const PATH_SYNERGIES := "res://data/synergies.json"
const PATH_ARTIFACTS := "res://data/artifacts.json"
const PATH_ENEMIES := "res://data/enemies.json"
const PATH_WAVES := "res://data/waves.json"
const PATH_BIOMES := "res://data/biomes.json"

var heroes: Array = []
var heroes_by_id: Dictionary = {}

var spells: Array = []
var spells_by_id: Dictionary = {}

var synergies: Dictionary = {}

var artifacts: Array = []
var artifacts_by_id: Dictionary = {}

var enemies: Dictionary = {}
var waves: Array = []
var biomes: Dictionary = {}  # biome_id -> BiomeDef


func _ready() -> void:
	_load_all()


func _load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("DataDB missing JSON: " + path)
		return null
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_error("DataDB failed to parse JSON: " + path)
	return parsed


func _load_all() -> void:
	var h: Variant = _load_json(PATH_HEROES)
	if h is Array:
		heroes = h
		heroes_by_id.clear()
		for item in heroes:
			heroes_by_id[item["id"]] = item

	var sp: Variant = _load_json(PATH_SPELLS)
	if sp is Array:
		spells = sp
		spells_by_id.clear()
		for item in spells:
			spells_by_id[item["id"]] = item

	var syn: Variant = _load_json(PATH_SYNERGIES)
	if syn is Dictionary:
		synergies = syn

	var art: Variant = _load_json(PATH_ARTIFACTS)
	if art is Array:
		artifacts = art
		artifacts_by_id.clear()
		for item in artifacts:
			artifacts_by_id[item["id"]] = item

	var en: Variant = _load_json(PATH_ENEMIES)
	if en is Dictionary:
		enemies = en

	var wv: Variant = _load_json(PATH_WAVES)
	if wv is Array:
		waves = wv

	var bm: Variant = _load_json(PATH_BIOMES)
	if bm is Dictionary:
		biomes.clear()
		for bid in bm.keys():
			biomes[str(bid)] = BiomeDef.from_dict(str(bid), bm[bid])


func get_hero(hero_id: String) -> Dictionary:
	return heroes_by_id.get(hero_id, heroes[0] if heroes.size() > 0 else {})


func get_spell(spell_id: String) -> Dictionary:
	return spells_by_id.get(spell_id, {})


func get_spell_tier(spell_id: String, tier: int) -> Dictionary:
	var spell := get_spell(spell_id)
	if spell.is_empty():
		return {}
	var tiers: Array = spell.get("tiers", [])
	if tiers.is_empty():
		return {}
	var idx := clampi(tier - 1, 0, tiers.size() - 1)
	return tiers[idx]


func get_artifact(artifact_id: String) -> Dictionary:
	return artifacts_by_id.get(artifact_id, {})


func get_enemy(enemy_id: String) -> Dictionary:
	return enemies.get(enemy_id, {})


func get_biome(biome_id: String) -> BiomeDef:
	if biomes.has(biome_id):
		return biomes[biome_id]
	if biomes.has(GameConstants.DEFAULT_BIOME_ID):
		return biomes[GameConstants.DEFAULT_BIOME_ID]
	return BiomeDef.new()


## 根据当前波次、主将出身阵营与本局随机 Boss 决定本波战斗生态
## 第 5 终极生态「裂隙穹核」严格限定于 D5 第 10 波双霸主终战 & 无尽每 5 波双 Boss 决战！
func pick_biome_for_wave(wave_num: int, hero_id: String) -> String:
	var hero := get_hero(hero_id)
	var home_fac := str(hero.get("faction", GameConstants.DEFAULT_BIOME_ID))
	var order := GameConstants.FACTIONS
	if wave_num > GameConstants.MAX_WAVES:
		if wave_num % 5 == 0:
			return "rift_core"
		return order[(wave_num - (GameConstants.MAX_WAVES + 1)) % order.size()]
	match wave_num:
		1, 2:
			return home_fac
		3, 4:
			var idx := (order.find(home_fac) + 1) % order.size()
			return order[idx]
		5:
			return "lyonar" if GameState.run_mid_boss == "boss_solaris" else "songhai"
		6, 7:
			return "abyssian"
		8, 9:
			return "lyonar"
		10:
			if GameState.danger_level >= 5:
				return "rift_core"
			return "abyssian" if GameState.run_final_boss == "boss_voidmother" else "vanar"
		_:
			return home_fac


func get_wave(wave_num: int) -> Dictionary:
	var d := clampi(GameState.danger_level, 0, 5)
	if wave_num >= 1 and wave_num <= waves.size():
		var base: Dictionary = waves[wave_num - 1].duplicate(true)
		# 动态接入本局第 5 波 / 第 10 波轮换 Boss（D5 第 10 波触发双终阶霸主！）
		if wave_num == 5:
			base["boss"] = GameState.run_mid_boss
		elif wave_num == 10:
			base["boss"] = GameState.run_final_boss
			if d >= 5:
				base["bosses"] = ["boss_borealjuggernaut", "boss_voidmother"]

		var elite_start_wave := 4 if d >= 1 else 6
		if not base.has("elite_chance"):
			base["elite_chance"] = 0.0 if wave_num < elite_start_wave else minf(0.42, 0.07 + float(wave_num - elite_start_wave) * 0.028 + float(d) * 0.025)

		# 危险 0–5 数值缩放（血量、伤害、移速与弹幕速度均衡提升）
		var hp_mult := 1.0 + (0.15 if d >= 1 else 0.0) + (0.12 if d >= 3 else 0.0) + (0.10 if d >= 5 else 0.0)
		var dmg_mult := 1.0 + (0.15 if d >= 1 else 0.0) + (0.12 if d >= 4 else 0.0)
		var spd_mult := 1.0 + (0.08 if d >= 3 else 0.0) + (0.06 if d >= 5 else 0.0)
		var proj_mult := 1.0 + (0.12 if d >= 2 else 0.0) + (0.08 if d >= 4 else 0.0)
		base["hp_scale"] = float(base.get("hp_scale", 1.0)) * hp_mult
		base["damage_scale"] = dmg_mult
		base["speed_scale"] = spd_mult
		base["proj_speed_scale"] = proj_mult
		base["boss_hp_scale"] = 1.0 + (0.15 if d >= 1 else 0.0) + (0.20 if d >= 3 else 0.0) + (0.20 if d >= 5 else 0.0)
		return base
	return _build_endless_wave(wave_num, d)


func _build_endless_wave(wave_num: int, d: int = 0) -> Dictionary:
	var extra := maxi(1, wave_num - waves.size())
	var is_boss_wave := (wave_num % 5 == 0)
	# 无尽模式平滑承接第 10 波血量曲线（9.80 -> 12.2+）与同步成长怪物伤害/移速
	var hp_scale := 10.00 * pow(1.22, float(extra)) * (1.0 + float(d) * 0.10)
	var dmg_scale := 1.0 + float(extra) * 0.14 + float(d) * 0.10
	var spd_scale := minf(1.38, 1.04 + float(extra) * 0.025 + float(d) * 0.02)
	var proj_scale := minf(1.42, 1.05 + float(extra) * 0.03 + float(d) * 0.03)
	var pool := [
		["phantom", 4],
		["azurite_lion", 4],
		["whistler", 3],
		["sniper", 4],
		["bomber", 4],
		["shielder", 3],
		["splitter", 4],
		["rhyno", 3],
		["abomination", 4],
	]
	var cfg := {
		"wave": wave_num,
		"duration": 68 if is_boss_wave else mini(62, 46 + extra * 2),
		"spawn_interval": maxf(0.38, (1.28 if is_boss_wave else 0.60) - float(extra) * 0.022),
		"batch": mini(8, (3 if is_boss_wave else 5) + extra / 3),
		"max_alive": mini(92, (36 if is_boss_wave else 68) + extra * 4),
		"hp_scale": hp_scale,
		"damage_scale": dmg_scale,
		"speed_scale": spd_scale,
		"proj_speed_scale": proj_scale,
		"elite_chance": minf(0.45, 0.18 + float(extra) * 0.024 + float(d) * 0.02),
		"pool": pool,
		"is_endless": true,
	}
	if is_boss_wave:
		# 无尽每 5 波从 4 位阵营霸主中轮换双霸主组合
		var pairs := [
			["boss_shinkagezendo", "boss_borealjuggernaut"],
			["boss_solaris", "boss_voidmother"],
			["boss_shinkagezendo", "boss_voidmother"],
			["boss_solaris", "boss_borealjuggernaut"],
		]
		var pair_idx := ((wave_num / 5) - 3) % pairs.size()
		var pair: Array = pairs[maxi(0, pair_idx)]
		cfg["boss"] = str(pair[0])
		cfg["bosses"] = pair
		cfg["boss_hp_scale"] = pow(1.24, float(extra)) * (1.0 + float(d) * 0.10)
	return cfg


func get_faction_color(faction: String) -> Color:
	var syn: Dictionary = synergies.get(faction, {})
	return Color.html(syn.get("color", "#ffffff"))


func get_faction_name(faction: String) -> String:
	var syn: Dictionary = synergies.get(faction, {})
	return str(syn.get("name", faction))


func preview_boss_for_wave(wave_num: int) -> String:
	var w := get_wave(wave_num)
	var bid := str(w.get("boss", ""))
	if bid.is_empty():
		return ""
	var ed := get_enemy(bid)
	return str(ed.get("name", bid))
