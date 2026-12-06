class_name ShopPanel
extends Control

## 波次间隙休整商店主界面（纯视图编排，货架概率与经济规则全部委托给 GameState.shop）

signal next_wave_requested()

var _header_label: Label
var _gold_label: Label
var _reroll_btn: Button
var _next_btn: Button
var _status_label: Label
var _offers_box: HBoxContainer
var _loadout_bar: ShopLoadoutBar
var _synergy_sidebar: ShopSynergySidebar


func _ready() -> void:
	UIHelper.fill_parent(self)
	_build_ui()


func _build_ui() -> void:
	UIWidgets.add_dimmed_backdrop(
		self,
		"res://assets/art/backgrounds/title_bg.png",
		Color(0.24, 0.26, 0.38, 1.0),
		Color(0.045, 0.055, 0.095, 0.78)
	)

	var margin := UIWidgets.make_margin_container(42, 42, 28, 28)
	add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 16)
	margin.add_child(root_v)

	root_v.add_child(_build_header_bar())

	_status_label = UIWidgets.make_label("", 17, UIPalette.ACCENT_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	root_v.add_child(_status_label)

	_offers_box = HBoxContainer.new()
	_offers_box.custom_minimum_size = Vector2(0, 410)
	_offers_box.add_theme_constant_override("separation", 18)
	root_v.add_child(_offers_box)

	var bot_h := HBoxContainer.new()
	bot_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bot_h.add_theme_constant_override("separation", 18)
	root_v.add_child(bot_h)

	var left_p := PanelContainer.new()
	left_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_p.size_flags_stretch_ratio = 1.32
	_loadout_bar = ShopLoadoutBar.new()
	_loadout_bar.shard_use_requested.connect(_on_use_shard_on_slot)
	_loadout_bar.sell_requested.connect(_on_sell_slot)
	left_p.add_child(_loadout_bar)
	bot_h.add_child(left_p)

	var right_p := PanelContainer.new()
	right_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_p.size_flags_stretch_ratio = 1.0
	bot_h.add_child(right_p)

	var right_v := VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 8)
	right_p.add_child(right_v)
	right_v.add_child(UIWidgets.make_label("阵营羁绊总览（2 / 4 / 6 阶质变）", 17, UIPalette.ACCENT_GOLD))

	_synergy_sidebar = ShopSynergySidebar.new()
	right_v.add_child(_synergy_sidebar)


func _build_header_bar() -> PanelContainer:
	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.08, 0.10, 0.16, 0.95), Color("#3f507a"), 2, 10, 14, true))

	var hdr_h := HBoxContainer.new()
	hdr_h.add_theme_constant_override("separation", 20)
	hdr.add_child(hdr_h)

	_header_label = UIWidgets.make_label("", 28)
	hdr_h.add_child(_header_label)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_h.add_child(sp)

	_gold_label = UIWidgets.make_label("", 26, UIPalette.ACCENT_GOLD)
	hdr_h.add_child(_gold_label)

	_reroll_btn = Button.new()
	_reroll_btn.custom_minimum_size = Vector2(205, 50)
	_reroll_btn.pressed.connect(_on_reroll_pressed)
	hdr_h.add_child(_reroll_btn)

	_next_btn = Button.new()
	_next_btn.custom_minimum_size = Vector2(240, 50)
	UIWidgets.style_accent_button(_next_btn, Color("#1f5e3b"), Color("#48c774"), Color("#28784b"), Color("#7bf2a2"))
	_next_btn.pressed.connect(_on_next_wave_pressed)
	hdr_h.add_child(_next_btn)
	return hdr


func open_shop() -> void:
	GameState.prepare_shop()
	_status_label.text = "提示：1★→2★→3★ 同阶二合一；3★→4★(4充能) 与 4★→5★神话(6充能) 满6槽也可直接买同名卡或用「升星残页」充能突破！"
	AudioMgr.play_music("shop")
	refresh_all()


## 公开布景接口（供自动化截图脚本或测试注入确定性货架）
func apply_custom_offers(custom_offers: Array[ShopOffer]) -> void:
	GameState.shop.set_custom_offers(custom_offers)
	refresh_all()


