extends Building
## Supply drone. Starts to visit when the town center is repaired. It flies down from above the
## screen and hovers a bit above the player's head. By day, when the player stands under it, it
## drops `coins_given` coins. Then it waits until the player pays 1 coin (cost), flies away and
## comes back `return_time` seconds later.

enum State { AWAY, ARRIVING, WAITING_DAY, WAITING_PAY, LEAVING }

@export var coins_given := 6
@export var return_time := 120.0
## First visit: this many seconds after the town center is repaired.
@export var first_visit_delay := 20.0
## Hover height (world y; the ground is at about 0).
@export var hover_y := -70.0
## Hover this far to the right of the town center, so it is not at the same x as the town center.
@export var hover_offset_x := 70.0
@export var fly_time := 2.5

const FLY_HEIGHT := 400.0 # starts and leaves this far above the hover point: off screen

var state := State.AWAY
var countdown := -1.0 # below 0: not started; set to first_visit_delay when the repair is seen


func _ready() -> void:
	super()
	visible = false
	slots.position.y = -22 # just above the drone sprite


func needs_work() -> bool:
	return false # builders have nothing to do here


func can_interact() -> bool:
	return state == State.WAITING_PAY


## The player paid: fly away.
func _finish() -> void:
	_clear_slots()
	state = State.LEAVING
	var tw := _fly_to(hover_y - FLY_HEIGHT)
	tw.tween_callback(func():
		visible = false
		countdown = return_time
		state = State.AWAY)


func _process(delta: float) -> void:
	super(delta)
	match state:
		State.AWAY:
			var town := _fixed_town_center()
			if town == null:
				return
			if countdown < 0:
				countdown = first_visit_delay
			countdown -= delta
			if countdown <= 0:
				_arrive(town)
		State.WAITING_DAY:
			var dn := get_tree().get_first_node_in_group("day_night")
			if player != null and (dn == null or not dn.is_night):
				_spawn_coins(coins_given, global_position + Vector2(0, 8))
				state = State.WAITING_PAY


func _arrive(town: Node2D) -> void:
	state = State.ARRIVING
	global_position = Vector2(town.global_position.x + hover_offset_x, hover_y - FLY_HEIGHT)
	visible = true
	_fly_to(hover_y).tween_callback(func(): state = State.WAITING_DAY)


func _fly_to(y: float) -> Tween:
	var tw := create_tween()
	tw.tween_property(self, "global_position:y", y, fly_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if y > global_position.y else Tween.EASE_IN)
	return tw


## The town center, when it is no longer the broken one; else null.
func _fixed_town_center() -> Node2D:
	for t in get_tree().get_nodes_in_group("town_center"):
		if not t.is_queued_for_deletion() and not t.scene_file_path.ends_with("_broken.tscn"):
			return t
	return null
