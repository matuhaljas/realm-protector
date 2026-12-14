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
## HUD line under the crypto wallet: time until the next visit, or that it waits for day.
var hud := CanvasLayer.new()
var timer_label := Label.new()


func _ready() -> void:
	super()
	visible = false
	slots.position.y = -22 # just above the drone sprite
	# The layer draws in screen space and does not follow this node's `visible`.
	timer_label.position = Vector2(16, 92) # under the wallet
	timer_label.add_theme_font_size_override("font_size", 14)
	timer_label.add_theme_color_override("font_color", Color("#ffe9a8"))
	timer_label.add_theme_color_override("font_outline_color", Color.BLACK)
	timer_label.add_theme_constant_override("outline_size", 4)
	timer_label.visible = false
	hud.add_child(timer_label)
	add_child(hud)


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
	_update_timer_label()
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
			if player != null and not _is_night():
				_spawn_coins(coins_given, global_position + Vector2(0, 8))
				state = State.WAITING_PAY


func _update_timer_label() -> void:
	var text := ""
	if state == State.AWAY and countdown >= 0:
		var secs := ceili(countdown)
		text = "Drone in %d:%02d" % [secs / 60, secs % 60]
	elif state == State.WAITING_DAY:
		text = "Drone drops credits at dawn" if _is_night() else "Drone is here: stand under it"
	timer_label.visible = text != ""
	timer_label.text = text


func _is_night() -> bool:
	var dn := get_tree().get_first_node_in_group("day_night")
	return dn != null and dn.is_night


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
