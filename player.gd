class_name Player
extends Node2D

signal interacted

const SPEED := 80.0

## Direction the player is facing (one of the 4 cardinal directions).
var facing := Vector2i(0, 1)


func _ready() -> void:
	_setup_input()
	var cam := Camera2D.new()
	cam.position_smoothing_enabled = true
	add_child(cam)


func _setup_input() -> void:
	var keys := {
		"move_left": KEY_A, "move_right": KEY_D,
		"move_up": KEY_W, "move_down": KEY_S,
		"interact": KEY_E,
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var ev := InputEventKey.new()
			ev.physical_keycode = keys[action]
			InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		interacted.emit()


func _physics_process(delta: float) -> void:
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir != Vector2.ZERO:
		if absf(dir.x) > absf(dir.y):
			facing = Vector2i(int(signf(dir.x)), 0)
		else:
			facing = Vector2i(0, int(signf(dir.y)))
	var step := dir * SPEED * delta
	var world := get_parent()
	if world.is_walkable(global_position + Vector2(step.x, 0)):
		position.x += step.x
	if world.is_walkable(global_position + Vector2(0, step.y)):
		position.y += step.y


func _draw() -> void:
	draw_rect(Rect2(-4, -6, 8, 12), Color.WHITE)  # placeholder sprite