class_name ScreenRouter
extends RefCounted

## 轻量级 UI 页面路由与弹窗栈管理器
## 替代 Main.gd 中多处手动切换各面板 .visible 的脆弱逻辑；
## 后续新增“法术图鉴 / 局外天赋 / 设置面板 / 暂停菜单”时，仅需 register_screen 或 push_modal。

const SCREEN_TITLE := "title"
const SCREEN_BATTLE := "battle"
const SCREEN_SHOP := "shop"

var _screens: Dictionary = {}        # screen_id -> Control
var _vignette_flags: Dictionary = {} # screen_id -> bool
var _vignette_rect: Control = null
var _ui_root: Control = null
var _active_screen_id: String = ""
var _modal_stack: Array[Control] = []


func setup(ui_root: Control, vignette_rect: Control = null) -> void:
	_ui_root = ui_root
	_vignette_rect = vignette_rect


func register_screen(screen_id: String, ctrl: Control, show_vignette: bool = false) -> void:
	_screens[screen_id] = ctrl
	_vignette_flags[screen_id] = show_vignette
	ctrl.visible = false
	if ctrl.get_parent() == null and _ui_root != null:
		_ui_root.add_child(ctrl)


func show_screen(screen_id: String) -> void:
	clear_modals()
	_active_screen_id = screen_id
	for id in _screens.keys():
		var ctrl: Control = _screens[id]
		if is_instance_valid(ctrl):
			ctrl.visible = (id == screen_id)
	if is_instance_valid(_vignette_rect):
		_vignette_rect.visible = bool(_vignette_flags.get(screen_id, false))


func get_active_screen_id() -> String:
	return _active_screen_id


func push_modal(modal: Control) -> void:
	if _ui_root != null and modal.get_parent() == null:
		_ui_root.add_child(modal)
	UIHelper.fill_parent(modal)
	modal.visible = true
	_modal_stack.append(modal)


func pop_modal() -> void:
	if _modal_stack.is_empty():
		return
	var top: Control = _modal_stack.pop_back()
	if is_instance_valid(top):
		top.visible = false


func clear_modals() -> void:
	for m in _modal_stack:
		if is_instance_valid(m):
			m.visible = false
	_modal_stack.clear()


func sync_all_bounds() -> void:
	if is_instance_valid(_vignette_rect):
		UIHelper.fill_parent(_vignette_rect)
	if is_instance_valid(_ui_root):
		UIHelper.fill_parent(_ui_root)
	for ctrl in _screens.values():
		if is_instance_valid(ctrl):
			UIHelper.fill_parent(ctrl)
	for m in _modal_stack:
		if is_instance_valid(m):
			UIHelper.fill_parent(m)
