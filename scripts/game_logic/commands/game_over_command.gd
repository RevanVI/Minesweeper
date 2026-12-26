class_name GameOverCommand
extends Command


var undo_callback: Callable

func execute() -> Array[Command]:
	print("Game lost")
	return []


func undo() -> void:
	undo_callback.call()
