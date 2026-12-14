extends "res://scripts/npc.gd"
## Took a tool from the tool stand. Works on the nearest job nobody else has: cutting marked
## trees, building paid upgrades, repairing walls (repairs only by day; see each building's
## needs_work). With nothing to do it wanders in town; at nightfall, if it is outside the
## outermost wall, it runs back behind it.

const LOOK_EVERY := 0.5
const WORK_DISTANCE := 12.0
const SAFE_INSIDE := 50.0 # how far behind the outer wall it waits at night
const SWINGS_PER_SECOND := 1.6

var job: Node2D = null
var look_timer := 0.0
## Hammer in the builder's hand, drawn in pixels; swings while working.
var hammer := Node2D.new()
var swing := 0.0 # 0..1 through one swing; a strike at the wrap


func _ready() -> void:
	super()
	hammer.position = Vector2(3, -12)
	hammer.visible = false
	hammer.draw.connect(_draw_hammer)
	add_child(hammer)


## Handle down from the hand, head at the end. Rotation does the swing.
func _draw_hammer() -> void:
	hammer.draw_rect(Rect2(-0.5, -7, 1, 7), Color("#93613a"))
	hammer.draw_rect(Rect2(-2, -9, 4, 2), Color("#a3b4cc"))
	hammer.draw_rect(Rect2(-2, -9, 4, 1), Color("#e8edf4"))


func home_x() -> float:
	return town_x()


func _walk(delta: float) -> void:
	if job and (not is_instance_valid(job) or job.is_queued_for_deletion() or not job.needs_work() or job.worker != self):
		_release()
	if job == null:
		look_timer -= delta
		if look_timer <= 0:
			look_timer = LOOK_EVERY
			_claim_nearest_job()
	if job == null:
		hammer.visible = false
		var safe = _night_safe_x()
		if safe == null:
			super(delta)
		else:
			_go_to(safe)
		return
	var dx := job.global_position.x - global_position.x
	if absf(dx) > WORK_DISTANCE:
		_go_to(job.global_position.x)
		return
	velocity.x = 0.0
	sprite.flip_h = dx < 0
	_hammer(delta, signf(dx) if dx != 0 else 1.0)
	job.work(delta)


## Raise the hammer, bring it down hard; each strike throws sparks at the job and bobs the builder.
func _hammer(delta: float, side: float) -> void:
	sprite.pause()
	sprite.frame = 0
	hammer.visible = true
	hammer.position.x = 3 * side
	swing += delta * SWINGS_PER_SECOND
	if swing >= 1.0:
		swing -= 1.0
		var at := global_position + Vector2(side * WORK_DISTANCE * 0.8, -10)
		Juice.burst(get_parent(), at, Color("#5fe3f2") if randf() < 0.6 else Color("#c8fbff"), 4, 60.0) # welding sparks
		Juice.squish(sprite, 0.12, 0.2)
	# slow wind-up over the back, fast drop to the front
	var t := swing / 0.75 if swing < 0.75 else 1.0 - (swing - 0.75) / 0.25
	hammer.rotation = side * lerpf(1.5, -0.8, ease(t, 2.0))


func _go_to(x: float) -> void:
	hammer.visible = false
	var dx := x - global_position.x
	idle = 0.0
	if absf(dx) < 2.0:
		velocity.x = 0.0
		sprite.pause()
		return
	velocity.x = signf(dx) * speed
	sprite.flip_h = dx < 0
	sprite.play()


func _claim_nearest_job() -> void:
	var best: Node2D = null
	for w in get_tree().get_nodes_in_group("workable"):
		if w.worker != null or not w.needs_work() or w.is_queued_for_deletion():
			continue
		if best == null or absf(w.global_position.x - global_position.x) < absf(best.global_position.x - global_position.x):
			best = w
	if best:
		best.worker = self
		job = best


func _release() -> void:
	if job and is_instance_valid(job) and job.worker == self:
		job.worker = null
	job = null


## At night, outside the outermost wall on our side: x just behind it. Otherwise null.
func _night_safe_x():
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn == null or not dn.is_night:
		return null
	var town := town_x()
	var outer: Node2D = null
	for w in get_tree().get_nodes_in_group("wall"):
		var wx: float = w.global_position.x
		if signf(wx - town) != signf(global_position.x - town):
			continue # only walls on our side
		if outer == null or absf(wx - town) > absf(outer.global_position.x - town):
			outer = w
	if outer == null:
		return null
	var side := signf(outer.global_position.x - town)
	var safe: float = outer.global_position.x - side * SAFE_INSIDE
	if (global_position.x - safe) * side > 0: # beyond the safe spot (outside, or at the wall)
		return safe
	return null


func _exit_tree() -> void:
	_release()


## Hit by an enemy: drops the tool and is a plain villager again.
func hit_by_enemy() -> void:
	drop_item("tool")
	become(load("res://scenes/villager.tscn"))
