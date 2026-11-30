extends Node
## Night waves. Each night: N(day) enemies, sent in a few waves through the rift portals at both
## ends of the world.
##
## Difficulty curve:  N(day) = round((base + day^exponent) * surge(day))
##   day^1.25 grows a bit faster than linear but far slower than exponential, so the town can
##   keep up by upgrading. surge(day) gives the nights a rhythm: every `surge_every`-th night is
##   a rift surge (x surge_mult), the night after is a breather (x breather_mult).
##   Nights 1-10: 3, 4, 6, 8, 14, 9, 13, 15, 18, 30   (15: 47, 20: 66)

@export var base := 2.0
@export var exponent := 1.25
@export var surge_every := 5
@export var surge_mult := 1.5
@export var breather_mult := 0.75
## When each wave comes (fraction of the night) and its share of the night's enemies.
@export var wave_times: Array[float] = [0.05, 0.35, 0.65]
@export var wave_shares: Array[float] = [0.25, 0.35, 0.40]
## Each wave is split between the two portals at 50% +/- this.
@export var side_spread := 0.1
## Never more than this many enemies alive at once; portals hold the rest back.
@export var max_alive := 40

var was_night := false
var night_total := 0
var sent: Array[bool] = []


func _ready() -> void:
	add_to_group("waves")


func enemies_for_night(day: int) -> int:
	var mult := 1.0
	if surge_every > 0 and day % surge_every == 0:
		mult = surge_mult
	elif surge_every > 0 and day > surge_every and day % surge_every == 1:
		mult = breather_mult
	return roundi((base + pow(day, exponent)) * mult)


func _process(_delta: float) -> void:
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn == null:
		return
	if dn.is_night and not was_night:
		night_total = enemies_for_night(dn.day)
		sent.clear()
		sent.resize(wave_times.size())
		sent.fill(false)
	was_night = dn.is_night
	if not dn.is_night:
		return
	var progress: float = (dn.time - dn.day_length) / dn.night_length
	for i in wave_times.size():
		if not sent[i] and progress >= wave_times[i]:
			sent[i] = true
			_send(_wave_size(i))


## Enemies in wave i. Uses running totals, so the waves always add up to the night's total.
func _wave_size(i: int) -> int:
	var before := 0.0
	for k in i:
		before += wave_shares[k]
	return roundi(night_total * (before + wave_shares[i])) - roundi(night_total * before)


func _send(count: int) -> void:
	var portals := get_tree().get_nodes_in_group("portal")
	if portals.is_empty() or count <= 0:
		return
	portals.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	var left: Node = portals[0]
	var right: Node = portals[-1]
	if left == right:
		left.release(count)
		return
	var to_left := roundi(count * randf_range(0.5 - side_spread, 0.5 + side_spread))
	left.release(to_left)
	right.release(count - to_left)
