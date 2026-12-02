extends RigidBody2D
## The player's lifegem, lying on the ground after an enemy knocked it out. The player gets it
## back by touching it. Enemies grab it like a coin (enemy.gd); if one carries it through a
## portal, the game is lost. In group "item" so enemies see it; villagers never claim it.

## Seconds before the player can pick it up again (it is thrown out of the player).
var pickup_delay := 0.0
var kind := "lifegem"
var job_scene: PackedScene = null


func _ready() -> void:
	add_to_group("item")


func free_items() -> int:
	return 0 # villagers: nothing to take here


func claim() -> void:
	pass


func release() -> void:
	pass


func _physics_process(delta: float) -> void:
	if pickup_delay > 0:
		pickup_delay -= delta
		return
	for body in $PickupArea.get_overlapping_bodies():
		if body.is_in_group("player"):
			body.set_lifegem(true)
			queue_free()
			return
