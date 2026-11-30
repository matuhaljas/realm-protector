extends CharacterBody2D
## Shared NPC wandering: stroll to a random spot near home, stand still a moment, repeat.

@export var speed := 40.0
## How far from home it strolls, in pixels.
@export var wander_range := 60.0

var target_x := 0.0
var idle := 0.0 # seconds to stand still before the next stroll

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	target_x = global_position.x
	idle = randf_range(0.0, 1.5)


## The x to wander around. Vagrants: where they spawned. Villagers: the town center.
func home_x() -> float:
	return global_position.x


## The town center's x (found by its group, so upgrades don't matter), or our own x if there is none.
func town_x() -> float:
	var town := get_tree().get_first_node_in_group("town_center") as Node2D
	return town.global_position.x if town else global_position.x


## An enemy jumped at this NPC. Vagrants have nothing to lose; jobs override this.
func hit_by_enemy() -> void:
	pass


## Drop a coin ("coin") or an item ("tool" / "weapon") here, tossed up a little.
func drop_item(kind: String) -> void:
	var thing: RigidBody2D
	if kind == "coin":
		thing = load("res://scenes/coin.tscn").instantiate()
	else:
		thing = load("res://scenes/item_drop.tscn").instantiate()
		thing.kind = kind
	thing.position = global_position + Vector2(0, -20)
	thing.linear_velocity = Vector2(randf_range(-60, 60), -140)
	get_parent().add_child.call_deferred(thing)


## Swap this NPC for another NPC scene on the same spot, facing the same way.
func become(scene: PackedScene) -> void:
	var npc := scene.instantiate()
	npc.position = position
	get_parent().add_child(npc)
	npc.get_node("AnimatedSprite2D").flip_h = sprite.flip_h
	queue_free()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	_walk(delta)
	move_and_slide()


func _walk(delta: float) -> void:
	var dx := target_x - global_position.x
	if absf(dx) > 2.0:
		velocity.x = signf(dx) * speed
		sprite.flip_h = dx < 0
		sprite.play()
		return
	velocity.x = 0.0
	sprite.pause()
	idle -= delta
	if idle <= 0:
		idle = randf_range(1.0, 3.0)
		target_x = home_x() + randf_range(-wander_range, wander_range)
