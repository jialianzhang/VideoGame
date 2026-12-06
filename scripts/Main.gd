extends Node2D

## 游戏根入口场景脚本
## 负责装配 BattleArena、后处理暗角层、UI 根与 ScreenRouter 页面路由，并协调单局波次流转。

var arena: BattleArena
var post_layer: CanvasLayer
var vignette_rect: ColorRect
var ui_layer: CanvasLayer
var ui_root: Control

var title_ui: TitleAndSelectUI
var battle_hud: BattleHUD
var shop_panel: ShopPanel
var router := ScreenRouter.new()


func _ready() -> void:
	arena = BattleArena.new()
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
	add_child(ui_layer)

	ui_root = Control.new()
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = UIHelper.build_cjk_theme()
	ui_layer.add_child(ui_root)
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(sync_ui_bounds)

	router.setup(ui_root, vignette_rect)

	battle_hud = BattleHUD.new()
	battle_hud.arena = arena
	battle_hud.fullscreen_toggle_requested.connect(toggle_fullscreen)
	router.register_screen(ScreenRouter.SCREEN_BATTLE, battle_hud, true)

	shop_panel = ShopPanel.new()
	shop_panel.next_wave_requested.connect(_on_next_wave_requested)
	router.register_screen(ScreenRouter.SCREEN_SHOP, shop_panel, false)

	title_ui = TitleAndSelectUI.new()
	title_ui.start_run_requested.connect(start_run)
	title_ui.continue_endless_requested.connect(_on_continue_endless)
	title_ui.return_to_select_requested.connect(return_to_select)
	title_ui.fullscreen_toggle_requested.connect(toggle_fullscreen)
	router.register_screen(ScreenRouter.SCREEN_TITLE, title_ui, false)

	router.show_screen(ScreenRouter.SCREEN_TITLE)
	sync_ui_bounds()

	EventBus.wave_completed.connect(_on_wave_completed)
	EventBus.run_victory.connect(_on_run_victory)
	EventBus.player_died.connect(_on_player_died)


func sync_ui_bounds() -> void:
	router.sync_all_bounds()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		toggle_fullscreen()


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
	GameState.start_new_run(hero_id)
	router.show_screen(ScreenRouter.SCREEN_BATTLE)
	arena.start_wave(1)


func enter_shop() -> void:
	arena.clear_arena()
	router.show_screen(ScreenRouter.SCREEN_SHOP)
	shop_panel.open_shop()


func return_to_select() -> void:
	arena.clear_arena()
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
	arena.clear_arena()
	router.show_screen(ScreenRouter.SCREEN_TITLE)
	title_ui.show_result(true)


func _on_player_died() -> void:
	await get_tree().create_timer(1.0).timeout
	arena.clear_arena()
	router.show_screen(ScreenRouter.SCREEN_TITLE)
	title_ui.show_result(false)
