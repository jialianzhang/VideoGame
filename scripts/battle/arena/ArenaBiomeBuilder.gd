class_name ArenaBiomeBuilder
extends RefCounted

## 竞技场生态地编与环境渲染器
## 负责 45×28 像素竞技场 TileMap 铺设、外圈守卫方尖碑/火盆与动态光源闪烁、虚空底板及中心曼陀罗法阵绘制。

# 8x4 瓦片图集坐标常量（消除铺砖代码中的魔法 Vector2i 坐标）
const TILE_FLOOR_A := Vector2i(0, 0)
const TILE_FLOOR_B := Vector2i(1, 0)
const TILE_FLOOR_C := Vector2i(2, 0)
const TILE_FLOOR_D := Vector2i(3, 0)
const TILE_FLOOR_CRACK_A := Vector2i(4, 0)
const TILE_FLOOR_CRACK_B := Vector2i(5, 0)
const TILE_NORTH_SHADOW := Vector2i(6, 0)
const TILE_EDGE_TRIM := Vector2i(7, 0)

const TILE_AVE_H := Vector2i(0, 1)
const TILE_AVE_V := Vector2i(1, 1)
const TILE_AVE_CROSS := Vector2i(2, 1)
const TILE_SANCTUARY_INNER := Vector2i(3, 1)
const TILE_SANCTUARY_RING := Vector2i(4, 1)
const TILE_PEDESTAL := Vector2i(5, 1)
const TILE_DECOR_A := Vector2i(6, 1)
const TILE_DECOR_B := Vector2i(7, 1)

const TILE_WALL_NORTH_TOP := Vector2i(0, 2)
const TILE_WALL_NORTH_FACE := Vector2i(1, 2)
const TILE_WALL_NORTH_PILLAR := Vector2i(2, 2)
const TILE_WALL_NORTH_BANNER := Vector2i(3, 2)
const TILE_PARAPET_SOUTH := Vector2i(4, 2)
const TILE_PARAPET_WEST := Vector2i(5, 2)
const TILE_PARAPET_EAST := Vector2i(6, 2)
const TILE_CORNER_BASTION := Vector2i(7, 2)

const TILE_VOID_A := Vector2i(0, 3)
const TILE_VOID_B := Vector2i(1, 3)
const TILE_CLIFF_DROP := Vector2i(2, 3)
const TILE_GATE_LEFT := Vector2i(3, 3)
const TILE_GATE_CENTER := Vector2i(4, 3)
const TILE_GATE_RIGHT := Vector2i(5, 3)
const TILE_SIDE_BASTION := Vector2i(6, 3)

const PILLAR_CELLS: Array[Vector2i] = [
	Vector2i(14, 1), Vector2i(43, 1),
	Vector2i(1, 8), Vector2i(56, 8),
	Vector2i(1, 18), Vector2i(56, 18),
	Vector2i(1, 27), Vector2i(56, 27),
	Vector2i(14, 34), Vector2i(43, 34),
]

const BRAZIER_CELLS: Array[Vector2i] = [
	Vector2i(2, 1), Vector2i(25, 1), Vector2i(32, 1), Vector2i(55, 1),
	Vector2i(2, 34), Vector2i(25, 34), Vector2i(32, 34), Vector2i(55, 34),
]

var current_biome_def: BiomeDef = BiomeDef.new()

var _void_layer: Node2D
var _tile_floor_layer: TileMapLayer
var _tile_wall_layer: TileMapLayer
var _floor_decal_layer: Node2D
var _pillar_layer: Node2D

var _biome_tilesets: Dictionary = {}
var _pillar_lights: Array[PointLight2D] = []
var _crest_tex: Texture2D
var _sigil_tex: Texture2D
var _env_time: float = 0.0


func attach_layers(
	void_layer: Node2D,
	tile_floor_layer: TileMapLayer,
	tile_wall_layer: TileMapLayer,
	floor_decal_layer: Node2D,
	pillar_layer: Node2D
) -> void:
	_void_layer = void_layer
	_tile_floor_layer = tile_floor_layer
	_tile_wall_layer = tile_wall_layer
	_floor_decal_layer = floor_decal_layer
	_pillar_layer = pillar_layer

	_void_layer.draw.connect(_draw_void_backdrop)
	_floor_decal_layer.draw.connect(_draw_floor_decals)


func apply_biome(biome_id: String) -> BiomeDef:
	current_biome_def = DataDB.get_biome(biome_id)
	_crest_tex = SpriteLoader.get_texture(current_biome_def.crest_path)
	_sigil_tex = SpriteLoader.get_texture(current_biome_def.sigil_path)
	_rebuild_tilemap()
	_rebuild_perimeter_props()
	if _void_layer:
		_void_layer.queue_redraw()
	if _floor_decal_layer:
		_floor_decal_layer.queue_redraw()
	return current_biome_def


func tick_environment(delta: float) -> void:
	_env_time += delta
	for i in range(_pillar_lights.size()):
		var pl := _pillar_lights[i]
		if is_instance_valid(pl):
			pl.energy = 0.92 + 0.24 * sin(_env_time * 5.6 + float(i) * 1.7)
	if _floor_decal_layer:
		_floor_decal_layer.queue_redraw()


