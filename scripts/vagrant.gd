extends "res://scripts/npc.gd"
## Wanders near its spawn. Walks to any coin inside CoinSearch, picks it up and becomes a villager.

const VILLAGER := preload("res://scenes/villager.tscn")
const PICKUP_DISTANCE := 8.0

var spawn_x := 0.0


func _ready() -> void:
	super()
	spawn_x = global_position.x


func home_x() -> float:
	return spawn_x


func _walk(delta: float) -> void:
	var coin := _nearest_coin()
	if coin == null:
		super(delta)
		return
	if global_position.distance_to(coin.global_position) < PICKUP_DISTANCE * scale.x:
		coin.queue_free()
		become(VILLAGER)
		return
	target_x = coin.global_position.x
	idle = 0.0
	var dx := target_x - global_position.x
	velocity.x = signf(dx) * speed if absf(dx) > 1.0 else 0.0
	sprite.flip_h = dx < 0
	sprite.play()


func _nearest_coin() -> Node2D:
	var best: Node2D = null
	for c in $CoinSearch.get_overlapping_bodies():
		if c.is_queued_for_deletion():
			continue
		if best == null or absf(c.global_position.x - global_position.x) < absf(best.global_position.x - global_position.x):
			best = c
	return best
