extends CharacterBody2D
## Walks toward the player. When a wall is in front it jumps at it: the wall takes 1 damage
## and the enemy is knocked back, lands, walks back and jumps again.
## It also jumps at NPCs in its way (they drop their coin, tool or weapon), grabs any coin or
## dropped item it touches, and then runs away from the town with it.

const SPEED := 60.0
const FLEE_SPEED := SPEED * 1.3
const JUMP_VELOCITY := -220.0
const JUMP_DISTANCE := 14.0 # jump when a wall or NPC is this close in front
const KNOCKBACK := Vector2(120, -160)
const HIT_DISTANCE := 10.0 # an NPC this close during a jump gets robbed
const GRAB_DISTANCE := 12.0
const PORTAL_REACH := 8.0 # a leaving enemy this close to its portal goes through it
const VANISH_TIME := 0.4
const FELL_Y := 300.0 # below this it fell off the edge of the world
const ICONS := {"coin": preload("res://assets/sprites/coin.png"),
	"tool": preload("res://assets/sprites/item_tool.png"), "weapon": preload("res://assets/sprites/item_weapon.png"),
	"lifegem": preload("res://assets/sprites/lifegem.png")}

## Damage at or above this breaks a shield (mortar shells do 3; guard and turret shots do 1).
const SHIELD_BREAK := 3
const SHIELD_R := 15.0 # bubble radius in the enemy's own px

var hp := 1
## Carried by a little shield drone: shots bounce off until a mortar shell pops the bubble.
var shielded := false
var shield_flash := 0.0
var drone := Node2D.new()
var loot := "" # "", "coin", "tool" or "weapon"
var hit_this_jump := false
var vanishing := false
var loot_icon := Sprite2D.new()


func _ready() -> void:
	loot_icon.position = Vector2(0, -26)
	loot_icon.visible = false
	add_child(loot_icon)
	if shielded:
		drone.draw.connect(_draw_shield)
		add_child(drone)


## Shield drone hovering over the head, and the bubble it projects around the enemy.
func _draw_shield() -> void:
	var bob := sin(Time.get_ticks_msec() / 200.0) * 1.0
	var c := Vector2(0, -10)
	var a := 0.25 + shield_flash * 0.5
	drone.draw_circle(c, SHIELD_R, Color(0.37, 0.89, 0.95, a * 0.4))
	drone.draw_arc(c, SHIELD_R, 0, TAU, 24, Color(0.78, 0.98, 1.0, a + 0.2), 1.0)
	var d := Vector2(-3, -28 + bob) # drone body
	drone.draw_rect(Rect2(d, Vector2(6, 3)), Color("#47526d"))
	drone.draw_rect(Rect2(d + Vector2(2, 1), Vector2(2, 1)), Color("#5fe3f2"))
	var spin := 3.0 if int(Time.get_ticks_msec() / 60) % 2 else 2.0 # rotor blur
	drone.draw_rect(Rect2(d + Vector2(-spin, -1), Vector2(spin, 1)), Color("#a3b4cc"))
	drone.draw_rect(Rect2(d + Vector2(6, -1), Vector2(spin, 1)), Color("#a3b4cc"))
	drone.draw_line(d + Vector2(3, 3), c + Vector2(0, -SHIELD_R + 1), Color(0.78, 0.98, 1.0, a), 1.0) # beam


func _physics_process(delta: float) -> void:
	if vanishing:
		return
	if shielded:
		shield_flash = move_toward(shield_flash, 0.0, delta * 4.0)
		drone.queue_redraw()
	# now and then the sprite tears sideways for a frame: rift creatures are half signal
	$AnimatedSprite2D.offset.x = randf_range(-2, 2) if randf() < 0.03 else 0.0
	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		hit_this_jump = false

	if not _leaving():
		_grab_loot()
	var dir := _direction()
	if is_on_floor() and dir:
		velocity.x = dir * (FLEE_SPEED if _leaving() else SPEED)
		$AnimatedSprite2D.flip_h = dir < 0
		if test_move(global_transform, Vector2(dir * JUMP_DISTANCE, 0)) or (not _leaving() and _npc_ahead(dir)):
			velocity.y = JUMP_VELOCITY
	elif is_on_floor():
		velocity.x = 0.0
	if not is_on_floor() and not _leaving() and not hit_this_jump:
		_rob_npc()

	move_and_slide()
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var wall := (hit.get_collider() as Node).get_parent()
		if wall.has_method("take_damage") and absf(hit.get_normal().x) > 0.5:
			wall.take_damage(1)
			velocity = Vector2(hit.get_normal().x * KNOCKBACK.x, KNOCKBACK.y)
			break

	var portal := _nearest_portal()
	if _leaving() and portal and absf(portal.global_position.x - global_position.x) < PORTAL_REACH:
		_vanish() # back through the portal (with or without loot)
	elif global_position.y > FELL_Y:
		queue_free() # walked off the end of the ground


## Toward the player normally; to the nearest portal when leaving (loot, or day has come).
## Carrying loot, or day has come: head back out to the portal.
func _leaving() -> bool:
	if loot != "":
		return true
	var dn := get_tree().get_first_node_in_group("day_night")
	return dn != null and not dn.is_night


