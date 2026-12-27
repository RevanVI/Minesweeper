class_name CursorLight
extends PointLight2D

enum LightSize { L64, L96, L128 }

const SIZE_ANIMATIONS := {
	LightSize.L64: &"L64",
	LightSize.L96: &"L96",
	LightSize.L128: &"L128",
}

@export var light_size: LightSize = LightSize.L64:
	set(value):
		light_size = value
		if is_node_ready():
			_animation_player.play(SIZE_ANIMATIONS[value])

@export var light_enabled: bool = true:
	set(value):
		light_enabled = value
		enabled = value

@onready var _animation_player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	_animation_player.play(SIZE_ANIMATIONS[light_size])


func _process(_delta: float) -> void:
	global_position = get_global_mouse_position()