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


## 根据当前波次与主将出身阵营决定本波战斗生态
func pick_biome_for_wave(wave_num: int, hero_id: String) -> String:
	var hero := get_hero(hero_id)
	var home_fac := str(hero.get("faction", GameConstants.DEFAULT_BIOME_ID))
	var order := GameConstants.FACTIONS
	if wave_num > GameConstants.MAX_WAVES:
		return order[(wave_num - (GameConstants.MAX_WAVES + 1)) % order.size()]
	match wave_num:
		1, 2:
			return home_fac
		3, 4:
			var idx := (order.find(home_fac) + 1) % order.size()
			return order[idx]
		5:
			return "songhai"
		6, 7:
			return "abyssian"
		8, 9:
			return "lyonar"
		10:
			return "vanar"
		_:
			return home_fac


func get_wave(wave_num: int) -> Dictionary:
	if wave_num >= 1 and wave_num <= waves.size():
		var base: Dictionary = waves[wave_num - 1].duplicate(true)
		# 第 6 波起自然引入精英怪，提升战斗节奏与升星残页产出
		if not base.has("elite_chance"):
			base["elite_chance"] = 0.0 if wave_num < 6 else (0.07 + float(wave_num - 6) * 0.025)
		return base
	return _build_endless_wave(wave_num)


func _build_endless_wave(wave_num: int) -> Dictionary:
	var extra := maxi(1, wave_num - waves.size())
	var is_boss_wave := (wave_num % 5 == 0)
	var hp_scale := 3.25 * pow(1.24, float(extra))
	var pool := [
		["phantom", 4],
		["azurite_lion", 4],
		["whistler", 4],
		["rhyno", 4],
		["abomination", 4],
		["archer", 3],
	]
	var cfg := {
		"wave": wave_num,
		"duration": 68 if is_boss_wave else mini(62, 46 + extra * 2),
		"spawn_interval": maxf(0.38, (1.30 if is_boss_wave else 0.62) - float(extra) * 0.022),
		"batch": mini(8, (3 if is_boss_wave else 5) + extra / 3),
		"max_alive": mini(92, (36 if is_boss_wave else 68) + extra * 4),
		"hp_scale": hp_scale,
		"elite_chance": minf(0.38, 0.16 + float(extra) * 0.024),
		"pool": pool,
		"is_endless": true,
	}
	if is_boss_wave:
		# 无尽模式每 5 波（第 15/20/... 波）同时刷新双裂隙霸主
		cfg["boss"] = "boss_shinkagezendo"
		cfg["bosses"] = ["boss_shinkagezendo", "boss_borealjuggernaut"]
		cfg["boss_hp_scale"] = pow(1.26, float(extra))
	return cfg


func get_faction_color(faction: String) -> Color:
	var syn: Dictionary = synergies.get(faction, {})
	return Color.html(syn.get("color", "#ffffff"))


func get_faction_name(faction: String) -> String:
	var syn: Dictionary = synergies.get(faction, {})
	return str(syn.get("name", faction))
