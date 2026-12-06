extends Node

## 贴图、精灵表动画帧与特效材质缓存管理器

const FX_ALIASES := {
	"fx_f1_bbs_roar": "pfx_holy_slash",
	"fx_f1_casterprojectile": "pfx_proj_holy",
	"fx_f1_sunbloom": "pfx_holy_sunburst",
	"fx_f1_aperionssurge": "pfx_holy_sunburst",
	"fx_crossslash": "pfx_cross_slash",
	"fx_f2_phoenixfire": "pfx_proj_fireball",
	"fx_bladestorm": "pfx_blade_storm",
	"fx_f2_bbs_blink": "pfx_blink_out",
	"fx_chainlightning": "pfx_zap_hit",
	"fx_shadowcreep": "pfx_creep_flames",
	"fx_f4_shadownova": "pfx_shadow_nova",
	"fx_f4_curseofagony": "pfx_proj_void_orb",
	"f6_flashfreeze": "pfx_frost_nova",
	"fx_f6_bbs_warbird": "pfx_proj_ice_lance",
	"f6_fx_winterswake": "pfx_blizzard_vortex",
}

var _unit_cache: Dictionary = {}
var _fx_pack_cache: Dictionary = {}
var _tex_cache: Dictionary = {}
var _additive_mat: CanvasItemMaterial = null
var _unshaded_mat: CanvasItemMaterial = null
var _cjk_font: Font = null
var _vignette_shader: Shader = null
var _outline_shader: Shader = null
var _shader_cache: Dictionary = {}
var _scene_cache: Dictionary = {}


func _exit_tree() -> void:
	_unit_cache.clear()
	_fx_pack_cache.clear()
	_tex_cache.clear()
	_additive_mat = null
	_unshaded_mat = null
	_cjk_font = null
	_vignette_shader = null
	_outline_shader = null
	_shader_cache.clear()
	_scene_cache.clear()


func get_cjk_font() -> Font:
	if _cjk_font == null:
		var sf := SystemFont.new()
		sf.font_names = UIPalette.FONT_FAMILIES
		_cjk_font = sf
	return _cjk_font


func get_vignette_shader() -> Shader:
	if _vignette_shader == null:
		_vignette_shader = load(UIHelper.VIGNETTE_SHADER_PATH)
	return _vignette_shader


func get_pixel_outline_shader() -> Shader:
	if _outline_shader == null:
		_outline_shader = load(UIHelper.OUTLINE_SHADER_PATH)
	return _outline_shader


func get_shader(path: String) -> Shader:
	if path.is_empty():
		return null
	if _shader_cache.has(path):
		return _shader_cache[path]
	if ResourceLoader.exists(path):
		var sh := load(path)
		if sh is Shader:
			_shader_cache[path] = sh
			return sh
	return null


func get_packed_scene(path: String) -> PackedScene:
	if path.is_empty():
		return null
	if _scene_cache.has(path):
		return _scene_cache[path]
	if ResourceLoader.exists(path):
		var sc := load(path)
		if sc is PackedScene:
			_scene_cache[path] = sc
			return sc
	return null


func get_additive_material() -> CanvasItemMaterial:
	if _additive_mat == null:
		_additive_mat = CanvasItemMaterial.new()
		_additive_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_additive_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _additive_mat


func get_unshaded_material() -> CanvasItemMaterial:
	if _unshaded_mat == null:
		_unshaded_mat = CanvasItemMaterial.new()
		_unshaded_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
		_unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded_mat


func get_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _tex_cache.has(path):
		return _tex_cache[path]

	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			tex = res
	if tex == null:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null:
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_tex_cache[path] = tex
	return tex


func get_unit_pack(unit_id: String) -> Dictionary:
	if _unit_cache.has(unit_id):
		return _unit_cache[unit_id]

	var meta_path := "res://assets/art/units/%s.json" % unit_id
	var png_path := "res://assets/art/units/%s.png" % unit_id
	if not FileAccess.file_exists(meta_path):
		push_error("SpriteLoader missing unit meta: " + meta_path)
		return {}

	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	var sheet := get_texture(png_path)
	if sheet == null or not (meta is Dictionary):
		push_error("SpriteLoader failed unit texture: " + png_path)
		return {}

	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	var cw := int(meta["cell_w"])
	var ch := int(meta["cell_h"])
	var cols := int(meta["cols"])
	var foot_y := float(meta["foot_y"])
	var anims: Dictionary = meta["animations"]

	for anim_name in anims.keys():
		var info: Dictionary = anims[anim_name]
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, float(info.get("fps", 10.0)))
		frames.set_animation_loop(anim_name, bool(info.get("loop", true)))
		_append_atlas_frames(frames, anim_name, sheet, cw, ch, cols, int(info["start"]), int(info["count"]))

	var pack := {
		"frames": frames,
		"offset": Vector2(0.0, ch * 0.5 - foot_y),
		"cell_size": Vector2(cw, ch),
	}
	_unit_cache[unit_id] = pack
	return pack


