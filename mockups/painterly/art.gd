extends Node2D
# Everything is built from thousands of tapered brush dabs, colour picked by form + light.
# kinds: world (sky..tanks..explosion), light (additive rays/glow), foreground (dark silhouettes), hud.

static var player_x := 250.0
static var enemy_x := 1095.0
static var crater_x := 880.0
static var player_ang := 41.0
static var enemy_ang := 30.0

var kind := "world"
var rng := RandomNumberGenerator.new()
var font: Font
var lx := 1.0                       # sign of light direction in the current local (possibly mirrored) frame
var lloc := Vector2(0.74, -0.67)    # light direction in local frame
const LIGHT := Vector2(0.74, -0.67) # toward the sun
const SUN := Vector2(880, 335)
const SHELL_A := 150.0

func _ready() -> void:
	font = load("res://assets/fonts/kenvector_future.ttf")

func _draw() -> void:
	rng.seed = 7
	match kind:
		"world": draw_world()
		"light": draw_light()
		"foreground": draw_foreground()
		"hud": draw_hud()

# ============================================================ brush primitives
func R(a: float, b: float) -> float:
	return rng.randf_range(a, b)

func dab(p: Vector2, ang: float, ln: float, w: float, col: Color) -> void:
	var d := Vector2.from_angle(ang)
	var n := Vector2(-d.y, d.x) * w * 0.5
	draw_colored_polygon(PackedVector2Array([p - d * ln * 0.5, p + n - d * ln * 0.12, p + d * ln * 0.5, p - n - d * ln * 0.12]), col)

func jit(c: Color, amt: float) -> Color:
	var k := R(-amt, amt)
	return Color(clampf(c.r + k, 0, 1), clampf(c.g + k * 0.8 + R(-amt, amt) * 0.4, 0, 1), clampf(c.b + k * 0.7, 0, 1), c.a)

func blob_pts(c: Vector2, r: float, jag: float, sx := 1.0, sy := 1.0, pts := 30) -> PackedVector2Array:
	var ph1 := R(0, 6.28)
	var ph2 := R(0, 6.28)
	var ph3 := R(0, 6.28)
	var out := PackedVector2Array()
	for i in pts:
		var a := TAU * i / pts
		var k := 1.0 + jag * (sin(a * 3 + ph1) * 0.5 + sin(a * 5 + ph2) * 0.3 + sin(a * 9 + ph3) * 0.2)
		out.append(c + Vector2(cos(a) * sx, sin(a) * sy) * r * k)
	return out

func blob(c: Vector2, r: float, col: Color, jag := 0.18, sx := 1.0, sy := 1.0) -> PackedVector2Array:
	var p := blob_pts(c, r, jag, sx, sy)
	draw_colored_polygon(p, col)
	return p

func in_poly_strokes(poly: PackedVector2Array, n: int, ang: float, ln: Vector2, w: Vector2, alpha: float, colfn: Callable) -> void:
	var bb := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		bb = bb.expand(p)
	var tries := 0
	var done := 0
	while done < n and tries < n * 6:
		tries += 1
		var p := Vector2(R(bb.position.x, bb.end.x), R(bb.position.y, bb.end.y))
		if not Geometry2D.is_point_in_polygon(p, poly):
			continue
		var col: Color = colfn.call(p)
		col.a = alpha
		dab(p, ang + R(-0.16, 0.16), R(ln.x, ln.y), R(w.x, w.y), col)
		done += 1

func lerp3(cols: Array, u: float) -> Color:
	u = clampf(u, 0.0, 1.0)
	if u < 0.5:
		return (cols[0] as Color).lerp(cols[1], u * 2.0)
	return (cols[1] as Color).lerp(cols[2], (u - 0.5) * 2.0)

# ============================================================ terrain
func ground(x: float) -> float:
	var y := 505.0
	y -= 55.0 * exp(-pow((x - 250.0) / 230.0, 2))
	y -= 68.0 * exp(-pow((x - 1095.0) / 250.0, 2))
	y += 24.0 * exp(-pow((x - 650.0) / 230.0, 2))
	y += 5.0 * sin(x * 0.021) + 3.0 * sin(x * 0.057 + 1.0)
	if crater_x > 0.0:
		var d := absf(x - crater_x)
		if d < 64.0:
			y += 36.0 * (1.0 - pow(d / 64.0, 2.0)) - 5.0
		y -= 9.0 * exp(-pow((d - 68.0) / 10.0, 2))
	return y

func slope_lit(x: float) -> float:
	var s := (ground(x + 6.0) - ground(x - 6.0)) / 12.0
	return clampf(0.5 + s * 1.5, 0.05, 1.0)

# ============================================================ world
func draw_world() -> void:
	paint_sky()
	paint_ridges()
	paint_terrain()
	paint_props()
	paint_explosion_back()
	draw_tank(Vector2(player_x, ground(player_x) + 3), 1.0, 1.35, "biscuit", player_ang)
	draw_tank(Vector2(enemy_x, ground(enemy_x) + 3), -1.0, 1.55, "brute", enemy_ang)
	if crater_x > 0.0:
		paint_explosion_front()
		paint_shell()

func paint_sky() -> void:
	var stops := [Color("1f2b3d"), Color("3f4a63"), Color("7a6a78"), Color("d08e5e"), Color("f5c27a")]
	draw_rect(Rect2(-100, -100, 1500, 700), Color("5b5a6e"))
	for row in range(-8, 62):
		var y := row * 8.0
		var t := clampf(y / 430.0, 0.0, 1.0)
		var f := t * 4.0
		var i := mini(int(f), 3)
		var col: Color = (stops[i] as Color).lerp(stops[i + 1], f - i)
		for k in 14:
			var x := R(-100, 1380)
			# warm the sky near the sun
			var near := clampf(1.0 - absf(x - SUN.x) / 700.0, 0.0, 1.0) * clampf(1.0 - absf(y - SUN.y) / 380.0, 0.0, 1.0)
			var c2 := col.lerp(Color("ffd08a"), near * 0.55)
			c2.a = 0.85
			dab(Vector2(x, y + R(-4, 4)), R(-0.05, 0.05), R(120, 300), R(10, 20), jit(c2, 0.03))
	# clouds: long horizontal strokes, underlit gold toward the sun
	for cl in [[160, 120, 340, 40], [520, 90, 300, 30], [1010, 150, 380, 38], [300, 230, 420, 34], [740, 205, 320, 26], [1180, 60, 260, 26]]:
		var cx: float = cl[0]
		var cy: float = cl[1]
		var cw: float = cl[2]
		var ch: float = cl[3]
		for i in int(cw * ch / 70.0):
			var p := Vector2(cx + R(-0.5, 0.5) * cw, cy + R(-0.5, 0.5) * ch)
			var edge: float = absf(p.y - cy) / (ch * 0.5)
			if R(0, 1) < edge * edge * 0.8:
				continue
			var lit := clampf(1.0 - p.distance_to(SUN) / 700.0, 0.0, 1.0)
			var base := Color("4c4a63").lerp(Color("f0a868"), lit * clampf((p.y - cy) / ch + 0.7, 0.2, 1.0))
			if p.y < cy - ch * 0.2:
				base = base.lerp(Color("c8b4b8"), 0.35 * lit)
			base.a = 0.7
			dab(p, R(-0.07, 0.04), R(40, 110), R(7, 15), jit(base, 0.04))
	# sun
	for i in 40:
		var r := 360.0 * pow(1.0 - i / 40.0, 1.6) + 20.0
		draw_circle(SUN, r, Color(1.0, 0.8, 0.45, 0.045))
	draw_circle(SUN, 38, Color("ffe7b0"))
	draw_circle(SUN, 28, Color("fff6dc"))

