class_name EnemyBehavior
extends RefCounted

## 敌人与 Boss AI 行为策略基类
## 后续新增敌人或 Boss 机制时，只需继承本类并在 BasicEnemyBehaviors.create_behavior 中注册。

var ai_timer: float = 1.5


func setup(_enemy: Node2D) -> void:
	ai_timer = randf_range(0.8, 1.8)


## 每帧推进已释放的延迟型机关/预警（即使本体被冻结也继续倒计时，例如冰原巨像冰环）
func tick_hazards(_enemy: Node2D, _delta: float) -> void:
	pass


## 敌人未冻结且玩家存活时的主 AI 行为
func tick_ai(_enemy: Node2D, _delta: float, _spd_mult: float) -> void:
	pass


## 敌人死亡时清理残留状态或预警
func on_death(_enemy: Node2D) -> void:
	pass


## 绘制该行为专属的地面预警（在 EnemyActor._draw() 中回调）
func draw_telegraphs(_enemy: Node2D) -> void:
	pass


## 导出供 3D 舞台高优先级威胁通道渲染的结构化地面预警描述
func get_telegraph_specs(_enemy: Node2D) -> Array[Dictionary]:
	return []
