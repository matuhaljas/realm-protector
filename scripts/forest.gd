extends Node2D
## Forest backdrop: wherever there are trees, forest layers are drawn behind them, over the
## sky/mountains/ruins, with ground fog. A few bushes grow in the foreground.
## Trees close together share one forest. Cut trees shrink it.

@export_enum("tall", "pines", "leafy", "dead") var style := "tall"
## Trees closer than this (px) belong to the same forest.
@export var cluster_gap := 120.0
## How far the forest reaches past the outermost trees (px).
@export var margin := 150.0
## Pixels at each end that fade out, so the forest blends into the city behind it.
@export var fade := 90.0
## Fog that thickens toward the ground, on top of the per-layer haze (0 = none).
@export var ground_fog := 0.35
## Foreground bushes per 100 px of forest.
@export var bushes_per_100px := 2.5
@export var ground_y := 10.0
@export var pixel_scale := 1.5
## After a tree is cut, its forest waits this long, then fades over `fade_out_time`.
@export var fade_delay := 5.0
@export var fade_out_time := 1.5

## Layers per style, back to front: [texture, haze toward the sky colour].
const LAYERS := {
	"tall": [["forest_tall_far", 0.35], ["forest_tall_near", 0.12]],
	"pines": [["forest_pines", 0.15]],
	"leafy": [["forest_leafy", 0.15]],
	"dead": [["forest_dead", 0.15]],
}
const BUSHES := [preload("res://assets/sprites/bush_0.png"), preload("res://assets/sprites/bush_1.png"), preload("res://assets/sprites/bush_2.png")]
const BUSH_Z := 4 # in front of trees and buildings, behind the player
const CAMP_CLEARANCE := 45.0 # no bushes this close to a vagrant camp

const SHADER := """shader_type canvas_item;
uniform vec4 haze : source_color;
uniform float amount;
uniform float ground_fog;
uniform float width;
uniform float height;
uniform float fade;
varying vec2 p;
void vertex() { p = VERTEX; }
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float low = clamp(p.y / height, 0.0, 1.0);
	c.rgb = mix(c.rgb, haze.rgb, clamp(amount + ground_fog * low * low, 0.0, 1.0));
	c.a *= clamp(min(p.x, width - p.x) / fade, 0.0, 1.0);
	COLOR = c;
}"""

var shader := Shader.new()
## One container per forest group, keyed by its x range, so unchanged forests stay as they are.
var groups := {}


func _ready() -> void:
	shader.code = SHADER
	_setup.call_deferred()


## Deferred, so trees and camps have joined their groups first.
func _setup() -> void:
	for t in get_tree().get_nodes_in_group("tree") + get_tree().get_nodes_in_group("camp"):
		t.tree_exited.connect(_on_tree_cut)
	_rebuild(false)


## Groups of tree (and vagrant camp) x positions: a new group starts after a gap wider than cluster_gap.
func clusters() -> Array:
	var anchors := get_tree().get_nodes_in_group("tree") + get_tree().get_nodes_in_group("camp")
	var xs: Array = anchors.filter(func(n): return not n.is_queued_for_deletion()).map(func(t): return t.global_position.x)
	xs.sort()
	var out := []
	for x in xs:
		if out.is_empty() or x - out[-1][1] > cluster_gap:
			out.append([x, x])
		else:
			out[-1][1] = x
	return out


func _on_tree_cut() -> void:
	if is_inside_tree():
		get_tree().create_timer(fade_delay).timeout.connect(_rebuild.bind(true))


## Make one forest per tree group. Groups that changed or vanished fade out (with `fade_in_out`),
## new ones fade in; groups that stayed the same are left alone.
func _rebuild(fade_in_out := true) -> void:
	if not is_inside_tree():
		return
	var day_night := get_parent().get_node_or_null("DayNight")
	var wanted := {}
	for c in clusters():
		wanted["%d:%d" % [c[0], c[1]]] = c

	for key in groups.keys():
		if not wanted.has(key):
			_remove_group(groups[key], day_night, fade_in_out)
			groups.erase(key)
	for key in wanted:
		if groups.has(key):
			continue
		var c = wanted[key]
		var x0: float = c[0] - margin
		var span: float = c[1] - c[0] + margin * 2
		var group := Node2D.new()
		group.set_meta("materials", [])
		add_child(group)
		for layer in LAYERS[style]:
			_add_layer(group, load("res://assets/sprites/%s.png" % layer[0]), layer[1], x0, span, day_night)
		_add_bushes(group, x0, span)
		if fade_in_out:
			group.modulate.a = 0.0
			create_tween().tween_property(group, "modulate:a", 1.0, fade_out_time)
		groups[key] = group


func _remove_group(group: Node2D, day_night: Node, fade_out: bool) -> void:
	var done := func():
		if day_night:
			for m in group.get_meta("materials"):
				day_night.haze_materials.erase(m)
		group.queue_free()
	if fade_out:
		create_tween().tween_property(group, "modulate:a", 0.0, fade_out_time).finished.connect(done)
	else:
		done.call()


func _add_layer(group: Node2D, tex: Texture2D, haze: float, x0: float, span: float, day_night: Node) -> void:
	var width := span / pixel_scale # in texture pixels
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, width, tex.get_height())
	s.scale = Vector2.ONE * pixel_scale
	s.position = Vector2(x0, ground_y - tex.get_height() * pixel_scale)
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("amount", haze)
	m.set_shader_parameter("ground_fog", ground_fog)
	m.set_shader_parameter("width", width)
	m.set_shader_parameter("height", float(tex.get_height()))
	m.set_shader_parameter("fade", fade / pixel_scale)
	m.set_shader_parameter("haze", Color.WHITE)
	s.material = m
	group.add_child(s)
	group.get_meta("materials").append(m)
	if day_night: # DayNight updates the haze colour (day -> night) on these too
		day_night.haze_materials.append(m)


## A few bushes along the ground. Seeded by the forest's position, so they don't jump around.
func _add_bushes(group: Node2D, x0: float, span: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x0)
	for i in int(span / 100.0 * bushes_per_100px):
		var b := Sprite2D.new()
		b.texture = BUSHES[rng.randi() % BUSHES.size()]
		b.centered = false
		b.scale = Vector2.ONE * pixel_scale
		b.flip_h = rng.randf() < 0.5
		var bx := x0 + rng.randf_range(fade, span - fade)
		if get_tree().get_nodes_in_group("camp").any(func(c): return absf(c.global_position.x - bx) < CAMP_CLEARANCE):
			b.free()
			continue # keep vagrant camps visible
		b.position = Vector2(bx - b.texture.get_width() * pixel_scale / 2, ground_y - 6 - b.texture.get_height() * pixel_scale)
		b.z_as_relative = false
		b.z_index = BUSH_Z
		group.add_child(b)
