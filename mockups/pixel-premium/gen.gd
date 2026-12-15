extends RefCounted
# Generates the whole 640x360 scene as one pixel buffer: sky, parallax, strata terrain, tanks (shaded
# from per-shape normals + rim light + selective outline), shadows, explosion, shell. Baked lighting.

const W := 640
const H := 360
const SUN := Vector2(0.88, -0.47)  # unit-ish direction TOWARD the sun (right, slightly up)
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

var closeup := false
var player_x := 150
var enemy_x := 472
var crater_x := 372
var player_ang := 38.0
var enemy_ang := 28.0

var px := PackedColorArray()
var h0 := PackedFloat32Array()
var solid := PackedByteArray()
var dist := PackedFloat32Array()
var nz := FastNoiseLite.new()
var nz2 := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var sun_pos := Vector2(585, 226)
var glows: Array = []  # [pos, radius, color, strength]
var ex_pos := Vector2.ZERO
var player_pos := Vector2.ZERO
var enemy_pos := Vector2.ZERO
var muzzle := Vector2.ZERO
var shell_pos := Vector2.ZERO

func bay(x: int, y: int) -> float:
	return (BAYER[(y & 3) * 4 + (x & 3)] + 0.5) / 16.0

func put(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		px[y * W + x] = c

func getc(x: int, y: int) -> Color:
	return px[clampi(y, 0, H - 1) * W + clampi(x, 0, W - 1)]

func mix(x: int, y: int, c: Color, a: float) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		px[y * W + x] = px[y * W + x].lerp(c, clampf(a, 0.0, 1.0))

func dmix(x: int, y: int, c: Color, a: float) -> void:  # dithered (pixel-style) translucency
	if a > bay(x, y):
		put(x, y, c)

func ramp(sh: String, mid: String, li: String) -> Array:
	var s := Color(sh)
	var m := Color(mid)
	var l := Color(li)
	return [s, s.lerp(m, 0.55), m, m.lerp(l, 0.55), l]

func pick(r: Array, v: float, x: int, y: int, amp := 0.28) -> Color:
	return r[clampi(int(v * 5.0 + (bay(x, y) - 0.5) * amp * 2.0), 0, 4)]

func gradient(stops: Array, t: float) -> Color:
	t = clampf(t, 0.0, 1.0)
	for i in stops.size() - 1:
		if t <= stops[i + 1][0]:
			var k: float = (t - stops[i][0]) / (stops[i + 1][0] - stops[i][0])
			return Color(stops[i][1]).lerp(Color(stops[i + 1][1]), k)
	return Color(stops[stops.size() - 1][1])

func surf(x: float) -> float:  # original (uncarved) surface height with tank pads
	var xi := clampi(int(x), 0, W - 1)
	return h0[xi]

# ============================================================== top level
func build() -> void:
	nz.seed = 7
	nz.frequency = 1.0
	nz.fractal_octaves = 3
	nz2.seed = 21
	nz2.frequency = 1.0
	rng.seed = 12
	px.resize(W * H)
	build_height()
	sky()
	mountains()
	terrain()
	props()
	player_pos = Vector2(player_x, surf(player_x))
	enemy_pos = Vector2(enemy_x, surf(enemy_x))
	tank_shadow(player_pos)
	tank_shadow(enemy_pos)
	draw_tank(false, player_pos, player_ang)
	draw_tank(true, enemy_pos, enemy_ang)
	if not closeup:
		glows.append([Vector2(crater_x, surf(crater_x) - 26), 85.0, Color(1.0, 0.5, 0.18), 0.5])
	apply_glows()
	if not closeup:
		trail_and_shell()
		explosion()
	vignette()

# ============================================================== height
func build_height() -> void:
	h0.resize(W)
	for x in W:
		var fx := float(x)
		var h := 262.0 - 26.0 * sin(fx * 0.0165 - 0.3) + 8.0 * sin(fx * 0.04 + 2.2) + 7.0 * nz2.get_noise_2d(fx * 0.03, 3.0) + 2.0 * nz2.get_noise_2d(fx * 0.11, 8.0)
		h0[x] = h
	for tx in [player_x, enemy_x]:  # flatten pads under tanks so tracks sit square
		var pad: float = h0[tx]
		for x in range(tx - 56, tx + 57):
			if x < 0 or x >= W:
				continue
			var w := 1.0 - smoothstep(34.0, 56.0, absf(x - tx))
			h0[x] = lerpf(h0[x], pad, w)

# ============================================================== sky
func sky() -> void:
	var stops := [[0.0, "#141c40"], [0.30, "#3b2f6e"], [0.52, "#8a4a86"], [0.70, "#d85f6a"], [0.86, "#f58f4f"], [1.0, "#ffcf7a"]]
	var bands := 22.0
	for y in H:
		for x in W:
			var t := float(y) / 250.0
			var d := Vector2(x, y).distance_to(sun_pos)
			t += 0.42 * exp(-d / 150.0) + 0.5 * exp(-d / 55.0)
			var b := floorf(t * bands + bay(x, y) * 0.95 - 0.1) / bands
			px[y * W + x] = gradient(stops, b + 0.5 / bands)
	# clouds: two stretched fbm layers, lit on the sun-facing edge
	for layer in 2:
		var yb := 70 + layer * 62
		var amp := 60.0 + layer * 20.0
		for y in range(yb - 44, yb + 60):
			for x in W:
				var dn := cloud_d(x, y, layer)
				if dn < 0.0:
					continue
				var dn2 := cloud_d(x + 3, y - 2, layer)
				var lit := dn - dn2
				var near_sun := exp(-absf(x - sun_pos.x) / 260.0)
				var c := Color("#6a3f7c").lerp(Color("#e0687e"), clampf(0.35 + y / 330.0, 0.0, 1.0))
				if lit > 0.012:
					c = Color("#f79a5a").lerp(Color("#ffc27a"), near_sun * (lit * 6.0))
				elif lit < -0.03:
					c = Color("#3d2c6a").lerp(Color("#5a3472"), near_sun)
				elif dn > 0.16:
					c = c.lerp(Color("#3d2c6a"), 0.5)
				put(x, y, c)
	# sun disc, partly behind the far ridge (drawn before mountains cover it)
	for y in range(-30, 31):
		for x in range(-30, 31):
			var r := sqrt(float(x * x + y * y))
			if r < 15.0:
				put(int(sun_pos.x) + x, int(sun_pos.y) + y, Color("#fff4c8") if r < 11.0 else Color("#ffe08a"))
			elif r < 24.0 and bay(x + 100, y + 100) < (24.0 - r) / 9.0 * 0.8:
				put(int(sun_pos.x) + x, int(sun_pos.y) + y, Color("#ffd27a"))

func cloud_d(x: int, y: int, layer: int) -> float:
	var yb := 70.0 + layer * 62.0
	var n := nz.get_noise_2d(x * (0.0045 + layer * 0.002), y * 0.020 + layer * 40.0) * 0.5 + 0.5
	var band := 1.0 - clampf(absf(y - yb) / (34.0 - layer * 6.0), 0.0, 1.0)
	return n * band - 0.30 if n * band > 0.30 else -1.0

# ============================================================== mountains
func ridge(x: int, base: float, amp: float, freq: float, seed_off: float) -> float:
	return base - amp * (nz.get_noise_2d(x * freq + seed_off, 7.0) * 0.5 + 0.5) - amp * 0.4 * nz2.get_noise_2d(x * freq * 2.7 + seed_off, 1.0)

func mountains() -> void:
	var layers := [
		{"base": 252.0, "amp": 78.0, "f": 0.0042, "off": 10.0, "top": "#b5668a", "bot": "#e6906e", "rim": "#ffd89a"},
		{"base": 270.0, "amp": 60.0, "f": 0.0062, "off": 90.0, "top": "#6a3f84", "bot": "#a05482", "rim": "#f9a977"},
		{"base": 290.0, "amp": 42.0, "f": 0.0090, "off": 200.0, "top": "#3a2a62", "bot": "#573a74", "rim": "#e98a6a"},
	]
	var li := 0
	for L in layers:
		var ys := PackedFloat32Array()
		ys.resize(W + 8)
		for x in W + 8:
			ys[x] = ridge(x, L["base"], L["amp"], L["f"], L["off"])
		for x in W:
			var top := int(ys[x])
			var facing := ys[mini(x + 3, W + 7)] - ys[maxi(x - 3, 0)]  # >0: slope faces the sun
			for y in range(top, H):
				var t := clampf(float(y - top) / 90.0, 0.0, 1.0)
				var tt := floorf(t * 6.0 + bay(x, y) * 0.9) / 6.0
				var c := Color(L["top"]).lerp(Color(L["bot"]), tt)
				var warm := exp(-absf(x - sun_pos.x) / 220.0) * 0.18 * (1.0 - t)
				c = c.lerp(Color("#ff9a5a"), warm)
				if y - top < 2 and facing > 0.5:
					c = Color(L["rim"])
				elif y - top < 1:
					c = c.lerp(Color(L["rim"]), 0.35)
				put(x, y, c)
		if li == 2:
			pines(ys)
		li += 1

func pines(ys: PackedFloat32Array) -> void:
	var x := 6
	while x < W:
		var hgt := rng.randi_range(12, 30)
		var base := int(ys[x]) + 3
		for r in hgt:
			var wdt := int(1.0 + float(r) / hgt * 5.0 * (1.0 if (r % 5) < 3 else 0.6))
			for dx in range(-wdt, wdt + 1):
				var c := Color("#1d1640")
				if dx >= wdt - 1 and r % 5 < 3:
					c = Color("#c86a6a")
				put(x + dx, base - hgt + r, c)
		put(x, base - hgt - 1, Color("#1d1640"))
		x += rng.randi_range(4, 15)

# ============================================================== terrain
func terrain() -> void:
	solid.resize(W * H)
	dist.resize(W * H)
	var ccx := float(crater_x)
	var ccy := surf(ccx) - 3.0
	for y in H:
		for x in W:
			var s := y >= h0[x]
			if not closeup or true:
				var q := Vector2((x - ccx) / 34.0, (y - ccy - 4.0) / 22.0)
				if q.length() < 1.0 + 0.12 * nz2.get_noise_2d(x * 0.35, y * 0.35):
					s = false
			solid[y * W + x] = 1 if s else 0
	chamfer()
	var rocks := make_stones()
	var speck := PackedByteArray()
	speck.resize(W * H)
	for i in W * H:
		speck[i] = rng.randi_range(0, 99)
	var R := {
		"grass": ramp("#14301f", "#4f9436", "#d6e46a"),
		"humus": ramp("#1c1320", "#5a3a2c", "#a46f45"),
		"clay": ramp("#2c1822", "#94532f", "#e5a057"),
		"rust": ramp("#2e1520", "#a03e26", "#f08a3c"),
		"sand": ramp("#2e2034", "#8a6a5c", "#d9b384"),
		"rock": ramp("#16142a", "#3e3a58", "#7c7490"),
		"deep": ramp("#0a0912", "#1e1c34", "#403e5e"),
		"stone": ramp("#221c2a", "#6e6672", "#d9c9b0"),
	}
	var ccv := Vector2(ccx, ccy)
	for y in H:
		for x in W:
			if solid[y * W + x] == 0:
				continue
			var d := dist[y * W + x]
			var s := float(y) - h0[x] + 0.05 * (x - 320.0) + 7.0 * nz.get_noise_2d(x * 0.012, y * 0.035)
			var key := "deep"
			var bound := 150.0
			var prev := 95.0
			if s < 4.0:
				key = "grass"
				bound = 4.0
				prev = -10.0
			elif s < 20.0:
				key = "humus"
				bound = 20.0
				prev = 4.0
			elif s < 46.0:
				key = "clay"
				bound = 46.0
				prev = 20.0
			elif s < 56.0:
				key = "rust"
				bound = 56.0
				prev = 46.0
			elif s < 100.0:
				key = "sand"
				bound = 100.0
				prev = 56.0
			elif s < 160.0:
				key = "rock"
				bound = 160.0
				prev = 100.0
			else:
				prev = 160.0
			var scorch := clampf(1.0 - (Vector2((x - ccx) / 34.0, (y - ccy - 4.0) / 22.0).length() - 1.0) * 2.6, 0.0, 1.0)
			if key == "grass" and (scorch > 0.0 or d > 5.0):
				key = "humus"
			var gx := dist[y * W + mini(x + 2, W - 1)] - dist[y * W + maxi(x - 2, 0)]
			var gy := dist[mini(y + 2, H - 1) * W + x] - dist[maxi(y - 2, 0) * W + x]
			var nv := Vector2(-gx, -gy)
			var lit := 0.0
			if nv.length() > 0.1:
				lit = nv.normalized().dot(SUN)
			var patch := nz2.get_noise_2d(x * 0.16, y * 0.16)
			var hsh := int(speck[y * W + x])
			var v := 0.40 + 0.13 * patch
			if hsh < 5:
				v += 0.2
			elif hsh > 94:
				v -= 0.16
			v += 0.5 * lit * exp(-d / 8.0) + 0.2 * exp(-d / 2.0)
			v -= 0.34 * smoothstep(0.0, 240.0, float(y) - h0[x])
			v += 0.16 * (float(int(floorf(s / 11.0)) % 2) - 0.5) if s > 56.0 else 0.0
			var sb := s - prev
			if sb < 1.2 and key != "grass":
				v += 0.2  # sunlit top edge of each bed
			elif sb < 3.0 and key != "grass":
				v -= 0.02
			elif bound - s < 2.5:
				v -= 0.16  # shaded underside
			var st := rocks[y * W + x] as int
			var col: Color
			if st >= 0:
				var sd: Array = stone_list[st]
				var nn := Vector2((x - sd[0]) / sd[2], (y - sd[1]) / sd[3])
				var sv := 0.55 + 0.36 * nn.dot(SUN) - 0.1 * nn.length()
				if nn.length() > 0.8:
					sv -= 0.25
				col = pick(R["stone"], sv - 0.3 * smoothstep(0.0, 240.0, float(y) - h0[x]), x, y, 0.05)
			else:
				var seam := fmod(s + 3.0 * nz.get_noise_2d(x * 0.03, 9.0) + 1000.0, 15.0)
				if seam < 1.0 and s > 56.0:
					v -= 0.2
				col = pick(R[key], v, x, y, 0.05)
			# sun-lit lip on grass / crest
			if key == "grass" and lit > 0.3 and d < 2.0:
				col = R["grass"][4]
			# scorch: soot + ember seam around the crater
			if scorch > 0.0:
				var k := scorch * (0.75 if patch > -0.2 else 0.95)
				col = col.lerp(Color("#150f16"), k)
				if scorch > 0.4 and d < 2.5 and hsh < 38:
					col = Color("#e0501f") if patch > 0.4 else Color("#8a2a1c")
			px[y * W + x] = col
	grass_blades()

var stone_list: Array = []

func make_stones() -> PackedInt32Array:
	var ids := PackedInt32Array()
	ids.resize(W * H)
	ids.fill(-1)
	for i in 70:
		var cx := rng.randf_range(0, W)
		var cy := h0[int(cx)] + rng.randf_range(6, 210)
		var rx := rng.randf_range(2.0, 6.5)
		var ry := rx * rng.randf_range(0.6, 0.9)
		stone_list.append([cx, cy, rx, ry])
		for y in range(int(cy - ry), int(cy + ry) + 1):
			for x in range(int(cx - rx), int(cx + rx) + 1):
				var q := Vector2((x - cx) / rx, (y - cy) / ry)
				if q.length() <= 1.0 and x >= 0 and x < W and y >= 0 and y < H:
					ids[y * W + x] = stone_list.size() - 1
	return ids

func chamfer() -> void:
	for i in W * H:
		dist[i] = 0.0 if solid[i] == 0 else 999.0
	for y in H:
		for x in W:
			var i := y * W + x
			if solid[i] == 0:
				continue
			var d := dist[i]
			if x > 0:
				d = minf(d, dist[i - 1] + 1.0)
			if y > 0:
				d = minf(d, dist[i - W] + 1.0)
				if x > 0:
					d = minf(d, dist[i - W - 1] + 1.4)
				if x < W - 1:
					d = minf(d, dist[i - W + 1] + 1.4)
			dist[i] = d
	for y in range(H - 1, -1, -1):
		for x in range(W - 1, -1, -1):
			var i := y * W + x
			if solid[i] == 0:
				continue
			var d := dist[i]
			if x < W - 1:
				d = minf(d, dist[i + 1] + 1.0)
			if y < H - 1:
				d = minf(d, dist[i + W] + 1.0)
				if x < W - 1:
					d = minf(d, dist[i + W + 1] + 1.4)
				if x > 0:
					d = minf(d, dist[i + W - 1] + 1.4)
			dist[i] = d

func grass_blades() -> void:
	var cols := [Color("#2f6a2f"), Color("#5a9a35"), Color("#93c441"), Color("#e7e36a")]
	var ccx := float(crater_x)
	for x in range(0, W):
		if absf(x - ccx) < 36.0:
			continue
		var top := int(h0[x])
		while top < H and solid[top * W + x] == 0:
			top += 1
		if top >= H or top < h0[x] - 2.0:
			continue
		if rng.randf() < 0.55:
			var hh := rng.randi_range(1, 3)
			for k in hh:
				var c: Color = cols[clampi(k + (1 if rng.randf() < 0.5 else 0), 0, 3)]
				if k == hh - 1 and SUN.x > 0 and rng.randf() < 0.5:
					c = cols[3]
				put(x, top - 1 - k, c)

# ============================================================== props
func props() -> void:
	# boulders half-buried near the surface, lit from the sun side
	var spots := [[78, 9, 8], [255, 6, 6], [330, 7, 7], [560, 8, 9]]
	for sp in spots:
		var cx: int = sp[0]
		var cy: float = h0[cx] - 1.0
		boulder(cx, cy, sp[1], sp[2])
	# dead tree on the left hill
	dead_tree(40, int(h0[40]) + 2)
	# splintered fence posts
	for fx in [215, 224, 233]:
		var top := int(h0[fx]) - 1
		for k in range(0, 9):
			put(fx, top - k, Color("#5a3a2c"))
			put(fx + 1, top - k, Color("#2c1c24"))
			if k > 5:
				put(fx - 1 + (k % 2), top - k, Color("#c88a50"))

func boulder(cx: int, cy: float, rx: int, ry: int) -> void:
	var r := ramp("#1c1626", "#6e6672", "#e0c8a8")
	for y in range(int(cy) - ry, int(cy) + 2):
		for x in range(cx - rx, cx + rx + 1):
			var q := Vector2(float(x - cx) / rx, (y - cy) / ry)
			if q.length() > 1.0:
				continue
			var v := 0.5 + 0.5 * q.dot(SUN) * 0.9 - 0.25 * q.length() + 0.12 * nz.get_noise_2d(x * 0.9, y * 0.9)
			put(x, y, pick(r, v, x, y, 0.15))
			if q.length() > 0.84 and q.dot(SUN) < 0.0:
				put(x, y, Color("#150f1c"))

func dead_tree(x0: int, y0: int) -> void:
	var dark := Color("#1a1228")
	var rim := Color("#f0a060")
	var branches := [[0, 0, -1, 38], [-1, 20, -8, 12], [0, 28, 9, 10], [-3, 12, 7, 12], [2, 31, -6, 8]]
	for b in branches:
		var bx: float = x0 + b[0]
		var by: float = y0 - b[1]
		var ex: float = bx + b[2]
		var ey: float = by - (b[3] if b[2] == -1 else b[3] * 0.7)
		var n := int(maxf(absf(ex - bx), absf(ey - by)))
		for i in n + 1:
			var t := float(i) / maxi(n, 1)
			var thick := 2 if (b[1] == 0 and t < 0.5) else 1
			var cx := int(lerpf(bx, ex, t))
			var cy := int(lerpf(by, ey, t))
			for k in thick:
				put(cx + k, cy, dark)
			put(cx + thick, cy, rim if rng.randf() < 0.7 else dark)

# ============================================================== shadows & glow
func tank_shadow(p: Vector2) -> void:
	for x in range(int(p.x) - 110, int(p.x) + 36):
		var along := (p.x + 36.0 - x) / 146.0
		var a := (1.0 - along) * 0.8 if x < p.x + 36 else 0.0
		if x > p.x - 6:
			a = 0.9
		for y in range(int(surf(x)) - 2, int(surf(x)) + 5):
			if y < H and solid[y * W + x] == 1:
				var yk := 1.0 - float(y - int(surf(x)) + 2) / 8.0
				var c := Color("#241830")
				if a * yk > bay(x, y):
					put(x, y, getc(x, y).lerp(c, 0.7))

func apply_glows() -> void:
	for g in glows:
		var p: Vector2 = g[0]
		var rad: float = g[1]
		var col: Color = g[2]
		for y in range(int(p.y - rad), int(p.y + rad)):
			for x in range(int(p.x - rad), int(p.x + rad)):
				var d := Vector2(x, y).distance_to(p)
				if d >= rad:
					continue
				var k: float = pow(1.0 - d / rad, 2.0) * g[3]
				var q := floorf(k * 5.0 + bay(x, y) * 0.9) / 5.0
				if q <= 0.0:
					continue
				var c := getc(x, y)
				put(x, y, Color(minf(c.r + col.r * q, 1.0), minf(c.g + col.g * q * 0.8, 1.0), minf(c.b + col.b * q * 0.5, 1.0)))

# ============================================================== tanks
const K := 1.4
const TW := 148
const TH := 100
const OX := 74
const OY := 92
const M_TRACK := 1
const M_WHEEL := 2
const M_HULL := 3
const M_HULL2 := 4
const M_STEEL := 5
const M_RUST := 6
const M_DIRT := 7
const M_EMIT := 8
const M_SKIN := 9
const M_LEATHER := 10
const M_GLASS := 11
const M_LINE := 12
const M_CREAM := 13
const M_RED := 14
const M_RIVET := 15

var tm := PackedInt32Array()
var tnx := PackedFloat32Array()
var tny := PackedFloat32Array()

func sc(v: float) -> int:
	return int(roundf(v * K))

func tpaint(lx: int, ly: int, mat: int, nx := 0.0, ny := 0.0) -> void:
	var xx := lx + OX
	var yy := ly + OY
	if xx < 0 or yy < 0 or xx >= TW or yy >= TH:
		return
	tm[yy * TW + xx] = mat
	tnx[yy * TW + xx] = nx
	tny[yy * TW + xx] = ny

func tget(lx: int, ly: int) -> int:
	var xx := lx + OX
	var yy := ly + OY
	if xx < 0 or yy < 0 or xx >= TW or yy >= TH:
		return 0
	return tm[yy * TW + xx]

func t_poly(pts: PackedVector2Array, mat: int, bevel := 2.6) -> void:
	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	var cen := Vector2.ZERO
	var spts := PackedVector2Array()
	for p in pts:
		spts.append(p * K)
	pts = spts
	for p in pts:
		mn = mn.min(p)
		mx = mx.max(p)
		cen += p
	cen /= pts.size()
	for y in range(int(mn.y) - 1, int(mx.y) + 2):
		for x in range(int(mn.x) - 1, int(mx.x) + 2):
			var q := Vector2(x + 0.5, y + 0.5)
			if not Geometry2D.is_point_in_polygon(q, pts):
				continue
			var best := 1e9
			var bn := Vector2.ZERO
			for i in pts.size():
				var a := pts[i]
				var b := pts[(i + 1) % pts.size()]
				var cp := Geometry2D.get_closest_point_to_segment(q, a, b)
				var dd := q.distance_to(cp)
				if dd < best:
					best = dd
					var e := (b - a).normalized()
					bn = Vector2(e.y, -e.x)
					if bn.dot((a + b) * 0.5 - cen) < 0.0:
						bn = -bn
			var w := clampf(1.0 - best / bevel, 0.0, 1.0)
			tpaint(x, y, mat, bn.x * w * 0.95, bn.y * w * 0.95)

func t_ell(cx: float, cy: float, rx: float, ry: float, mat: int, ymax := 1000.0, flat := 0.0) -> void:
	cx *= K
	cy *= K
	rx *= K
	ry *= K
	ymax = ymax * K if ymax < 999.0 else ymax
	for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
		for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
			if y > ymax:
				continue
			var q := Vector2((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry)
			if q.length() <= 1.0:
				tpaint(x, y, mat, q.x * (1.0 - flat), q.y * (1.0 - flat))

func t_rrect(x0: float, y0: float, x1: float, y1: float, rad: float, mat: int, bevel := 2.4) -> void:
	x0 *= K
	y0 *= K
	x1 *= K
	y1 *= K
	rad *= K
	var c := Vector2((x0 + x1) * 0.5, (y0 + y1) * 0.5)
	var hs := Vector2((x1 - x0) * 0.5, (y1 - y0) * 0.5)
	for y in range(int(y0) - 1, int(y1) + 2):
		for x in range(int(x0) - 1, int(x1) + 2):
			var q := Vector2(x + 0.5, y + 0.5) - c
			var sd := sdr(q, hs, rad)
			if sd > 0.0:
				continue
			var e := 0.6
			var g := Vector2(sdr(q + Vector2(e, 0), hs, rad) - sdr(q - Vector2(e, 0), hs, rad), sdr(q + Vector2(0, e), hs, rad) - sdr(q - Vector2(0, e), hs, rad))
			var w := clampf(1.0 + sd / bevel, 0.0, 1.0)
			var n := g.normalized() if g.length() > 0.001 else Vector2.ZERO
			tpaint(x, y, mat, n.x * w * 0.95, n.y * w * 0.95)

func sdr(q: Vector2, hs: Vector2, r: float) -> float:
	var d := q.abs() - hs + Vector2(r, r)
	return minf(maxf(d.x, d.y), 0.0) + d.max(Vector2.ZERO).length() - r

func t_bar(p0: Vector2, ang_deg: float, length: float, thick: float, mat: int) -> void:
	p0 *= K
	length *= K
	thick *= K
	var a := Vector2(cos(deg_to_rad(ang_deg)), -sin(deg_to_rad(ang_deg)))
	var perp := Vector2(a.y, -a.x)
	var p1 := p0 + a * length
	var mn := p0.min(p1) - Vector2(thick, thick)
	var mx := p0.max(p1) + Vector2(thick, thick)
	for y in range(int(mn.y), int(mx.y) + 1):
		for x in range(int(mn.x), int(mx.x) + 1):
			var q := Vector2(x + 0.5, y + 0.5) - p0
			var t := q.dot(a)
			var u := q.dot(perp)
			if t >= 0.0 and t <= length and absf(u) <= thick * 0.5:
				var k := u / (thick * 0.5)
				tpaint(x, y, mat, perp.x * k * 0.9, perp.y * k * 0.9)

func tank_ramps(brute: bool) -> Dictionary:
	var r := {
		M_TRACK: ramp("#0e0c14", "#2a232b", "#564a50"),
		M_WHEEL: ramp("#16141e", "#4c4a5a", "#a2a0ae"),
		M_STEEL: ramp("#1c1a28", "#6e7080", "#dcd6cc"),
		M_RUST: ramp("#2e1418", "#98441f", "#e8903c"),
		M_DIRT: ramp("#1e1418", "#4e3428", "#8a6040"),
		M_SKIN: ramp("#6a2f38", "#d3946e", "#f9cfa4"),
		M_LEATHER: ramp("#221418", "#5e3524", "#a96a38"),
		M_GLASS: ramp("#5a2c10", "#e0982c", "#fff0a0"),
		M_CREAM: ramp("#5a4a5c", "#e6d4b0", "#fff8de"),
		M_RED: ramp("#3a1020", "#b8342c", "#ff8250"),
		M_RIVET: ramp("#2a2230", "#9a8a8a", "#fff0c8"),
	}
	if brute:
		r[M_HULL] = ramp("#161422", "#4f4a62", "#9a96ae")
		r[M_HULL2] = ramp("#0f0d18", "#2c283a", "#58546c")
		r[M_RED] = ramp("#3a0e1a", "#b0302a", "#ff7a48")
	else:
		r[M_HULL] = ramp("#40253a", "#c58c45", "#f8dc92")
		r[M_HULL2] = ramp("#241a28", "#665638", "#a68a54")
	return r

func draw_tank(brute: bool, base: Vector2, ang: float) -> void:
	tm.resize(TW * TH)
	tm.fill(0)
	tnx.resize(TW * TH)
	tny.resize(TW * TH)
	tnx.fill(0.0)
	tny.fill(0.0)
	if brute:
		geo_brute(ang)
	else:
		geo_biscuit(ang)
	weather(brute)
	resolve(brute, base)

func rivets(pts: Array) -> void:
	for p in pts:
		tpaint(sc(p[0]), sc(p[1]), M_RIVET, 0.0, -0.5)

func vline(x: int, y0: int, y1: int, mat := M_LINE) -> void:
	x = sc(x)
	for y in range(sc(y0), sc(y1) + 1):
		if tget(x, y) in [M_HULL, M_HULL2, M_RED, M_STEEL]:
			tpaint(x, y, mat)

func hline(y: int, x0: int, x1: int, mat := M_LINE) -> void:
	y = sc(y)
	for x in range(sc(x0), sc(x1) + 1):
		if tget(x, y) in [M_HULL, M_HULL2, M_RED, M_STEEL]:
			tpaint(x, y, mat)

func running_gear(x0: int, x1: int, rwheel: float, big: float, nwheels: int) -> void:
	t_rrect(x0, -14, x1, -1, 5.5, M_TRACK)
	var span := float(x1 - x0 - 2 * big - 2.0)
	for i in nwheels:
		var cx := x0 + big + 1.0 + span * float(i) / (nwheels - 1)
		var r := big if (i == 0 or i == nwheels - 1) else rwheel
		t_ell(cx, -7.5, r, r, M_WHEEL)
		t_ell(cx, -7.5, 1.2, 1.2, M_RIVET, 1000.0, 0.6)
	for x in range(sc(x0) + 5, sc(x1) - 4):  # track links on the top and bottom runs
		if x % 4 == 0:
			tpaint(x, sc(-14), M_LINE)
			tpaint(x, -1, M_LINE)

func geo_biscuit(ang: float) -> void:
	running_gear(-27, 27, 3.4, 5.3, 6)
	t_poly(PackedVector2Array([Vector2(-29, -12), Vector2(-29, -16), Vector2(27, -16), Vector2(31, -12)]), M_HULL2, 2.0)
	t_poly(PackedVector2Array([Vector2(-27, -15), Vector2(-27, -24), Vector2(-21, -28), Vector2(16, -28), Vector2(27, -19), Vector2(27, -15)]), M_HULL)
	# exhaust, jerrycan
	t_rrect(-33, -29, -28, -21, 1.5, M_STEEL)
	t_rrect(-25, -35, -19, -27, 1.5, M_RED)
	t_bar(Vector2(12, -34), ang, 31, 4.2, M_STEEL)
	t_bar(Vector2(12 + cos(deg_to_rad(ang)) * 24, -34 - sin(deg_to_rad(ang)) * 24), ang, 7, 6.4, M_WHEEL)
	t_bar(Vector2(12 + cos(deg_to_rad(ang)) * 9, -34 - sin(deg_to_rad(ang)) * 9), ang, 3, 5.6, M_HULL2)
	t_ell(0, -33, 12.5, 10.0, M_HULL, -27.0)
	t_rrect(-13, -29, 13, -26, 1.2, M_HULL2, 1.5)
	t_rrect(8, -38, 15, -29, 2.0, M_HULL2)
	# commander peeking out of the hatch (goggles on the forehead)
	t_rrect(-9, -43, 1, -39, 1.5, M_HULL2)
	t_ell(-4, -44, 3.0, 3.2, M_SKIN)
	t_ell(-4, -46, 3.6, 2.0, M_LEATHER, -45.0)
	for gx in [-5, -3]:
		tpaint(sc(gx), sc(-44), M_GLASS)
		tpaint(sc(gx) + 1, sc(-44), M_GLASS)
	tpaint(sc(-2), sc(-42), M_LINE)
	# antenna + pennant
	t_bar(Vector2(-12, -36), 100.0, 22, 1.0, M_LINE)
	t_poly(PackedVector2Array([Vector2(-16, -58), Vector2(-9, -56), Vector2(-16, -54)]), M_RED, 0.5)
	# markings: roundel, stripe
	t_ell(-9, -21, 4.2, 4.2, M_CREAM, 1000.0, 0.7)
	t_ell(-9, -21, 2.0, 2.0, M_RED, 1000.0, 0.7)
	for y in range(sc(-27), sc(-16)):
		for x in range(sc(7), sc(11)):
			if tget(x, y) == M_HULL:
				tpaint(x, y, M_CREAM)
	vline(-17, -27, -16)
	vline(13, -27, -17)
	hline(-24, -26, -15)
	rivets([[-25, -18], [-25, -25], [-20, -26], [-3, -26], [4, -26], [15, -26], [24, -18], [-19, -16], [4, -16], [20, -16], [-3, -22], [3, -22]])
	rivets([[-10, -35], [8, -35], [-8, -28], [11, -28]])

func geo_brute(ang: float) -> void:
	running_gear(-32, 32, 3.8, 6.6, 6)
	# skirt armour plates with gaps
	t_poly(PackedVector2Array([Vector2(-31, -14), Vector2(-31, -26), Vector2(-24, -30), Vector2(20, -30), Vector2(32, -22), Vector2(32, -14)]), M_HULL2, 2.0)
	for xr in [[-30, -12], [-10, 10], [12, 30]]:
		t_rrect(xr[0], -26, xr[1], -15, 1.5, M_HULL, 2.2)
	# upper hull
	t_poly(PackedVector2Array([Vector2(-31, -27), Vector2(-31, -36), Vector2(-23, -40), Vector2(15, -40), Vector2(29, -30), Vector2(29, -27)]), M_HULL)
	# spikes
	t_poly(PackedVector2Array([Vector2(32, -29), Vector2(43, -23), Vector2(32, -17)]), M_STEEL, 3.0)
	t_poly(PackedVector2Array([Vector2(-31, -28), Vector2(-38, -23), Vector2(-31, -18)]), M_STEEL, 3.0)
	t_rrect(-28, -49, -23, -38, 1.5, M_STEEL)  # stack
	t_rrect(-29, -51, -22, -48, 1.0, M_LINE)
	t_bar(Vector2(19, -44), ang, 33, 6.2, M_STEEL)
	t_bar(Vector2(19 + cos(deg_to_rad(ang)) * 26, -44 - sin(deg_to_rad(ang)) * 26), ang, 8, 9.0, M_WHEEL)
	t_bar(Vector2(19 + cos(deg_to_rad(ang)) * 10, -44 - sin(deg_to_rad(ang)) * 10), ang, 3, 8.0, M_HULL2)
	t_poly(PackedVector2Array([Vector2(-15, -39), Vector2(-17, -49), Vector2(-9, -56), Vector2(11, -56), Vector2(18, -49), Vector2(18, -39)]), M_HULL, 3.0)
	t_rrect(13, -54, 22, -40, 2.0, M_HULL2)
	# eye slit + brow: the personality
	t_bar(Vector2(1, -48), 0.0, 11, 2.4, M_EMIT)
	t_poly(PackedVector2Array([Vector2(-1, -52), Vector2(13, -49.5), Vector2(13, -51.5), Vector2(-1, -54)]), M_LINE, 0.1)
	# red war stripes on skirts, skull on turret
	for y in range(sc(-26), sc(-14)):
		for x in range(sc(-30), sc(30)):
			if tget(x, y) == M_HULL and x > sc(-10) and x < sc(10):
				tpaint(x, y, M_RED, tnx[(y + OY) * TW + x + OX], tny[(y + OY) * TW + x + OX])
	var sk := ["01110", "11111", "10101", "01110", "01010"]
	for r in 5:
		for c in 5:
			if sk[r][c] == "1":
				tpaint(sc(-12) + c, sc(-47) + r, M_CREAM, 0.0, 0.0)
	for x in [-10, 10]:
		vline(x, -39, -16)
	vline(11, -39, -30)
	hline(-30, -22, 28)
	rivets([[-29, -17], [-12, -17], [-9, -17], [9, -17], [13, -17], [29, -17], [-29, -25], [-12, -25], [-9, -25], [9, -25], [13, -25], [29, -25], [-20, -38], [0, -38], [10, -38], [-10, -43], [15, -43], [-14, -50], [15, -52]])

func weather(brute: bool) -> void:
	for ly in range(-90, 2):
		for lx in range(-72, 72):
			var m := tget(lx, ly)
			if m == 0:
				continue
			var n := nz.get_noise_2d(lx * 1.4 + (80 if brute else 0), ly * 1.4)
			var n2 := nz2.get_noise_2d(lx * 0.35 + 7.0, ly * 0.35)
			var edge := tget(lx, ly - 1) == 0 or tget(lx - 1, ly) == 0 or tget(lx + 1, ly) == 0 or tget(lx, ly + 1) == 0
			var nxv := tnx[(ly + OY) * TW + lx + OX]
			var nyv := tny[(ly + OY) * TW + lx + OX]
			if m in [M_HULL, M_HULL2, M_STEEL]:
				if n2 > (0.12 if brute else 0.3) and ly > sc(-30):
					tpaint(lx, ly, M_RUST, nxv, nyv)
				elif edge and n > 0.15:
					tpaint(lx, ly, M_STEEL, nxv, nyv)  # chipped paint down to bare metal
				elif n > 0.9:
					tpaint(lx, ly, M_RUST, nxv, nyv)
			if ly > sc(-10) and m in [M_TRACK, M_WHEEL, M_HULL, M_HULL2, M_RUST]:
				if n2 + (ly + sc(10)) * -0.05 > 0.08 or (ly > -5 and n > -0.2):
					tpaint(lx, ly, M_DIRT, nxv, nyv)

func resolve(brute: bool, base: Vector2) -> void:
	var f := -1 if brute else 1
	var rr := tank_ramps(brute)
	var lvec := Vector3(0.78 * f, -0.55, 0.45).normalized()
	var out := PackedColorArray()
	out.resize(TW * TH)
	out.fill(Color(0, 0, 0, 0))
	var rim_w := 2 if brute else 1
	var emits: Array = []
	for yy in TH:
		for xx in TW:
			var i := yy * TW + xx
			var m := tm[i]
			var lx := xx - OX
			var ly := yy - OY
			if m == 0:
				continue
			var wx := int(base.x) + f * lx
			var wy := int(base.y) + ly
			if m == M_EMIT:
				out[i] = Color("#ffe27a") if (lx % 2 == 0 or true) else Color.WHITE
				emits.append(Vector2(wx, wy))
				continue
			if m == M_LINE:
				out[i] = Color("#120c1c")
				continue
			var nxl := tnx[i]
			var nyl := tny[i]
			var n3 := Vector3(nxl, nyl, sqrt(maxf(0.0, 1.0 - nxl * nxl - nyl * nyl))).normalized()
			var s := 0.28 + 0.8 * maxf(n3.dot(lvec), 0.0)
			if brute:
				s -= 0.12  # backlit: sun is behind
			if ly > sc(-6):
				s -= 0.1  # ground occlusion low on the vehicle
			if m == M_GLASS:
				s = 0.8
			# rim light from the low sun on edges that face it
			var rim := false
			for k in range(1, rim_w + 1):
				if tget(lx + f * k, ly) == 0 or tget(lx + f * k, ly - 1) == 0 or tget(lx, ly - k) == 0:
					rim = true
			var col: Color = pick(rr[m], s, wx, wy, 0.07)
			if rim and m != M_TRACK:
				col = Color("#ffd98a").lerp(rr[m][4], 0.35) if m != M_DIRT else rr[m][3]
			elif rim:
				col = rr[m][3]
			out[i] = col
	# selective outline: dark, tinted by the neighbour's shadow tone, on the sun-away / ground sides
	for yy in TH:
		for xx in TW:
			var i := yy * TW + xx
			if tm[i] != 0:
				continue
			var lx := xx - OX
			var ly := yy - OY
			var nb := 0
			if tget(lx - f, ly) != 0:
				nb = tget(lx - f, ly)
			elif tget(lx, ly + 1) != 0:
				nb = tget(lx, ly + 1)
			if nb != 0 and nb != M_LINE:
				var dk: Color = rr[nb][0] if nb in rr else Color("#120c1c")
				out[i] = dk.darkened(0.45)
	for yy in TH:
		for xx in TW:
			var c := out[yy * TW + xx]
			if tm[yy * TW + xx] != 0 or c.a > 0.0 and c != Color(0, 0, 0, 0):
				if c.a > 0.0:
					put(int(base.x) + f * (xx - OX), int(base.y) + yy - OY, c)
	for e in emits:
		glows.append([e, 6.0, Color(1.0, 0.6, 0.15), 0.3])

# ============================================================== shell, trail, explosion
func trail_and_shell() -> void:
	var p0 := Vector2(player_x + 17 + cos(deg_to_rad(player_ang)) * 50.0, player_pos.y - 48 - sin(deg_to_rad(player_ang)) * 50.0)
	muzzle = p0
	var xl := float(crater_x)
	var yl := surf(xl)
	var apex := 120.0
	var u_shell := 0.58
	var pts: Array = []
	for i in 400:
		var u := float(i) / 400.0 * 1.0
		var x := lerpf(p0.x, xl, u)
		var y := lerpf(p0.y, yl, u) - 4.0 * apex * u * (1.0 - u)
		pts.append(Vector2(x, y))
	var si := int(u_shell * 400)
	shell_pos = pts[si]
	var acc := 0.0
	for i in range(0, si):
		var q: Vector2 = pts[i]
		var age := float(si - i) / float(si)  # 0 near shell, 1 at the gun
		if i > 0:
			acc += (pts[i] as Vector2).distance_to(pts[i - 1])
		if acc < 4.0:
			continue
		acc = 0.0
		var sz := 3 if age < 0.35 else (2 if age < 0.7 else 1)
		var c := Color("#fff0b0").lerp(Color("#ff9a3a"), clampf(age * 2.5, 0.0, 1.0))
		if age > 0.4:
			c = Color("#ff9a3a").lerp(Color("#b08a8e"), clampf((age - 0.4) * 2.0, 0.0, 1.0))
		var fade := 1.0 - age * 0.75
		for dy in sz:
			for dx in sz:
				dmix(int(q.x) + dx - sz / 2, int(q.y) + dy - sz / 2 + (1 if age > 0.5 else 0), c, fade + 0.2)
	# shell body + hot halo
	var dirv: Vector2 = (pts[si + 1] - pts[si - 1]).normalized()
	glows.append([shell_pos, 26.0, Color(1.0, 0.7, 0.3), 0.55])
	apply_glows_last()
	var sr := ramp("#2a2230", "#8a8590", "#f0e6d0")
	for k in range(-5, 4):
		var q := shell_pos + dirv * k
		var thick := 2 if k < 2 else 1
		if k > 2:
			thick = 1
		for t in range(-thick, thick):
			var c: Color = sr[3] if t < 0 else sr[1]
			if k >= 2:
				c = Color("#ffe8a0")
			if k < -3:
				c = sr[2]
			put(int(q.x), int(q.y) + t, c)
	put(int(shell_pos.x + dirv.x * 4), int(shell_pos.y + dirv.y * 4), Color.WHITE)

func apply_glows_last() -> void:
	var g = glows.pop_back()
	glows.clear()
	glows.append(g)
	apply_glows()
	glows.clear()

func explosion() -> void:
	var cx := float(crater_x)
	var gy := surf(cx)
	ex_pos = Vector2(cx + 4, gy - 44)
	smoke_plume(cx, gy)
	# fireball: noise-warped radial ramp, elongated upward
	var fire := [Color("#fffbe6"), Color("#ffe566"), Color("#ffb52e"), Color("#f0701f"), Color("#b8381e"), Color("#5a1c20")]
	for y in range(int(ex_pos.y) - 56, int(ex_pos.y) + 40):
		for x in range(int(ex_pos.x) - 50, int(ex_pos.x) + 50):
			var dv := Vector2(x, y) - ex_pos
			var dy := dv.y * (0.78 if dv.y < 0.0 else 1.25)
			var dd := sqrt(dv.x * dv.x + dy * dy)
			var warp := 7.0 * nz.get_noise_2d(x * 0.09, y * 0.09) + 4.0 * nz2.get_noise_2d(x * 0.22, y * 0.22)
			var t := (dd + warp) / 33.0
			if t >= 1.0:
				continue
			var idx := clampi(int(t * 6.0 + (bay(x, y) - 0.5) * 0.9), 0, 5)
			if y > gy + 4 and solid[clampi(y, 0, H - 1) * W + clampi(x, 0, W - 1)] == 1:
				continue  # keep the fire out of the ground below the crater lip
			put(x, y, fire[idx])
	# flame tongues
	for i in 5:
		var a := deg_to_rad(-90.0 + (i - 2) * 24.0)
		for s in range(10, 30):
			var wob := 2.0 * sin(s * 0.5 + i)
			var p := ex_pos + Vector2(cos(a), sin(a)) * s + Vector2(wob, 0)
			var w := maxi(1, int(4.0 - s / 8.0))
			for k in w:
				put(int(p.x) + k - w / 2, int(p.y), fire[clampi(2 + (s - 10) / 6, 2, 4)])
	debris(cx, gy)

func smoke_plume(cx: float, gy: float) -> void:
	var puffs := [
		[cx - 20, gy - 160, 27], [cx + 2, gy - 144, 25], [cx - 28, gy - 130, 22], [cx + 10, gy - 122, 21],
		[cx - 12, gy - 110, 19], [cx + 18, gy - 100, 17], [cx - 2, gy - 90, 16], [cx + 8, gy - 82, 13],
	]
	var smk := ramp("#1a1424", "#5a4658", "#e8a888")
	for p in puffs:
		var c := Vector2(p[0], p[1])
		var r: float = p[2]
		for y in range(int(c.y - r - 3), int(c.y + r + 4)):
			for x in range(int(c.x - r - 3), int(c.x + r + 4)):
				var dv := Vector2(x, y) - c
				var rw := r + 3.5 * nz.get_noise_2d(x * 0.14, y * 0.14)
				if dv.length() > rw:
					continue
				var nn := dv / rw
				var sun := nn.dot(SUN)  # sun from the right
				var fire := clampf(-nn.y * 0.5 + 0.5, 0.0, 1.0) * clampf(1.0 - (ex_pos.distance_to(c) - 30.0) / 90.0, 0.0, 1.0)
				var v := 0.30 + 0.38 * maxf(sun, 0.0) + 0.45 * fire * fire + 0.12 * nz2.get_noise_2d(x * 0.25, y * 0.25)
				var col: Color = pick(smk, v, x, y, 0.2)
				if fire > 0.55 and bay(x, y) < fire - 0.35:
					col = col.lerp(Color("#ff9a3a"), 0.8)
				if dv.length() > rw - 1.2 and sun < -0.1:
					col = smk[0]
				dmix(x, y, col, 0.97 if p[1] > gy - 100 else 0.9)

func dust(cx: float, gy: float) -> void:
	var dr := ramp("#3a2528", "#8a6046", "#e0a468")
	for side in [-1, 1]:
		for i in range(1, 5):
			var c := Vector2(cx + side * (24 + i * 7), gy - 6 - i * 1.5)
			var r := 7.0 + i * 0.5
			for y in range(int(c.y - r), int(c.y + r)):
				for x in range(int(c.x - r), int(c.x + r)):
					var dv := Vector2(x, y) - c
					if dv.length() > r or (y > gy + 1 and solid[clampi(y, 0, H - 1) * W + clampi(x, 0, W - 1)] == 1):
						continue
					var v := 0.35 + 0.5 * (dv / r).dot(SUN) * 0.6 + 0.3 * (1.0 - float(i) / 5.0)
					dmix(x, y, pick(dr, v, x, y, 0.2), 0.8 - i * 0.1)

func debris(cx: float, gy: float) -> void:
	for i in 34:
		var a := rng.randf_range(-170.0, -10.0)
		var d := rng.randf_range(18.0, 78.0)
		var p := ex_pos + Vector2(cos(deg_to_rad(a)), sin(deg_to_rad(a))) * d * Vector2(1.0, 0.85)
		var big := i < 12
		var w := rng.randi_range(2, 4) if big else 1
		var h := maxi(1, w - 1)
		for dy in h:
			for dx in w:
				put(int(p.x) + dx, int(p.y) + dy, Color("#3a2630") if dy > 0 or dx == 0 else Color("#7a4a34"))
		if big:
			put(int(p.x) + w - 1, int(p.y), Color("#ffb060"))  # catches the fire/sun on its top-right
			put(int(p.x) - 1, int(p.y) + 1, Color("#ff7a30"))  # hot trailing ember
		else:
			put(int(p.x), int(p.y), Color("#ffd060") if i % 2 == 0 else Color("#ff8a30"))

func vignette() -> void:
	for y in H:
		for x in W:
			var dx := (x - W * 0.5) / (W * 0.5)
			var dy := (y - H * 0.45) / (H * 0.6)
			var k := clampf((dx * dx * 0.7 + dy * dy * 0.5) - 0.55, 0.0, 1.0)
			var q := floorf(k * 4.0 * 1.6 + bay(x, y) * 0.9) / 6.0
			if q > 0.0:
				var c := getc(x, y)
				put(x, y, c.lerp(Color("#140c24"), clampf(q * 0.55, 0.0, 0.5)))

func to_image() -> Image:
	var data := PackedByteArray()
	data.resize(W * H * 4)
	for i in W * H:
		var c := px[i]
		data[i * 4] = int(clampf(c.r, 0, 1) * 255.0)
		data[i * 4 + 1] = int(clampf(c.g, 0, 1) * 255.0)
		data[i * 4 + 2] = int(clampf(c.b, 0, 1) * 255.0)
		data[i * 4 + 3] = 255
	return Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, data)
