extends Node2D
# One Art node per `kind`; each paints one depth layer. Everything is code-drawn.
# Light: low golden-hour sun on the right (SUN). Lit sides face right/up (warm),
# shadow sides face left/down (cool teal-violet). Outlines thin out with distance.

const INK := Color("2a1838")
const CREAM := Color("fff0d0")
const W := 1280.0
const H := 720.0
const SUN := Vector2(1125, 222)
const TILT := 1.3  # tank scale

static var player_x := 250.0
static var enemy_x := 1000.0
static var crater_x := 775.0
static var crater_r := 82.0
static var crater_d := 70.0
static var player_ang := 50.0
static var enemy_ang := 26.0

var kind := ""
var ld := Vector2(0.75, -0.66).normalized()
var font: Font = load("res://assets/fonts/kenvector_future.ttf")

func _ready() -> void:
	if kind == "terrain":
		material = terrain_material()

func _draw() -> void:
	call("draw_" + kind)

# Surface profile (height + smoothed slope light) is baked to a 1-row float texture for the dirt shader.
static func terrain_material() -> ShaderMaterial:
	var img := Image.create(int(W), 1, false, Image.FORMAT_RGF)
	var raw: Array[float] = []
	for x in int(W):
		raw.append(slope_lit(x))
	for x in int(W):
		var acc := 0.0
		for o in range(-14, 15):
			acc += raw[clampi(x + o, 0, int(W) - 1)]
		img.set_pixel(x, 0, Color(surface(x), acc / 29.0, 0.0))
	var m := ShaderMaterial.new()
	m.shader = load("res://terrain.gdshader")
	m.set_shader_parameter("prof", ImageTexture.create_from_image(img))
	m.set_shader_parameter("crater", Vector2(crater_x, surface(crater_x) - 28.0))
	m.set_shader_parameter("crater_r", crater_r)
	return m

# ------------------------------------------------------------ world functions
static func surface(x: float) -> float:
	var y := 505.0 + 26.0 * sin(x * 0.0055 + 1.0) + 12.0 * sin(x * 0.014 + 2.0)
	y -= 85.0 * exp(-pow((x - player_x) / 120.0, 2.0))
	y -= 30.0 * exp(-pow((x - (enemy_x + 30.0)) / 130.0, 2.0))
	if crater_x > 0.0:
		var u := (x - crater_x) / crater_r
		if absf(u) < 1.0:
			y += crater_d * pow(1.0 - u * u, 0.62)
		y -= 9.0 * exp(-pow((absf(u) - 1.08) / 0.2, 2.0))
	return y

static func slope_lit(x: float) -> float:
	var dy := (surface(x + 14.0) - surface(x - 14.0)) / 28.0
	return clampf(0.55 + dy * 1.2, 0.0, 1.0)

static func tank_base(x: float) -> Vector2:
	return Vector2(x, surface(x) + 6.0)

static func tank_rot(x: float) -> float:
	return atan2(surface(x + 34.0) - surface(x - 34.0), 68.0) * 0.45

static func pivot_world() -> Vector2:
	return tank_base(player_x) + Vector2(4, -62).rotated(tank_rot(player_x)) * TILT

static func muzzle_world() -> Vector2:
	return pivot_world() + Vector2.from_angle(-deg_to_rad(player_ang)) * 72.0 * TILT

static func boom_world() -> Vector2:
	return Vector2(crater_x + 14.0, surface(crater_x + 14.0) - 8.0)

static func shell_pos(t: float) -> Vector2:
	var a := muzzle_world()
	var b := boom_world()
	var h := (tan(deg_to_rad(player_ang)) * (b.x - a.x) + (b.y - a.y)) / 4.0
	return Vector2(lerpf(a.x, b.x, t), lerpf(a.y, b.y, t) - h * 4.0 * t * (1.0 - t))

# ------------------------------------------------------------ helpers
func ramp(stops: Array, t: float) -> Color:
	for i in range(1, stops.size()):
		if t <= stops[i][0]:
			var a: Array = stops[i - 1]
			var b: Array = stops[i]
			return (a[1] as Color).lerp(b[1], (t - a[0]) / maxf(b[0] - a[0], 0.0001))
	return stops[stops.size() - 1][1]

func circ(c: Vector2, r: float, n := 28) -> PackedVector2Array:
	return ell(c, r, r, n)

func ell(c: Vector2, rx: float, ry: float, n := 28) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		p.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return p