func _direction() -> float:
	if _leaving():
		var portal := _nearest_portal()
		if portal:
			return signf(portal.global_position.x - global_position.x)
		return signf(global_position.x - _town_x()) if global_position.x != _town_x() else 1.0
	var player := get_tree().get_first_node_in_group("player") as Node2D
	return signf(player.global_position.x - global_position.x) if player else 0.0


func _nearest_portal() -> Node2D:
	var best: Node2D = null
	for p in get_tree().get_nodes_in_group("portal"):
		if best == null or absf(p.global_position.x - global_position.x) < absf(best.global_position.x - global_position.x):
			best = p
	return best


## Shrink and fade into the portal, then gone. With the lifegem, the game is lost.
func _vanish() -> void:
	vanishing = true
	if loot == "lifegem":
		var screen := get_tree().get_first_node_in_group("game_over")
		if screen:
			screen.game_over()
	velocity = Vector2.ZERO
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 0.0, VANISH_TIME)
	tw.tween_property(self, "scale", scale * 0.3, VANISH_TIME)
	tw.chain().tween_callback(queue_free)


func _town_x() -> float:
	var town := get_tree().get_first_node_in_group("town_center") as Node2D
	return town.global_position.x if town else 0.0


## An NPC or the player just in front: jump at it.
func _npc_ahead(dir: float) -> bool:
	for n in _targets():
		var dx: float = (n.global_position.x - global_position.x) * dir
		if dx > 0 and dx < JUMP_DISTANCE + 6 and absf(n.global_position.y - global_position.y) < 20:
			return true
	return false


## NPCs and the player: what an enemy jumps at and robs.
func _targets() -> Array:
	return get_tree().get_nodes_in_group("npc") + get_tree().get_nodes_in_group("player")


## Mid-jump: an NPC or the player we land on drops what it has (npc.gd / player.gd hit_by_enemy).
func _rob_npc() -> void:
	for n in _targets():
		if n.is_queued_for_deletion():
			continue
		var d: Vector2 = n.global_position - global_position
		if absf(d.x) < HIT_DISTANCE and absf(d.y) < 24:
			hit_this_jump = true
			n.hit_by_enemy()
			velocity = Vector2(-signf(d.x if d.x != 0 else 1.0) * KNOCKBACK.x, KNOCKBACK.y)
			return


func _grab_loot() -> void:
	for group in ["coin", "item"]:
		for thing in get_tree().get_nodes_in_group(group):
			if thing.is_queued_for_deletion():
				continue
			if global_position.distance_to(thing.global_position) < GRAB_DISTANCE * scale.x:
				loot = "coin" if group == "coin" else thing.kind
				thing.queue_free()
				loot_icon.texture = ICONS[loot]
				loot_icon.visible = true
				return


func take_damage(n: int) -> void:
	if vanishing:
		return
	if shielded:
		if n < SHIELD_BREAK:
			shield_flash = 1.0 # the shot bounces off
			Sfx.play(self, "shield", global_position, -8.0)
			return
		shielded = false # popped; the blast spends itself on the bubble
		drone.queue_free()
		Sfx.play(self, "shield", global_position, 0.0, 0.6)
		Juice.burst(get_parent(), global_position + Vector2(0, -15), Color("#5fe3f2"), 14, 120.0)
		return
	hp -= n
	if hp > 0:
		_glitch(0.12)
		return
	if loot != "": # shot while carrying loot: it falls where we died
		var thing: RigidBody2D
		if loot == "coin":
			thing = load("res://scenes/coin.tscn").instantiate()
		elif loot == "lifegem":
			thing = load("res://scenes/lifegem.tscn").instantiate()
		else:
			thing = load("res://scenes/item_drop.tscn").instantiate()
			thing.kind = loot
		thing.position = global_position + Vector2(0, -16)
		thing.linear_velocity = Vector2(0, -100)
		get_parent().add_child.call_deferred(thing)
		loot = ""
	# leave the fight at once (no more targeting, no collisions), then glitch out of existence
	vanishing = true
	remove_from_group("enemy")
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	Juice.burst(get_parent(), global_position + Vector2(0, -12), Color("#ff3bd0"), 6, 70.0)
	Juice.burst(get_parent(), global_position + Vector2(0, -12), Color("#5fe3f2"), 6, 70.0)
	Sfx.play(self, "glitch", global_position, -8.0)
	_glitch(0.25).tween_callback(queue_free)


## A few frames of torn, colour-split flicker. Returns the tween so a caller can chain on it.
func _glitch(time: float) -> Tween:
	var s: AnimatedSprite2D = $AnimatedSprite2D
	var tw := create_tween()
	var steps := int(time / 0.04)
	for i in steps:
		tw.tween_callback(func() -> void:
			s.offset.x = randf_range(-4, 4)
			s.modulate = Color(2, 0.4, 1.8) if i % 2 else Color(0.4, 2, 2.2)
			s.scale.y = 1.0 - 0.6 * float(i) / steps if vanishing else 1.0)
		tw.tween_interval(0.04)
	tw.tween_callback(func() -> void:
		s.offset.x = 0.0
		s.modulate = Color.WHITE)
	return tw