func ridge_y(x: float, base: float, amp: float, seed_: float) -> float:
	return base - amp * (0.6 * sin(x * 0.006 + seed_) + 0.3 * sin(x * 0.015 + seed_ * 2.3) + 0.15 * sin(x * 0.037 + seed_ * 4.1))

func paint_ridges() -> void:
	var layers := [[392.0, 60.0, 1.0, Color("a07a82"), Color("6e6277")], [425.0, 52.0, 2.7, Color("7e6674"), Color("4f4559")], [458.0, 44.0, 4.4, Color("5a4b55"), Color("372f3d")]]
	for L in layers:
		var poly := PackedVector2Array()
		poly.append(Vector2(-60, 620))
		for x in range(-60, 1341, 20):
			poly.append(Vector2(x, ridge_y(x, L[0], L[1], L[2])))
		poly.append(Vector2(1340, 620))
		draw_colored_polygon(poly, L[4])
		var cols := [L[4], (L[4] as Color).lerp(L[3], 0.5), L[3]]
		in_poly_strokes(poly, 650, 0.0, Vector2(30, 70), Vector2(8, 15), 0.75, func(p: Vector2) -> Color:
			var depth := (p.y - ridge_y(p.x, L[0], L[1], L[2])) / 90.0
			var sunk := clampf(1.0 - p.distance_to(SUN) / 800.0, 0.0, 1.0)
			return jit(lerp3(cols, (1.0 - depth) * 0.7 + sunk * 0.55 - 0.15), 0.025))
	# distant pines on the nearest ridge
	for i in 46:
		var x := R(-20, 1300)
		var y := ridge_y(x, 458.0, 44.0, 4.4) + 3
		var h := R(18, 34)
		var sun := clampf(1.0 - Vector2(x, y).distance_to(SUN) / 700.0, 0.0, 1.0)
		for k in 7:
			var fy := y - h * k / 7.0
			var wv := (1.0 - k / 7.0) * h * 0.22 + 1.5
			dab(Vector2(x, fy), 0.0, wv * 2.0, 5.5, Color("2c2530").lerp(Color("8a5a48"), sun * 0.5))
	# atmospheric haze pooled low in the valley, lit by the sun
	for i in 70:
		var x := R(-40, 1320)
		var near := clampf(1.0 - absf(x - SUN.x) / 600.0, 0.0, 1.0)
		dab(Vector2(x, R(440, 500)), 0.0, R(120, 260), R(14, 28), Color(0.95, 0.66, 0.5, 0.07 + near * 0.08))

func paint_terrain() -> void:
	var poly := PackedVector2Array()
	for x in range(-60, 1341, 6):
		poly.append(Vector2(x, ground(x)))
	poly.append(Vector2(1340, 900))
	poly.append(Vector2(-60, 900))
	draw_colored_polygon(poly, Color("21170f"))
	var deep := Color("120c09")
	for i in 11000:
		var x := R(-60, 1340)
		var d := pow(R(0, 1), 1.9) * 330.0
		var y := ground(x) + d + 1.0
		if y > 800:
			continue
		var lit := slope_lit(x)
		var depth_t := clampf(d / 220.0, 0.0, 1.0)
		var col: Color
		var ang := R(-0.12, 0.12)
		var ln := Vector2(14, 34)
		if d < 11.0:
			var grass := Color("4d5527").lerp(Color("b79a45"), lit * 0.9)
			col = grass.lerp(Color("e8c070"), clampf(lit - 0.6, 0.0, 1.0) * 0.5)
			ang = atan2(ground(x + 6) - ground(x - 6), 12.0) + R(-0.25, 0.25)
		else:
			var soil := Color("3a2819").lerp(Color("85613a"), lit * (1.0 - depth_t) * 0.9)
			col = soil.lerp(deep, depth_t * 0.8)
			if R(0, 1) < 0.1:
				col = col.lerp(Color("5c5149"), 0.5)  # embedded stone grit
		col.a = 0.82
		# lit-side shading: the sun grazes the right-facing slopes, left slopes sit in cool shadow
		if lit < 0.4 and d < 40.0:
			col = col.lerp(Color("2a2536"), 0.35)
		dab(Vector2(x, y), ang, R(ln.x, ln.y), R(5, 11), jit(col, 0.035))
	# broad glazes: warm light pooled on sun-facing slopes, cool shade on the others
	for i in 420:
		var x := R(-60, 1340)
		var lit := slope_lit(x)
		var col := Color(1.0, 0.7, 0.34, 0.1) if lit > 0.55 else Color(0.18, 0.15, 0.3, 0.14)
		dab(Vector2(x, ground(x) + R(8, 70)), R(-0.08, 0.08), R(40, 90), R(6, 12), col)
	# strata hints and scattered stones
	for i in 90:
		var x := R(-60, 1340)
		var d := R(40, 210)
		dab(Vector2(x, ground(x) + d), R(-0.05, 0.05), R(60, 160), R(2, 4), Color(0.05, 0.03, 0.02, 0.35))
	if crater_x > 0.0:
		paint_crater()

