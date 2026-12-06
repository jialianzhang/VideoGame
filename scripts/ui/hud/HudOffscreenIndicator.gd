class_name HudOffscreenIndicator
extends Control

## 离屏方向指示器覆盖层（自动追踪屏外 Boss、裂隙宝箱与生态符阵并绘制边缘箭头标签）

var arena: BattleArena
var _font: Font
var _time: float = 0.0


func _ready() -> void:
	UIHelper.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UIPalette.get_cjk_font()


func tick(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if arena == null or not arena.wave_active or _font == null:
		return
	if size.x < 100.0 or size.y < 100.0:
		return

	var on_screen_rect := Rect2(26.0, 26.0, size.x - 52.0, size.y - 52.0)
	var safe_rect := Rect2(66.0, 114.0, size.x - 132.0, size.y - 252.0)
	var center := size * 0.5
	var targets := _collect_targets()
	var pulse := 0.86 + 0.14 * sin(_time * 6.0)

	for tgt in targets:
		var spos: Vector2 = arena.project_world_to_screen(tgt["world_pos"], 0.9)
		if on_screen_rect.has_point(spos):
			continue
		_draw_target_indicator(spos, center, safe_rect, tgt, pulse)


func _collect_targets() -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	for b_raw in arena.active_bosses:
		if not is_instance_valid(b_raw):
			continue
		var b: EnemyActor = b_raw
		if not b.is_dead:
			targets.append({
				"world_pos": b.global_position,
				"label": "BOSS",
				"color": UIPalette.ACCENT_BOSS,
				"priority": 3,
			})

	for it_raw in arena.interactables:
		if not is_instance_valid(it_raw):
			continue
		var it: ArenaInteractable = it_raw
		if it.is_used:
			continue
		var meta := it.get_indicator_meta()
		targets.append({
			"world_pos": it.global_position,
			"label": str(meta.get("label", "圣坛")),
			"color": meta.get("color", UIPalette.ACCENT_GOLD),
			"priority": int(meta.get("priority", 1)),
		})
	return targets


func _draw_target_indicator(spos: Vector2, center: Vector2, safe_rect: Rect2, tgt: Dictionary, pulse: float) -> void:
	var delta_v := spos - center
	if delta_v.length_squared() < 1.0:
		return
	var dir := delta_v.normalized()
	var tx := 99999.0
	var ty := 99999.0
	if absf(dir.x) > 0.001:
		tx = ((safe_rect.end.x if dir.x > 0.0 else safe_rect.position.x) - center.x) / dir.x
	if absf(dir.y) > 0.001:
		ty = ((safe_rect.end.y if dir.y > 0.0 else safe_rect.position.y) - center.y) / dir.y
	var edge_pos := center + dir * maxf(10.0, minf(tx, ty))

	var col: Color = tgt["color"]
	var is_boss := int(tgt["priority"]) >= 3
	var arrow_sz := (19.0 if is_boss else 14.5) * pulse
	var perp := Vector2(-dir.y, dir.x)
	var tip := edge_pos + dir * (arrow_sz * 0.78)
	var back_l := edge_pos - dir * (arrow_sz * 0.55) + perp * (arrow_sz * 0.60)
	var back_r := edge_pos - dir * (arrow_sz * 0.55) - perp * (arrow_sz * 0.60)

	if is_boss or int(tgt["priority"]) >= 2:
		draw_arc(edge_pos, arrow_sz * 1.15, 0.0, TAU, 20, Color(col.r, col.g, col.b, 0.34 * pulse), 2.2)

	var out_pts := PackedVector2Array([
		tip + dir * 2.5,
		back_l - dir * 2.0 + perp * 2.5,
		back_r - dir * 2.0 - perp * 2.5,
	])
	draw_colored_polygon(out_pts, Color(0.04, 0.05, 0.09, 0.92))
	draw_colored_polygon(PackedVector2Array([tip, back_l, back_r]), col)

	var label_txt := str(tgt["label"])
	if arena != null and is_instance_valid(arena.player):
		var dist_m := int(round(arena.player.global_position.distance_to(tgt["world_pos"]) * StageCoords.INV_PPM))
		label_txt = "%s · %dm" % [label_txt, maxi(1, dist_m)]
	var label_center := edge_pos - dir * 36.0
	var font_sz := 14 if is_boss else 13
	var txt_w := _font.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz).x
	var pill_rect := Rect2(label_center.x - txt_w * 0.5 - 9.0, label_center.y - 11.0, txt_w + 18.0, 22.0)
	draw_rect(pill_rect, Color(0.045, 0.06, 0.105, 0.86), true)
	draw_rect(pill_rect, Color(col.r, col.g, col.b, 0.92), false, 1.8)
	draw_string(
		_font,
		Vector2(pill_rect.position.x + 9.0, pill_rect.position.y + 16.0),
		label_txt,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_sz,
		col.lerp(Color.WHITE, 0.25)
	)
