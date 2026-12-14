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
var hint := Label.new()
var hint_shown := false # shown once per camp, the first time the player walks over it
const HINT_RANGE := 50.0
const HINT_HOLD := 4.0


func _ready() -> void:
	add_to_group("camp")
	hint.text = "Drop a credit (E) to hire a drifter"
	hint.add_theme_font_size_override("font_size", 8)
	hint.add_theme_color_override("font_color", Color("#ffe9a8"))
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 3)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.size = Vector2(160, 12)
	hint.position = Vector2(-80, -64)
	hint.modulate.a = 0.0
	hint.z_index = 50 # in front of the trees and bushes around the camp
	add_child(hint)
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
	if not hint_shown:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player and absf(player.global_position.x - global_position.x) < HINT_RANGE:
			hint_shown = true
			var tw := create_tween()
			tw.tween_property(hint, "modulate:a", 1.0, FADE_TIME)
			tw.tween_interval(HINT_HOLD)
			tw.tween_property(hint, "modulate:a", 0.0, FADE_TIME)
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
