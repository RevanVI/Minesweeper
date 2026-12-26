class_name GameOverCommand
extends Command


var undo_callback: Callable
var game_over_callback: Callable

func execute() -> Array[Command]:
	print("GameOverCommand: execute")
	game_over_callback.call()
	return []


func undo() -> void:
	undo_callback.call()
