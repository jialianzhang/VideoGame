extends Node

## 开发期 HD-2D 3D 舞台检视与多视角自动抓图工具 (tools/StageShowcase.tscn)
## 快捷键：
##   1–5 / ← → : 切换全部 5 大生态（圣光 / 忍庭 / 深渊 / 冰原 / 裂隙穹核）
##   P         : 循环切换氛围阶段（常态 / 波次末段高压 / Boss 一阶段 / Boss 二阶段异变）
##   C         : 循环切换镜头模式（实战中场 / 实战北移抬头 / 实战南移 / 标题巡游 / 商店预览 / 自由漫游）
##   Q         : 循环切换画面品质（电影 / 平衡 / 流畅）
##   SPACE     : 在场中生成 4 种地面战斗战痕 + 触发 5★ 神话场景光影共振
##   H         : 显隐调试 HUD
## 命令行自动验收：
##   godot --path . --windowed --resolution 1600x900 res://tools/StageShowcase.tscn -- --capture-dir=scratch/stage_v3

const BIOMES := ["lyonar", "songhai", "abyssian", "vanar", "rift_core"]
const STATE_LABELS := ["常态", "波次末段高压", "Boss 一阶段", "Boss 二阶段异变"]
const CAM_LABELS := ["实战中场", "实战北移抬头", "实战南移", "标题全景巡游", "商店暮光预览", "自由漫游 (WASD/QE)"]

var _arena: BattleArena
var _hud_layer: CanvasLayer
var _info_label: Label
var _biome_idx: int = 0
var _state_idx: int = 0
var _cam_idx: int = 1
var _quality_idx: int = SettingsStore.QUALITY_CINEMATIC
var _free_pos: Vector3 = Vector3(29.0, 10.5, 22.0)
var _free_yaw: float = 0.0
var _free_pitch: float = -24.0


func _ready() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(GameConstants.WINDOWED_SIZE)

	GameState.start_new_run("lyonar_general")
	_arena = BattleArena.new()
	add_child(_arena)
	_arena.start_wave(1)
	_arena.wave_director.wave_time_left = 9999.0
	_arena.wave_director._spawn_portals.clear()
	_arena.player.invuln_timer = 99999.0

	_setup_hud()
	_apply_current_selection()

	var cap_dir := _get_capture_dir_arg()
	if not cap_dir.is_empty():
		call_deferred("_run_verification_capture", cap_dir)


func _get_capture_dir_arg() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):
			return a.substr("--capture-dir=".length())
	return ""


func _setup_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 30
	add_child(_hud_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(18, 18)
	panel.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.05, 0.07, 0.12, 0.86), UIPalette.ACCENT_GOLD, 2, 10, 12))
	_hud_layer.add_child(panel)

	_info_label = UIWidgets.make_label("", 15, Color("#edf2ff"))
	panel.add_child(_info_label)


func _refresh_hud() -> void:
	if _info_label == null:
		return
	var bid: String = BIOMES[_biome_idx]
	var bdef := DataDB.get_biome(bid)
	_info_label.text = "HD-2D 舞台检视器  |  生态: [%d/5] %s (%s)  |  状态: %s  |  视角: %s  |  画质: %s\n[1-5/←→] 切生态  [P] 切阶段  [C] 切镜头  [Q] 切画质  [SPACE] 战痕+神话共振  [H] 隐HUD" % [
		_biome_idx + 1, bdef.display_name, bid,
		STATE_LABELS[_state_idx],
		CAM_LABELS[_cam_idx],
		SettingsStore.get_quality_label(_quality_idx),
	]


func _apply_current_selection() -> void:
	var bid: String = BIOMES[_biome_idx]
	_arena._apply_biome(bid)
	var st := _arena.stage_3d
	if st == null:
		return
	st.apply_graphics_quality(_quality_idx)
	st.set_debug_camera_override(false)

	var r := GameConstants.ARENA_RECT
	var center := r.get_center()
	match _cam_idx:
		0:
			st.set_stage_mode(ArenaStage3D.MODE_GAMEPLAY, bid, false)
			_arena.player.position = center
			st.snap_camera_to(_arena.player.position)
		1:
			st.set_stage_mode(ArenaStage3D.MODE_GAMEPLAY, bid, false)
			_arena.player.position = Vector2(center.x, r.position.y + 340.0)
			st.snap_camera_to(_arena.player.position)
		2:
			st.set_stage_mode(ArenaStage3D.MODE_GAMEPLAY, bid, false)
			_arena.player.position = Vector2(center.x, r.end.y - 420.0)
			st.snap_camera_to(_arena.player.position)
		3:
			st.set_stage_mode(ArenaStage3D.MODE_TITLE_ORBIT, bid, false)
		4:
			st.set_stage_mode(ArenaStage3D.MODE_SHOP_PREVIEW, bid, false)
		5:
			st.set_stage_mode(ArenaStage3D.MODE_GAMEPLAY, bid, false)
			st.set_debug_camera_override(true, _free_pos, _free_pos + Vector3(0.0, -5.0, -14.0), 44.0)

	# 氛围阶段状态
	st.set_wave_tension(1.0 if _state_idx == 1 else 0.0)
	if _state_idx == 2:
		st.debug_set_boss_drama_peak(true, false)
	elif _state_idx == 3:
		st.debug_set_boss_drama_peak(true, true)
	else:
		st.debug_set_boss_drama_peak(false, false)

	_refresh_hud()


