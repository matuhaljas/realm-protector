extends Control
## HUD crypto wallet: a small handheld device in the top-left corner. Its screen shows the
## player's coins as a pixel counter that ticks toward the real value, a spinning hologram coin
## and a capacity bar (Player.CAPACITY). Receiving flashes it cyan, spending flashes it gold and
## the device flinches. Drawn in pixels, PX screen pixels per art pixel.

const PX := 3
const SIZE := Vector2(46, 26) # art px
const SCREEN := Rect2(3, 3, 32, 20)
const TICK := 0.06 # seconds per counter step, so a big payment rolls instead of jumping
const SHOW_AFTER := 3.0 # seconds the wallet stays visible after the count changed
const FADE := 0.2 # seconds to fade in or out
const CELLS := 10
## 3x5 digits, drawn 2x (6x10 art px), one row per 3-bit number (top row first; 4 = left pixel).
const DIGITS := [
	[7, 5, 5, 5, 7], [2, 6, 2, 2, 7], [7, 1, 7, 4, 7], [7, 1, 7, 1, 7], [5, 5, 7, 1, 1],
	[7, 4, 7, 1, 7], [7, 4, 7, 5, 7], [7, 1, 1, 2, 2], [7, 5, 7, 5, 7], [7, 5, 7, 1, 7]]

const CASE := Color("#313850")
const CASE_LIT := Color("#687896")
const CASE_DARK := Color("#1f2433")
const SCREEN_BG := Color("#0b1620")
const INK := Color("#5fe3f2")
const INK_DIM := Color("#155a73")
const GOLD := Color("#ffd84a")

var target := 0
var shown := 0
var tick := 0.0
var show_time := 0.0
var flash := 0.0 # 1 right after a change, fades to 0
var flash_color := INK
var capacity := 40


func _ready() -> void:
	modulate.a = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# pinned to the top-left corner of the screen
	offset_left = 10
	offset_top = 8
	offset_right = 10 + SIZE.x * PX
	offset_bottom = 8 + SIZE.y * PX
	pivot_offset = SIZE * PX / 2.0
	var player = get_tree().get_first_node_in_group("player")
	if player:
		capacity = player.get_script().get_script_constant_map().get("CAPACITY", capacity)


func set_count(n: int) -> void:
	if n < target:
		Juice.squish(self, 0.15, 0.3) # the wallet flinches when coins are spent
		flash_color = GOLD
		flash = 1.0
	elif n > target:
		flash_color = INK
		flash = 1.0
	target = n
	show_time = SHOW_AFTER


func _process(delta: float) -> void:
	# Visible while the count moves (and SHOW_AFTER s after), or while the player touches something usable.
	show_time = maxf(show_time - delta, 0)
	var player = get_tree().get_first_node_in_group("player")
	var wanted: bool = show_time > 0 or shown != target or (player != null and player.focus != null)
	modulate.a = move_toward(modulate.a, 1.0 if wanted else 0.0, delta / FADE)
	flash = maxf(flash - delta * 3.0, 0.0)
	tick -= delta
	if shown != target and tick <= 0:
		tick = TICK
		shown += signi(target - shown)
	queue_redraw()


func _px(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x * PX, y * PX, w * PX, h * PX), c)


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	# case: slate body with the corners cut, lit from the top-left
	_px(1, 0, SIZE.x - 2, SIZE.y, CASE)
	_px(0, 1, SIZE.x, SIZE.y - 2, CASE)
	_px(1, 0, SIZE.x - 2, 1, CASE_LIT)
	_px(0, 1, 1, SIZE.y - 2, CASE_LIT)
	_px(1, SIZE.y - 1, SIZE.x - 2, 1, CASE_DARK)
	_px(SIZE.x - 1, 1, 1, SIZE.y - 2, CASE_DARK)
	# screen
	var s := SCREEN
	_px(s.position.x - 1, s.position.y - 1, s.size.x + 2, s.size.y + 2, CASE_DARK)
	_px(s.position.x, s.position.y, s.size.x, s.size.y, SCREEN_BG.lerp(flash_color, flash * 0.35))
	# hologram coin: its width follows cos, so it seems to spin
	var w := roundf(absf(cos(t * 2.5)) * 6.0) + 1.0
	var cx := s.position.x + 6
	var cy := s.position.y + 3
	_px(cx - floorf(w / 2.0), cy + 1, w, 6, GOLD.darkened(0.25))
	_px(cx - floorf(w / 2.0) + 1, cy, maxf(w - 2, 1), 8, GOLD.darkened(0.25))
	_px(cx - floorf(w / 2.0) + 1, cy, maxf(w - 2, 1), 1, GOLD)
	if w >= 5: # the face: a little cyan chip mark
		_px(cx - 1, cy + 3, 2, 2, INK)
	# counter, right-aligned
	var text := str(shown)
	var x := s.end.x - 2 - text.length() * 8 + 2
	for ch in text:
		_digit(DIGITS[int(ch)], x, s.position.y + 3, INK.lerp(flash_color, flash))
		x += 8
	# capacity cells along the bottom of the screen
	var full := ceili(float(target) / capacity * CELLS) if target > 0 else 0
	for i in CELLS:
		var on := i < full
		_px(s.position.x + 2 + i * 3, s.end.y - 4, 2, 2, (GOLD if i >= CELLS - 2 else INK) if on else INK_DIM)
	# scanlines
	for y in range(int(s.position.y), int(s.end.y), 2):
		_px(s.position.x, y, s.size.x, 1, Color(0, 0, 0, 0.18))
	# side: status LED (blinks the flash colour, else slow green) and two buttons
	var led := flash_color if flash > 0 else Color("#a6dc58", 0.5 + 0.5 * sin(t * 2.0))
	_px(SIZE.x - 7, 4, 3, 2, led)
	_px(SIZE.x - 8, 10, 5, 3, CASE_LIT)
	_px(SIZE.x - 8, 12, 5, 1, CASE_DARK)
	_px(SIZE.x - 8, 16, 5, 3, CASE_LIT)
	_px(SIZE.x - 8, 18, 5, 1, CASE_DARK)


func _digit(rows: Array, x: float, y: float, c: Color) -> void:
	for r in rows.size():
		for b in 3:
			if rows[r] & (4 >> b):
				_px(x + b * 2, y + r * 2, 2, 2, c)
