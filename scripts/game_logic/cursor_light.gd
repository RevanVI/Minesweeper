@tool
class_name CursorLight
extends PointLight2D

enum LightSize {
	L64 = 0,
	L96 = 1,
	L128 = 2,
}

@export var light_size: LightSize:
	set(new_light_size):
		light_size = new_light_size
		_update_light_size()
@export var light_enabled: bool = true:
	set(new_light_enabled):
		light_enabled = new_light_enabled
		_update_light_enabled()

@onready var anim_player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	_update_light_size()
	_update_light_enabled()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var mouse_world_pos: Vector2 = get_global_mouse_position()
	global_position = mouse_world_pos


func _update_light_size() -> void:
	if anim_player == null:
		print("CursorLight: tried update light size without animation player")
		return
	anim_player.play(str(LightSize.keys()[light_size]))


func _update_light_enabled() -> void:
	enabled = light_enabled