func paint_crater() -> void:
	# freshly turned dark earth, scorched lip, loose clods
	for i in 520:
		var x := crater_x + R(-76, 76)
		var d := absf(x - crater_x)
		var y := ground(x) + R(-2, 14)
		var inside := clampf(1.0 - d / 70.0, 0.0, 1.0)
		var col := Color("1a100b").lerp(Color("5b3d27"), (1.0 - inside) * R(0.2, 1.0))
		if R(0, 1) < 0.3:
			col = col.lerp(Color("c9742a"), inside * 0.5)  # still-hot cracks
		col.a = 0.85
		dab(Vector2(x, y), R(-0.4, 0.4) + (0.5 if x > crater_x else -0.5) * inside, R(10, 24), R(4, 9), col)
	for i in 70:
		var a := R(PI, TAU)
		var x := crater_x + cos(a) * R(60, 100)
		dab(Vector2(x, ground(x) - R(1, 5)), R(-0.3, 0.3), R(8, 18), R(3, 7), Color(0.04, 0.03, 0.03, 0.8))

func paint_props() -> void:
	# stones set into the hillside (volume: dark body, light crown strokes toward the sun)
	for s in [[120.0, 20.0], [455.0, 15.0], [705.0, 24.0], [1185.0, 22.0], [610.0, 10.0]]:
		var c := Vector2(s[0], ground(s[0]) - s[1] * 0.35)
		var p := blob_pts(c, s[1], 0.25, 1.35, 0.8, 18)
		draw_colored_polygon(p, Color("2d2830"))
		var cols := [Color("1e1a20"), Color("4a4146"), Color("b49a78")]
		in_poly_strokes(p, int(s[1] * 3), 0.3, Vector2(8, 16), Vector2(4, 8), 0.8, func(q: Vector2) -> Color:
			return jit(lerp3(cols, 0.5 + ((q.x - c.x) * 0.014 - (q.y - c.y) * 0.02) * 0.9), 0.03))
	# wind-bent grass tufts along the crest
	for i in 520:
		var x := R(-50, 1330)
		if crater_x > 0.0 and absf(x - crater_x) < 70.0:
			continue
		var gy := ground(x) + 2
		var lit := slope_lit(x)
		var h := R(9, 26)
		var col := Color("4a5226").lerp(Color("d8b45c"), lit * R(0.4, 1.0))
		col.a = 0.85
		dab(Vector2(x + h * 0.15, gy - h * 0.5), -1.35 + R(-0.2, 0.3), h, R(2.5, 4.5), jit(col, 0.04))
	# fence posts on the left rise, for scale
	for x in [60.0, 98.0, 136.0, 176.0]:
		var gy := ground(x)
		dab(Vector2(x, gy - 22), -1.5708, 46, 6, Color("2b2018"))
		dab(Vector2(x + 2, gy - 24), -1.5708, 38, 2.4, Color("a98558"))
	draw_line(Vector2(60, ground(60) - 38), Vector2(176, ground(176) - 38), Color("1a140f"), 2.0)

# ============================================================ tanks
func tank_xf(pos: Vector2, facing: float, s: float) -> Transform2D:
	var tilt := atan2(ground(pos.x + 40.0 * s) - ground(pos.x - 40.0 * s), 80.0 * s)
	return Transform2D(tilt, Vector2.ONE, 0.0, pos) * Transform2D(0.0, Vector2(facing * s, s), 0.0, Vector2.ZERO)

func set_local_light(facing: float) -> void:
	lloc = Vector2(LIGHT.x * facing, LIGHT.y).normalized()
	lx = signf(lloc.x)

func shade_col(p: Vector2, c: Vector2, hw: float, hh: float, cols: Array) -> Color:
	var t := ((p.x - c.x) / hw) * lloc.x * 0.6 + ((p.y - c.y) / hh) * lloc.y * 0.6
	t += R(-0.07, 0.07)
	return lerp3(cols, (t + 1.0) * 0.5)

func shaded(poly: PackedVector2Array, cols: Array, ang := 0.0, dens := 1.0, w := Vector2(4, 7), rim_strength := 1.0) -> void:
	var bb := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		bb = bb.expand(p)
	var c := bb.get_center()
	var hw := maxf(bb.size.x * 0.5, 1.0)
	var hh := maxf(bb.size.y * 0.5, 1.0)
	draw_colored_polygon(poly, (cols[0] as Color).lerp(cols[1], 0.4))
	var n := int(bb.size.x * bb.size.y / 22.0 * dens)
	in_poly_strokes(poly, maxi(n, 8), ang, Vector2(10, 20), w, 0.85, func(p: Vector2) -> Color:
		return jit(shade_col(p, c, hw, hh, cols), 0.012))
	rim_light(poly, rim_strength)

func rim_light(poly: PackedVector2Array, strength := 1.0) -> void:
	var sum := 0.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		sum += a.x * b.y - b.x * a.y
	var sgn := 1.0 if sum > 0.0 else -1.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var e := b - a
		if e.length() < 0.5:
			continue
		var nrm := Vector2(e.y, -e.x).normalized() * sgn
		var d := nrm.dot(lloc)
		if d > 0.25:
			draw_line(a, b, Color(1.0, 0.76, 0.42, 0.9 * d * strength), 2.4)
			draw_line(a - nrm * 1.8, b - nrm * 1.8, Color(1.0, 0.86, 0.6, 0.35 * d * strength), 1.4)
		elif d < -0.2:
			draw_line(a, b, Color(0.03, 0.02, 0.04, 0.45), 2.2)

func rivet(p: Vector2, r := 2.3, mid := Color("6d6a62")) -> void:
	draw_circle(p + Vector2(0.9, 1.1), r, Color(0, 0, 0, 0.45))
	draw_circle(p, r, mid)
	draw_circle(p + lloc * r * 0.45, r * 0.5, Color(1.0, 0.88, 0.62, 0.9))

func seam(a: Vector2, b: Vector2, w := 1.6) -> void:
	draw_line(a, b, Color(0.02, 0.015, 0.02, 0.7), w)
	draw_line(a - lloc * 1.2, b - lloc * 1.2, Color(1.0, 0.8, 0.5, 0.3), 1.0)

func rust_in(poly: PackedVector2Array, n: int, strength := 1.0) -> void:
	var cols := [Color("4a2411"), Color("8c4a22"), Color("c27a38")]
	in_poly_strokes(poly, n, R(-0.3, 0.3), Vector2(4, 9), Vector2(1.5, 3.5), 0.3 * strength, func(_p: Vector2) -> Color:
		return jit(lerp3(cols, R(0.0, 1.0)), 0.04))

func streaks(x: float, y0: float, n: int, col: Color) -> void:
	for i in n:
		var xx := x + R(-1, 1) * 22.0
		dab(Vector2(xx, y0 + R(2, 14)), 1.5708, R(10, 26), R(1.4, 2.8), Color(col.r, col.g, col.b, R(0.25, 0.5)))

func scratches(poly: PackedVector2Array, n: int) -> void:
	in_poly_strokes(poly, n, R(-0.7, 0.7), Vector2(5, 14), Vector2(0.8, 1.5), 0.4, func(_p: Vector2) -> Color:
		return Color(1.0, 0.9, 0.72))

