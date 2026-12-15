extends Node2D
# Pixel HUD in the 640x360 space: dark riveted steel plates, amber type, readable gauges.

const INK := Color("#120c1c")
const PLATE := Color(0.075, 0.06, 0.1, 0.88)
const PLATE_HI := Color("#3a2c48")
const EDGE := Color("#6b5a52")
const AMBER := Color("#ffbf4a")
const CREAM := Color("#f6e9cc")
const GREEN := Color("#76d36a")
const GREEN_HI := Color("#c7f58a")
const RED := Color("#e5483c")
const RED_HI := Color("#ff9a62")

var player_pos := Vector2.ZERO
var enemy_pos := Vector2.ZERO
var angle_deg := 38.0
var power := 0.72
var big: FontFile
var small: FontFile

func _ready() -> void:
	big = load("res://assets/fonts/kenpixel_square.ttf")
	small = load("res://assets/fonts/kenpixel_mini_square.ttf")
	for f in [big, small]:
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		f.hinting = TextServer.HINTING_NONE
	queue_redraw()

func txt(p: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, f: FontFile = null) -> void:
	var ft := f if f else small
	draw_string(ft, p + Vector2(0, 1), s, align, w, size, INK)
	draw_string(ft, p + Vector2(1, 0), s, align, w, size, INK)
	draw_string(ft, p + Vector2(1, 1), s, align, w, size, INK)
	draw_string(ft, p, s, align, w, size, col)

func plate(r: Rect2, accent := AMBER) -> void:
	draw_rect(r.grow(1), INK)
	draw_rect(r, PLATE)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), EDGE)
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), Color("#07040c"))
	draw_rect(Rect2(r.position + Vector2(0, 1), Vector2(r.size.x, 1)), PLATE_HI)
	draw_rect(Rect2(r.position + Vector2(0, 2), Vector2(2, r.size.y - 4)), accent)
	for c in [Vector2(r.position.x + r.size.x - 4, r.position.y + 3), Vector2(r.position.x + r.size.x - 4, r.position.y + r.size.y - 5)]:
		draw_rect(Rect2(c, Vector2(1, 1)), EDGE.lightened(0.3))
		draw_rect(Rect2(c + Vector2(1, 1), Vector2(1, 1)), INK)

func hp_bar(r: Rect2, frac: float, mid: Color, hi: Color) -> void:
	draw_rect(r.grow(1), INK)
	draw_rect(r, Color("#2a2030"))
	var w := floorf(r.size.x * frac)
	draw_rect(Rect2(r.position, Vector2(w, r.size.y)), mid)
	draw_rect(Rect2(r.position, Vector2(w, 2)), hi)
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(w, 1)), mid.darkened(0.35))
	for x in range(int(r.position.x) + 10, int(r.end.x), 10):
		draw_rect(Rect2(x, r.position.y, 1, r.size.y), INK)

func combatant(x: float, name_: String, hp: int, frac: float, mid: Color, hi: Color, accent: Color, right := false) -> void:
	var r := Rect2(x, 8, 142, 30)
	plate(r, accent)
	txt(Vector2(x + 8, 21), name_, 16, CREAM, HORIZONTAL_ALIGNMENT_LEFT, -1.0, big)
	txt(Vector2(x + 134, 19), "%d" % hp, 8, accent, HORIZONTAL_ALIGNMENT_RIGHT, 0.0)
	hp_bar(Rect2(x + 8, 26, 118, 6), frac, mid, hi)

func _draw() -> void:
	# turn banner
	var b := Rect2(250, 8, 140, 24)
	plate(b)
	draw_rect(Rect2(b.position.x + 4, b.position.y + 4, 3, b.size.y - 8), AMBER)
	draw_rect(Rect2(b.end.x - 7, b.position.y + 4, 3, b.size.y - 8), AMBER)
	txt(Vector2(b.position.x, b.position.y + 18), "YOUR TURN", 16, AMBER, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, big)
	combatant(10, "BISCUIT", 84, 0.84, GREEN, GREEN_HI, Color("#d9a441"))
	combatant(488, "BRUTE", 41, 0.41, RED, RED_HI, RED)
	wind()
	dock()
	tags()

func wind() -> void:
	var r := Rect2(268, 36, 104, 14)
	plate(r, Color("#6a8ab8"))
	txt(Vector2(r.position.x + 8, r.position.y + 10), "WIND", 8, Color("#9fb6d8"))
	for i in 5:
		var col := CREAM if i < 3 else Color("#4a4258")
		var x := r.position.x + 44 + i * 9
		for k in 4:
			draw_rect(Rect2(x + k, r.position.y + 3 + k, 1, 1), col)
			draw_rect(Rect2(x + k, r.position.y + 10 - k, 1, 1), col)
	txt(Vector2(r.end.x - 6, r.position.y + 10), "3", 8, CREAM, HORIZONTAL_ALIGNMENT_RIGHT, 0.0)

func dock() -> void:
	var r := Rect2(10, 308, 172, 44)
	plate(r)
	# angle dial
	var c := Vector2(36, 346)
	for a in range(0, 91, 5):
		var d := Vector2(cos(deg_to_rad(a)), -sin(deg_to_rad(a)))
		var on := a <= angle_deg
		var maj := a % 15 == 0
		var p0 := c + d * (21.0 if maj else 23.0)
		var p1 := c + d * 26.0
		var col := AMBER if on else Color("#5a4c66")
		draw_line(p0.floor() + Vector2(0.5, 0.5), p1.floor() + Vector2(0.5, 0.5), col, 1.0)
	var np := c + Vector2(cos(deg_to_rad(angle_deg)), -sin(deg_to_rad(angle_deg))) * 19.0
	draw_line(c.floor() + Vector2(0.5, 0.5), np.floor() + Vector2(0.5, 0.5), CREAM, 1.0)
	draw_rect(Rect2(c.x - 2, c.y - 2, 4, 4), CREAM)
	txt(Vector2(c.x + 31, c.y - 4), "%d°" % int(angle_deg), 16, CREAM, HORIZONTAL_ALIGNMENT_LEFT, -1.0, big)
	# power
	txt(Vector2(106, 322), "POWER", 8, Color("#b9a8c8"))
	txt(Vector2(176, 322), "%d" % int(power * 100.0), 8, AMBER, HORIZONTAL_ALIGNMENT_RIGHT, 0.0)
	var segs := 14
	for i in segs:
		var col := Color("#3a2e44")
		if i < int(round(power * segs)):
			col = AMBER.lerp(RED, clampf(float(i - 7) / 7.0, 0.0, 1.0))
		draw_rect(Rect2(106 + i * 5, 326, 4, 8), INK)
		draw_rect(Rect2(107 + i * 5, 327, 3, 6), col)
	txt(Vector2(106, 346), "SHELL: HE", 8, Color("#8e809e"))

func tags() -> void:
	for t in [[player_pos, "BISCUIT", GREEN], [enemy_pos, "BRUTE", RED]]:
		var p: Vector2 = t[0]
		var top := p + Vector2(0, -96 if t[1] == "BRUTE" else -88)
		var r := Rect2(top.x - 17, top.y, 34, 4)
		draw_rect(r.grow(1), INK)
		draw_rect(r, Color("#2a2030"))
		draw_rect(Rect2(r.position, Vector2(34 * (0.84 if t[1] == "BISCUIT" else 0.41), 4)), t[2])
		draw_rect(Rect2(r.position, Vector2(34 * (0.84 if t[1] == "BISCUIT" else 0.41), 1)), t[2].lightened(0.4))
