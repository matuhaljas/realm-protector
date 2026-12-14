extends RigidBody2D
## A coin in the world. The player picks it up while touching it, but only if the purse has room.
## Coins don't collide with each other (they are on their own layer), so they can lie on top of each other.

## Seconds before this coin can be picked up (coins that fell out of a full purse).
var pickup_delay := 0.0
## Coins the player dropped with E: not picked up until the player has stepped off them once.
var wait_for_exit := false


func _ready() -> void:
	add_to_group("coin")


func _physics_process(delta: float) -> void:
	if pickup_delay > 0:
		pickup_delay -= delta
		return
	var player: Node2D = null
	for body in $PickupArea.get_overlapping_bodies():
		if body.is_in_group("player"):
			player = body
	if wait_for_exit:
		wait_for_exit = player != null
		return
	if player and player.coins < player.CAPACITY:
		player.add_coins(1)
		Juice.burst(get_parent(), global_position, Color("#5fe3f2"), 4, 40.0) # credit blip
		Sfx.play(self, "blip", global_position, -6.0)
		queue_free()