func draw_tank(pos: Vector2, facing: float, s: float, who: String, ang_deg: float) -> void:
	var xf := tank_xf(pos, facing, s)
	set_local_light(facing)
	# cast shadow and contact dirt in world space (soft, stretched away from the sun)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for i in 14:
		blob(pos + Vector2(-48 * s - i * 3, 4 + i * 0.4), 40.0 * s, Color(0.04, 0.03, 0.05, 0.1), 0.1, 2.3, 0.15)
	draw_set_transform_matrix(xf)
	var biscuit := who == "biscuit"
	var hull_cols: Array = [Color("12130d"), Color("474a35"), Color("a09c72")] if biscuit else [Color("0e0605"), Color("45201a"), Color("92493a")]
	var tur_cols: Array = [Color("14150e"), Color("4d5038"), Color("a8a47c")] if biscuit else [Color("181310"), Color("3d3431"), Color("8c7060")]
	var steel: Array = [Color("0f0e0e"), Color("2f2f31"), Color("86837a")]
	# ---- running gear
	var tr := PackedVector2Array([Vector2(-84, -17), Vector2(-78, -33), Vector2(-60, -37), Vector2(70, -37), Vector2(88, -29), Vector2(92, -17), Vector2(84, -2), Vector2(70, 1), Vector2(-66, 1), Vector2(-80, -4)])
	shaded(tr, [Color("0a0908"), Color("27231f"), Color("5b5148")], 0.0, 1.0, Vector2(3, 6), 0.6)
	for i in 17:
		var x := -72.0 + i * 9.6
		seam(Vector2(x, -36), Vector2(x - 2, -29), 1.3)
	for i in 6:
		var wc := Vector2(-62 + i * 24.0, -17)
		draw_circle(wc, 13, Color("0b0a0a"))
		shaded(blob_pts(wc, 11.5, 0.02, 1, 1, 14), steel, 0.0, 0.6, Vector2(3, 5), 0.8)
		draw_circle(wc, 4.4, Color("17140f"))
		rivet(wc + Vector2(0, -7.5), 1.6)
		rivet(wc + Vector2(6.5, 3.5), 1.6)
		rivet(wc + Vector2(-6.5, 3.5), 1.6)
	# mud, dust and oil on the running gear
	for i in 90:
		var x := R(-84, 90)
		dab(Vector2(x, R(-12, 2)), R(-0.4, 0.4), R(8, 20), R(3, 7), Color(0.30, 0.22, 0.13, R(0.35, 0.7)) if R(0, 1) < 0.75 else Color(0.06, 0.05, 0.04, 0.5))
	# fender over the tracks
	var fender := PackedVector2Array([Vector2(-88, -37), Vector2(-86, -44), Vector2(72, -44), Vector2(98, -34), Vector2(92, -31), Vector2(70, -35), Vector2(-82, -34)])
	shaded(fender, hull_cols, 0.0, 1.2, Vector2(3, 6))
	# ---- hull
	var hull: PackedVector2Array
	if biscuit:
		hull = PackedVector2Array([Vector2(-80, -40), Vector2(-84, -58), Vector2(-70, -72), Vector2(34, -74), Vector2(60, -68), Vector2(88, -48), Vector2(86, -40)])
	else:
		hull = PackedVector2Array([Vector2(-82, -40), Vector2(-86, -62), Vector2(-66, -74), Vector2(40, -76), Vector2(66, -70), Vector2(92, -50), Vector2(90, -40)])
	shaded(hull, hull_cols, 0.1, 1.0)
	# panel lines and rivets
	seam(Vector2(-40, -72), Vector2(-40, -42))
	seam(Vector2(20, -74), Vector2(26, -42))
	seam(Vector2(-82, -50), Vector2(-40, -50))
	for rx in [-72.0, -56.0, -22.0, -8.0, 38.0]:
		rivet(Vector2(rx, -46), 2.2)
	for ry in [-56.0, -66.0]:
		rivet(Vector2(-76, ry), 2.0)
		rivet(Vector2(-44, ry), 2.0)
	rivet(Vector2(46, -58), 2.2)
	rivet(Vector2(54, -52), 2.2)
	# headlamp / hatch on the glacis
	var lamp := Vector2(78, -52)
	draw_circle(lamp, 6.0, Color("120f0d"))
	draw_circle(lamp, 4.4, Color("ffcf70"))
	draw_circle(lamp + Vector2(-1, -1), 2.0, Color("fff4d0"))
	rust_in(hull, 60)
	rust_in(PackedVector2Array([Vector2(-84, -48), Vector2(-40, -48), Vector2(-40, -40), Vector2(-84, -40)]), 40)
	streaks(-60, -42, 5, Color("2a1409"))
	scratches(hull, 36)
	if biscuit:
		paint_biscuit_details()
	else:
		paint_brute_details()
	# ---- turret
	var dome := PackedVector2Array()
	var cx := -4.0 if biscuit else -8.0
	var rx := 40.0 if biscuit else 46.0
	var ry := 32.0 if biscuit else 28.0
	for i in 25:
		var a := PI + PI * i / 24.0
		dome.append(Vector2(cx + cos(a) * rx, -74.0 + sin(a) * ry))
	dome.append(Vector2(cx + rx + 8, -74))
	shaded(dome, tur_cols, 0.3, 1.1)
	seam(Vector2(cx - rx, -76), Vector2(cx + rx + 6, -76), 2.0)
	for a in [PI * 1.15, PI * 1.5, PI * 1.82]:
		rivet(Vector2(cx + cos(a) * (rx - 7), -74 + sin(a) * (ry - 7)), 2.0)
	rust_in(dome, 40)
	scratches(dome, 22)
	# commander hatch
	var hp := Vector2(cx - 8, -74 - ry + 3)
	shaded(PackedVector2Array([hp + Vector2(-11, 2), hp + Vector2(-8, -6), hp + Vector2(8, -6), hp + Vector2(11, 2)]), steel, 0.0, 1.0, Vector2(3, 5))
	draw_circle(hp + Vector2(0, -7), 2.0, Color("c8a050"))
	if biscuit:
		pass
	else:
		# two crude exhaust stacks
		for sx in [-26.0, -14.0]:
			shaded(PackedVector2Array([Vector2(sx - 4, -96), Vector2(sx + 4, -96), Vector2(sx + 5, -80), Vector2(sx - 5, -80)]), steel, PI * 0.5, 0.8, Vector2(2, 4))
			draw_circle(Vector2(sx, -97), 4.0, Color("050404"))
	# ---- barrel & mantlet
	var pivot := Vector2(cx + rx - 4, -86)
	draw_set_transform_matrix(xf * Transform2D(-deg_to_rad(ang_deg), pivot))
	var saved := lloc
	lloc = lloc.rotated(deg_to_rad(ang_deg))
	var blen := 84.0 if biscuit else 78.0
	var bw := 6.0 if biscuit else 7.5
	var barrel := PackedVector2Array([Vector2(0, -bw), Vector2(blen, -bw + 0.8), Vector2(blen, bw - 0.8), Vector2(0, bw)])
	shaded(barrel, steel, 0.0, 1.0, Vector2(2.5, 4.5), 0.9)
	shaded(PackedVector2Array([Vector2(blen - 18, -bw - 2), Vector2(blen + 7, -bw - 3.5), Vector2(blen + 7, bw + 3.5), Vector2(blen - 18, bw + 2)]), steel, 0.0, 1.0, Vector2(2.5, 4.5), 0.9)
	seam(Vector2(blen - 18, -bw - 2), Vector2(blen - 18, bw + 2))
	for i in 3:
		seam(Vector2(blen - 12 + i * 6, -bw - 3), Vector2(blen - 12 + i * 6, bw + 3), 1.1)
	draw_circle(Vector2(blen + 7, 0), 4.2, Color("050404"))
	for i in 4:
		dab(Vector2(R(10, blen - 20), R(-bw, bw)), 0.0, R(8, 20), 2.0, Color(0.54, 0.29, 0.14, 0.5))
	var mant := blob_pts(Vector2(2, 0), 13.0, 0.04, 1.0, 1.0, 16)
	shaded(mant, tur_cols, 0.0, 1.2, Vector2(3, 6), 1.0)
	rivet(Vector2(-2, -6), 1.8)
	rivet(Vector2(-2, 6), 1.8)
	lloc = saved
	draw_set_transform_matrix(Transform2D.IDENTITY)

