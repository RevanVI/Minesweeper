class_name Command
extends RefCounted


func _init() -> void:
	pass


func execute() -> Array[Command]:
	# Some commands can produce other result that need to be executed the same way
	# So we collect and return array of these commands
	return []


func undo() -> void:
	pass