func _process(delta: float) -> void:
	if _cam_idx == 5 and _arena != null and _arena.stage_3d != null:
		var spd := 18.0 * delta
		var fwd := Vector3(-sin(deg_to_rad(_free_yaw)), 0.0, -cos(deg_to_rad(_free_yaw)))
		var right := Vector3(cos(deg_to_rad(_free_yaw)), 0.0, -sin(deg_to_rad(_free_yaw)))
		if Input.is_key_pressed(KEY_W):
			_free_pos += fwd * spd
		if Input.is_key_pressed(KEY_S):
			_free_pos -= fwd * spd
		if Input.is_key_pressed(KEY_A):
			_free_pos -= right * spd
		if Input.is_key_pressed(KEY_D):
			_free_pos += right * spd
		if Input.is_key_pressed(KEY_E):
			_free_pos.y += spd * 0.7
		if Input.is_key_pressed(KEY_Q):
			_free_pos.y = maxf(1.5, _free_pos.y - spd * 0.7)
		var look := _free_pos + Vector3(-sin(deg_to_rad(_free_yaw)), sin(deg_to_rad(_free_pitch)), -cos(deg_to_rad(_free_yaw))) * 15.0
		_arena.stage_3d.set_debug_camera_override(true, _free_pos, look, 44.0)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var kc := (event as InputEventKey).keycode
	match kc:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			_biome_idx = int(kc - KEY_1)
			_apply_current_selection()
		KEY_LEFT:
			_biome_idx = (_biome_idx - 1 + BIOMES.size()) % BIOMES.size()
			_apply_current_selection()
		KEY_RIGHT:
			_biome_idx = (_biome_idx + 1) % BIOMES.size()
			_apply_current_selection()
		KEY_P:
			_state_idx = (_state_idx + 1) % STATE_LABELS.size()
			_apply_current_selection()
		KEY_C:
			_cam_idx = (_cam_idx + 1) % CAM_LABELS.size()
			_apply_current_selection()
		KEY_Q:
			if _cam_idx != 5:
				_quality_idx = (_quality_idx + 1) % 3
				_apply_current_selection()
		KEY_H:
			if _hud_layer != null:
				_hud_layer.visible = not _hud_layer.visible
		KEY_SPACE:
			_spawn_demo_scars_and_resonance()


func _spawn_demo_scars_and_resonance() -> void:
	if _arena == null or _arena.player == null:
		return
	var c := _arena.player.global_position
	EventBus.request_spawn_ground_scar.emit(c + Vector2(-180, -60), "holy", 180.0, Color(1.0, 0.90, 0.54, 0.72))
	EventBus.request_spawn_ground_scar.emit(c + Vector2(180, -60), "scorch", 180.0, Color(1.0, 0.62, 0.56, 0.72))
	EventBus.request_spawn_ground_scar.emit(c + Vector2(-160, 120), "void", 180.0, Color(0.88, 0.52, 1.0, 0.72))
	EventBus.request_spawn_ground_scar.emit(c + Vector2(160, 120), "frost", 180.0, Color(0.74, 0.94, 1.0, 0.72))
	EventBus.request_mythic_beat.emit(c, "lyonar", false)


func _wait_render(frames: int = 8) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _save_shot(out_dir: String, filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(filename))
	print("[StageShowcase] Saved: ", out_dir.path_join(filename))