func paint_biscuit_details() -> void:
	# cream hand-painted stripe and roundel: the tank's face
	draw_line(Vector2(-84, -58), Vector2(86, -48), Color(0.0, 0.0, 0.0, 0.0), 1.0)
	for i in 70:
		var t := R(0, 1)
		var p := Vector2(lerpf(-78, 70, t), lerpf(-66, -50, t) + R(-2.2, 2.2))
		dab(p, 0.05 + 0.1 * t, R(10, 20), R(3, 5.5), Color(0.9, 0.78, 0.5, 0.8))
	draw_circle(Vector2(-22, -60), 10.5, Color("2a1d12"))
	draw_circle(Vector2(-22, -60), 8.6, Color("d9c08a"))
	draw_circle(Vector2(-22, -60), 6.4, Color("8a3a22"))
	draw_circle(Vector2(-22, -60), 2.6, Color("d9c08a"))
	# rear kit: bedroll, jerry can, antenna with a scrap of red cloth
	var roll := blob_pts(Vector2(-70, -82), 9.0, 0.03, 1.3, 1.0, 14)
	shaded(roll, [Color("2a2018"), Color("7a5a38"), Color("c49a62")], 0.0, 1.2, Vector2(3, 5))
	seam(Vector2(-78, -84), Vector2(-77, -75), 1.6)
	seam(Vector2(-62, -84), Vector2(-61, -75), 1.6)
	var can := PackedVector2Array([Vector2(-50, -74), Vector2(-34, -74), Vector2(-34, -92), Vector2(-50, -92)])
	shaded(can, [Color("1d2514"), Color("4e5c32"), Color("98a45a")], 0.0, 1.1, Vector2(3, 5))
	seam(Vector2(-50, -83), Vector2(-34, -83), 1.2)
	seam(Vector2(-47, -92), Vector2(-47, -74), 1.0)
	draw_line(Vector2(-82, -70), Vector2(-90, -150), Color("1a1512"), 1.6)
	var flag := PackedVector2Array([Vector2(-89, -148), Vector2(-70, -142), Vector2(-79, -134), Vector2(-88, -138)])
	draw_colored_polygon(flag, Color("a4301f"))
	draw_line(Vector2(-89, -148), Vector2(-70, -142), Color(1.0, 0.7, 0.4, 0.8), 1.6)

func paint_brute_details() -> void:
	# bolted slab armour over the glacis, a painted fang grin, a glowing slit eye
	var slab := PackedVector2Array([Vector2(48, -72), Vector2(70, -68), Vector2(94, -50), Vector2(92, -42), Vector2(56, -46)])
	shaded(slab, [Color("0e0b0a"), Color("2f2927"), Color("7a6a60")], 0.5, 1.1, Vector2(3, 6))
	seam(Vector2(58, -46), Vector2(94, -50), 2.0)
	for p in [Vector2(56, -64), Vector2(66, -60), Vector2(76, -54), Vector2(86, -48), Vector2(60, -52)]:
		rivet(p, 2.8, Color("5a554e"))
	# side skirts with notches
	for i in 5:
		var x := -60.0 + i * 28.0
		var sk := PackedVector2Array([Vector2(x, -34), Vector2(x + 24, -34), Vector2(x + 22, -14), Vector2(x + 2, -14)])
		shaded(sk, [Color("100c0b"), Color("3b2a25"), Color("8b5a42")], 0.0, 1.0, Vector2(3, 5), 0.7)
		rivet(Vector2(x + 6, -29), 1.8)
		rivet(Vector2(x + 18, -29), 1.8)
	# fang grin (hand-painted off-white, uneven)
	for i in 6:
		var x := -78.0 + i * 6.0
		var tooth := PackedVector2Array([Vector2(x, -66), Vector2(x + 5, -66), Vector2(x + 2.5, -52 + R(-4, 3))])
		draw_colored_polygon(tooth, Color(0.86, 0.8, 0.66, 0.92))
	draw_line(Vector2(-79, -66), Vector2(-45, -66), Color("120a08"), 2.0)
	# rust-eaten patches
	rust_in(PackedVector2Array([Vector2(-20, -74), Vector2(30, -74), Vector2(30, -50), Vector2(-20, -50)]), 80, 1.3)
	# scorch from a hit on the turret ring, still smouldering
	blob(Vector2(-36, -88), 8.0, Color(0.02, 0.02, 0.02, 0.8), 0.3)
	blob(Vector2(-36, -88), 4.0, Color(0.9, 0.35, 0.1, 0.9), 0.3)
	# chain hanging off the rear
	for i in 6:
		draw_circle(Vector2(-88 + sin(i * 0.6) * 2, -66 + i * 3.6), 2.2, Color("5e5850"))
	# slit eye
	var eye := PackedVector2Array([Vector2(26, -96), Vector2(40, -90), Vector2(26, -87)])
	draw_colored_polygon(eye, Color("ff9a28"))
	draw_circle(Vector2(31, -91), 8.0, Color(1.0, 0.55, 0.15, 0.22))

