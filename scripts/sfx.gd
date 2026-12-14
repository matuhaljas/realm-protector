class_name Sfx
## One-shot sound effects from assets/sounds/ (made by tools/audio/sfx.py).

const SOUNDS := {
	"blip": preload("res://assets/sounds/blip.wav"),
	"zap": preload("res://assets/sounds/zap.wav"),
	"boom": preload("res://assets/sounds/boom.wav"),
	"glitch": preload("res://assets/sounds/glitch.wav"),
	"shield": preload("res://assets/sounds/shield.wav"),
}
const MIN_GAP := 0.05 # seconds; the same sound again sooner is skipped, so a big fight stays listenable

static var _last := {}


## Play `name` at world position `at`, a little detuned so repeats don't sound identical.
static func play(from: Node, name: String, at: Vector2, volume_db := 0.0, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last.get(name, -1.0) < MIN_GAP:
		return
	_last[name] = now
	var p := AudioStreamPlayer2D.new()
	p.stream = SOUNDS[name]
	p.volume_db = volume_db
	p.pitch_scale = pitch * randf_range(0.92, 1.08)
	p.max_distance = 700.0
	from.get_tree().current_scene.add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()