func _run_verification_capture(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	AudioMgr.muted = true
	_hud_layer.visible = false
	var empty_slots: Array[SpellSlot] = []
	GameState.set_debug_loadout(empty_slots, [], 999, 0, 0, 0)
	_arena.spell_runner.reset_cooldowns()
	await _wait_render(6)

	var r := GameConstants.ARENA_RECT
	var center := r.get_center()
	var north_pos := Vector2(center.x, r.position.y + 340.0)

	# 1–10: 5 大生态 × （北移抬头常态 + Boss 二阶段异变含战痕）
	var scar_map := {
		"lyonar": ["holy", Color(1.0, 0.90, 0.55, 0.72)],
		"songhai": ["scorch", Color(1.0, 0.58, 0.56, 0.72)],
		"abyssian": ["void", Color(0.88, 0.52, 1.0, 0.72)],
		"vanar": ["frost", Color(0.74, 0.95, 1.0, 0.72)],
		"rift_core": ["holy", Color(0.75, 0.96, 1.0, 0.72)],
	}
	var shot_idx := 1
	for bi in range(BIOMES.size()):
		var bid: String = BIOMES[bi]
		_biome_idx = bi
		_quality_idx = SettingsStore.QUALITY_CINEMATIC
		_cam_idx = 1
		_state_idx = 0
		_apply_current_selection()
		_arena.player.position = north_pos
		_arena.stage_3d.snap_camera_to(north_pos)
		await _wait_render(14)
		await _save_shot(out_dir, "%02d_%s_north_normal.png" % [shot_idx, bid])
		shot_idx += 1

		# Boss 二阶段巅峰异变 + 克制战痕
		_state_idx = 3
		_apply_current_selection()
		_arena.player.position = north_pos
		_arena.stage_3d.snap_camera_to(north_pos)
		var sc_cfg: Array = scar_map[bid]
		EventBus.request_spawn_ground_scar.emit(north_pos + Vector2(-210, 60), str(sc_cfg[0]), 195.0, sc_cfg[1])
		EventBus.request_spawn_ground_scar.emit(north_pos + Vector2(210, 80), str(sc_cfg[0]), 185.0, sc_cfg[1])
		await _wait_render(16)
		await _save_shot(out_dir, "%02d_%s_boss_p2.png" % [shot_idx, bid])
		shot_idx += 1

	# 11: 中场实战可读性对比（圣光金殿：4 种战痕 + 敌人 + 英雄 + 5★ 特效叠加）
	_biome_idx = 0
	_state_idx = 0
	_cam_idx = 0
	_quality_idx = SettingsStore.QUALITY_CINEMATIC
	_apply_current_selection()
	_arena.player.position = center
	_arena.stage_3d.snap_camera_to(center)
	_arena.debug_spawn_enemy("rhyno", center + Vector2(-210, -40), 4.0, true)
	_arena.debug_spawn_enemy("azurite_lion", center + Vector2(220, 50), 3.0, false)
	_arena.debug_spawn_interactable("biome_rune", center + Vector2(-260, 120))
	_spawn_demo_scars_and_resonance()
	EventBus.request_spawn_fx.emit("pfx_mythic_smite", center + Vector2(180, -35), 1.65, 0.0, Color(1.38, 1.30, 1.0))
	await _wait_render(10)
	await _save_shot(out_dir, "11_mid_arena_combat_readability.png")

	# 12: 流畅画质档（Performance）下的裂隙穹核，确认零后处理依然锐利美观
	_biome_idx = 4
	_state_idx = 0
	_cam_idx = 1
	_quality_idx = SettingsStore.QUALITY_PERFORMANCE
	_apply_current_selection()
	await _wait_render(10)
	await _save_shot(out_dir, "12_rift_core_quality_performance.png")

	# 13–14: 实例化真实 Main.tscn 验证标题选将 3D 实景舞台 & 波间商店 3D 实景舞台！
	_arena.queue_free()
	await _wait_render(4)
	var main_scn: PackedScene = load("res://scenes/Main.tscn")
	var main := main_scn.instantiate()
	add_child(main)
	main.arena.stage_3d.apply_graphics_quality(SettingsStore.QUALITY_CINEMATIC)
	main.arena.set_backdrop_mode(ArenaStage3D.MODE_TITLE_ORBIT, "songhai", false)
	main.title_ui._request_stage_preview("songhai")
	await _wait_render(16)
	await _save_shot(out_dir, "13_title_live_3d_songhai.png")

	main.arena.set_backdrop_mode(ArenaStage3D.MODE_TITLE_ORBIT, "rift_core", false)
	main.title_ui._request_stage_preview("rift_core")
	await _wait_render(16)
	await _save_shot(out_dir, "14_title_live_3d_rift_core.png")

	GameState.start_new_run("vanar_general")
	GameState.wave = 9
	GameState.danger_level = 5
	GameState.gold = 180
	main.enter_shop()
	await _wait_render(16)
	await _save_shot(out_dir, "15_shop_live_3d_next_rift_core.png")

	print("[StageShowcase] All 15 verification shots saved successfully!")
	get_tree().quit(0)