# ============================================================ shell, trail
func shell_at(u: float) -> Vector2:
	var m := muzzle()
	return Vector2(lerpf(m.x, crater_x, u), lerpf(m.y, 468.0, u) - 4.0 * SHELL_A * u * (1.0 - u))

func muzzle() -> Vector2:
	var xf := tank_xf(Vector2(player_x, ground(player_x) + 3), 1.0, 1.35)
	return xf * (Vector2(36, -86) + Vector2.from_angle(-deg_to_rad(player_ang)) * 93.0)

func paint_shell() -> void:
	var u0 := 0.5
	# trail: smoke puffs growing and thinning behind the shell, warm underlit
	for i in 46:
		var u := u0 - 0.03 - i * 0.0085
		if u < 0.0:
			break
		var age := i / 46.0
		var p := shell_at(u) + Vector2(R(-3, 3), R(-3, 3))
		var r := 5.0 + age * 18.0
		var lit := clampf(1.0 - p.distance_to(SUN) / 700.0, 0.0, 1.0)
		var base := Color("6d6275").lerp(Color("e9a572"), 0.3 + lit * 0.4)
		base.a = (0.55 - age * 0.38)
		blob(p, r, base, 0.25)
		var hl := base.lightened(0.25)
		hl.a *= 0.8
		blob(p + Vector2(r * 0.25, -r * 0.3), r * 0.55, hl, 0.25)
	# hot ember wake right behind the shell
	for i in 8:
		var q := shell_at(u0 - 0.012 - i * 0.006)
		draw_circle(q, 5.0 - i * 0.5, Color(1.0, 0.65 - i * 0.05, 0.25, 0.5 - i * 0.05))
	var sp := shell_at(u0)
	var dir := (shell_at(u0 + 0.01) - shell_at(u0 - 0.01)).normalized()
	var ang := dir.angle()
	draw_set_transform_matrix(Transform2D(ang, sp))
	var body := PackedVector2Array([Vector2(-11, -4.5), Vector2(4, -4.5), Vector2(12, 0), Vector2(4, 4.5), Vector2(-11, 4.5)])
	lloc = LIGHT.rotated(-ang)
	shaded(body, [Color("0d0c0c"), Color("3d3a38"), Color("c4b8a0")], 0.0, 1.0, Vector2(2, 3), 1.0)
	draw_line(Vector2(-3, -4.5), Vector2(-3, 4.5), Color("a0762e"), 2.4)
	draw_set_transform_matrix(Transform2D.IDENTITY)

# ============================================================ explosion
func smoke_blob(c: Vector2, r: float, heat: float) -> void:
	var cool := Color("463c44").lerp(Color("2b2428"), clampf((460.0 - c.y) / 260.0, 0.0, 1.0) * 0.4)
	var hot := Color("8a4a2c")
	var base := cool.lerp(hot, heat)
	var p := blob_pts(c, r, 0.11, 1.0, 0.94, 40)
	draw_colored_polygon(p, base.darkened(0.15))
	# lit crescent toward the sun / fire, shadow crescent away
	var cols := [base.darkened(0.45), base, base.lerp(Color("f4a860"), 0.55 + heat * 0.3)]
	var cc := c
	in_poly_strokes(p, int(r * r / 22.0), R(-0.5, 0.5), Vector2(10, 22), Vector2(6, 12), 0.8, func(q: Vector2) -> Color:
		var t := ((q.x - cc.x) * LIGHT.x + (q.y - cc.y) * LIGHT.y) / (r * 1.0)
		return jit(lerp3(cols, 0.38 + t * 0.55), 0.03))
	# warm rim where the sun catches the edge
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		var mid := (a + b) * 0.5
		var nrm := (mid - c).normalized()
		var d := nrm.dot(LIGHT)
		if d > 0.35:
			draw_line(a, b, Color(1.0, 0.7, 0.38, 0.7 * d), 2.6)

func paint_explosion_back() -> void:
	if crater_x < 0.0:
		return
	var base := Vector2(crater_x, 450)
	# dust skirt rolling out along the ground
	for i in 24:
		var x := crater_x + R(-190, 190)
		blob(Vector2(x, ground(x) - R(2, 14)), R(16, 30), Color(0.48, 0.34, 0.24, 0.55), 0.3, 1.5, 0.7)
	# heavy smoke column, wide and dark, leaning with the wind
	var puffs := [[-60, -8, 40], [-10, -14, 56], [-70, -50, 52], [-20, -60, 64], [-90, -100, 56], [-40, -112, 70], [-100, -150, 52], [-60, -166, 62], [-14, -150, 52], [-120, -210, 56], [-84, -230, 64], [-30, -236, 62], [10, -212, 44], [-150, -250, 46], [-100, -280, 54], [-50, -290, 50], [-4, -270, 40], [-70, -320, 38]]
	for pf in puffs:
		var c := base + Vector2(pf[0], pf[1])
		smoke_blob(c, pf[2], clampf(1.0 - (-pf[1]) / 190.0, 0.0, 1.0) * 0.95)

func paint_explosion_front() -> void:
	var c := Vector2(crater_x, 448)
	# flung earth: clods on ballistic arcs with motion streaks
	for i in 34:
		var a := R(-2.7, -0.45)
		var sp := R(60, 190)
		var pos := c + Vector2(cos(a), sin(a)) * sp * R(0.5, 1.0) + Vector2(0, 14)
		for k in 5:
			var tp := pos - Vector2(cos(a), sin(a)) * k * 6.0
			dab(tp, a, 8, R(1.5, 3.0), Color(0.16, 0.1, 0.07, 0.3 - k * 0.05))
		var sz := R(3.5, 9.0)
		var cl := blob_pts(pos, sz, 0.35, 1.2, 0.9, 7)
		draw_colored_polygon(cl, Color("120b08"))
		var cols := [Color("0e0907"), Color("3a2619"), Color("c98a4a")]
		in_poly_strokes(cl, 5, 0.2, Vector2(3, 6), Vector2(2, 4), 0.9, func(q: Vector2) -> Color:
			return lerp3(cols, 0.5 + ((q.x - pos.x) * LIGHT.x + (q.y - pos.y) * LIGHT.y) / sz * 0.6))
	# fireball: layered irregular blobs, hot core
	var ramp := [Color(0.22, 0.05, 0.03, 0.5), Color("7a1d0a"), Color("c9460f"), Color("f58a26"), Color("ffc659"), Color("fff1b8"), Color("fffdf0")]
	for i in 40:
		var t := i / 39.0
		var f := t * 6.0
		var k := mini(int(f), 5)
		var col: Color = (ramp[k] as Color).lerp(ramp[k + 1], f - k)
		blob(c + Vector2(-4 * (1.0 - t) + 4 * t, 8.0 - 26.0 * t), lerpf(98.0, 9.0, pow(t, 0.8)), col, 0.17 - 0.1 * t, 1.15 - 0.12 * t, 0.95)
	# flame tongues as brush strokes thrown outward
	for i in 120:
		var a := R(-3.0, -0.15)
		var r := R(24, 84)
		var p := c + Vector2(cos(a), sin(a)) * r
		var t := r / 84.0
		var col := Color("fff0a0").lerp(Color("d84a14"), t)
		col.a = 0.75
		dab(p, a, R(14, 34), R(5, 10) * (1.2 - t * 0.5), col)
	# crisp dark scorch smears across the fireball edge for weight
	for i in 28:
		var a := R(-3.0, -0.1)
		var p := c + Vector2(cos(a), sin(a)) * R(52, 72)
		dab(p, a + 1.57, R(10, 24), R(4, 8), Color(0.12, 0.05, 0.03, 0.55))

