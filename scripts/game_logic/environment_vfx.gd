class_name EnvironmentVFX
extends Node2D

var _effects: Array[Node2D] = []


func play(mine_type: MineType) -> void:
	_clear()
	for scene in mine_type.screen_effects:
		var fx: Node2D = scene.instantiate()
		_effects.append(fx)
		add_child(fx)


func _clear() -> void:
	for fx in _effects:
		fx.queue_free()
	_effects.clear()