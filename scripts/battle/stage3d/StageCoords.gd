class_name StageCoords
extends RefCounted

## 2D 确定性战斗平面 (3712×2304, 64px/格) 与 3D HD-2D 舞台 (58m×36m, 1m/格) 坐标桥接工具

const PIXELS_PER_METER := 64.0
const INV_PPM := 1.0 / 64.0
const ARENA_W_3D := GameConstants.GRID_COLS * 1.0
const ARENA_D_3D := GameConstants.GRID_ROWS * 1.0

## HD-2D 立牌倾角：立牌底边锚定地面 y=0，向南上方 31.5° 英雄透视摄像机微微后仰 19°，兼顾正视饱满度与真实斜拉阴影
const BILLBOARD_TILT_RAD := deg_to_rad(-19.0)


static func to_3d(pos_2d: Vector2, y_height: float = 0.0) -> Vector3:
	return Vector3(pos_2d.x * INV_PPM, y_height, pos_2d.y * INV_PPM)


static func len_3d(px_len: float) -> float:
	return px_len * INV_PPM


## 将 2D 方向向量映射为 Godot 3D Y 轴朝向角（+Z 南向正对镜头为 yaw = 0，+X 东向为 +PI/2，-Z 北向露背披风为 PI）
static func dir_to_yaw(dir_2d: Vector2) -> float:
	if dir_2d.length_squared() < 0.0001:
		return 0.0
	return PI * 0.5 - dir_2d.angle()


## 生成底边精确落在 y=0 的直立矩形网格，使方向光阴影从脚底无缝投出
static func make_standing_quad(width_m: float, height_m: float) -> QuadMesh:
	var qm := QuadMesh.new()
	qm.size = Vector2(width_m, height_m)
	qm.center_offset = Vector3(0.0, height_m * 0.5, 0.0)
	return qm


## 生成平铺在地面 (XZ 平面，法线朝 +Y) 的圆盘/方形贴花网格
static func make_ground_quad(size_x: float, size_z: float) -> PlaneMesh:
	var pm := PlaneMesh.new()
	pm.size = Vector2(size_x, size_z)
	return pm
