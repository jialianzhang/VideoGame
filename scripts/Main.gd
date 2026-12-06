extends Node2D

## 游戏根入口场景脚本
## 负责装配 BattleArena、后处理暗角层、UI 根、ScreenRouter 页面路由与 ESC 暂停/设置弹窗。

var arena: BattleArena
var post_layer: CanvasLayer
var vignette_rect: ColorRect
var ui_layer: CanvasLayer
var ui_root: Control

var title_ui: TitleAndSelectUI
var battle_hud: BattleHUD
var shop_panel: ShopPanel
var pause_modal: PauseSettingsModal
var router := ScreenRouter.new()
var _dev_vfx_cycle_idx: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	arena = BattleArena.new()
	arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(arena)

	# 电影级暗角后处理层（位于竞技场之上、HUD 之下）
	post_layer = CanvasLayer.new()
	post_layer.layer = 5
	add_child(post_layer)

	vignette_rect = ColorRect.new()
	vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette_rect.material = UIHelper.make_vignette_material()
	vignette_rect.visible = false
	post_layer.add_child(vignette_rect)
	vignette_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui_layer)

	ui_root = Control.new()
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.process_mode = Node.PROCESS_MODE_ALWAYS
	ui_root.theme = UIHelper.build_cjk_theme()
	ui_layer.add_child(ui_root)
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(sync_ui_bounds)

	router.setup(ui_root, vignette_rect)

	battle_hud = BattleHUD.new()
	battle_hud.arena = arena
	battle_hud.fullscreen_toggle_requested.connect(toggle_fullscreen)
	battle_hud.pause_requested.connect(toggle_pause_modal)
	router.register_screen(ScreenRouter.SCREEN_BATTLE, battle_hud, true)

	shop_panel = ShopPanel.new()
	shop_panel.next_wave_requested.connect(_on_next_wave_requested)
	router.register_screen(ScreenRouter.SCREEN_SHOP, shop_panel, false)

	title_ui = TitleAndSelectUI.new()
	title_ui.start_run_requested.connect(start_run)
	title_ui.continue_endless_requested.connect(_on_continue_endless)
	title_ui.return_to_select_requested.connect(return_to_select)
	title_ui.fullscreen_toggle_requested.connect(toggle_fullscreen)
	title_ui.settings_requested.connect(func(): open_settings_modal(false))
	title_ui.preview_biome_requested.connect(_on_title_preview_biome)
	router.register_screen(ScreenRouter.SCREEN_TITLE, title_ui, false)

	pause_modal = PauseSettingsModal.new()
	pause_modal.resume_requested.connect(close_pause_modal)
	pause_modal.restart_requested.connect(_on_pause_restart)
	pause_modal.return_to_select_requested.connect(_on_pause_return_to_select)
	pause_modal.fullscreen_toggle_requested.connect(toggle_fullscreen)
	ui_root.add_child(pause_modal)

	router.show_screen(ScreenRouter.SCREEN_TITLE)
	sync_ui_bounds()
	arena.set_backdrop_mode(ArenaStage3D.MODE_TITLE_ORBIT, _get_title_initial_biome(), false)

	EventBus.wave_completed.connect(_on_wave_completed)
	EventBus.run_victory.connect(_on_run_victory)
	EventBus.player_died.connect(_on_player_died)


func sync_ui_bounds() -> void:
	router.sync_all_bounds()
	if is_instance_valid(pause_modal):
		UIHelper.fill_parent(pause_modal)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		toggle_fullscreen()
	elif event.is_action_pressed("pause"):
		toggle_pause_modal()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F9:
		_trigger_dev_vfx_cycle()
		get_viewport().set_input_as_handled()


func _trigger_dev_vfx_cycle() -> void:
	if arena == null or not arena.wave_active or arena.player == null or DataDB.spells.is_empty():
		return
	var spell: Dictionary = DataDB.spells[_dev_vfx_cycle_idx % DataDB.spells.size()]
	_dev_vfx_cycle_idx = (_dev_vfx_cycle_idx + 1) % DataDB.spells.size()
	var sid := str(spell.get("id", ""))
	var tier_data := DataDB.get_spell_tier(sid, 5)
	if tier_data.is_empty():
		return
	var casted := arena.spell_runner._try_cast_spell(spell, tier_data, 5, arena.player, arena.enemies)
	var label_txt := "✦ [F9 5★演示] %s" % str(spell.get("name", sid))
	if not casted:
		EventBus.request_spawn_fx.emit(str(spell.get("fx_id", "")), arena.player.global_position, 1.65, 0.0, Color(1.3, 1.25, 1.1))
	EventBus.request_floating_text.emit(arena.player.global_position + Vector2(0, -64), label_txt, Color("#ffe066"), 1.22)