# ============================================================ light, foreground
func draw_light() -> void:
	rng.seed = 11
	# volumetric shafts fanning from the sun, broken by painted gaps
	for i in 20:
		var a := R(0.35, 2.75)
		var w := R(0.02, 0.06)
		var ln := R(600, 1200)
		var pts := PackedVector2Array([SUN, SUN + Vector2.from_angle(a - w) * ln, SUN + Vector2.from_angle(a + w) * ln])
		draw_colored_polygon(pts, Color(1.0, 0.72, 0.4, R(0.012, 0.03)))
	# soft bloom on the fire and the sun
	for i in 22:
		draw_circle(SUN, 30.0 + i * 10.0, Color(1.0, 0.62, 0.28, 0.012))
	if crater_x > 0.0:
		for i in 18:
			draw_circle(Vector2(crater_x, 440), 40.0 + i * 12.0, Color(1.0, 0.45, 0.12, 0.016))
		# sparks
		for i in 40:
			var a := R(-2.9, -0.2)
			var p := Vector2(crater_x, 450) + Vector2(cos(a), sin(a)) * R(60, 230)
			draw_circle(p, R(1.0, 2.2), Color(1.0, R(0.6, 0.9), 0.3, 0.9))
	# dust and pollen motes caught in the shafts
	for i in 90:
		var p := Vector2(R(0, 1280), R(60, 560))
		var near := clampf(1.0 - p.distance_to(SUN) / 800.0, 0.0, 1.0)
		draw_circle(p, R(0.8, 2.0), Color(1.0, 0.82, 0.55, 0.12 + near * 0.35))

func draw_foreground() -> void:
	rng.seed = 23
	# dark umber hill crest low in frame plus grass blades, only a thin warm rim catches light
	var poly := PackedVector2Array()
	for x in range(-40, 1321, 10):
		var y := 700.0 - 56.0 * exp(-pow((x - 60.0) / 190.0, 2)) - 30.0 * exp(-pow((x - 1230.0) / 150.0, 2)) + 5.0 * sin(x * 0.04)
		poly.append(Vector2(x, y))
	poly.append(Vector2(1320, 760))
	poly.append(Vector2(-40, 760))
	draw_colored_polygon(poly, Color("0d0907"))
	in_poly_strokes(poly, 300, R(-0.2, 0.2), Vector2(20, 44), Vector2(6, 12), 0.85, func(p: Vector2) -> Color:
		return Color("1c130d").lerp(Color("2d2012"), R(0, 1)) if p.y > 690 else Color("261a10").lerp(Color("4a3216"), R(0, 0.6)))
	for i in 330:
		var x := R(-30, 1300)
		var gy := 700.0 - 56.0 * exp(-pow((x - 60.0) / 190.0, 2)) - 30.0 * exp(-pow((x - 1230.0) / 150.0, 2)) + 5.0 * sin(x * 0.04)
		var h := R(26, 90) * (1.0 + 0.8 * exp(-pow((x - 60.0) / 190.0, 2)))
		var lean := R(0.1, 0.5)
		var col := Color("0b0806").lerp(Color("1d1a0c"), R(0, 1))
		dab(Vector2(x + h * 0.25 * lean * 2, gy - h * 0.5), -1.5708 + lean, h, R(3, 6), col)
		if R(0, 1) < 0.22:
			dab(Vector2(x + h * 0.4 * lean * 2, gy - h * 0.9), -1.5708 + lean, h * 0.3, R(1.4, 2.4), Color(0.75, 0.52, 0.22, 0.55))
	# a big foreground stone, left, almost black
	var rock := blob_pts(Vector2(70, 690), 64.0, 0.18, 1.6, 0.8, 22)
	draw_colored_polygon(rock, Color("0a0809"))
	var cols := [Color("08060a"), Color("1c161a"), Color("5e4630")]
	in_poly_strokes(rock, 90, 0.3, Vector2(12, 26), Vector2(4, 9), 0.8, func(q: Vector2) -> Color:
		return lerp3(cols, 0.3 + ((q.x - 70) * 0.006 - (q.y - 690) * 0.016) * 0.9))
	rim_light_world(rock)

func rim_light_world(poly: PackedVector2Array) -> void:
	lloc = LIGHT
	rim_light(poly, 0.8)

# ============================================================ HUD
const BRASS := Color("b98f3e")
const BRASS_HI := Color("efcd7e")
const BRASS_LO := Color("5e4116")
const CREAM := Color("e8d9b4")

func chamfer(r: Rect2, c: float) -> PackedVector2Array:
	return PackedVector2Array([r.position + Vector2(c, 0), Vector2(r.end.x - c, r.position.y), Vector2(r.end.x, r.position.y + c), Vector2(r.end.x, r.end.y - c), Vector2(r.end.x - c, r.end.y), Vector2(r.position.x + c, r.end.y), Vector2(r.position.x, r.end.y - c), Vector2(r.position.x, r.position.y + c)])

