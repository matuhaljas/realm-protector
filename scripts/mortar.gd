extends Node2D
## Mortar on the town hall roof (town center level 1 and up). The player docks with F while
## standing at the town hall: then ← → (or A / D) tilt the barrel, Space fires, F leaves.
## It fires slowly and every shell blows up a wide area (mortar_shell.gd). The camera leans
## toward where the shell will land. Works next to the guards, walls and turrets, not instead.

const RELOAD := 4.0 # seconds between shots
## Range follows the wall rings: at town center level N the longest shot (45 degree tilt) lands
## PAST_WALL px beyond the N-th wall from the town hall, on both sides. With this map that is
## about 410 / 680 / 1055 / 1205 px (the right side has only 3 walls, so
## level 3 must reach x 980 there and level 4 goes EXTRA_RING beyond it).
const PAST_WALL := 75.0
const EXTRA_RING := 150.0
const AIM_SPEED := 1.1 # radians per second
const AIM_LIMIT := 1.35 # radians either side of straight up
const DOCK_RANGE := 55.0 # player this close to the town center x can dock
const ART_SCALE := 1.5
const BARREL_LEN := 13.0 # art px, from the pivot to the muzzle
const PIVOT := Vector2(0, -7) # art px above the mount point
const CAMERA_LEAN := 0.5 # share of the distance to the landing point the camera moves: both stay in view
const CAMERA_MAX := 420.0
const SHELL := preload("res://scripts/mortar_shell.gd")

var aim := -0.6 # radians from straight up; negative = left
var reload := 0.0
var docked := false
var kick := 0.0 # barrel recoil, art px
var level := 0 # town center level it was last upgraded with
var hint := Label.new()
var hud := CanvasLayer.new()
## The aim arc draws on its own layer that follows the camera, so the night tint does not hide it.
var aim_layer := CanvasLayer.new()
var aim_view := Node2D.new()


func _ready() -> void:
	z_index = 3
	hint.text = "← →  aim     Space  fire     F  leave"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color("#c8fbff"))
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 4)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_top = -40
	hint.visible = false
	hud.add_child(hint)
	add_child(hud)
	aim_layer.follow_viewport_enabled = true
	aim_view.draw.connect(_draw_aim)
	aim_layer.add_child(aim_view)
	add_child(aim_layer)


## The town center it sits on, or null while the town center is still broken.
func _town() -> Node2D:
	if Building.town_level(get_tree()) < 1:
		return null
	for t in get_tree().get_nodes_in_group("town_center"):
		if not t.is_queued_for_deletion():
			return t
	return null


func _player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func _can_dock() -> bool:
	var p := _player()
	return visible and p != null and absf(p.global_position.x - global_position.x) < DOCK_RANGE


func _process(delta: float) -> void:
	var town := _town()
	visible = town != null
	var now := Building.town_level(get_tree())
	if town != null and now != level:
		if level > 0: # upgraded along with the town hall
			Juice.squish(self, 0.3, 0.5)
			Juice.burst(get_parent(), global_position + Vector2(0, -12), Color("#5fe3f2"), 12, 90.0)
		level = now
	if town == null:
		_set_docked(false)
		return
	# sit on the roof: the top of the town center sprite
	var s := town.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var h: float = s.sprite_frames.get_frame_texture(s.animation, 0).get_height()
	global_position = town.global_position + Vector2(0, (s.position.y - h / 2.0 + 2) * town.scale.y)

	reload = maxf(reload - delta, 0.0)
	kick = move_toward(kick, 0.0, delta * 12.0)
	if docked:
		if not _can_dock():
			_set_docked(false)
		else:
			var turn := Input.get_axis("ui_left", "ui_right") + float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
			aim = clampf(aim + clampf(turn, -1, 1) * AIM_SPEED * delta, -AIM_LIMIT, AIM_LIMIT)
	_lean_camera(delta)
	queue_redraw()
	aim_view.queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not visible:
		return
	if key.physical_keycode == KEY_F and (docked or _can_dock()):
		_set_docked(not docked)
		get_viewport().set_input_as_handled()
	elif key.physical_keycode == KEY_SPACE and docked:
		_fire()
		get_viewport().set_input_as_handled()


func _set_docked(on: bool) -> void:
	if docked == on:
		return
	docked = on
	hint.visible = on
	var p := _player()
	if p:
		p.docked = on
	if on:
		aim = -absf(aim) if p and p.get_node("AnimatedSprite2D").flip_h else absf(aim)
		Juice.squish(self, 0.15, 0.3)


## Muzzle speed whose longest shot (45 degrees, fired from up on the roof) lands just past the
## level-th wall ring. Found by bisection on the landing distance.
func _speed() -> float:
	var want := _reach(maxi(level, 1))
	var h := SHELL.GROUND_Y - global_position.y # launch height above the ground
	var lo := 50.0
	var hi := 2000.0
	for i in 30:
		var v := (lo + hi) / 2.0
		var c := v / sqrt(2.0) # horizontal and vertical speed at 45 degrees
		var t := (c + sqrt(c * c + 2.0 * SHELL.GRAVITY * h)) / SHELL.GRAVITY
		if c * t < want:
			lo = v
		else:
			hi = v
	return hi


## Distance from the town hall to just past its n-th wall, the farther of the two sides. Counts
## every wall spot (dirt mounds too), so the range does not change when walls break or upgrade.
func _reach(n: int) -> float:
	var sides := {-1: [], 1: []}
	for c in get_parent().get_children():
		var file: String = c.scene_file_path.get_file().get_basename() if c is Node2D else ""
		if file == "wall" or file.begins_with("wall_"):
			var dx: float = c.global_position.x - global_position.x
			sides[1 if dx > 0 else -1].append(absf(dx))
	var reach := 300.0 # no walls at all: a modest default
	for d in sides.values():
		if d.is_empty():
			continue
		d.sort()
		# a side with fewer than n walls: past its last wall, plus EXTRA_RING per missing ring
		reach = maxf(reach, d[mini(n, d.size()) - 1] + PAST_WALL + maxi(n - d.size(), 0) * EXTRA_RING)
	return reach


