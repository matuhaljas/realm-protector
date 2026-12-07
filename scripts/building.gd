class_name Building
extends Area2D

## Coins needed to upgrade to next_level.
@export var cost := 3
## Scene that replaces this one when all slots are full. Empty = max level.
@export var next_level: PackedScene
## Seconds a builder has to work after paying before the upgrade happens. 0 = instant.
@export var build_time := 0.0
## Town center level needed before this building can be upgraded. 0 = never locked.
@export var town_level_needed := 0

const SECONDS_PER_COIN := 0.25
## Hold E this long before the first coin goes in. A shorter tap drops a coin instead (player.gd).
const PAY_DELAY := 0.2
const SLOT_SPACING := 8.0
## Slot scale in world units, the same for every building whatever its own scale.
const SLOT_SIZE := 1.8
const SLOTS_Y := -72.0
const EMPTY := Color(0.6, 0.6, 0.65, 0.55)
const PLATE := Color(0.086, 0.075, 0.122, 0.35) # faint dark plate behind the slots
## Little "E" key cap right of the slots: hold E to pay.
const KEY_FACE := Color("#d8d4c8")
const KEY_EDGE := Color("#8a8678")
const KEY_GLYPH := Color("#16131f")
const COIN_TEX := preload("res://assets/sprites/coin.png")
const LOCK_TEX := preload("res://assets/sprites/lock.png")
const COIN_SCENE := preload("res://scenes/coin.tscn")
const DROP_AFTER := 2.0 # seconds without a new coin before an unfinished payment falls out

var player: Node2D = null
var paid := 0
var hold := -PAY_DELAY
var since_last_coin := 0.0
var armed := false # E must be released once, so one long press does not chain upgrades.
var slots := Node2D.new()
## Padlock over a building whose upgrade the town center level still locks.
var lock_icon := Sprite2D.new()
## Paid and waiting for / being built by a builder.
var under_construction := false
var build_progress := 0.0
## The builder that claimed this job (one builder per job).
var worker: Node = null


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	slots.position.y = SLOTS_Y
	# Tall buildings (the domes) get their slots above the sprite instead of on top of it.
	var sprite := get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite and sprite.sprite_frames.has_animation("default"):
		var tex := sprite.sprite_frames.get_frame_texture("default", 0)
		slots.position.y = minf(SLOTS_Y, sprite.position.y - tex.get_height() / 2.0 - 8)
	slots.visible = false
	slots.scale = Vector2.ONE * SLOT_SIZE / scale
	slots.draw.connect(_draw_plate)
	add_child(slots)
	_build_slots()
	lock_icon.texture = LOCK_TEX
	lock_icon.position = slots.position
	lock_icon.scale = slots.scale
	lock_icon.visible = false
	add_child(lock_icon)
	add_to_group("workable")


## Builder jobs: true while there is work here for a builder.
func needs_work() -> bool:
	return under_construction


## A builder standing here works for `delta` seconds.
func work(delta: float) -> void:
	build_progress += delta
	if build_progress >= build_time:
		_complete()


## Dark plate behind all slots, a thin 0.5 px edge around the coins (about 1 screen px),
## and the E key cap to its right. The slots only show while the player stands here.
func _draw_plate() -> void:
	var w := cost * SLOT_SPACING - 1
	slots.draw_rect(Rect2(-w / 2.0, -3.5, w, 7), PLATE)
	var x := w / 2.0 + 2
	slots.draw_rect(Rect2(x, -3.5, 7, 7), KEY_EDGE)
	slots.draw_rect(Rect2(x, -3.5, 7, 6), KEY_FACE)
	# pixel "E": a stem and three arms, 3x5
	slots.draw_rect(Rect2(x + 2, -3, 1, 5), KEY_GLYPH)
	slots.draw_rect(Rect2(x + 3, -3, 2, 1), KEY_GLYPH)
	slots.draw_rect(Rect2(x + 3, -1, 1, 1), KEY_GLYPH)
	slots.draw_rect(Rect2(x + 3, 1, 2, 1), KEY_GLYPH)