func rrect_pts(r: Rect2, rad: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cs := [r.position + Vector2(rad, rad), Vector2(r.end.x - rad, r.position.y + rad), r.end - Vector2(rad, rad), Vector2(r.position.x + rad, r.end.y - rad)]
	for i in 4:
		for a in 7:
			var ang := deg_to_rad(i * 90.0 + 180.0 + a * 15.0)
			pts.append(cs[i] + Vector2(cos(ang), sin(ang)) * rad)
	return pts

func star_pts(c: Vector2, r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		p.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	return p

func gear_pts(c: Vector2, r: float, teeth: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in teeth * 4:
		var a := TAU * i / (teeth * 4.0)
		var rr := r if (i % 4 == 1 or i % 4 == 2) else r * 0.8
		p.append(c + Vector2(cos(a), sin(a)) * rr)
	return p

func shifted(pts: PackedVector2Array, off: Vector2) -> PackedVector2Array:
	var q := PackedVector2Array()
	for p in pts:
		q.append(p + off)
	return q

func chaikin(pts: PackedVector2Array, it: int) -> PackedVector2Array:
	var p := pts
	for _i in it:
		var q := PackedVector2Array()
		for i in p.size():
			var a := p[i]
			var b := p[(i + 1) % p.size()]
			q.append(a.lerp(b, 0.25))
			q.append(a.lerp(b, 0.75))
		p = q
	return p

func fill(pts: PackedVector2Array, col: Color) -> void:
	if pts.size() < 3 or col.a <= 0.0:
		return
	if Geometry2D.triangulate_polygon(pts).is_empty():
		return
	draw_colored_polygon(pts, col)

func fill_many(polys: Array, col: Color) -> void:
	for pc in polys:
		fill(pc, col)

func outline(pts: PackedVector2Array, col: Color, w: float) -> void:
	if w <= 0.0:
		return
	var c := pts.duplicate()
	c.append(pts[0])
	draw_polyline(c, col, w, true)

# Cel-shaded polygon: base fill, shadow crescent on the side away from the light,
# rim crescent on the lit side, then outline.
func shaded(pts: PackedVector2Array, base: Color, shade: Color, rim: Color, ow := 5.0, d := -1.0, ink := INK) -> void:
	var bb := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		bb = bb.expand(p)
	if d < 0.0:
		d = clampf(minf(bb.size.x, bb.size.y) * 0.16, 3.0, 11.0)
	fill(pts, base)
	fill_many(Geometry2D.clip_polygons(pts, shifted(pts, ld * d)), shade)
	fill_many(Geometry2D.clip_polygons(pts, shifted(pts, -ld * d * 0.55)), rim)
	outline(pts, ink, ow)

func clip_to(pts: PackedVector2Array, region: PackedVector2Array) -> Array:
	return Geometry2D.intersect_polygons(pts, region)

func rect_pts(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])

func grad_poly(poly: PackedVector2Array, y0: float, y1: float, c0: Color, c1: Color, steps: int) -> void:
	for i in steps:
		var ya := lerpf(y0, y1, float(i) / steps)
		var yb := lerpf(y0, y1, float(i + 1) / steps) + 1.0
		if i == steps - 1:
			yb = H + 60.0
		if i == 0:
			ya = -60.0
		fill_many(clip_to(poly, rect_pts(Rect2(-60, ya, W + 120, yb - ya))), c0.lerp(c1, (i + 0.5) / steps))

func line_o(pts: PackedVector2Array, col: Color, w: float, ow := 2.5) -> void:
	draw_polyline(pts, INK, w + ow * 2.0, true)
	draw_polyline(pts, col, w, true)

func txt(s: String, pos: Vector2, size: int, col := CREAM, ow := 8, ocol := INK) -> void:
	var sz := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var p := pos + Vector2(-sz.x / 2.0, (font.get_ascent(size) - font.get_descent(size)) / 2.0)
	if ow > 0:
		draw_string_outline(font, p + Vector2(0, 3), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ow, Color(0.05, 0.0, 0.1, 0.55))
		draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ow, ocol)
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

# ------------------------------------------------------------ SKY
func draw_sky() -> void:
	var stops := [[0.0, Color("241f5e")], [0.25, Color("5a3590")], [0.45, Color("c2508f")], [0.62, Color("ff7f6e")], [0.8, Color("ffb56e")], [1.0, Color("ffdc98")]]
	var steps := 90
	for i in steps:
		var t := (i + 0.5) / steps
		draw_rect(Rect2(0, i * 560.0 / steps, W, 560.0 / steps + 1.0), ramp(stops, t))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 34:
		var p := Vector2(rng.randf() * W, rng.randf() * 190.0)
		draw_circle(p, rng.randf_range(0.8, 1.8), Color(1, 0.95, 0.85, rng.randf_range(0.25, 0.8) * (1.0 - p.y / 220.0)))
	for k in [[560.0, 0.07], [420.0, 0.09], [300.0, 0.12], [200.0, 0.16], [120.0, 0.22]]:
		draw_circle(SUN, k[0], Color(1.0, 0.72, 0.42, k[1]))
	draw_circle(SUN, 62, Color(1.0, 0.86, 0.55, 0.9))
	draw_circle(SUN, 50, Color("fff4c8"))
	draw_circle(SUN + Vector2(-8, -8), 34, Color("ffffee"))
	draw_clouds()
	draw_balloon(Vector2(420, 215), 0.55, 0.0)
	draw_balloon(Vector2(610, 150), 0.38, 0.0)
	for b in [[Vector2(120, 150), 1.0], [Vector2(152, 168), 0.8], [Vector2(96, 178), 0.7], [Vector2(178, 140), 0.65], [Vector2(135, 198), 0.55]]:
		draw_bird(b[0], b[1])

func draw_clouds() -> void:
	var base := Color("ffb0a0")
	var shade := Color("a8508f")
	var rim := Color("fff0c4")
	# long streaks near the horizon, then puffier banks higher up
	for c in [[Vector2(300, 330), 380.0, 20.0], [Vector2(760, 352), 300.0, 16.0], [Vector2(110, 392), 260.0, 14.0], [Vector2(1160, 384), 240.0, 14.0]]:
		cloud(c[0], c[1], c[2], base, shade, rim, 0.0, false)
	for c in [[Vector2(230, 80), 250.0, 46.0], [Vector2(780, 118), 210.0, 38.0], [Vector2(1120, 70), 230.0, 40.0], [Vector2(520, 268), 190.0, 30.0], [Vector2(965, 190), 160.0, 26.0]]:
		cloud(c[0], c[1], c[2], Color("ffa4a8"), Color("8c4690"), rim, 0.0, true)

func cloud(p: Vector2, w: float, h: float, base: Color, shade: Color, rim: Color, _a: float, puffy: bool) -> void:
	var poly := rrect_pts(Rect2(p.x - w / 2.0, p.y - h / 2.0, w, h), h / 2.0)
	if puffy:
		for q in [[-0.22, -0.55, 0.42], [0.08, -0.8, 0.55], [0.3, -0.4, 0.38]]:
			var bump := circ(p + Vector2(w * q[0], h * q[1]), h * q[2] * 1.5, 20)
			var m := Geometry2D.merge_polygons(poly, bump)
			if m.size() > 0:
				poly = m[0]
	var old := ld
	ld = Vector2(0.9, -0.35).normalized()
	shaded(poly, base, shade, rim, 0.0, 12.0)
	ld = old
	var lower := clip_to(poly, rect_pts(Rect2(p.x - w, p.y + h * 0.12, w * 2.0, h * 2.0)))
	fill_many(lower, Color(shade, 0.8))

func draw_bird(p: Vector2, s: float) -> void:
	var pts := PackedVector2Array([p + Vector2(-14, -2) * s, p + Vector2(-7, -9) * s, p + Vector2(0, 0), p + Vector2(7, -9) * s, p + Vector2(14, -2) * s])
	draw_polyline(pts, Color("3a1f4f"), 3.0 * s, true)

func draw_balloon(p: Vector2, s: float, _hz: float) -> void:
	var env := ell(p, 34 * s, 42 * s, 32)
	var cols := [Color("ff5d73"), Color("fff0d0")]
	fill(env, Color("fff0d0"))
	for i in 5:
		if i % 2 == 0:
			var band := PackedVector2Array([Vector2(p.x - 34 * s + i * 13.6 * s, p.y - 60 * s), Vector2(p.x - 34 * s + (i + 1) * 13.6 * s, p.y - 60 * s), Vector2(p.x - 34 * s + (i + 1) * 13.6 * s, p.y + 60 * s), Vector2(p.x - 34 * s + i * 13.6 * s, p.y + 60 * s)])
			fill_many(clip_to(env, band), cols[0])
	var old := ld
	ld = Vector2(0.75, -0.5).normalized()
	fill_many(Geometry2D.clip_polygons(env, shifted(env, ld * 12.0 * s)), Color(0.35, 0.1, 0.4, 0.45))
	ld = old
	outline(env, Color("5a2f66"), 2.0)
	var bk := Vector2(p.x, p.y + 62 * s)
	draw_line(p + Vector2(-14, 36) * s, bk + Vector2(-8, 0) * s, Color("5a2f66"), 1.5)
	draw_line(p + Vector2(14, 36) * s, bk + Vector2(8, 0) * s, Color("5a2f66"), 1.5)
	fill(rrect_pts(Rect2(bk.x - 9 * s, bk.y, 18 * s, 12 * s), 2.0), Color("8a4a3a"))

# ------------------------------------------------------------ DISTANT LAYERS
func mesa_layer(prof: Array, c_top: Color, c_haze: Color, shade: Color, rim: Color, y0: float, y1: float, stripe: Color) -> void:
	var raw := PackedVector2Array()
	for p in prof:
		raw.append(Vector2(p[0], p[1]))
	raw.append(Vector2(W + 40, 760))
	raw.append(Vector2(-40, 760))
	var pts := chaikin(raw, 2)
	grad_poly(pts, y0, y1, c_top, c_haze, 14)
	var y := y0
	var k := 0
	while y < y1:
		if k % 2 == 0:
			fill_many(clip_to(pts, rect_pts(Rect2(-50, y, W + 100, 7.0))), stripe)
		y += 17.0
		k += 1
	fill_many(Geometry2D.clip_polygons(pts, shifted(pts, Vector2(16, 5))), shade)
	fill_many(Geometry2D.clip_polygons(pts, shifted(pts, Vector2(-9, 5))), rim)

func draw_far() -> void:
	var prof := [[-20, 440], [40, 410], [58, 340], [150, 334], [172, 400], [262, 432], [330, 418], [352, 352], [384, 344], [470, 340], [492, 412], [570, 442], [700, 432], [730, 384], [748, 366], [850, 360], [872, 384], [892, 432], [960, 444], [1010, 408], [1034, 346], [1126, 340], [1152, 350], [1172, 412], [1300, 432]]
	mesa_layer(prof, Color("c0689a"), Color("ffb78a"), Color(0.5, 0.2, 0.55, 0.35), Color(1.0, 0.85, 0.55, 0.55), 330.0, 470.0, Color(1, 0.8, 0.7, 0.08))
	# distant natural arch
	var c := Vector2(640, 438)
	var arch := PackedVector2Array()
	for i in 17:
		arch.append(c + Vector2(cos(PI + i * PI / 16.0), sin(PI + i * PI / 16.0)) * 70.0)
	for i in 17:
		var a := TAU - i * PI / 16.0
		arch.append(c + Vector2(cos(a), sin(a)) * 40.0 * Vector2(1.0, 1.0))
	var arch_col := Color("b4608f")
	var old := ld
	fill(arch, arch_col)
	fill_many(Geometry2D.clip_polygons(arch, shifted(arch, Vector2(10, 4))), Color(0.5, 0.2, 0.55, 0.4))
	fill_many(Geometry2D.clip_polygons(arch, shifted(arch, Vector2(-6, 6))), Color(1, 0.85, 0.55, 0.55))
	ld = old

func draw_mid() -> void:
	var prof := [[-20, 474], [20, 444], [40, 404], [120, 398], [150, 442], [230, 474], [300, 460], [322, 418], [338, 384], [424, 378], [444, 424], [520, 470], [600, 484], [660, 470], [690, 424], [704, 402], [790, 400], [820, 432], [850, 474], [940, 482], [1012, 456], [1042, 424], [1064, 404], [1160, 400], [1190, 444], [1230, 474], [1300, 474]]
	mesa_layer(prof, Color("6a3688"), Color("b8527e"), Color(0.2, 0.06, 0.36, 0.5), Color(1.0, 0.7, 0.4, 0.6), 380.0, 500.0, Color(0.2, 0.05, 0.3, 0.12))
	# tiny ruined tower on a mesa with a warm lit window
	var tw := Vector2(352, 378)
	var body := rrect_pts(Rect2(tw.x - 9, tw.y - 44, 18, 44), 2.0)
	shaded(body, Color("6a3a84"), Color("3c1d5e"), Color("ffb878"), 1.5, 4.0, Color("3c1d5e"))
	fill(PackedVector2Array([tw + Vector2(-12, -44), tw + Vector2(0, -60), tw + Vector2(12, -44)]), Color("5a2f78"))
	fill(rect_pts(Rect2(tw.x - 2, tw.y - 30, 4, 8)), Color("ffd070"))
	# windows of a small village glowing in the haze
	for v in [[732, 402], [746, 402], [1090, 402], [1104, 402], [1118, 402]]:
		fill(rect_pts(Rect2(v[0], v[1] - 10, 5, 7)), Color("ffd070"))

func draw_hills() -> void:
	var pts := PackedVector2Array()
	for x in range(-20, int(W) + 30, 10):
		pts.append(Vector2(x, hill_y(x)))
	var poly := pts.duplicate()
	poly.append(Vector2(W + 30, 760))
	poly.append(Vector2(-20, 760))
	grad_poly(poly, 430.0, 640.0, Color("2c7470"), Color("3f5d72"), 12)
	fill_many(Geometry2D.clip_polygons(poly, shifted(poly, Vector2(18, 7))), Color(0.08, 0.06, 0.3, 0.4))
	fill_many(Geometry2D.clip_polygons(poly, shifted(poly, Vector2(-9, 6))), Color(1.0, 0.8, 0.45, 0.4))
	draw_polyline(pts, Color("1d3f55"), 3.0, true)
	for c in [[90, 0.9], [395, 0.7], [575, 1.0], [700, 0.8], [1190, 0.85]]:
		cactus(Vector2(c[0], hill_y(c[0]) + 6.0), c[1])
	for b in [[170, 1.0], [470, 0.9], [770, 1.1], [1090, 0.9], [1250, 0.8]]:
		bush(Vector2(b[0], hill_y(b[0]) + 5.0), b[1])

static func hill_y(x: float) -> float:
	return 478.0 + 22.0 * sin(x * 0.006 + 3.0) + 9.0 * sin(x * 0.017 + 1.0)

func cactus(base: Vector2, s: float) -> void:
	var col := Color("2f8f74")
	var parts := [rrect_pts(Rect2(base.x - 9 * s, base.y - 74 * s, 18 * s, 78 * s), 9 * s), rrect_pts(Rect2(base.x - 30 * s, base.y - 54 * s, 12 * s, 30 * s), 6 * s), rrect_pts(Rect2(base.x - 30 * s, base.y - 34 * s, 28 * s, 11 * s), 5 * s), rrect_pts(Rect2(base.x + 18 * s, base.y - 46 * s, 12 * s, 26 * s), 6 * s), rrect_pts(Rect2(base.x + 2 * s, base.y - 28 * s, 28 * s, 11 * s), 5 * s)]
	for p in parts:
		shaded(p, col, Color("17504f"), Color("e8e87a"), 2.5, 5.0, Color("14303f"))

func bush(base: Vector2, s: float) -> void:
	var poly := circ(base + Vector2(-14, -8) * s, 16 * s, 16)
	for q in [[10, -14, 20], [32, -6, 15]]:
		var m := Geometry2D.merge_polygons(poly, circ(base + Vector2(q[0], q[1]) * s, q[2] * s, 16))
		if m.size() > 0:
			poly = m[0]
	shaded(poly, Color("3f9a6a"), Color("1c5a56"), Color("f2e880"), 2.5, 6.0, Color("14303f"))

# ------------------------------------------------------------ TERRAIN
func ground_pts(step := 4) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for x in range(-12, int(W) + 16, step):
		pts.append(Vector2(x, surface(x)))
	return pts

func draw_terrain() -> void:
	var poly := ground_pts()
	poly.append(Vector2(W + 16.0, H + 40.0))
	poly.append(Vector2(-12.0, H + 40.0))
	draw_colored_polygon(poly, Color.WHITE)

func draw_props() -> void:
	draw_buried()
	draw_crater_scorch()
	draw_grass()

func rock(c: Vector2, r: float, seed_i: int, base: Color, shade: Color, rim: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	var pts := PackedVector2Array()
	for i in 9:
		var a := TAU * i / 9.0
		pts.append(c + Vector2(cos(a) * r * rng.randf_range(0.8, 1.15), sin(a) * r * rng.randf_range(0.7, 1.0)))
	shaded(chaikin(pts, 1), base, shade, rim, 3.0, r * 0.22)

func draw_buried() -> void:
	ld = Vector2(0.7, -0.7).normalized()
	# roots hanging from the grass
	for rt in [[40.0, 80.0], [188.0, 100.0], [340.0, 70.0], [610.0, 90.0], [1090.0, 100.0], [1230.0, 80.0]]:
		var pts := PackedVector2Array()
		for i in 8:
			pts.append(Vector2(rt[0] + sin(i * 0.9 + rt[0]) * 9.0 + i * 3.0, surface(rt[0]) + 18.0 + i * rt[1] / 8.0))
		draw_polyline(pts, INK, 9.0, true)
		draw_polyline(pts, Color("9a5a44"), 5.0, true)
		draw_polyline(shifted(pts, Vector2(1.5, -0.5)), Color("ffb070"), 1.8, true)
	var rc := [Color("9a7aa8"), Color("4f3470"), Color("ffc890")]
	for r in [[Vector2(76, 596), 24.0], [Vector2(318, 648), 30.0], [Vector2(520, 626), 18.0], [Vector2(714, 612), 14.0], [Vector2(1010, 640), 30.0], [Vector2(1190, 604), 20.0], [Vector2(255, 565), 12.0], [Vector2(950, 590), 12.0], [Vector2(430, 590), 10.0]]:
		rock(r[0], r[1], int(r[0].x), rc[0], rc[1], rc[2])
	# rusty cog, a ribcage fossil, glowing crystals: the world has a history
	var cog := gear_pts(Vector2(150, 664), 40.0, 9)
	shaded(cog, Color("d0763c"), Color("7a3a3c"), Color("ffcf8a"), 3.5, 7.0)
	shaded(circ(Vector2(150, 664), 13.0, 16), Color("4a2a56"), Color("2a1838"), Color("8a6aa8"), 3.0, 3.0)
	ribs(Vector2(868, 640))
	crystals(Vector2(612, 672))

func ribs(c: Vector2) -> void:
	var spine := PackedVector2Array([c + Vector2(-64, -6), c + Vector2(-20, -14), c + Vector2(24, -12), c + Vector2(66, -4)])
	line_o(spine, Color("f0dcc0"), 8.0)
	for i in 4:
		var x := c.x - 46 + i * 31
		var pts := PackedVector2Array()
		for k in 8:
			var t := k / 7.0
			pts.append(Vector2(x + 16 * sin(t * 1.8) * (1.0 - t * 0.2), c.y - 10 + t * 56 + 4 * t))
		line_o(pts, Color("f0dcc0"), 7.0, 2.2)
		draw_polyline(shifted(pts, Vector2(2, 0)), Color("fff8e4"), 2.0, true)

func crystals(c: Vector2) -> void:
	for g in [[72.0, 0.12], [52.0, 0.18], [36.0, 0.26]]:
		draw_circle(c + Vector2(0, -22), g[0], Color(0.3, 1.0, 0.9, g[1] * 0.45))
	for k in [[-26.0, 40.0, 14.0, -0.2], [0.0, 66.0, 18.0, 0.0], [24.0, 36.0, 12.0, 0.25]]:
		var base := c + Vector2(k[0], 0)
		var tip := base + Vector2(0, -k[1]).rotated(k[3])
		var pts := PackedVector2Array([base + Vector2(-k[2], 0), base + Vector2(-k[2] * 0.7, -k[1] * 0.55).rotated(k[3]), tip, base + Vector2(k[2] * 0.7, -k[1] * 0.55).rotated(k[3]), base + Vector2(k[2], 0)])
		shaded(pts, Color("52f2dc"), Color("1a8f9a"), Color("e8fffa"), 3.0, 5.0)

func draw_crater_scorch() -> void:
	if crater_x < 0.0:
		return
	# glowing embers along the crater lip, soft heat bloom at the floor, cracks fanning out
	var glow := PackedVector2Array()
	var lip := PackedVector2Array()
	for x in range(int(crater_x - crater_r), int(crater_x + crater_r) + 1, 4):
		glow.append(Vector2(x, surface(x) + 6.0))
		lip.append(Vector2(x, surface(x) + 9.0))
	draw_polyline(lip, INK, 17.0, true)
	draw_polyline(lip, Color("4a1f3c"), 10.0, true)
	draw_polyline(glow, Color(1.0, 0.45, 0.2, 0.5), 4.0, true)
	var bottom := Vector2(crater_x, surface(crater_x))
	draw_circle(bottom + Vector2(0, -4), 40, Color(1.0, 0.5, 0.2, 0.16))
	draw_circle(bottom + Vector2(0, -4), 22, Color(1.0, 0.7, 0.3, 0.2))
	for cr in [[-0.7, 52.0], [0.9, 44.0]]:
		var p0 := Vector2(crater_x + cr[0] * crater_r * 1.08, surface(crater_x + cr[0] * crater_r * 1.08) + 18.0)
		draw_polyline(PackedVector2Array([p0, p0 + Vector2(cr[0] * 12.0, cr[1] * 0.5), p0 + Vector2(cr[0] * 4.0, cr[1])]), Color("2e1634"), 3.0, true)

func in_crater(x: float, pad := 0.0) -> bool:
	return crater_x > 0.0 and absf(x - crater_x) < crater_r + pad

func draw_grass() -> void:
	var run_ink := PackedVector2Array()
	var run_dark := PackedVector2Array()
	var cols_lit := PackedColorArray()
	var cols_dark := PackedColorArray()
	var runs: Array = []
	var cur: Array = []
	for x in range(-12, int(W) + 16, 4):
		if in_crater(x, -2.0):
			if cur.size() > 1:
				runs.append(cur)
			cur = []
			continue
		cur.append(x)
	if cur.size() > 1:
		runs.append(cur)
	for r in runs:
		var base := PackedVector2Array()
		var lipc := PackedColorArray()
		var hic := PackedColorArray()
		for x in r:
			var lit := slope_lit(x)
			base.append(Vector2(x, surface(x) + 11.0))
			lipc.append(Color("2c8a72").lerp(Color("bfe04a"), lit))
			hic.append(Color("5ec08a").lerp(Color("f8ffa8"), lit))
		draw_polyline(base, INK, 31.0, true)
		draw_polyline(base, Color("1d6a62"), 23.0, true)
		draw_polyline_colors(shifted(base, Vector2(0, -3)), lipc, 16.0, true)
		draw_polyline_colors(shifted(base, Vector2(0, -8)), hic, 4.5, true)
		draw_polyline(shifted(base, Vector2(0, 12)), Color(0.15, 0.05, 0.25, 0.35), 8.0, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var x := -6.0
	while x < W + 6.0:
		x += rng.randf_range(7.0, 13.0)
		if in_crater(x, 4.0):
			continue
		var lit := slope_lit(x)
		var hgt := rng.randf_range(10.0, 24.0)
		var lean := 5.0 + rng.randf_range(0.0, 6.0)
		var bp := Vector2(x, surface(x) + 1.0)
		var blade := PackedVector2Array([bp + Vector2(-4, 0), bp + Vector2(lean * 0.3, -hgt * 0.6), bp + Vector2(lean, -hgt), bp + Vector2(4 + lean * 0.3, -hgt * 0.55), bp + Vector2(4, 0)])
		fill(blade, Color("2f9a6c").lerp(Color("c8e850"), lit))
		outline(blade, Color("1c4a4a"), 2.2)
	# flowers: tiny warm dots for colour accents
	for f in [[60, 0], [335, 1], [560, 0], [700, 1], [1100, 0], [1215, 1]]:
		var fp := Vector2(f[0], surface(f[0]) - 6.0)
		draw_line(fp + Vector2(0, 8), fp, Color("1c4a4a"), 2.0)
		fill(circ(fp, 5.0, 10), Color("ffe36b") if f[1] == 0 else Color("ff7a8a"))
		outline(circ(fp, 5.0, 10), INK, 1.5)

# ------------------------------------------------------------ TANKS
func draw_tanks() -> void:
	for t in [[player_x, 1.0], [enemy_x, -1.0]]:
		var b := tank_base(t[0])
		var r := tank_rot(t[0])
		draw_set_transform(b + Vector2(-30.0 * (-t[1]) * -1.0, 3.0), r, Vector2(1, 0.2))
		draw_circle(Vector2.ZERO, 82.0, Color(0.1, 0.03, 0.3, 0.38))
		draw_set_transform(b + Vector2(0, 2), r, Vector2(1, 0.16))
		draw_circle(Vector2.ZERO, 66.0, Color(0.08, 0.02, 0.2, 0.45))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	tank_player(tank_base(player_x), tank_rot(player_x), player_ang)
	tank_enemy(tank_base(enemy_x), tank_rot(enemy_x), enemy_ang)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func barrel(piv: Vector2, d: Vector2, length: float, w0: float, w1: float, base: Color, shade: Color, rim: Color) -> void:
	var n := d.orthogonal()
	var body := PackedVector2Array([piv + n * w0 / 2.0, piv + d * length + n * w1 / 2.0, piv + d * length - n * w1 / 2.0, piv - n * w0 / 2.0])
	shaded(body, base, shade, rim, 4.5, 4.0)
	var mw := w1 + 8.0
	var mz := PackedVector2Array([piv + d * (length - 12.0) + n * mw / 2.0, piv + d * (length + 6.0) + n * mw / 2.0, piv + d * (length + 6.0) - n * mw / 2.0, piv + d * (length - 12.0) - n * mw / 2.0])
	shaded(mz, base.darkened(0.1), shade, rim, 4.5, 3.0)
	var cw := w0 + 8.0
	var cl := PackedVector2Array([piv + d * 6.0 + n * cw / 2.0, piv + d * 22.0 + n * cw / 2.0, piv + d * 22.0 - n * cw / 2.0, piv + d * 6.0 - n * cw / 2.0])
	shaded(cl, base.lightened(0.05), shade, rim, 4.5, 3.0)

func tank_player(base: Vector2, rot: float, ang: float) -> void:
	ld = Vector2(0.75, -0.66).normalized()
	draw_set_transform(base, rot, Vector2(TILT, TILT))
	var d := Vector2.from_angle(-deg_to_rad(ang))
	var piv := Vector2(4, -62)
	# antenna + pennant (streams with the wind, to the right)
	var ant := PackedVector2Array([Vector2(-30, -76), Vector2(-34, -108), Vector2(-40, -134)])
	line_o(ant, Color("c8c0e8"), 2.5, 2.0)
	var flag := PackedVector2Array([Vector2(-40, -134), Vector2(-24, -140), Vector2(-4, -135), Vector2(14, -138), Vector2(-4, -127), Vector2(-24, -125), Vector2(-40, -120)])
	shaded(flag, Color("ff9a2e"), Color("c2501e"), Color("ffe08a"), 3.0, 3.5)
	fill(star_pts(Vector2(-22, -131), 5.5), CREAM)
	fill(circ(Vector2(-40, -136), 4.0, 10), Color("ffd24a"))
	outline(circ(Vector2(-40, -136), 4.0, 10), INK, 2.0)
	barrel(piv, d, 70.0, 17.0, 13.0, Color("8b9ad0"), Color("424f8c"), Color("e2eaff"))
	# hull
	var hull := rrect_pts(Rect2(-60, -58, 120, 38), 17.0)
	shaded(hull, Color("30d3c1"), Color("107a90"), Color("c4fff2"), 5.0, 9.0)
	var band := rrect_pts(Rect2(-54, -42, 108, 10), 5.0)
	shaded(band, Color("ffc23a"), Color("d97d22"), Color("fff0a0"), 3.0, 3.0)
	for sx in [-38, -14, 10, 34]:
		fill(star_pts(Vector2(sx, -37), 4.2), Color("fff3c4") if sx == 10 else Color("ffe08a"))
	for rx in [-48, 48]:
		fill(circ(Vector2(rx, -50), 2.4, 8), Color("107a90"))
	# scratch and dent: the tank has been through things
	draw_line(Vector2(-36, -52), Vector2(-24, -47), Color(1, 1, 1, 0.55), 2.0, true)
	draw_line(Vector2(-33, -56), Vector2(-26, -53), Color(1, 1, 1, 0.4), 1.5, true)
	fill(ell(Vector2(40, -50), 6.0, 3.5, 10), Color(0.05, 0.3, 0.4, 0.5))
	# headlight
	draw_circle(Vector2(56, -34), 15.0, Color(1.0, 0.9, 0.4, 0.12))
	shaded(circ(Vector2(56, -34), 6.5, 14), Color("fff0a0"), Color("ffc23a"), Color.WHITE, 3.0, 2.0)
	# tracks + wheels
	var trk := rrect_pts(Rect2(-66, -30, 132, 32), 16.0)
	shaded(trk, Color("52477f"), Color("2b2358"), Color("9a8ccf"), 5.0, 7.0)
	for wx in [-45, -15, 15, 45]:
		shaded(circ(Vector2(wx, -14), 12.5, 20), Color("8878b8"), Color("453a78"), Color("d6ccf8"), 3.5, 4.0)
		shaded(circ(Vector2(wx, -14), 4.5, 10), Color("ffc23a"), Color("c2701c"), Color("fff0a0"), 2.0, 1.5)
	for mx in [[-58, -2], [-30, 1], [8, 0], [52, -3]]:
		fill(ell(Vector2(mx[0], mx[1]), 7.0, 3.5, 10), Color(0.35, 0.2, 0.28, 0.85))
	# turret dome
	var dome := PackedVector2Array()
	for a in range(180, 361, 10):
		dome.append(Vector2(cos(deg_to_rad(a)) * 37.0, -56.0 + sin(deg_to_rad(a)) * 33.0))
	shaded(dome, Color("4ee8d6"), Color("1d96a6"), Color("e4fffa"), 5.0, 9.0)
	var hatch := rrect_pts(Rect2(-20, -90, 22, 7), 3.0)
	shaded(hatch, Color("ffc23a"), Color("c2701c"), Color("fff0a0"), 2.5, 2.0)
	# big goggle eye: attitude comes from the heavy lid and where it looks
	shaded(circ(Vector2(13, -68), 18.0, 24), Color("ff9d2e"), Color("b84a1c"), Color("ffe08a"), 4.0, 4.0)
	var eye := circ(Vector2(13, -68), 13.0, 24)
	fill(eye, Color("fffaf0"))
	fill_many(Geometry2D.clip_polygons(eye, shifted(eye, ld * 4.0)), Color("c8c0e8"))
	var pup := Vector2(13, -68) + d * 4.5
	fill(circ(pup, 7.5, 16), Color("1c1038"))
	fill(circ(pup + Vector2(2.5, -3), 2.6, 8), Color.WHITE)
	var lid := PackedVector2Array([Vector2(-8, -92), Vector2(40, -92), Vector2(40, -66), Vector2(6, -76), Vector2(-8, -80)])
	for pc in clip_to(eye, lid):
		fill(pc, Color("4ee8d6"))
		outline(pc, INK, 2.8)
	outline(eye, INK, 3.0)
	# exhaust puff pipe at the rear
	shaded(rrect_pts(Rect2(-68, -52, 12, 22), 4.0), Color("6a5ea0"), Color("2b2358"), Color("a89ce0"), 3.0, 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func tank_enemy(base: Vector2, rot: float, ang: float) -> void:
	ld = Vector2(-0.75, -0.66).normalized()
	draw_set_transform(base, rot, Vector2(-TILT, TILT))
	var d := Vector2.from_angle(-deg_to_rad(ang))
	var piv := Vector2(8, -86)
	var crim := Color("d92f52")
	var crim_d := Color("7e1a4a")
	var crim_r := Color("ff9a8a")
	# rear exhaust stacks
	for sx in [-56, -42]:
		shaded(rrect_pts(Rect2(sx - 5, -104, 10, 40), 3.0), Color("4a3a68"), Color("241a44"), Color("9a80c0"), 3.5, 3.0)
		fill(ell(Vector2(sx, -104), 5.0, 2.5, 10), Color("0e0820"))
	# barrel (heavy, flared)
	barrel(piv, d, 74.0, 24.0, 19.0, Color("6a5a8e"), Color("2a2050"), Color("b8a4e8"))
	# hull wedge
	var hull := PackedVector2Array([Vector2(-76, -28), Vector2(-72, -62), Vector2(-42, -74), Vector2(34, -74), Vector2(82, -42), Vector2(78, -24)])
	shaded(chaikin(hull, 1), crim, crim_d, crim_r, 5.0, 10.0)
	var glacis := PackedVector2Array([Vector2(40, -72), Vector2(80, -42), Vector2(76, -26), Vector2(50, -26)])
	shaded(glacis, Color("a42248"), Color("5e153e"), crim_r, 3.5, 5.0)
	# shark grille teeth
	for i in 5:
		var tx := 46.0 + i * 7.0
		var tooth := PackedVector2Array([Vector2(tx, -46 + i * 3.0), Vector2(tx + 7.0, -46 + i * 3.0), Vector2(tx + 3.5, -34 + i * 3.0)])
		fill(tooth, CREAM)
		outline(tooth, INK, 2.0)
	# claw slashes decal
	for i in 3:
		var sl := PackedVector2Array([Vector2(-48 + i * 14, -64), Vector2(-40 + i * 14, -64), Vector2(-52 + i * 14, -34), Vector2(-60 + i * 14, -34)])
		fill(sl, Color("ffcf3a"))
		outline(sl, INK, 2.2)
	# battle damage: scorch, crack, dent
	fill(ell(Vector2(60, -52), 12.0, 8.0, 12), Color(0.1, 0.02, 0.15, 0.55))
	draw_polyline(PackedVector2Array([Vector2(20, -70), Vector2(28, -60), Vector2(22, -52), Vector2(30, -44)]), INK, 2.5, true)
	# spikes along the back
	for sx in [-64, -50, -36]:
		var sp := PackedVector2Array([Vector2(sx - 7, -70), Vector2(sx + 2, -96 + absi(sx + 50) * 0.3), Vector2(sx + 8, -72)])
		shaded(sp, Color("f0dcc0"), Color("a88a7a"), Color.WHITE, 3.0, 3.0)
	# tracks + cogs
	var trk := rrect_pts(Rect2(-84, -32, 168, 34), 10.0)
	shaded(trk, Color("3e3060"), Color("1e1440"), Color("8670b8"), 5.0, 7.0)
	for cx in [-56, 0, 56]:
		shaded(gear_pts(Vector2(cx, -15), 15.5, 9), Color("7a68a8"), Color("3a2e68"), Color("c8baf0"), 3.0, 4.0)
		shaded(circ(Vector2(cx, -15), 4.5, 10), Color("ff7a3a"), Color("b0381c"), Color("ffcf8a"), 2.0, 1.5)
	for mx in [[-70, -3], [-20, 0], [30, -2], [70, -4]]:
		fill(ell(Vector2(mx[0], mx[1]), 8.0, 3.5, 10), Color(0.3, 0.16, 0.26, 0.85))
	# turret: boxy, brooding
	var tur := PackedVector2Array([Vector2(-36, -72), Vector2(-28, -106), Vector2(20, -110), Vector2(42, -90), Vector2(38, -72)])
	shaded(chaikin(tur, 1), Color("b02450"), Color("63153f"), crim_r, 5.0, 9.0)
	# glowing slit eye and heavy brow
	draw_circle(Vector2(24, -90), 22.0, Color(1.0, 0.8, 0.2, 0.1))
	draw_circle(Vector2(24, -88), 13.0, Color(1.0, 0.8, 0.2, 0.16))
	var eye := PackedVector2Array([Vector2(4, -92), Vector2(34, -85), Vector2(31, -77), Vector2(8, -83)])
	fill(eye, Color("ffe23a"))
	fill(circ(Vector2(28, -83), 3.2, 8), Color("d11a2a"))
	outline(eye, INK, 2.5)
	var brow := PackedVector2Array([Vector2(-2, -100), Vector2(42, -91), Vector2(42, -84), Vector2(34, -86), Vector2(-2, -94)])
	fill(brow, INK)
	# torn black war flag
	var ant := PackedVector2Array([Vector2(-22, -104), Vector2(-26, -126), Vector2(-30, -150)])
	line_o(ant, Color("8670b8"), 2.5, 2.0)
	var flag := PackedVector2Array([Vector2(-30, -150), Vector2(-10, -156), Vector2(8, -152), Vector2(2, -146), Vector2(12, -140), Vector2(-8, -142), Vector2(-30, -136)])
	shaded(flag, Color("2a1838"), Color("160a24"), Color("8a60b8"), 2.5, 3.0)
	fill(circ(Vector2(-14, -147), 3.5, 8), Color("ffe23a"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ------------------------------------------------------------ SHELL + FX GLOW
func draw_shell() -> void:
	var p := shell_pos(0.4)
	for g in [[44.0, 0.12], [30.0, 0.2], [20.0, 0.3]]:
		draw_circle(p, g[0], Color(1.0, 0.8, 0.3, g[1]))
	var old := ld
	ld = Vector2(0.75, -0.66).normalized()
	shaded(circ(p, 11.0, 20), Color("4a3a78"), Color("1c1038"), Color("ffcf6a"), 3.5, 3.5)
	fill(circ(p + Vector2(4, -4), 2.6, 8), Color("fff6c0"))
	ld = old

# Cartoon cloud blob: scalloped outline (cusps between lobes), so it reads as puffy, not a circle.
func lumpy(c: Vector2, r: float, seed_i: int, lobes := 7, n := 56) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	var ph := rng.randf() * TAU
	var amp := rng.randf_range(0.1, 0.16)
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		var rr := r * (1.0 - amp + amp * 1.6 * absf(sin(a * lobes * 0.5 + ph)))
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts

# Shaded blob: base, shadow crescent away from the sun, optional underglow crescent (lit by the fire), warm rim, ink outline.
func puff(c: Vector2, r: float, seed_i: int, tones: Array, ow := 4.0, lobes := 7) -> PackedVector2Array:
	var pts := lumpy(c, r, seed_i, lobes)
	var d := r * 0.26
	fill(pts, tones[0])
	fill_many(Geometry2D.clip_polygons(pts, shifted(pts, ld * d)), tones[1])
	if tones.size() > 3:
		fill_many(Geometry2D.clip_polygons(pts, shifted(pts, Vector2(0, -d * 1.1))), tones[3])
	fill_many(Geometry2D.clip_polygons(pts, shifted(pts, -ld * d * 0.6)), tones[2])
	outline(pts, INK, ow)
	return pts

func tongue(base: Vector2, deg: float, length: float, w: float, tones: Array, ow := 4.0, bend := 0.25) -> void:
	var d := Vector2.from_angle(deg_to_rad(deg))
	var n := d.orthogonal()
	var pts := PackedVector2Array([base - n * w, base + d * length * 0.45 - n * w * 1.15, base + d * length * 0.8 + n * w * (0.5 + bend * 2.0), base + d * length + n * w * bend * 3.0, base + d * length * 0.62 + n * w * 0.9, base + d * length * 0.4 + n * w * 1.25, base + n * w])
	pts = chaikin(pts, 2)
	fill(pts, tones[0])
	fill_many(Geometry2D.clip_polygons(pts, shifted(pts, ld * w * 0.45)), tones[1])
	fill_many(Geometry2D.clip_polygons(pts, shifted(pts, -ld * w * 0.3)), tones[2])
	outline(pts, INK, ow)

func draw_boom() -> void:
	if crater_x < 0.0:
		return
	ld = Vector2(0.75, -0.66).normalized()
	var e := boom_world()
	var c0 := e + Vector2(-22, -116)
	var smoke := [Color("7d5ca0"), Color("3b2566"), Color("ffb48a"), Color(1.0, 0.5, 0.2, 0.5)]
	var smoke_hi := [Color("8f6cae"), Color("42296e"), Color("ffc8a0")]
	# smoke column, rear puffs (highest) first; low ones glow from the fire beneath
	for p in [[Vector2(-64, -350), 42.0, 21, 2], [Vector2(14, -346), 38.0, 22, 2], [Vector2(-30, -304), 60.0, 23, 2], [Vector2(-96, -266), 48.0, 24, 2], [Vector2(20, -262), 48.0, 25, 1], [Vector2(-44, -226), 56.0, 26, 1], [Vector2(-102, -196), 42.0, 27, 1], [Vector2(16, -194), 38.0, 28, 1]]:
		puff(e + p[0], p[1], p[2], smoke if p[3] == 1 else smoke_hi, 4.0 if p[3] == 1 else 3.5)
	# shockwave ring lying on the ground plane (front arc over the crater lip)
	var ring_c := Vector2(crater_x, surface(crater_x + crater_r * 1.3) - 2.0)
	var ring := PackedVector2Array()
	for i in 49:
		var a := PI * 0.04 + i * PI * 0.92 / 48.0
		ring.append(ring_c + Vector2(cos(a) * 128.0, sin(a) * 24.0))
	draw_polyline(ring, INK, 15.0, true)
	draw_polyline(ring, Color("ffe6bc"), 8.0, true)
	draw_polyline(shifted(ring, Vector2(0, -2.0)), Color("ffffff"), 2.5, true)
	# ground dust kicked out sideways
	var dust := [Color("f0a070"), Color("a8506e"), Color("ffe0b0")]
	for dd in [[-150, 22.0, 31], [-112, 15.0, 32], [-196, 13.0, 33]]:
		var px: float = e.x + dd[0]
		var pc := Vector2(px, surface(px) - dd[1] * 0.4)
		var dp := lumpy(pc, dd[1], dd[2], 5, 36)
		var flat := PackedVector2Array()
		for q in dp:
			flat.append(pc + (q - pc) * Vector2(1.5, 0.75))
		fill(flat, dust[0])
		fill_many(Geometry2D.clip_polygons(flat, shifted(flat, ld * dd[1] * 0.3)), dust[1])
		fill_many(Geometry2D.clip_polygons(flat, shifted(flat, -ld * dd[1] * 0.2)), dust[2])
		outline(flat, INK, 3.0)
	# flame tongues behind the fireball
	var fl := [Color("ff5a26"), Color("b82a3c"), Color("ffa040")]
	for t in [[-98.0, 140.0, 34.0], [-62.0, 118.0, 30.0], [-134.0, 118.0, 30.0], [-28.0, 90.0, 24.0], [-168.0, 88.0, 24.0]]:
		tongue(c0 + Vector2.from_angle(deg_to_rad(t[0])) * 34.0, t[0], t[1], t[2], fl, 4.5)
	# fireball: layered, hot centre offset toward the sun side
	puff(c0, 86.0, 41, [Color("e8362e"), Color("8c1c46"), Color("ff9a40")], 5.5, 9)
	puff(c0 + Vector2(5, -6), 68.0, 42, [Color("ff6a22"), Color("d83a22"), Color("ffb038")], 0.0, 9)
	puff(c0 + Vector2(9, -11), 46.0, 43, [Color("ffa42c"), Color("f0661e"), Color("ffe070")], 0.0, 8)
	puff(c0 + Vector2(12, -15), 26.0, 44, [Color("ffe070"), Color("ffb030"), Color("fff6c8")], 0.0, 6)
	puff(c0 + Vector2(14, -17), 12.0, 45, [Color("fffbe8"), Color("fff0a8"), Color.WHITE], 0.0, 5)
	for t in [[-96.0, 70.0, 16.0], [-66.0, 56.0, 12.0], [-124.0, 54.0, 12.0]]:
		tongue(c0 + Vector2(10, -14) + Vector2.from_angle(deg_to_rad(t[0])) * 22.0, t[0], t[1], t[2], [Color("ffd23a"), Color("ff9a2a"), Color("fff6b0")], 0.0)
	# flying dirt: ballistic arcs from the crater mouth, each with a motion streak behind it
	var o := e + Vector2(0, -26)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for ch in [[-104.0, 560.0, 0.42, 13.0], [-72.0, 520.0, 0.5, 10.0], [-132.0, 500.0, 0.48, 9.0], [-52.0, 470.0, 0.6, 14.0], [-152.0, 440.0, 0.62, 8.0], [-32.0, 430.0, 0.66, 9.0], [-86.0, 640.0, 0.38, 7.0], [-118.0, 600.0, 0.3, 6.0], [-168.0, 380.0, 0.74, 11.0], [-12.0, 400.0, 0.78, 8.0]]:
		var v: Vector2 = Vector2.from_angle(deg_to_rad(ch[0])) * ch[1]
		var t: float = ch[2]
		var pos: Vector2 = o + v * t + Vector2(0, 450.0 * t * t)
		var vel: Vector2 = v + Vector2(0, 900.0 * t)
		var sz: float = ch[3]
		var back: Vector2 = vel.normalized() * -1.0
		var nrm: Vector2 = back.orthogonal()
		var streak := PackedVector2Array([pos + back * (sz * 0.4) + nrm * sz * 0.8, pos + back * (sz * 5.5 + 0.03 * vel.length()), pos + back * (sz * 0.4) - nrm * sz * 0.8])
		fill(streak, Color(1.0, 0.72, 0.42, 0.5))
		var pts := PackedVector2Array()
		for i in 7:
			var ang := TAU * i / 7.0 + rng.randf_range(-0.3, 0.3)
			pts.append(pos + Vector2(cos(ang), sin(ang)) * sz * rng.randf_range(0.7, 1.15))
		shaded(pts, Color("d08650"), Color("6a2e50"), Color("ffc890"), 3.2, sz * 0.3)
		fill(circ(pos + Vector2(sz * 0.2, -sz * 0.25), maxf(sz * 0.1, 1.2), 6), Color(1, 0.9, 0.7, 0.8))

func draw_flash() -> void:
	if crater_x < 0.0:
		return
	var e := boom_world()
	var c0 := e + Vector2(-22, -116)
	for g in [[190.0, 0.06], [130.0, 0.09], [96.0, 0.11]]:
		draw_circle(c0, g[0], Color(1.0, 0.62, 0.25, g[1]))
	# thin impact rays fanning out from the core flash
	for i in 14:
		var a := deg_to_rad(-180.0 + i * 180.0 / 13.0 + sin(i * 2.3) * 5.0)
		var L := 170.0 + 70.0 * absf(sin(i * 1.9))
		var wdt := 0.045 + 0.02 * (i % 3)
		var d0 := Vector2.from_angle(a - wdt)
		var d1 := Vector2.from_angle(a + wdt)
		draw_polygon(PackedVector2Array([c0 + Vector2.from_angle(a) * 70.0, c0 + d0 * L, c0 + d1 * L]), PackedColorArray([Color(1, 0.95, 0.7, 0.4), Color(1, 0.6, 0.2, 0.0), Color(1, 0.6, 0.2, 0.0)]))
	# heat bloom inside the crater so the bowl glows
	draw_circle(Vector2(e.x, surface(e.x) - 6.0), 60.0, Color(1.0, 0.5, 0.15, 0.16))
	# sparks
	for sp in [[-110.0, 640.0, 0.30], [-80.0, 700.0, 0.26], [-140.0, 620.0, 0.34], [-60.0, 600.0, 0.4], [-165.0, 520.0, 0.42], [-20.0, 540.0, 0.45], [-95.0, 760.0, 0.22], [-125.0, 720.0, 0.2]]:
		var v: Vector2 = Vector2.from_angle(deg_to_rad(sp[0])) * sp[1]
		var t: float = sp[2]
		var pos: Vector2 = e + Vector2(0, -26) + v * t + Vector2(0, 450.0 * t * t)
		var vel: Vector2 = v + Vector2(0, 900.0 * t)
		draw_line(pos - vel * 0.045, pos, Color(1.0, 0.85, 0.4, 0.95), 3.5, true)
		draw_circle(pos, 2.6, Color(1.0, 0.97, 0.8, 1.0))

# ------------------------------------------------------------ FOREGROUND (near layer: big, dark, soft-focus)
func soft_fill(pts: PackedVector2Array, col: Color, spread := 8.0) -> void:
	for k in [1.0, 0.62, 0.3]:
		for pc in Geometry2D.offset_polygon(pts, spread * k):
			fill(pc, Color(col, 0.17))
	fill(pts, col)

func fg_rim(pts: PackedVector2Array, d: float, col: Color) -> void:
	fill_many(Geometry2D.clip_polygons(pts, shifted(pts, -ld * d)), col)

func fg_rock(c: Vector2, r: float, seed_i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	var pts := PackedVector2Array()
	for i in 11:
		var a := TAU * i / 11.0
		pts.append(c + Vector2(cos(a) * r * rng.randf_range(0.82, 1.12), sin(a) * r * rng.randf_range(0.66, 0.95)))
	pts = chaikin(pts, 1)
	soft_fill(pts, Color("3a2360"), r * 0.07)
	fill_many(Geometry2D.clip_polygons(pts, shifted(pts, ld * r * 0.3)), Color("1c1038"))
	fg_rim(pts, r * 0.09, Color(1.0, 0.62, 0.36, 0.85))
	var facet := PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.1), c + Vector2(-r * 0.1, -r * 0.55), c + Vector2(r * 0.2, -r * 0.2), c + Vector2(-r * 0.2, r * 0.1)])
	fill(facet, Color(1.0, 0.6, 0.4, 0.12))

func fg_blade(base: Vector2, h: float, lean: float, w: float, col: Color) -> void:
	var l := PackedVector2Array()
	var rgt := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		var ctr := base + Vector2(lean * t * t, -h * t)
		var hw := w * sin(PI * clampf(t * 0.92 + 0.08, 0.0, 1.0)) + 0.5
		l.append(ctr + Vector2(-hw, 0))
		rgt.append(ctr + Vector2(hw, 0))
	rgt.reverse()
	l.append_array(rgt)
	soft_fill(l, col, 4.0)

# Near layer: two big dark rises frame the lower corners (low in the middle so the HUD stays clear).
static func fg_y(x: float) -> float:
	var left := pow(maxf(0.0, 1.0 - (x + 30.0) / 400.0), 1.6) * 150.0
	var right := pow(maxf(0.0, (x - 880.0) / 430.0), 1.6) * 160.0
	return 724.0 - left - right + 7.0 * sin(x * 0.012 + 1.0)

func draw_foreground() -> void:
	ld = Vector2(0.7, -0.7).normalized()
	var dark := Color("1f1238")
	var gm := PackedVector2Array()
	for x in range(-30, int(W) + 40, 16):
		gm.append(Vector2(x, fg_y(x)))
	gm.append(Vector2(W + 40, H + 60))
	gm.append(Vector2(-30, H + 60))
	soft_fill(gm, Color("2a1848"), 8.0)
	fg_rim(gm, 6.0, Color(1.0, 0.6, 0.35, 0.5))
	# wreck: a cannon barrel planted in the left rise
	var bo := Vector2(70, fg_y(70) + 70.0)
	var bd := Vector2.from_angle(deg_to_rad(-62.0))
	var bn := bd.orthogonal()
	var bar := PackedVector2Array([bo + bn * 38.0, bo + bd * 250.0 + bn * 28.0, bo + bd * 264.0 + bn * 6.0, bo + bd * 248.0 - bn * 24.0, bo - bn * 42.0])
	soft_fill(bar, Color("3a2362"), 6.0)
	for bt in [0.22, 0.58, 0.92]:
		var bp: Vector2 = bo + bd * 250.0 * bt
		draw_line(bp + bn * (36.0 - 9.0 * bt), bp - bn * (34.0 - 11.0 * bt), Color("1c1038"), 8.0, true)
	fg_rim(bar, 6.0, Color(1.0, 0.62, 0.36, 0.7))
	# half-buried cog in the right rise
	var cc := Vector2(1150, fg_y(1150) + 60.0)
	var cog := gear_pts(cc, 118.0, 12)
	soft_fill(cog, Color("3a2362"), 6.0)
	draw_arc(cc, 72.0, 0, TAU, 40, Color("1c1038"), 12.0, true)
	fg_rim(cog, 6.0, Color(1.0, 0.62, 0.36, 0.7))
	for r in [[Vector2(20, fg_y(20) + 70.0), 138.0, 11], [Vector2(235, fg_y(235) + 52.0), 70.0, 12], [Vector2(1262, fg_y(1262) + 74.0), 140.0, 13], [Vector2(1040, fg_y(1040) + 52.0), 66.0, 14], [Vector2(660, fg_y(660) + 66.0), 62.0, 15]]:
		fg_rock(r[0], r[1], r[2])
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for cl in [[-10.0, 300.0, 10, 1.0], [980.0, 1290.0, 11, 1.0], [300.0, 980.0, 12, 0.3]]:
		for i in cl[2]:
			var bx: float = rng.randf_range(cl[0], cl[1])
			var h: float = rng.randf_range(70.0, 150.0) * cl[3]
			var lean := rng.randf_range(-20.0, 20.0) + (50.0 if bx > 640.0 else -44.0)
			var col := dark.lerp(Color("123c4a"), rng.randf() * 0.8)
			fg_blade(Vector2(bx, fg_y(bx) + 14.0), h, lean, rng.randf_range(7.0, 12.0), col)
	for f in [[84, 520], [226, 600], [1214, 500], [1100, 590], [1262, 470]]:
		draw_circle(Vector2(f[0], f[1]), 9.0, Color(1.0, 0.8, 0.4, 0.14))
		draw_circle(Vector2(f[0], f[1]), 3.2, Color(1.0, 0.9, 0.55, 0.85))

# ------------------------------------------------------------ LIGHT + GRADE
func draw_rays() -> void:
	for i in 11:
		var a := deg_to_rad(112.0 + i * 8.5)
		var wide := 0.035 + 0.02 * (i % 3)
		var p0 := SUN
		var p1 := SUN + Vector2.from_angle(a - wide) * 1500.0
		var p2 := SUN + Vector2.from_angle(a + wide) * 1500.0
		var c0 := Color(1.0, 0.75, 0.4, 0.03 + 0.01 * (i % 2))
		draw_polygon(PackedVector2Array([p0, p1, p2]), PackedColorArray([c0, Color(c0, 0.0), Color(c0, 0.0)]))

# ------------------------------------------------------------ HUD
func panel(r: Rect2, accent: Color) -> void:
	ld = Vector2(0.4, -0.9).normalized()
	fill(rrect_pts(Rect2(r.position + Vector2(0, 6), r.size), 16.0), Color(0.05, 0.0, 0.1, 0.4))
	shaded(rrect_pts(r, 16.0), Color("3c2358"), Color("26143e"), Color("7a56a0"), 4.0, 6.0)
	var ip := rrect_pts(r.grow(-6.0), 11.0)
	ip.append(ip[0])
	draw_polyline(ip, Color(accent, 0.75), 2.0, true)

func bar(r: Rect2, frac: float, col: Color, col_d: Color) -> void:
	shaded(rrect_pts(r, r.size.y / 2.0), Color("150a28"), Color("0c0518"), Color("3a2458"), 3.5, 3.0)
	var inner := Rect2(r.position + Vector2(3, 3), Vector2((r.size.x - 6.0) * frac, r.size.y - 6.0))
	var pts := rrect_pts(inner, inner.size.y / 2.0)
	old_ld_fill(pts, col, col_d)
	for i in range(1, 10):
		draw_line(Vector2(r.position.x + 3 + (r.size.x - 6) * i / 10.0, r.position.y + 4), Vector2(r.position.x + 3 + (r.size.x - 6) * i / 10.0, r.end.y - 4), Color(0.08, 0.02, 0.18, 0.55), 2.0)

func old_ld_fill(pts: PackedVector2Array, col: Color, col_d: Color) -> void:
	fill(pts, col)
	fill_many(Geometry2D.clip_polygons(pts, shifted(pts, Vector2(0, -4.0))), col_d)
	var hi := PackedVector2Array()
	for p in pts:
		hi.append(Vector2(p.x, lerpf(p.y, pts[0].y, 0.0)))
	var b := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		b = b.expand(p)
	fill_many(clip_to(pts, rect_pts(Rect2(b.position.x, b.position.y, b.size.x, b.size.y * 0.38))), Color(1, 1, 1, 0.3))

func portrait(c: Vector2, enemy: bool) -> void:
	ld = Vector2(0.6, -0.8).normalized()
	var pl := Color("e0475a") if enemy else Color("30d3c1")
	shaded(circ(c, 25.0, 28), pl, pl.darkened(0.4), pl.lightened(0.5), 4.0, 5.0)
	if enemy:
		var eye := PackedVector2Array([c + Vector2(-16, -6), c + Vector2(15, 1), c + Vector2(12, 8), c + Vector2(-12, 3)])
		fill(eye, Color("ffe23a"))
		fill(PackedVector2Array([c + Vector2(-18, -13), c + Vector2(18, -2), c + Vector2(18, 1), c + Vector2(-18, -8)]), INK)
		outline(eye, INK, 2.0)
	else:
		fill(circ(c + Vector2(2, 1), 13.0, 18), Color("fffaf0"))
		fill(circ(c + Vector2(6, 2), 6.5, 12), Color("1c1038"))
		fill(circ(c + Vector2(8, -1), 2.2, 8), Color.WHITE)
		outline(circ(c + Vector2(2, 1), 13.0, 18), INK, 2.5)

func hp_panel(r: Rect2, name_s: String, hp: String, frac: float, enemy: bool) -> void:
	panel(r, Color("ff6a7a") if enemy else Color("5af0dc"))
	portrait(Vector2(r.position.x + 44, r.position.y + 42), enemy)
	txt(name_s, Vector2(r.position.x + 120, r.position.y + 24), 18, Color("ffd24a"), 6)
	txt(hp, Vector2(r.end.x - 52, r.position.y + 24), 16, CREAM, 6)
	var col := Color("ff5a5e") if enemy else Color("5ee890")
	var cold := Color("b82e4a") if enemy else Color("1f9a70")
	bar(Rect2(r.position.x + 78, r.position.y + 42, r.size.x - 96, 24), frac, col, cold)

func draw_hud() -> void:
	hp_panel(Rect2(22, 20, 290, 80), "BISCUIT", "82/100", 0.82, false)
	hp_panel(Rect2(968, 20, 290, 80), "BRUTE", "38/100", 0.38, true)
	# banner
	ld = Vector2(0.4, -0.9).normalized()
	for s in [-1.0, 1.0]:
		var tail := PackedVector2Array([Vector2(640 + s * 128, 24), Vector2(640 + s * 190, 24), Vector2(640 + s * 170, 46), Vector2(640 + s * 190, 68), Vector2(640 + s * 128, 68)])
		shaded(tail, Color("e8841f"), Color("a8481c"), Color("ffc860"), 4.0, 4.0)
	fill(rrect_pts(Rect2(496, 20, 288, 62), 18.0), Color(0.05, 0, 0.1, 0.35))
	shaded(rrect_pts(Rect2(496, 14, 288, 62), 18.0), Color("ffbf3a"), Color("e8801c"), Color("fff2a8"), 5.0, 8.0)
	txt("YOUR TURN", Vector2(640, 46), 28, CREAM, 10)
	panel(Rect2(562, 88, 156, 36), Color("ffd24a"))
	txt("TURN 7", Vector2(640, 107), 15, Color("ffd24a"), 6)
	draw_wind()
	draw_gauge()

func draw_wind() -> void:
	panel(Rect2(498, 624, 284, 78), Color("5af0dc"))
	# windsock
	var o := Vector2(540, 664)
	draw_line(o + Vector2(0, 26), o + Vector2(0, -26), INK, 6.0)
	draw_line(o + Vector2(0, 26), o + Vector2(0, -26), Color("c8c0e8"), 3.0)
	for i in 4:
		var x0 := 4.0 + i * 10.0
		var h0 := 16.0 - i * 3.2
		var h1 := 16.0 - (i + 1) * 3.2
		var seg := PackedVector2Array([o + Vector2(x0, -26 - h0 / 2.0 + i * 1.5), o + Vector2(x0 + 10, -26 - h1 / 2.0 + (i + 1) * 1.5 + 2), o + Vector2(x0 + 10, -26 + h1 / 2.0 + (i + 1) * 1.5 + 2), o + Vector2(x0, -26 + h0 / 2.0 + i * 1.5)])
		fill(seg, Color("ff7a3a") if i % 2 == 0 else CREAM)
		outline(seg, INK, 2.5)
	txt("WIND", Vector2(640, 646), 16, Color("a8e8ff"), 6)
	for i in 6:
		var x := 596.0 + i * 24.0
		var chev := PackedVector2Array([Vector2(x, 662), Vector2(x + 12, 662), Vector2(x + 22, 674), Vector2(x + 12, 686), Vector2(x, 686), Vector2(x + 10, 674)])
		var lit := i < 4
		fill(chev, Color("5ae8ff") if lit else Color("2a1e4a"))
		outline(chev, INK, 2.5)
		if lit:
			fill(PackedVector2Array([Vector2(x + 2, 664), Vector2(x + 11, 664), Vector2(x + 14, 668), Vector2(x + 5, 668)]), Color(1, 1, 1, 0.5))
	txt("4", Vector2(748, 664), 34, Color("fff0d0"), 9)

func degree_sign(c: Vector2, r: float, col: Color) -> void:
	draw_arc(c + Vector2(0, 2.0), r, 0.0, TAU, 20, Color(0.05, 0.0, 0.1, 0.55), 6.0, true)
	draw_arc(c, r, 0.0, TAU, 20, INK, 6.5, true)
	draw_arc(c, r, 0.0, TAU, 20, col, 3.0, true)

# Aim gauge in the HUD's own language: dark violet plate with a light rim, notched like the health bars,
# gold segments for the filled angle, round gold knob, and a panel badge for the readout.
func draw_gauge() -> void:
	var c := pivot_world()
	var r := 122.0
	var a0 := -PI / 2.0
	draw_arc(c, r, a0, 0.0, 48, Color(0.05, 0, 0.1, 0.4), 30.0, true)
	draw_arc(c + Vector2(0, 4), r, a0, 0.0, 48, Color(0.05, 0, 0.1, 0.35), 30.0, true)
	draw_arc(c, r, a0, 0.0, 48, INK, 30.0, true)
	draw_arc(c, r + 2.0, a0, 0.0, 48, Color("3c2358"), 22.0, true)
	draw_arc(c, r + 9.5, a0 + 0.02, -0.02, 48, Color("7a56a0"), 2.5, true)
	draw_arc(c, r - 10.0, a0 + 0.04, -0.04, 48, Color(Color("5af0dc"), 0.7), 2.0, true)
	var ang := deg_to_rad(player_ang)
	for i in 18:
		var s0 := -deg_to_rad(i * 5.0) - 0.0
		var s1 := -deg_to_rad((i + 1) * 5.0)
		var seg_hi := -deg_to_rad(i * 5.0 + 2.5)
		var filled := i * 5.0 + 2.5 <= player_ang
		var half := i * 5.0 < player_ang and not filled
		draw_arc(c, r, s1 + 0.03, s0 - 0.03, 6, Color("ffbf3a") if filled or half else Color("1a0f34"), 14.0, true)
		if filled or half:
			draw_arc(c, r - 3.0, s1 + 0.05, s0 - 0.05, 6, Color("fff0a0"), 3.5, true)
			draw_arc(c, r + 4.5, s1 + 0.05, s0 - 0.05, 6, Color("e8801c"), 3.0, true)
	for a in [0, 30, 60, 90]:
		var dd := Vector2.from_angle(-deg_to_rad(a))
		draw_line(c + dd * (r + 18), c + dd * (r + 25), INK, 6.0, true)
		draw_line(c + dd * (r + 18), c + dd * (r + 24), Color("ffe6bc"), 3.0, true)
	var d := Vector2.from_angle(-ang)
	for i in 7:
		draw_circle(muzzle_world() + d * (24.0 + i * 20.0), 3.2 - i * 0.2, Color(1, 0.95, 0.7, 0.9 - i * 0.1))
	var tip := c + d * r
	ld = Vector2(0.6, -0.8).normalized()
	shaded(circ(tip, 14.0, 20), Color("ffd24a"), Color("e8801c"), Color("fff6c0"), 4.0, 4.0)
	fill(circ(tip + Vector2(1, 0), 5.0, 12), Color("2a1e4a"))
	var lab := c + Vector2.from_angle(-deg_to_rad(player_ang + 12.0)) * (r + 52.0)
	panel(Rect2(lab.x - 44, lab.y - 20, 88, 40), Color("ffd24a"))
	var tw := font.get_string_size("50", HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	txt("50", lab + Vector2(-9, 1), 22, Color("ffd24a"), 7)
	degree_sign(lab + Vector2(-9 + tw / 2.0 + 7.5, -7), 4.2, Color("ffd24a"))
	var base := tank_base(player_x)
	var pr := Rect2(base.x - 84, base.y + 30, 168, 28)
	shaded(rrect_pts(pr, 14.0), Color("150a28"), Color("0c0518"), Color("3a2458"), 4.0, 3.0)
	var fr := Rect2(pr.position + Vector2(4, 4), Vector2(160.0 * 0.72, 20))
	var fp := rrect_pts(fr, 10.0)
	fill(fp, Color("ff8a2a"))
	fill_many(clip_to(fp, rect_pts(Rect2(fr.position.x, fr.position.y, fr.size.x * 0.5, fr.size.y))), Color("ffc23a"))
	fill_many(clip_to(fp, rect_pts(Rect2(fr.position.x, fr.position.y, fr.size.x, fr.size.y * 0.4))), Color(1, 1, 1, 0.3))
	txt("POWER 72", pr.get_center(), 13, CREAM, 5)
