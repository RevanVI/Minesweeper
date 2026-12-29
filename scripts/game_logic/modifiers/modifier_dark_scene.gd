class_name ModifierDarkScene
extends ModifierBase

@export var light_size: CursorLight.LightSize = CursorLight.LightSize.L64
@export var dark_color: Color

var cursor_scene: PackedScene = preload("res://scenes/cursor_light.tscn")