func plate(r: Rect2, leather := false) -> void:
	var poly := chamfer(r, 8.0)
	var cols := [Color("120f0d"), Color("2b241f"), Color("4a4037")]
	if leather:
		cols = [Color("1d110b"), Color("3d2316"), Color("62402a")]
	# soft drop shadow
	for i in 4:
		draw_colored_polygon(chamfer(Rect2(r.position + Vector2(2, 4), r.size).grow(i * 2.0 + 1.0), 8.0), Color(0, 0, 0, 0.12))
	lloc = Vector2(-0.4, -0.9)
	draw_colored_polygon(poly, cols[1])
	in_poly_strokes(poly, int(r.get_area() / 60.0), R(-0.05, 0.05), Vector2(14, 34), Vector2(3, 6), 0.9, func(p: Vector2) -> Color:
		var t := (p.y - r.position.y) / r.size.y
		return jit(lerp3(cols, 0.78 - t * 0.9), 0.02))
	# brass frame with bevel
	var ins := chamfer(r.grow(-4.0), 6.0)
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		draw_line(a, b, BRASS_LO, 4.0)
		draw_line(a, b, BRASS, 2.6)
		var top := (b - a).normalized().x > 0.0 and a.y <= r.position.y + 1 or (b - a).normalized().y < 0.0 and a.x <= r.position.x + 1
		if top:
			draw_line(a + Vector2(0, 1), b + Vector2(0, 1), BRASS_HI, 1.0)
	if leather:
		for i in ins.size():
			var a := ins[i]
			var b := ins[(i + 1) % ins.size()]
			draw_dashed_line(a, b, Color(0.9, 0.78, 0.5, 0.55), 1.2, 4.0)
	for c in [r.position + Vector2(6, 6), Vector2(r.end.x - 6, r.position.y + 6), Vector2(r.position.x + 6, r.end.y - 6), r.end - Vector2(6, 6)]:
		rivet(c, 2.1, Color("8a6a2a"))

func text(s: String, pos: Vector2, size: int, col: Color, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, pos + Vector2(1, 2), s, align, w, size, Color(0, 0, 0, 0.6))
	draw_string(font, pos, s, align, w, size, col)

func gauge(r: Rect2, frac: float, fill: Array) -> void:
	draw_rect(r.grow(2.0), BRASS_LO)
	draw_rect(r, Color("0b0908"))
	var f := Rect2(r.position, Vector2(r.size.x * frac, r.size.y))
	draw_rect(f, fill[1])
	for i in int(f.size.x / 5.0):
		dab(Vector2(f.position.x + 3 + i * 5.0, f.position.y + R(0.2, 0.8) * f.size.y), 1.5708, f.size.y * R(0.5, 1.0), R(2, 4), jit(fill[1], 0.05))
	draw_rect(Rect2(f.position, Vector2(f.size.x, f.size.y * 0.3)), Color(fill[2].r, fill[2].g, fill[2].b, 0.5))
	draw_rect(Rect2(f.position + Vector2(0, f.size.y * 0.78), Vector2(f.size.x, f.size.y * 0.22)), Color(0, 0, 0, 0.35))
	for i in range(1, 10):
		var x := r.position.x + r.size.x * i / 10.0
		draw_line(Vector2(x, r.end.y - 3), Vector2(x, r.end.y), Color(0, 0, 0, 0.7), 1.0)

func draw_hud() -> void:
	rng.seed = 5
	# turn banner, top centre (leather)
	var ban := Rect2(520, 14, 240, 46)
	plate(ban, true)
	text("YOUR TURN", Vector2(520, 46), 22, CREAM, 240, HORIZONTAL_ALIGNMENT_CENTER)
	# wind, under the banner
	var wnd := Rect2(540, 68, 200, 32)
	plate(wnd)
	text("WIND", Vector2(558, 90), 13, Color("c9b27e"))
	var ax := 624.0
	draw_line(Vector2(ax, 84), Vector2(ax + 50, 84), CREAM, 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(ax + 50, 77), Vector2(ax + 62, 84), Vector2(ax + 50, 91)]), CREAM)
	text("4", Vector2(ax + 74, 90), 13, CREAM)
	# Biscuit, top left
	var pb := Rect2(22, 18, 292, 62)
	plate(pb)
	text("BISCUIT", Vector2(38, 44), 17, CREAM)
	text("78 / 100", Vector2(190, 44), 13, Color("c9b27e"), 110, HORIZONTAL_ALIGNMENT_RIGHT)
	gauge(Rect2(38, 54, 258, 12), 0.78, [Color("1c2814"), Color("7d9a3c"), Color("c9d98a")])
	# Brute, top right
	var eb := Rect2(966, 18, 292, 62)
	plate(eb)
	text("BRUTE", Vector2(982, 44), 17, CREAM)
	text("46 / 120", Vector2(1134, 44), 13, Color("c9b27e"), 108, HORIZONTAL_ALIGNMENT_RIGHT)
	gauge(Rect2(982, 54, 258, 12), 0.38, [Color("3a130b"), Color("b8452a"), Color("f0a070")])
	# angle dial + power bar, bottom centre
	var dial := Rect2(440, 622, 400, 82)
	plate(dial)
	var dc := Vector2(512, 692)
	draw_arc(dc, 54.0, -PI * 0.5, 0.0, 24, BRASS_LO, 5.0)
	draw_arc(dc, 54.0, -PI * 0.5, 0.0, 24, BRASS, 3.0)
	for i in range(0, 10):
		var a := -deg_to_rad(i * 10.0)
		var big := i % 3 == 0
		draw_line(dc + Vector2.from_angle(a) * (44.0 if big else 47.0), dc + Vector2.from_angle(a) * 52.0, CREAM, 1.8 if big else 1.0)
	var na := -deg_to_rad(player_ang)
	draw_line(dc, dc + Vector2.from_angle(na) * 46.0, Color(0, 0, 0, 0.6), 4.0)
	draw_line(dc, dc + Vector2.from_angle(na) * 46.0, Color("ffb54a"), 2.4)
	draw_circle(dc, 5.0, BRASS)
	draw_circle(dc, 2.0, BRASS_LO)
	text("%d" % int(player_ang) + "°", Vector2(572, 656), 24, CREAM)
	text("ANGLE", Vector2(572, 684), 11, Color("c9b27e"))
	text("POWER", Vector2(650, 650), 12, Color("c9b27e"))
	text("68", Vector2(770, 650), 14, CREAM, 50, HORIZONTAL_ALIGNMENT_RIGHT)
	gauge(Rect2(650, 662, 168, 14), 0.68, [Color("4a2208"), Color("e08a2a"), Color("ffd890")])
	# fine aim guide in the world: dotted arc from the barrel
	var m := muzzle()
	for i in 12:
		var q := m + Vector2.from_angle(-deg_to_rad(player_ang)) * (10.0 + i * 9.0) + Vector2(0, i * i * 0.18)
		draw_circle(q, 2.0 - i * 0.1, Color(1.0, 0.9, 0.62, 0.85 - i * 0.06))
