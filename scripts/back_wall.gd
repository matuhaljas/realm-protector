extends Node2D
## A long town wall in the background, behind the buildings. On each side it runs from the town
## center out to the outermost standing wall, in the style of that wall's level, and rises out of
## the ground when it appears or changes. Drawn in pixels; the node's scale makes them world size.

const CHECK_EVERY := 0.5
const RISE_TIME := 0.8
const GROUND_Y := 8.0 # world y where the wall stands (bottom of the front walls)

## Per tier (wall_wood = 0, wall_lvl_N = N): height in px and colours [dark, main, light, accent].
const STYLES := [
	{"h": 18, "c": ["#2a1c16", "#4a3022", "#6b4630", "#3a261b"]}, # wooden palisade
	{"h": 22, "c": ["#1f2430", "#363e52", "#4f5a72", "#8a95ab"]}, # metal panels
	{"h": 24, "c": ["#1f2430", "#363e52", "#4f5a72", "#5fd6e8"]}, # metal base + light field
	{"h": 28, "c": ["#232330", "#3b3c4e", "#565870", "#6e7088"]}, # stone blocks
	{"h": 32, "c": ["#202230", "#383b50", "#535872", "#5fd6e8"]}, # fortress
]

var check_timer := 0.0
## side (-1 left, 1 right) -> {"x": local x of the outer end, "tier": int, "rise": 0..1}
var sides := {}


func _ready() -> void:
	z_index = -1
	scale = Vector2.ONE * 1.5
	position.y = GROUND_Y


func _process(delta: float) -> void:
	check_timer -= delta
	if check_timer <= 0:
		check_timer = CHECK_EVERY
		_update_sides()
	var rising := false
	for s in sides.values():
		if s.rise < 1.0:
			s.rise = minf(s.rise + delta / RISE_TIME, 1.0)
			rising = true
	if rising:
		queue_redraw()


## Find the outermost standing wall on each side and its tier; redraw if anything changed.
func _update_sides() -> void:
	var town := get_tree().get_first_node_in_group("town_center") as Node2D
	var town_x := town.global_position.x if town else 0.0
	var found := {}
	for w in get_tree().get_nodes_in_group("wall"):
		var tier := _tier(w)
		if tier < 0 or w.broken or w.is_queued_for_deletion():
			continue
		var side := 1 if w.global_position.x > town_x else -1
		if not found.has(side) or absf(w.global_position.x - town_x) > absf(found[side].wx - town_x):
			found[side] = {"wx": w.global_position.x, "tier": tier}
	var changed := false
	for side in [-1, 1]:
		var old = sides.get(side)
		if not found.has(side):
			changed = changed or old != null
			sides.erase(side)
			continue
		var x: float = to_local(Vector2(found[side].wx, 0)).x
		var tier: int = found[side].tier
		if old == null or old.tier != tier or absf(old.x - x) > 1.0:
			# a new or upgraded wall rises again; a moved end just redraws
			var rise: float = 0.0 if old == null or old.tier != tier else old.rise
			sides[side] = {"x": x, "tier": tier, "rise": rise, "town": to_local(Vector2(town_x, 0)).x}
			changed = true
	if changed:
		queue_redraw()


## wall_wood.tscn = 0, wall_lvl_N.tscn = N; the dirt mound (wall.tscn) has no back wall.
static func _tier(w: Node) -> int:
	var file: String = w.scene_file_path.get_file().get_basename()
	if file == "wall_wood":
		return 0
	if file.begins_with("wall_lvl_"):
		return clampi(file.trim_prefix("wall_lvl_").to_int(), 1, STYLES.size() - 1)
	return -1


func _draw() -> void:
	for s in sides.values():
		var x0 := floorf(minf(s.town, s.x))
		var x1 := ceilf(maxf(s.town, s.x))
		var style: Dictionary = STYLES[s.tier]
		var h := roundf(style.h * _ease(s.rise))
		if h >= 1:
			_draw_segment(x0, x1, h, s.tier, style.c.map(func(c): return Color(c)))


func _ease(t: float) -> float:
	return 1.0 - pow(1.0 - t, 3.0)


## One wall run from x0 to x1 (local px), h px tall, bottom at y = 0.
func _draw_segment(x0: float, x1: float, h: float, tier: int, c: Array) -> void:
	var dark: Color = c[0]
	var main: Color = c[1]
	var light: Color = c[2]
	var accent: Color = c[3]
	var w := x1 - x0
	match tier:
		0: # palisade: 4 px logs with pointed tops and a crossbeam
			for x in range(int(x0), int(x1), 4):
				var top := -h + (1.0 if (x / 4) % 2 else 0.0)
				draw_rect(Rect2(x, top + 2, 4, -top - 2), main)
				draw_rect(Rect2(x + 1, top, 2, 2), main)
				draw_rect(Rect2(x, top + 2, 1, -top - 2), light)
				draw_rect(Rect2(x + 3, top + 2, 1, -top - 2), dark)
			draw_rect(Rect2(x0, -h * 0.6, w, 2), accent)
		1, 2: # metal panels with rivets and a top rail
			var body := h if tier == 1 else h * 0.45
			draw_rect(Rect2(x0, -body, w, body), main)
			for x in range(int(x0), int(x1), 10):
				draw_rect(Rect2(x, -body, 1, body), dark)
				draw_rect(Rect2(x + 3, -body + 3, 1, 1), accent if tier == 1 else light)
			draw_rect(Rect2(x0, -body, w, 2), light)
			if tier == 2: # light field above the base, between posts
				draw_rect(Rect2(x0, -h, w, h - body), Color(accent, 0.25))
				draw_rect(Rect2(x0, -h, w, 1), Color(accent, 0.7))
				for x in range(int(x0), int(x1), 20):
					draw_rect(Rect2(x, -h - 1, 2, h + 1 - body), dark)
		_: # stone or fortress: brick rows and battlements
			var wall_top := -h + 4
			draw_rect(Rect2(x0, wall_top, w, -wall_top), main)
			var row := 0
			for y in range(int(wall_top) + 4, 0, 4):
				draw_rect(Rect2(x0, y, w, 1), dark)
				var shift := 4 if row % 2 else 0
				for x in range(int(x0) + shift, int(x1), 8):
					draw_rect(Rect2(x, y - 3, 1, 3), dark)
				row += 1
			for x in range(int(x0), int(x1) - 3, 8):
				draw_rect(Rect2(x, -h, 5, 4), main)
				draw_rect(Rect2(x, -h, 5, 1), light)
			draw_rect(Rect2(x0, wall_top, w, 1), light)
			if tier >= 4: # a glowing strip along the fortress
				draw_rect(Rect2(x0, wall_top + 6, w, 1), Color(accent, 0.8))
	draw_rect(Rect2(x0, -2, w, 2), Color(0, 0, 0, 0.35)) # contact shadow on the ground