func refresh_all() -> void:
	var next_w := GameState.wave + 1
	var boss_tag := GameState.shop.get_next_wave_boss_tag(next_w)
	var prefix := "无尽第 %d 波休整商店" % GameState.wave if GameState.wave > GameState.MAX_WAVES else "第 %d 波休整商店" % GameState.wave
	_header_label.text = "%s  ·  准备迎战第 %d 波%s" % [prefix, next_w, boss_tag]
	_gold_label.text = "灵珠: %d  ·  升星残页: %d" % [GameState.gold, GameState.ascension_shards]

	var total_free := GameState.get_total_free_rerolls()
	if total_free > 0:
		_reroll_btn.text = "刷新商店 (免费×%d)" % total_free
		_reroll_btn.disabled = false
	else:
		_reroll_btn.text = "刷新商店 (%d 灵珠)" % GameState.shop.reroll_cost
		_reroll_btn.disabled = GameState.gold < GameState.shop.reroll_cost
	_next_btn.text = "出征第 %d 波 →" % next_w

	_rebuild_offer_cards()
	_loadout_bar.refresh()
	_synergy_sidebar.refresh()


func _rebuild_offer_cards() -> void:
	for c in _offers_box.get_children():
		c.queue_free()

	for i in range(GameState.shop.offers.size()):
		var card := ShopOfferCard.new()
		card.setup(GameState.shop.offers[i], i)
		card.buy_requested.connect(_on_buy_offer)
		card.lock_toggled.connect(_on_toggle_lock)
		_offers_box.add_child(card)


func _on_buy_offer(idx: int) -> void:
	var offer := GameState.shop.offers[idx]
	if offer.sold:
		return
	if offer.is_spell():
		var res := GameState.buy_spell(offer.id, offer.tier, offer.price)
		if not res.is_empty():
			offer.sold = true
			offer.locked = false
			AudioMgr.play_sfx("victory" if res == "mythic" else ("equip" if res == "added" else "gold"), 0.0)
			match res:
				"mythic":
					_status_label.text = "✦ 终极突破！法术已晋升 ★★★★★ 神话形态！"
				"ascended":
					_status_label.text = "★ 充能突破成功！法术已觉醒至 ★★★★！"
				"fed":
					_status_label.text = "⚡ 已吸收同名法术能量，升星充能进度推进！"
				"merged":
					_status_label.text = "合成升级成功！法术已升阶！"
				_:
					_status_label.text = "已装备新法术！"
	elif GameState.buy_artifact(offer.id, offer.price):
		offer.sold = true
		offer.locked = false
		AudioMgr.play_sfx("equip", 0.0)
		_status_label.text = "已获得被动神器，跨流派联动词条立即生效！"
	refresh_all()


func _on_use_shard_on_slot(slot_idx: int) -> void:
	var res := GameState.use_ascension_shard(slot_idx)
	if res.is_empty():
		return
	AudioMgr.play_sfx("victory" if res == "mythic" else "gold", 0.0)
	match res:
		"mythic":
			_status_label.text = "✦ 升星残页共鸣！法术成功突破 ★★★★★ 神话终极形态！"
		"ascended":
			_status_label.text = "★ 升星残页充能完成！法术已突破 ★★★★ 觉醒！"
		_:
			_status_label.text = "⚡ 已消耗 1 枚升星残页，升星充能 +1！"
	refresh_all()


func _on_toggle_lock(idx: int) -> void:
	GameState.shop.toggle_lock(idx)
	AudioMgr.play_sfx("ui_select", -4.0)
	refresh_all()


func _on_sell_slot(slot_idx: int) -> void:
	var refund := GameState.sell_spell(slot_idx)
	if refund > 0:
		AudioMgr.play_sfx("gold", -2.0)
		_status_label.text = "已售出法术，返还 %d 灵珠。" % refund
		refresh_all()


func _on_reroll_pressed() -> void:
	if not GameState.reroll_shop():
		return
	AudioMgr.play_sfx("ui_select", -2.0)
	refresh_all()


func _on_next_wave_pressed() -> void:
	AudioMgr.play_sfx("ui_select", 0.0)
	next_wave_requested.emit()
