class_name TurnQueue
extends Node

signal turn_changed(current_turn: int)
signal undo_started()
signal undo_ended()

var turn_queue: Array[TurnData]
var current_turn: int
var turn_commands: Array[Command]
var is_turn_processing: bool = false

# Commands execute immediately when added. A turn closes only when
# commit_turn() is called, so marks accumulate and are bundled into
# the next reveal's turn.

# there is small chance that turn can be reset in undo while they wait for coroutines
# use simple counter to identify if our process is outdated
var reset_count: int = 0


func _init() -> void:
	turn_queue = []
	current_turn = 0


func add_command(command: Command) -> void:
	print("TurnQueue: executing command: " + str(command))
	if is_turn_processing:
		# Logic-level guard: commands must never be added while a turn is
		# being processed. Harmless today (all commands are synchronous),
		# but the invariant must hold regardless of how commands are added.
		assert(false, "TurnQueue: add_command() called while a turn is processing")
		return
	is_turn_processing = true
	command.execute()
	turn_commands.append(command)
	is_turn_processing = false


func commit_turn() -> void:
	print("TurnQueue: committing turn " + str(current_turn) + " with " + str(turn_commands.size()) + " commands")
	if turn_commands.is_empty():
		return
	var turn_data = TurnData.new(current_turn, turn_commands)
	turn_commands = []
	turn_queue.append(turn_data)
	current_turn += 1
	turn_changed.emit(current_turn)


func reset() -> void:
	print("TurnQueue: reset")
	turn_queue.clear()
	turn_commands.clear()
	is_turn_processing = false
	current_turn = 0
	reset_count += 1
	turn_changed.emit(current_turn)


func undo(count: int) -> void:
	print("TurnQueue: undo requested for " + str(count) + " turn(s)")
	if is_turn_processing:
		# Logic-level guard: undo must never be called while a undo is
		# being processed.
		assert(false, "TurnQueue: undo() called while a turn is processing")
		return
	is_turn_processing = true
	undo_started.emit()

	var turn_pause = 0.2
	var local_reset_count = reset_count
	count = min(count, current_turn)

	while turn_commands.size() > 0 or count > 0:
		for i in range(turn_commands.size() - 1, -1, -1):
			print("TurnQueue: undoing command: " + str(turn_commands[i]))
			turn_commands[i].undo()
			await get_tree().create_timer(turn_pause).timeout
			if local_reset_count != reset_count:
				# The queue was reset mid-undo; everything is stale.
				# Deliberately no undo_ended here: after a reset the UI is
				# re-initialized and must not be driven by signals from this
				# outdated coroutine.
				print("TurnQueue: undo aborted, queue was reset")
				return
		turn_commands.clear()

		if count > 0:
			turn_commands = turn_queue[current_turn - 1].commands
			count -= 1
			current_turn -= 1
			print("TurnQueue: reverted to turn " + str(current_turn))
			turn_changed.emit(current_turn)

	turn_queue.resize(current_turn)
	is_turn_processing = false
	print("TurnQueue: undo complete")
	undo_ended.emit()


func is_undo_possible() -> bool:
	if turn_queue.size() > 0 or turn_commands.size() > 0:
		return true
	return false