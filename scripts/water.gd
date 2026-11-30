extends CanvasLayer
## River in the lower foreground: everything below the ground tiles is water that reflects the
## world above it (flipped, rippling), with rubble drifting along on the surface.
## It lives on its own CanvasLayer, drawn after the world, so it can read the finished frame;
## that also keeps it out of the night CanvasModulate, so night is applied here by hand.

## World y of the water's top edge (bottom of the ground tiles) and of the ground surface.
@export var water_top := 48.0
@export var ground_surface := 0.0
## Reflection height compared to the real thing (1 = same height).
@export var squash := 0.8
@export var shallow := Color("#2c4a52")
@export var deep := Color("#122229")
@export var rubble_count := 6

const RUBBLE := [preload("res://assets/sprites/rubble_0.png"), preload("res://assets/sprites/rubble_1.png"),
	preload("res://assets/sprites/rubble_2.png"), preload("res://assets/sprites/rubble_3.png"),
	preload("res://assets/sprites/rubble_4.png")]

const SHADER := """shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float water_top;       // screen uv y of the water's top edge
uniform float mirror;          // screen uv y of the ground surface (reflection line)
uniform float squash;
uniform vec2 px;               // size of one screen pixel in uv
uniform vec4 shallow : source_color;
uniform vec4 deep : source_color;
uniform vec4 night : source_color;  // night tint, for the water's own colour
void fragment() {
	float d = SCREEN_UV.y - water_top;
	float depth = clamp(d / max(1.0 - water_top, 0.001), 0.0, 1.0);
	float row = floor(SCREEN_UV.y / px.y);
	float wave = sin(row * 0.9 + TIME * 2.2) + 0.6 * sin(row * 0.37 - TIME * 1.4);
	vec2 uv = vec2(SCREEN_UV.x + wave * px.x * (1.0 + depth * 2.5), mirror - d * squash);
	uv = (floor(uv / px) + 0.5) * px;
	vec3 refl = texture(screen_tex, uv).rgb;
	vec3 water = mix(shallow.rgb, deep.rgb, depth) * night.rgb;
	vec3 col = mix(refl * 0.75, water, 0.4 + depth * 0.45);
	// glints: short light streaks drifting with the current
	float cell = floor((SCREEN_UV.x / px.x + TIME * 6.0) / 9.0);
	float g = step(0.992, fract(sin(row * 12.9898 + cell * 78.233) * 43758.5453));
	col += g * 0.22 * night.rgb;
	// waterline right under the dirt
	if (d < px.y * 2.0) col = mix(col, vec3(0.55, 0.68, 0.72) * night.rgb, 0.55);
	COLOR = vec4(col, 1.0);
}"""

var rect := ColorRect.new()
var mat := ShaderMaterial.new()
var pieces := [] # {sprite, x (world), lane 0..1, speed, phase}


func _ready() -> void:
	layer = 1
	mat.shader = Shader.new()
	mat.shader.code = SHADER
	rect.material = mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	for i in rubble_count:
		var s := Sprite2D.new()
		add_child(s)
		# the view isn't known yet: x far to the left makes the first frame spread them over it
		pieces.append({"sprite": s, "x": -1e9, "lane": 0.0, "speed": 0.0, "phase": 0.0})


## Give a piece a new look, lane and speed, at world x `x`.
func _respawn(p: Dictionary, x: float) -> void:
	p.sprite.texture = RUBBLE[randi() % RUBBLE.size()]
	p.sprite.flip_h = randf() < 0.5
	p.x = x
	p.lane = randf()               # 0 = near the bank, 1 = further down the screen
	p.speed = randf_range(8.0, 20.0)
	p.phase = randf() * TAU


func _process(delta: float) -> void:
	var vp := get_viewport()
	var size := vp.get_visible_rect().size
	if size.x < 2.0:
		return # the window has no size yet on the first frame
	var xf := vp.get_canvas_transform()
	var top: float = (xf * Vector2(0, water_top)).y
	var cam := vp.get_camera_2d()
	var zoom: float = cam.zoom.y if cam else 1.0
	rect.position = Vector2(0, top)
	rect.size = Vector2(size.x, maxf(size.y - top, 0))
	mat.set_shader_parameter("water_top", top / size.y)
	mat.set_shader_parameter("mirror", (xf * Vector2(0, ground_surface)).y / size.y)
	mat.set_shader_parameter("squash", squash)
	mat.set_shader_parameter("px", Vector2.ONE / size)
	mat.set_shader_parameter("shallow", shallow)
	mat.set_shader_parameter("deep", deep)
	var night := _night_tint()
	mat.set_shader_parameter("night", night)

	var t := Time.get_ticks_msec() / 1000.0
	var right: float = (xf.affine_inverse() * Vector2(size.x, 0)).x
	var left: float = (xf.affine_inverse() * Vector2(0, 0)).x
	for p in pieces:
		p.x += p.speed * delta
		if p.x < -1e8:
			_respawn(p, randf_range(left, right)) # first frame: spread over the view
		elif p.x > right + 20:
			_respawn(p, left - randf_range(20, 220)) # gone right: drifts in again from somewhere off the left
		elif p.x < left - 240:
			_respawn(p, right + randf_range(20, 220)) # player walked right past it: waits off the right
		var world_y: float = water_top + 4 + p.lane * 40 + sin(t * 1.6 + p.phase) * 1.2
		var s: Sprite2D = p.sprite
		s.position = (xf * Vector2(p.x, world_y)).round()
		s.scale = Vector2.ONE * zoom * (1.5 - 0.4 * p.lane)   # further pieces look smaller
		s.modulate = night * Color(1, 1, 1).lerp(deep, 0.25 + 0.35 * p.lane)
		s.modulate.a = 1.0


## The night tint the world gets from DayNight's CanvasModulate (this layer is outside it).
func _night_tint() -> Color:
	var tint := get_tree().current_scene.get_node_or_null("DayNight/CanvasModulate") if get_tree().current_scene else null
	if tint == null:
		for n in get_tree().root.find_children("CanvasModulate", "CanvasModulate", true, false):
			return n.color
		return Color.WHITE
	return tint.color
