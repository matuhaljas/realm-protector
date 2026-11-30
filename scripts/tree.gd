extends Building
## A tree: pay 1 coin to mark it (it plays "cut"). A builder then cuts it: CUT_TIME seconds
## after the builder arrives the tree is gone and drops coins.

const CUT_TIME := 5.0
const ONE_COIN_CHANCE := 0.6 # else 2 coins

var marked := false
var cut_progress := 0.0


func _ready() -> void:
	add_to_group("tree")
	super()


func can_interact() -> bool:
	return not marked


func _finish() -> void:
	marked = true
	_clear_slots() # the coin is spent, so the 2 s drop rule must not give it back
	$AnimatedSprite2D.play("cut")
	set_progress(0.0)


func needs_work() -> bool:
	return marked and not is_queued_for_deletion()


func work(delta: float) -> void:
	cut_progress += delta
	set_progress(cut_progress / CUT_TIME)
	if cut_progress >= CUT_TIME:
		_spawn_coins(1 if randf() < ONE_COIN_CHANCE else 2, global_position + Vector2(0, -20))
		queue_free()