## One empty coin slot per coin of cost. Call again after cost changes.
func _build_slots() -> void:
	for s in slots.get_children():
		s.free()
	for i in cost:
		var s := Sprite2D.new()
		s.texture = COIN_TEX
		s.modulate = EMPTY
		s.position.x = (i - (cost - 1) / 2.0) * SLOT_SPACING
		slots.add_child(s)
	slots.queue_redraw()


## True when the player may put coins in right now. A tree on top blocks upgrades.
func can_interact() -> bool:
	return next_level != null and not under_construction and not locked() and not get_overlapping_areas().any(func(a): return a.is_in_group("tree"))


## The town center is not far enough yet for this upgrade.
func locked() -> bool:
	return town_level(get_tree()) < town_level_needed


## Level of the town center: 0 while broken, then 1..4.
# ponytail: reads the level from the scene file name (town_center_lvlN); add an @export level to the
# town center scenes if those names change.
static func town_level(tree: SceneTree) -> int:
	for t in tree.get_nodes_in_group("town_center"):
		if t.is_queued_for_deletion():
			continue
		var file: String = t.scene_file_path.get_file().get_basename()
		return file.trim_prefix("town_center_lvl").to_int() if file.begins_with("town_center_lvl") else 0
	return 0


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player = body
		player.nearby.append(self)


func _on_body_exited(body: Node2D) -> void:
	if body == player:
		player.nearby.erase(self)
		player = null


func _exit_tree() -> void:
	if player:
		player.nearby.erase(self)


func _process(delta: float) -> void:
	var focused: bool = player != null and player.focus == self
	slots.visible = focused
	lock_icon.visible = player != null and next_level != null and not under_construction and locked()
	if paid > 0:
		since_last_coin += delta
		if since_last_coin >= DROP_AFTER:
			_drop_coins()
	# ponytail: hardcoded E key, move to an "interact" Input Map action if controller support is needed.
	if not Input.is_physical_key_pressed(KEY_E):
		armed = true
		hold = -PAY_DELAY
		return
	if not focused or not armed or player.coins <= 0:
		return
	hold += delta
	while hold >= 0 and paid < cost and player.coins > 0:
		hold -= SECONDS_PER_COIN
		player.add_coins(-1)
		var slot: Sprite2D = slots.get_child(paid)
		slot.modulate = Color.WHITE
		Juice.squish(slot, 0.45, 0.25)
		Juice.burst(get_parent(), slot.global_position, Juice.GOLD, 5, 50.0)
		Juice.squish_planted(get_node_or_null("AnimatedSprite2D"), 0.06, 0.25)
		paid += 1
		since_last_coin = 0.0
	if paid == cost:
		_finish()


## Paid coins fall out as real coins that can be picked up again.
func _drop_coins() -> void:
	_spawn_coins(paid, slots.global_position)
	_clear_slots()


func _clear_slots() -> void:
	for s in slots.get_children():
		s.modulate = EMPTY
	paid = 0
	since_last_coin = 0.0


func _spawn_coins(n: int, at: Vector2) -> void:
	for i in n:
		var coin: Node2D = COIN_SCENE.instantiate()
		get_parent().add_child(coin)
		coin.global_position = at + Vector2((i - (n - 1) / 2.0) * SLOT_SPACING, 0)


## All slots full. Upgrades now, or waits for a builder when build_time > 0; subclasses override this.
func _finish() -> void:
	if build_time > 0 and next_level:
		under_construction = true
		Juice.squish_planted(get_node_or_null("AnimatedSprite2D"), 0.15, 0.4)
		_clear_slots()
		return
	_complete()


## The upgrade itself: swap this building for next_level.
func _complete() -> void:
	var next: Node2D = next_level.instantiate()
	next.position = position
	next.z_index = z_index
	get_parent().add_child(next)
	# the new level pops up out of the ground
	Juice.squish_planted(next.get_node_or_null("AnimatedSprite2D"), 0.3, 0.5)
	Juice.burst(get_parent(), global_position + Vector2(0, -20), Juice.GOLD, 18, 120.0)
	Juice.burst(get_parent(), global_position, Color(0.75, 0.68, 0.55), 12, 60.0) # dust
	Juice.shake(self, 3.0, 0.3)
	queue_free()
