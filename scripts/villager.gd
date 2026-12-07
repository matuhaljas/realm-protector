extends "res://scripts/npc.gd"
## Wanders around the town center. When a stand has a free item, or a tool or weapon lies on the
## ground, walks there, takes it and gets that job (weapon -> guard, tool -> builder).

const LOOK_EVERY := 0.5 # seconds between looks for a free item
const TAKE_DISTANCE := 6.0
const RUN_MULT := 2.0 # runs this much faster to a free tool or weapon

var stand: Node2D = null # the stand or dropped item we claimed
var look_timer := 0.0


func home_x() -> float:
	return town_x()


func _ready() -> void:
	super()
	idle = 0.0 # a new villager heads into town right away


func _walk(delta: float) -> void:
	if stand == null or not is_instance_valid(stand):
		stand = null
		look_timer -= delta
		if look_timer <= 0:
			look_timer = LOOK_EVERY
			_claim_nearest_stand()
		if stand == null:
			sprite.speed_scale = 1.0
			super(delta)
			return
	var dx := stand.global_position.x - global_position.x
	if absf(dx) < TAKE_DISTANCE:
		stand.take_item()
		var job: PackedScene = stand.job_scene
		stand = null
		become(job)
		return
	idle = 0.0
	velocity.x = signf(dx) * speed * RUN_MULT
	sprite.speed_scale = RUN_MULT # faster steps
	sprite.flip_h = dx < 0
	sprite.play()


## Nearest stand with a free item, dropped tool/weapon, or unstaffed mining rig (same claim interface).
func _claim_nearest_stand() -> void:
	var best: Node2D = null
	for s in get_tree().get_nodes_in_group("stand") + get_tree().get_nodes_in_group("item") + get_tree().get_nodes_in_group("worksite"):
		if s.free_items() > 0 and s.job_scene and (best == null or absf(s.global_position.x - global_position.x) < absf(best.global_position.x - global_position.x)):
			best = s
	if best:
		best.claim()
		stand = best


## If we disappear on the way (removed, killed later), give the item back to the others.
func _exit_tree() -> void:
	if stand and is_instance_valid(stand):
		stand.release()
		stand = null


## Robbed by an enemy: drops a coin and is a vagrant again.
func hit_by_enemy() -> void:
	drop_item("coin")
	become(load("res://scenes/vargrant.tscn"))