func get_fx_pack(fx_id: String) -> Dictionary:
	var resolved_id := str(FX_ALIASES.get(fx_id, fx_id))
	if _fx_pack_cache.has(resolved_id):
		return _fx_pack_cache[resolved_id]

	var meta_path := "res://assets/art/fx/pixelfx/%s.json" % resolved_id
	var png_path := "res://assets/art/fx/pixelfx/%s.png" % resolved_id
	var is_pixelfx := true
	if not FileAccess.file_exists(meta_path):
		meta_path = "res://assets/art/fx/%s.json" % resolved_id
		png_path = "res://assets/art/fx/%s.png" % resolved_id
		is_pixelfx = false

	if not FileAccess.file_exists(meta_path):
		push_error("SpriteLoader missing fx meta: " + resolved_id)
		return {}

	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	var sheet := get_texture(png_path)
	if sheet == null or not (meta is Dictionary):
		push_error("SpriteLoader failed fx texture: " + png_path)
		return {}

	var frames := SpriteFrames.new()
	if not frames.has_animation("play"):
		frames.add_animation("play")
	if frames.has_animation("default"):
		frames.remove_animation("default")

	var should_loop := bool(meta.get("loop", false))
	frames.set_animation_speed("play", float(meta.get("fps", 18.0)))
	frames.set_animation_loop("play", should_loop)

	var cw := int(meta["cell_w"])
	var ch := int(meta["cell_h"])
	var cols := int(meta["cols"])
	var rows := int(meta.get("rows", maxi(1, int(ceil(float(meta["count"]) / float(maxi(1, cols)))))))
	var count := int(meta["count"])
	var fps := float(meta.get("fps", 18.0))
	_append_atlas_frames(frames, "play", sheet, cw, ch, cols, 0, count)

	var has_light := bool(meta.get("has_light", false))
	var light_sheet: Texture2D = null
	if is_pixelfx and has_light:
		var light_path := "res://assets/art/fx/pixelfx/%s_light.png" % resolved_id
		light_sheet = get_texture(light_path)
		if light_sheet == null:
			has_light = false

	var off_x := float(meta.get("offset_x", 0.0))
	var off_y := float(meta.get("offset_y", 0.0))
	var piv_u := float(meta.get("pivot_u", 0.5 - off_x / maxf(1.0, float(cw))))
	var piv_v := float(meta.get("pivot_v", 0.5 - off_y / maxf(1.0, float(ch))))

	var pack := {
		"id": resolved_id,
		"frames": frames,
		"color_sheet": sheet,
		"light_sheet": light_sheet,
		"has_light": has_light,
		"cols": cols,
		"rows": rows,
		"count": count,
		"fps": fps,
		"offset": Vector2(off_x, off_y),
		"pivot_uv": Vector2(piv_u, piv_v),
		"additive": bool(meta.get("additive", false)),
		"loop": should_loop,
		"is_pixelfx": is_pixelfx,
		"mode": str(meta.get("mode", "billboard")),
		"impact_time": float(meta.get("impact_time", 0.0)),
		"glow_boost": float(meta.get("glow_boost", 1.95)),
		"scale_mult": float(meta.get("scale_mult", 1.0)),
		"cell_size": Vector2(cw, ch),
	}
	_fx_pack_cache[resolved_id] = pack
	return pack


func get_fx_frames(fx_id: String) -> SpriteFrames:
	var pack := get_fx_pack(fx_id)
	if pack.is_empty():
		return null
	return pack["frames"]


func make_fx_sprite(
	fx_id: String,
	scale_val: float = 1.0,
	tint: Color = Color.WHITE,
	force_loop: bool = false
) -> AnimatedSprite2D:
	var pack := get_fx_pack(fx_id)
	if pack.is_empty():
		return null
	var spr := AnimatedSprite2D.new()
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var frames: SpriteFrames = pack["frames"]
	if force_loop and not bool(pack["loop"]):
		frames = frames.duplicate(true)
		frames.set_animation_loop("play", true)
	spr.sprite_frames = frames
	spr.offset = pack["offset"]
	spr.scale = Vector2(scale_val, scale_val)
	spr.modulate = tint
	if bool(pack["additive"]):
		spr.material = get_additive_material()
	elif bool(pack["is_pixelfx"]):
		spr.material = get_unshaded_material()
	return spr


## 统一精灵表网格切片工具，消除单位表与特效表的重复切分逻辑
func _append_atlas_frames(
	frames: SpriteFrames,
	anim_name: String,
	sheet: Texture2D,
	cell_w: int,
	cell_h: int,
	cols: int,
	start_idx: int,
	count: int
) -> void:
	for i in range(count):
		var idx := start_idx + i
		var c := idx % cols
		var r := idx / cols
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(c * cell_w, r * cell_h, cell_w, cell_h)
		frames.add_frame(anim_name, atlas)