func _muzzle() -> Vector2:
	return global_position + (PIVOT + Vector2.UP.rotated(aim) * BARREL_LEN) * ART_SCALE


func _fire() -> void:
	if reload > 0:
		return
	reload = RELOAD
	kick = 4.0
	var shell := SHELL.new()
	shell.velocity = Vector2.UP.rotated(aim) * _speed()
	get_parent().add_child(shell)
	shell.global_position = _muzzle()
	Juice.burst(get_parent(), _muzzle(), Color("#ffb347"), 10, 110.0)
	Juice.burst(get_parent(), _muzzle(), Color(0.8, 0.8, 0.85, 0.8), 6, 40.0) # smoke
	Juice.squish(self, 0.2, 0.35)
	Juice.shake(self, 2.5, 0.2)
	Sfx.play(self, "boom", _muzzle(), -10.0, 1.6) # launch thump


## Where a shell fired now would come down: points along its arc, in global coordinates.
func _arc() -> PackedVector2Array:
	var pts := PackedVector2Array()
	var pos := _muzzle()
	var v := Vector2.UP.rotated(aim) * _speed()
	for i in 200:
		pts.append(pos)
		v.y += SHELL.GRAVITY * 0.03
		pos += v * 0.03
		if pos.y >= SHELL.GROUND_Y:
			pts.append(pos)
			break
	return pts


func _lean_camera(delta: float) -> void:
	var p := _player()
	var cam := p.get_node_or_null("Camera2D") as Camera2D if p else null
	if cam == null:
		return
	var want := 0.0
	if docked:
		want = clampf((_arc()[-1].x - p.global_position.x) * CAMERA_LEAN, -CAMERA_MAX, CAMERA_MAX)
	cam.position.x = lerpf(cam.position.x, want / p.scale.x, 3.0 * delta)


## Dotted arc and the blast area where it lands, in global px (aim_layer follows the camera).
func _draw_aim() -> void:
	if not docked or not visible:
		return
	var arc := _arc()
	for i in range(0, arc.size() - 1, 2):
		aim_view.draw_rect(Rect2(arc[i] - Vector2(1.5, 1.5), Vector2(3, 3)), Color("#5fe3f2", 0.9 if reload <= 0 else 0.35))
	var land := arc[-1]
	aim_view.draw_arc(land, SHELL.BLAST_RADIUS, PI, TAU, 24, Color("#ff3b3b", 0.7), 1.5)
	aim_view.draw_rect(Rect2(land - Vector2(1, 6), Vector2(2, 6)), Color("#ff3b3b"))


func _draw() -> void:
	# barrel: slate tube with a cyan ring at the muzzle, pushed back by recoil
	draw_set_transform(PIVOT * ART_SCALE, aim, Vector2.ONE * ART_SCALE)
	var back := kick
	draw_rect(Rect2(-2.5, -BARREL_LEN + back, 5, BARREL_LEN), Color("#47526d"))
	draw_rect(Rect2(-2.5, -BARREL_LEN + back, 1, BARREL_LEN), Color("#687896"))
	draw_rect(Rect2(1.5, -BARREL_LEN + back, 1, BARREL_LEN), Color("#313850"))
	draw_rect(Rect2(-3, -BARREL_LEN + back, 6, 2), Color("#22a6c4"))
	draw_rect(Rect2(-3, -BARREL_LEN + back, 6, 1), Color("#5fe3f2"))
	for i in level - 1: # one cyan band per upgrade
		draw_rect(Rect2(-3, -BARREL_LEN + back + 4 + i * 3, 6, 1), Color("#22a6c4"))
	draw_rect(Rect2(-3, -4 + back, 6, 2), Color("#313850"))
	# mount: a squat turret with a hazard band
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * ART_SCALE)
	draw_circle(PIVOT, 4.5, Color("#47526d"))
	draw_circle(PIVOT + Vector2(-1, -1), 2.5, Color("#687896"))
	draw_rect(Rect2(-8, -4, 16, 4), Color("#313850"))
	draw_rect(Rect2(-8, -4, 16, 1), Color("#687896"))
	for i in range(-8, 8, 4):
		draw_rect(Rect2(i, -2, 2, 2), Color("#ffd84a"))
	# reload lamp: red while loading, cyan when ready
	draw_rect(Rect2(6, -7, 2, 2), Color("#5fe3f2") if reload <= 0 else Color("#ff3b3b"))
	if reload > 0: # reload bar under the mount
		draw_rect(Rect2(-8, 1, 16, 2), Color("#16131f"))
		draw_rect(Rect2(-8, 1, 16 * (1.0 - reload / RELOAD), 2), Color("#e8c547"))
	if not docked and _can_dock(): # F key cap: "dock here"
		var k := Vector2(-3.5, -26)
		draw_rect(Rect2(k, Vector2(7, 7)), Color("#8a8678"))
		draw_rect(Rect2(k, Vector2(7, 6)), Color("#d8d4c8"))
		var g := Color("#16131f")
		draw_rect(Rect2(k + Vector2(2, 0.5), Vector2(1, 5)), g)
		draw_rect(Rect2(k + Vector2(3, 0.5), Vector2(2, 1)), g)
		draw_rect(Rect2(k + Vector2(3, 2.5), Vector2(1, 1)), g)