func toggle_pause_modal() -> void:
	if pause_modal != null and pause_modal.visible:
		close_pause_modal()
		return
	var active := router.get_active_screen_id()
	if active == ScreenRouter.SCREEN_BATTLE and arena.wave_active:
		open_settings_modal(true)
	elif active == ScreenRouter.SCREEN_SHOP or active == ScreenRouter.SCREEN_TITLE:
		open_settings_modal(false)


func open_settings_modal(in_battle: bool) -> void:
	if pause_modal == null:
		return
	if in_battle:
		get_tree().paused = true
	pause_modal.open_modal(in_battle)


func close_pause_modal() -> void:
	if pause_modal != null:
		pause_modal.visible = false
	get_tree().paused = false


func _on_pause_restart() -> void:
	close_pause_modal()
	start_run(GameState.hero_id)


func _on_pause_return_to_select() -> void:
	close_pause_modal()
	return_to_select()


func toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(GameConstants.WINDOWED_SIZE)
		var screen_size := DisplayServer.screen_get_size()
		DisplayServer.window_set_position((screen_size - GameConstants.WINDOWED_SIZE) / 2)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	call_deferred("sync_ui_bounds")


func start_run(hero_id: String) -> void:
	close_pause_modal()
	GameState.start_new_run(hero_id)
	router.show_screen(ScreenRouter.SCREEN_BATTLE)
	arena.start_wave(1)


func _get_title_initial_biome() -> String:
	if GameState.danger_level >= 5:
		return "rift_core"
	var h := DataDB.get_hero(GameState.hero_id)
	return str(h.get("faction", "lyonar"))


func _on_title_preview_biome(biome_id: String) -> void:
	if router.get_active_screen_id() != ScreenRouter.SCREEN_TITLE:
		return
	if arena != null and not arena.wave_active:
		arena.set_backdrop_mode(ArenaStage3D.MODE_TITLE_ORBIT, biome_id, true)


func enter_shop() -> void:
	close_pause_modal()
	arena.clear_arena()
	var next_biome := DataDB.pick_biome_for_wave(GameState.wave + 1, GameState.hero_id)
	arena.set_backdrop_mode(ArenaStage3D.MODE_SHOP_PREVIEW, next_biome, false)
	router.show_screen(ScreenRouter.SCREEN_SHOP)
	shop_panel.open_shop()


func return_to_select() -> void:
	close_pause_modal()
	arena.clear_arena()
	arena.set_backdrop_mode(ArenaStage3D.MODE_TITLE_ORBIT, _get_title_initial_biome(), false)
	router.show_screen(ScreenRouter.SCREEN_TITLE)
	title_ui.show_hero_select()


func _on_wave_completed(_wave_num: int) -> void:
	enter_shop()


func _on_next_wave_requested() -> void:
	router.show_screen(ScreenRouter.SCREEN_BATTLE)
	arena.start_wave(GameState.wave + 1)


func _on_continue_endless() -> void:
	GameState.endless_mode = true
	enter_shop()


func _on_run_victory() -> void:
	var final_biome := arena.current_biome if arena != null else "lyonar"
	close_pause_modal()
	arena.clear_arena()
	arena.set_backdrop_mode(ArenaStage3D.MODE_TITLE_ORBIT, final_biome, false)
	router.show_screen(ScreenRouter.SCREEN_TITLE)
	title_ui.show_result(true)


func _on_player_died() -> void:
	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree() or router.get_active_screen_id() != ScreenRouter.SCREEN_BATTLE:
		return
	var final_biome := arena.current_biome if arena != null else "abyssian"
	close_pause_modal()
	arena.clear_arena()
	arena.set_backdrop_mode(ArenaStage3D.MODE_TITLE_ORBIT, final_biome, false)
	router.show_screen(ScreenRouter.SCREEN_TITLE)
	title_ui.show_result(false)