func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2(
		(float(cell.x) + 0.5) * GameConstants.WORLD_TILE,
		(float(cell.y) + 0.5) * GameConstants.WORLD_TILE
	)


func _get_or_build_tileset(def: BiomeDef) -> TileSet:
	if _biome_tilesets.has(def.id):
		return _biome_tilesets[def.id]
	var ts := TileSet.new()
	ts.tile_size = Vector2i(GameConstants.TILE_SIZE, GameConstants.TILE_SIZE)
	var src := TileSetAtlasSource.new()
	src.texture = SpriteLoader.get_texture(def.tileset_path)
	src.texture_region_size = Vector2i(GameConstants.TILE_SIZE, GameConstants.TILE_SIZE)
	for r in range(4):
		for c in range(8):
			src.create_tile(Vector2i(c, r))
	ts.add_source(src, 0)
	_biome_tilesets[def.id] = ts
	return ts


func _rebuild_tilemap() -> void:
	var ts := _get_or_build_tileset(current_biome_def)
	_tile_floor_layer.clear()
	_tile_wall_layer.clear()
	_tile_floor_layer.tile_set = ts
	_tile_wall_layer.tile_set = ts

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(current_biome_def.id) * 1337 + 42

	var pedestal_set: Dictionary = {}
	for c in PILLAR_CELLS:
		pedestal_set[c] = true
	for c in BRAZIER_CELLS:
		pedestal_set[c] = true

	var cols := GameConstants.GRID_COLS
	var rows := GameConstants.GRID_ROWS

	# 1. 外围深渊虚空瓦片环
	for cy in range(-6, rows + 6):
		for cx in range(-7, cols + 7):
			if cx >= 0 and cx < cols and cy >= 0 and cy < rows:
				continue
			var v_tile := TILE_VOID_B if rng.randf() < 0.14 else TILE_VOID_A
			_tile_floor_layer.set_cell(Vector2i(cx, cy), 0, v_tile)

	# 2. 45×28 可行走竞技场地砖与建筑地标（中心圣坛、大道、石台底座）
	var center_cell := Vector2(float(cols - 1) * 0.5, float(rows - 1) * 0.5)
	for cy in range(rows):
		for cx in range(cols):
			var cell := Vector2i(cx, cy)
			var tile := _pick_floor_tile(cell, center_cell, pedestal_set, rng)
			_tile_floor_layer.set_cell(cell, 0, tile)

	# 3. 3D 风格四周神殿围墙、封闭大门与角楼堡垒
	_build_walls(cols, rows)


func _pick_floor_tile(
	cell: Vector2i,
	center_cell: Vector2,
	pedestal_set: Dictionary,
	rng: RandomNumberGenerator
) -> Vector2i:
	if pedestal_set.has(cell):
		return TILE_PEDESTAL
	if cell.y == 0:
		return TILE_NORTH_SHADOW

	var dist := Vector2(cell.x, cell.y).distance_to(center_cell)
	if dist <= 4.35:
		return TILE_SANCTUARY_INNER
	if dist <= 5.35:
		return TILE_SANCTUARY_RING

	var cx := cell.x
	var cy := cell.y
	var mid_x := GameConstants.GRID_COLS / 2
	var mid_y := GameConstants.GRID_ROWS / 2
	var right_ave := GameConstants.GRID_COLS - 8
	var bot_ave := GameConstants.GRID_ROWS - 6
	var is_h_ave := (cy == mid_y - 1 or cy == mid_y) or (cy == 5 and cx >= 7 and cx <= right_ave) or (cy == bot_ave and cx >= 7 and cx <= right_ave)
	var is_v_ave := (cx == mid_x or cx == mid_x - 1) or (cx == 7 and cy >= 5 and cy <= bot_ave) or (cx == right_ave and cy >= 5 and cy <= bot_ave)
	if is_h_ave and is_v_ave:
		return TILE_AVE_CROSS
	if is_h_ave and (cy == mid_y - 1 or cy == 5 or cy == bot_ave):
		return TILE_AVE_H
	if is_v_ave:
		return TILE_AVE_V
	if cy == GameConstants.GRID_ROWS - 1 or cx == 0 or cx == GameConstants.GRID_COLS - 1:
		return TILE_EDGE_TRIM

	var r := rng.randf()
	if r < 0.38:
		return TILE_FLOOR_A
	if r < 0.72:
		return TILE_FLOOR_B
	if r < 0.84:
		return TILE_FLOOR_C
	if r < 0.92:
		return TILE_FLOOR_D
	if r < 0.955:
		return TILE_DECOR_B
	if r < 0.972:
		return TILE_DECOR_A
	if r < 0.988:
		return TILE_FLOOR_CRACK_A
	return TILE_FLOOR_CRACK_B


