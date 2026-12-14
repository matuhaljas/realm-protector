extends Node
## Day/night cycle. One number, `darkness` (0 = day, 1 = night), drives the screen tint and
## the day->night background crossfade. The sun (by day) and moon (by night) cross the screen
## in an arc, so their position shows how much of the day or night is left.

@export var day_length := 100.0
@export var night_length := 60.0
## Seconds of dusk at the end of the day and of dawn at the end of the night.
@export var fade_time := 4.0
## Screen color at full night.
@export var night_tint := Color(0.35, 0.38, 0.6)
@export var sun_moon: Node2D
## Background sprites with a "_day" texture. Each gets a "_night" copy that fades in.
@export var backgrounds: Array[Sprite2D] = []
## Arc shape, as parts of the visible screen size, measured from the screen center.
@export var arc_width := 0.45 # 0.5 = touches the screen edges
@export var arc_low := 0.05 # y at sunrise/sunset (+ is down)
@export var arc_high := -0.35 # y at noon

## Day number banner in Roman numerals (assets/sprites/roman/<style>_<glyph>.png).
@export_enum("stone", "gold", "holo") var numeral_style := "gold"
## Seconds into the day before the banner starts to fade in.
@export var banner_delay := 5.0
## Seconds the banner is on screen, counted from when it starts to appear.
@export var banner_hold := 5.0
@export var banner_fade := 1.0
@export var banner_scale := 3

## Background haze, per layer in the same order as `backgrounds` (Sky, Mountains, Ruins).
## The layer stays solid but its colours are blended toward the sky colour: 0 = untouched, 1 = flat haze.
@export var haze: Array[float] = [0.0, 0.45, 0.3]
@export var haze_day := Color("#83a5ca") # sky colour behind the mountains
@export var haze_night := Color("#151736")

const HAZE_SHADER := """shader_type canvas_item;
uniform vec4 haze : source_color;
uniform float amount;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(mix(c.rgb, haze.rgb, amount), c.a);
}"""

var day := 1
var banner := HBoxContainer.new()
var haze_materials: Array[ShaderMaterial] = []
var time := 0.0
var is_night := false
var darkness := 0.0
var night_sprites: Array[Sprite2D] = []
var planet := Sprite2D.new()
var hum := AudioStreamPlayer.new()

@onready var tint: CanvasModulate = $CanvasModulate
@onready var sprite: AnimatedSprite2D = sun_moon.get_node("AnimatedSprite2D")


func _ready() -> void:
	add_to_group("day_night")
	var shader := Shader.new()
	shader.code = HAZE_SHADER
	for i in backgrounds.size():
		var bg := backgrounds[i]
		var night := Sprite2D.new()
		night.texture = load(bg.texture.resource_path.replace("_day", "_night"))
		night.modulate.a = 0.0
		bg.add_child(night)
		night_sprites.append(night)
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("amount", haze[i] if i < haze.size() else 0.0)
		bg.material = mat
		night.material = mat # day and night image of a layer share the same haze
		haze_materials.append(mat)
	if not backgrounds.is_empty():
		_extend_up(backgrounds[0])
		_extend_up(night_sprites[0])
		planet.texture = preload("res://assets/sprites/planet.png")
		planet.position = Vector2(-85, -50) # sky pixels, up and left of the middle
		backgrounds[0].add_child(planet) # after the night sky, so it stays on top of it

	var layer := CanvasLayer.new() # own layer: not darkened by the night tint
	layer.layer = 2
	add_child(layer)
	banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	banner.offset_top = 24
	banner.alignment = BoxContainer.ALIGNMENT_CENTER
	banner.add_theme_constant_override("separation", banner_scale)
	layer.add_child(banner)
	_build_banner()
	var loop: AudioStreamWAV = preload("res://assets/sounds/hum.wav")
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = int(loop.get_length() * loop.mix_rate)
	hum.stream = loop
	hum.volume_db = -80.0
	add_child(hum)
	hum.play()
	_update()


func _process(delta: float) -> void:
	var previous := time
	time = fmod(time + delta, day_length + night_length)
	if time < previous: # wrapped from night into a new day
		day += 1
		_build_banner()
	_update()


## Stretch the sky image's top row of pixels far upward, so screens taller than 16:9 show sky
## above the image instead of the gray clear color. A child sprite with the parent's material
## and modulate, so it is drawn exactly like the sky, day and night.
static func _extend_up(sky: Sprite2D) -> void:
	const HEIGHT := 400.0 # in the sky's own pixels
	var strip := Sprite2D.new()
	strip.texture = sky.texture
	strip.region_enabled = true
	strip.region_rect = Rect2(0, 0, sky.texture.get_width(), 1)
	strip.scale.y = HEIGHT
	strip.position.y = -sky.texture.get_height() / 2.0 - HEIGHT / 2.0
	strip.use_parent_material = true
	strip.show_behind_parent = true # the night sky (a child too) stays on top of the day strip
	sky.add_child(strip)


static func to_roman(n: int) -> String:
	var out := ""
	for pair in [[100, "C"], [90, "XC"], [50, "L"], [40, "XL"], [10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]:
		while n >= pair[0]:
			out += pair[1]
			n -= pair[0]
	return out


func _build_banner() -> void:
	for c in banner.get_children():
		c.free()
	for ch in to_roman(day):
		var tex: Texture2D = load("res://assets/sprites/roman/%s_%s.png" % [numeral_style, ch])
		var rect := TextureRect.new()
		rect.texture = tex
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.custom_minimum_size = tex.get_size() * banner_scale
		banner.add_child(rect)


func _update() -> void:
	is_night = time >= day_length
	var length := night_length if is_night else day_length
	var t := time - day_length if is_night else time
	var p := t / length
	var fade := smoothstep(length - fade_time, length, t)
	darkness = 1.0 - fade if is_night else fade

	# Banner: fades in at banner_delay, on screen for banner_hold s, then fades out.
	var shown := 0.0
	if not is_night:
		var end := banner_delay + banner_hold
		shown = minf(clampf((t - banner_delay) / banner_fade, 0, 1), clampf((end + banner_fade - t) / banner_fade, 0, 1))
	banner.modulate.a = shown

	tint.color = Color.WHITE.lerp(night_tint, darkness)
	var haze_color := haze_day.lerp(haze_night, darkness)
	for mat in haze_materials:
		mat.set_shader_parameter("haze", haze_color)
	for n in night_sprites:
		n.modulate.a = darkness
	hum.volume_db = linear_to_db(maxf(darkness * 0.5, 0.0001)) # low drone, only at night
	planet.modulate.a = lerpf(0.55, 1.0, darkness) # faint in the blue day sky
	for l in get_tree().get_nodes_in_group("night_glow"):
		l.energy = darkness * l.get_meta("strength")

	sprite.play("moon" if is_night else "sun")
	var cam := get_viewport().get_camera_2d()
	if cam:
		var view := get_viewport().get_visible_rect().size / cam.zoom
		sun_moon.global_position = cam.get_screen_center_position() + Vector2(
			lerpf(-arc_width, arc_width, p) * view.x,
			lerpf(arc_low, arc_high, sin(PI * p)) * view.y)
