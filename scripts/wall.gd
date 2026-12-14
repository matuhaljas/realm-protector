extends Building
## A wall that stops enemies, loses HP when hit, breaks at 0 HP and can be rebuilt for `level` coins.

@export var max_hp := 10
@export var level := 1

const BLOCK_LAYER := 4 # physics layer 3 "wall_block"
const BAR_COLUMNS := 10
const REPAIR_EVERY := 1.0 # seconds per builder hammer hit
const REPAIR_HP := 3 # HP restored per hit
const BAR_FRAME := Color("#16131f")
const BAR_FULL := Color("#d94a3a")
const BAR_EMPTY := Color("#3a3a44")

var hp := 0
var broken := false
## The player paid the rebuild of a broken wall; a builder still has to hammer it up.
var rebuild_paid := false
var repair_timer := 0.0
var upgrade_cost := 0
var blocker := StaticBody2D.new()
var bar := Node2D.new()
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var sprite_y := sprite.position.y


func _ready() -> void:
	super()
	add_to_group("wall")
	hp = max_hp
	upgrade_cost = cost

	# The enemy collides with this body, the size of the wall sprite, not with the player's interaction area.
	var tex := sprite.sprite_frames.get_frame_texture("default", 0)
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = tex.get_size()
	shape.position = sprite.position
	blocker.collision_layer = BLOCK_LAYER
	blocker.collision_mask = 0
	blocker.add_child(shape)
	add_child(blocker)
	Juice.glow(self, Color("#5fe3f2"), 36.0, Vector2(0, sprite.position.y - tex.get_height() / 2.0), 0.6)

	var rows := ceili(max_hp / float(BAR_COLUMNS))
	bar.position = Vector2(-15, sprite.position.y - tex.get_height() / 2.0 - 2 - (rows * 3 + 1))
	bar.visible = false
	bar.draw.connect(_draw_bar)
	add_child(bar)
	slots.position.y = minf(SLOTS_Y, bar.position.y - 9) # clear of the HP bar


## Pixel bar: rows of 10 segments, 2x2 px each with a 1 px gap, inside a dark frame.
func _draw_bar() -> void:
	var rows := ceili(max_hp / float(BAR_COLUMNS))
	bar.draw_rect(Rect2(0, 0, BAR_COLUMNS * 3 + 1, rows * 3 + 1), BAR_FRAME)
	for i in max_hp:
		var at := Vector2(1 + (i % BAR_COLUMNS) * 3, 1 + (i / BAR_COLUMNS) * 3)
		bar.draw_rect(Rect2(at, Vector2(2, 2)), BAR_FULL if i < hp else BAR_EMPTY)


## A broken wall can always be rebuilt; only the upgrade waits for the town center.
func locked() -> bool:
	return not broken and super()


func can_interact() -> bool:
	if broken:
		return not rebuild_paid # pay the rebuild once; then it waits for a builder
	return super()


func take_damage(n: int) -> void:
	if broken:
		return
	hp = maxi(hp - n, 0)
	# force field takes the hit: flash bright, throw cyan sparks
	sprite.modulate = Color(1.8, 2.2, 2.4)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.2)
	Juice.burst(get_parent(), global_position + Vector2(0, sprite.position.y), Color("#5fe3f2"), 4, 60.0)
	Sfx.play(self, "shield", global_position, -10.0, 0.7)
	bar.visible = hp < max_hp and hp > 0
	bar.queue_redraw()
	if hp == 0:
		_break()


func _break() -> void:
	broken = true
	sprite.play("broken")
	# Keep the bottom of the rubble where the bottom of the wall was.
	var full_h := sprite.sprite_frames.get_frame_texture("default", 0).get_height()
	var broken_h := sprite.sprite_frames.get_frame_texture("broken", 0).get_height()
	sprite.position.y = sprite_y + (full_h - broken_h) / 2.0
	blocker.collision_layer = 0
	_drop_coins()
	cost = level
	_build_slots()


func _finish() -> void:
	if not broken:
		super()
		return
	# rebuild paid: now a builder has to hammer it back up (see work)
	rebuild_paid = true
	Juice.squish_planted(sprite, 0.15, 0.4)
	_clear_slots()


func site_active() -> bool:
	return super() or (broken and rebuild_paid)


func site_progress() -> float:
	return super() if under_construction else float(hp) / max_hp


## Builder jobs: building an upgrade, or (by day only) repairing a damaged or paid-for broken wall.
func needs_work() -> bool:
	if under_construction:
		return true
	if not _is_day():
		return false
	return (broken and rebuild_paid) or (not broken and hp < max_hp)


func work(delta: float) -> void:
	if under_construction:
		super(delta)
		return
	repair_timer += delta
	while repair_timer >= REPAIR_EVERY:
		repair_timer -= REPAIR_EVERY
		hp = mini(hp + REPAIR_HP, max_hp)
		bar.visible = hp < max_hp
		bar.queue_redraw()
	if hp >= max_hp:
		repair_timer = 0.0
		bar.visible = false
		if broken:
			_restore()


## Back from rubble to a standing wall.
func _restore() -> void:
	broken = false
	rebuild_paid = false
	hp = max_hp
	bar.visible = false
	sprite.play("default")
	sprite.position.y = sprite_y
	blocker.collision_layer = BLOCK_LAYER
	_clear_slots()
	cost = upgrade_cost
	_build_slots()


func _process(delta: float) -> void:
	super(delta)
	# a weak force field flickers like bad signal
	if not broken and hp <= max_hp * 0.4 and randf() < 0.12:
		sprite.modulate.a = randf_range(0.35, 0.85)
	elif sprite.modulate.a < 1.0 and randf() < 0.5:
		sprite.modulate.a = 1.0


func _is_day() -> bool:
	var dn := get_tree().get_first_node_in_group("day_night")
	return dn == null or not dn.is_night