func _build_walls(cols: int, rows: int) -> void:
	var gate_c := cols / 2
	for cx in range(cols):
		_tile_wall_layer.set_cell(Vector2i(cx, -2), 0, TILE_WALL_NORTH_TOP)
		var face := TILE_WALL_NORTH_FACE
		if cx == gate_c - 1:
			face = TILE_GATE_LEFT
		elif cx == gate_c:
			face = TILE_GATE_CENTER
		elif cx == gate_c + 1:
			face = TILE_GATE_RIGHT
		elif cx % 4 == 0:
			face = TILE_WALL_NORTH_PILLAR
		elif cx % 4 == 2:
			face = TILE_WALL_NORTH_BANNER
		_tile_wall_layer.set_cell(Vector2i(cx, -1), 0, face)

		_tile_wall_layer.set_cell(Vector2i(cx, rows), 0, TILE_PARAPET_SOUTH)
		_tile_wall_layer.set_cell(Vector2i(cx, rows + 1), 0, TILE_CLIFF_DROP)

	for cy in range(rows):
		var west_tile := TILE_SIDE_BASTION if (cy % 7 == 0) else TILE_PARAPET_WEST
		var east_tile := TILE_SIDE_BASTION if (cy % 7 == 0) else TILE_PARAPET_EAST
		_tile_wall_layer.set_cell(Vector2i(-1, cy), 0, west_tile)
		_tile_wall_layer.set_cell(Vector2i(cols, cy), 0, east_tile)

	for corner in [
		Vector2i(-1, -2), Vector2i(cols, -2),
		Vector2i(-1, -1), Vector2i(cols, -1),
		Vector2i(-1, rows), Vector2i(cols, rows),
	]:
		_tile_wall_layer.set_cell(corner, 0, TILE_CORNER_BASTION)


func _rebuild_perimeter_props() -> void:
	for c in _pillar_layer.get_children():
		c.queue_free()
	_pillar_lights.clear()

	var pack := SpriteLoader.get_unit_pack(current_biome_def.pillar_unit)
	var light_tex := SpriteLoader.get_texture(GameConstants.POINT_LIGHT_TEX)
	var light_col := current_biome_def.light_color
	var trim := current_biome_def.trim_color

	# 8 座外圈守卫方尖碑 / 图腾
	for cell in PILLAR_CELLS:
		var holder := Node2D.new()
		holder.position = _cell_center(cell)
		_pillar_layer.add_child(holder)

		if not pack.is_empty():
			var spr := AnimatedSprite2D.new()
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.sprite_frames = pack["frames"]
			spr.offset = pack["offset"]
			spr.scale = Vector2(1.75, 1.75)
			spr.material = UIHelper.make_pixel_outline_material(Color(trim.r * 0.55, trim.g * 0.55, trim.b * 0.55, 0.85), 1.0)
			var anim := "breathing" if spr.sprite_frames.has_animation("breathing") else "idle"
			spr.play(anim)
			holder.add_child(spr)

		_attach_prop_light(holder, light_tex, light_col, 2.7, 0.95, Vector2(0, -28))

	# 6 座 PixelFX 烈焰火盆
	for cell in BRAZIER_CELLS:
		var holder := Node2D.new()
		holder.position = _cell_center(cell) + Vector2(0, 10)
		_pillar_layer.add_child(holder)

		var bspr := SpriteLoader.make_fx_sprite(current_biome_def.brazier_fx, 1.4, Color(1.15, 1.15, 1.15, 1.0), true)
		if bspr:
			bspr.play("play")
			bspr.frame = randi() % maxi(1, bspr.sprite_frames.get_frame_count("play"))
			holder.add_child(bspr)

		_attach_prop_light(holder, light_tex, light_col, 3.1, 1.15, Vector2(0, -34))


func _attach_prop_light(
	parent: Node2D,
	tex: Texture2D,
	col: Color,
	tex_scale: float,
	energy: float,
	offset: Vector2
) -> void:
	var pl := PointLight2D.new()
	pl.texture = tex
	pl.texture_scale = tex_scale
	pl.energy = energy
	pl.color = col
	pl.position = offset
	parent.add_child(pl)
	_pillar_lights.append(pl)


func _draw_void_backdrop() -> void:
	_void_layer.draw_rect(GameConstants.ARENA_RECT.grow(720.0), current_biome_def.void_bg)


func _draw_floor_decals() -> void:
	var trim := current_biome_def.trim_color
	var c := GameConstants.ARENA_RECT.get_center()

	if _sigil_tex != null:
		var s_sz := Vector2(320.0, 320.0)
		_floor_decal_layer.draw_texture_rect(_sigil_tex, Rect2(c - s_sz * 0.5, s_sz), false, Color(1.0, 1.0, 1.0, 0.72))

	_floor_decal_layer.draw_arc(c, 224.0, _env_time * 0.14, _env_time * 0.14 + PI * 1.35, 48, Color(trim.r, trim.g, trim.b, 0.24), 2.2)
	_floor_decal_layer.draw_arc(c, 182.0, -_env_time * 0.19, -_env_time * 0.19 + PI * 1.25, 42, Color(trim.r, trim.g, trim.b, 0.18), 1.8)
	if _crest_tex != null:
		var csz := Vector2(148.0, 148.0)
		_floor_decal_layer.draw_texture_rect(_crest_tex, Rect2(c - csz * 0.5, csz), false, Color(1.0, 1.0, 1.0, 0.22))
