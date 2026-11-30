extends Node2D
## A vagrant camp in the forest. Keeps up to max_vagrants vagrants around it; each one that
## leaves (recruited) is replaced respawn_time seconds later. The camp is destroyed when no
## trees are left inside its TreeDetection area; vagrants already out stay.

const VAGRANT := preload("res://scenes/vargrant.tscn")
const FADE_TIME := 0.6
const CHECK_EVERY := 0.5 # seconds between looks for trees in TreeDetection

@export var max_vagrants := 2
@export var respawn_time := 120.0

var check_timer := CHECK_EVERY # the first look waits, so the area has found its overlaps
var timers: Array[float] = [] # one countdown per empty slot
var vagrants := 0
var destroyed := false


func _ready() -> void:
	add_to_group("camp")
	for i in max_vagrants:
		_spawn.call_deferred()


## Trees standing inside TreeDetection right now.
func trees_in_range() -> Array:
	return $TreeDetection.get_overlapping_areas().filter(func(a): return a.is_in_group("tree") and not a.is_queued_for_deletion())


func _destroy() -> void:
	destroyed = true
	timers.clear()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	tw.tween_callback(queue_free)


func _spawn() -> void:
	if destroyed:
		return
	var v := VAGRANT.instantiate()
	v.position = Vector2(global_position.x + randf_range(-12, 12), global_position.y - 20)
	get_parent().add_child(v)
	vagrants += 1
	v.tree_exited.connect(_on_vagrant_left)


## Recruited (or otherwise gone): start this slot's respawn countdown.
func _on_vagrant_left() -> void:
	vagrants -= 1
	if not destroyed and is_inside_tree():
		timers.append(respawn_time)


func _process(delta: float) -> void:
	if destroyed:
		return
	check_timer -= delta
	if check_timer <= 0:
		check_timer = CHECK_EVERY
		if trees_in_range().is_empty():
			_destroy()
			return
	for i in range(timers.size() - 1, -1, -1):
		timers[i] -= delta
		if timers[i] <= 0:
			timers.remove_at(i)
			if vagrants < max_vagrants:
				_spawn()
