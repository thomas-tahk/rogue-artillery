extends Node3D
# Stylized 3D side-view battle. Everything is built in code from primitives + custom shaders.
# Capture: `-- --capture [--closeup]` saves res://shot.png / shot2.png.

const SUN_DIR := Vector3(-0.85, 0.30, 0.50)
const AMBER := Color(0.97, 0.68, 0.22)
const CREAM := Color(0.95, 0.91, 0.80)
const PLATE := Color(0.06, 0.07, 0.08, 0.88)
const EDGE := Color(0.30, 0.32, 0.34)
var closeup := false
var cam: Camera3D
var rng := RandomNumberGenerator.new()
var font: FontFile
var crater_x := 3.6
var bis_x := -7.8
var bru_x := 7.4
var muzzle := Vector3.ZERO
var bis_node: Node3D
var bru_node: Node3D
var shell_angle := 0.0
var terrain_mat: ShaderMaterial

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	closeup = "--closeup" in args
	rng.seed = 11
	font = load("res://assets/fonts/kenvector_future.ttf")
	if closeup:
		bis_x = -3.6
		bru_x = 3.8
		crater_x = 99.0
	build_world()
	build_tanks()
	if not closeup:
		build_shell_and_explosion()
	build_hud()
	if "--capture" in args:
		for i in 10:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("res://shot2.png" if closeup else "res://shot.png")
		get_tree().quit()

# ------------------------------------------------------------ terrain
func hgt(x: float) -> float:
	var h := 3.0 + 1.1 * sin(0.19 * x + 0.5) + 0.35 * sin(0.55 * x + 1.3)
	var dx := x - crater_x
	h -= 1.25 * exp(-(dx * dx) / (2.0 * 1.15 * 1.15))
	var ar := absf(dx) - 2.35
	h += 0.28 * exp(-(ar * ar) / (2.0 * 0.45 * 0.45))
	return h

func slab(f: Callable, x0: float, x1: float, step: float, z0: float, z1: float, ybot: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := x0
	while x < x1 - 0.001:
		var xa := x
		var xb := x + step
		var ha: float = f.call(xa)
		var hb: float = f.call(xb)
		var n := Vector3(-(hb - ha) / step, 1.0, 0.0).normalized()
		_tri(st, [Vector3(xa, ha, z0), Vector3(xb, hb, z0), Vector3(xb, hb, z1)], n, [ha, hb, hb])
		_tri(st, [Vector3(xa, ha, z0), Vector3(xb, hb, z1), Vector3(xa, ha, z1)], n, [ha, hb, ha])
		var nf := Vector3(0, 0, 1)
		_tri(st, [Vector3(xa, ha, z1), Vector3(xb, hb, z1), Vector3(xb, ybot, z1)], nf, [ha, hb, hb])
		_tri(st, [Vector3(xa, ha, z1), Vector3(xb, ybot, z1), Vector3(xa, ybot, z1)], nf, [ha, hb, ha])
		var nb := Vector3(0, 0, -1)
		_tri(st, [Vector3(xb, hb, z0), Vector3(xa, ha, z0), Vector3(xa, ybot, z0)], nb, [hb, ha, ha])
		_tri(st, [Vector3(xb, hb, z0), Vector3(xa, ybot, z0), Vector3(xb, ybot, z0)], nb, [hb, ha, hb])
		x += step
	return st.commit()

func _tri(st: SurfaceTool, v: Array, n: Vector3, hs: Array) -> void:
	for i in 3:
		st.set_normal(n)
		st.set_uv(Vector2(hs[i], 0.0))
		st.add_vertex(v[i])

func mk_mat(shader_path: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(shader_path)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

func inst(parent: Node, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.08, 0.16, 0.38)
	sm.sky_horizon_color = Color(0.80, 0.55, 0.50)
	sm.ground_horizon_color = Color(0.85, 0.45, 0.28)
	sm.ground_bottom_color = Color(0.25, 0.14, 0.14)
	sm.sky_curve = 0.18
	sm.sun_angle_max = 18.0
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.44, 0.64)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.5
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.52, 0.50)
	env.fog_density = 0.0042
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = false
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.78, 0.55)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.6
	add_child(sun)
	sun.look_at_from_position(SUN_DIR.normalized() * 30.0, Vector3(0, 3, 0))
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.45, 0.58, 0.95)
	rim.light_energy = 0.55
	add_child(rim)
	rim.look_at_from_position(Vector3(10, 8, -12), Vector3(0, 2, 0))

	cam = Camera3D.new()
	cam.fov = 30.0
	cam.far = 400.0
	add_child(cam)
	if closeup:
		cam.look_at_from_position(Vector3(0.0, 5.6, 18.0), Vector3(0.0, 3.9, 0.0))
	else:
		cam.look_at_from_position(Vector3(0.0, 6.2, 24.5), Vector3(0.0, 4.0, 0.0))

	var q := QuadMesh.new()
	q.size = Vector2(500, 130)
	inst(self, q, mk_mat("res://sky_clouds.gdshader"), Vector3(0, 45, -190), Vector3.ZERO, Vector3.ONE, false)

	# the playable terrain slab (strata cross-section on the front cut)
	terrain_mat = mk_mat("res://terrain.gdshader", {"crater_x": crater_x})
	inst(self, slab(hgt, -32.0, 32.0, 0.25, -2.6, 2.2, -5.0), terrain_mat)
	build_scenery()
	build_backdrop()

func build_scenery() -> void:
	var rock_m := mk_mat("res://matte.gdshader", {"base_col": Color(0.42, 0.40, 0.40), "alt_col": Color(0.25, 0.30, 0.18), "freq": 2.0})
	for r in [[-4.5, 1.3, 0.9], [1.8, 1.4, 0.7], [13.5, 1.9, 1.0], [-14.5, 1.6, 1.2], [3.2, -0.8, 0.5], [-12.0, 1.7, 0.6]]:
		var sph := SphereMesh.new()
		sph.radial_segments = 7
		sph.rings = 4
		var z: float = r[1]
		var s: float = r[2]
		inst(self, sph, rock_m, Vector3(r[0], hgt(r[0]) + 0.1, z), Vector3(0.3, r[0], 0.2), Vector3(s * 1.1, s * 0.7, s))
	var pine_m := mk_mat("res://matte.gdshader", {"base_col": Color(0.03, 0.12, 0.09), "alt_col": Color(0.06, 0.18, 0.09), "freq": 1.5})
	var trunk_m := mk_mat("res://matte.gdshader", {"base_col": Color(0.2, 0.12, 0.07), "alt_col": Color(0.12, 0.08, 0.05)})
	for x in [-16.0, -13.0, -6.5, -1.0, 11.5, 14.0, 16.5, 19.0, -19.0, 3.5]:
		pine(x, hgt(x), rng.randf_range(-2.3, -1.5), rng.randf_range(0.9, 1.5), pine_m, trunk_m)

func pine(x: float, y: float, z: float, s: float, pm: Material, tm: Material) -> void:
	var tr := CylinderMesh.new()
	tr.top_radius = 0.07 * s
	tr.bottom_radius = 0.1 * s
	tr.height = 0.7 * s
	inst(self, tr, tm, Vector3(x, y + 0.3 * s, z))
	for i in 4:
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = (0.75 - i * 0.14) * s
		c.height = 1.1 * s
		c.radial_segments = 8
		inst(self, c, pm, Vector3(x, y + (0.8 + i * 0.6) * s, z), Vector3(0, i * 0.7, 0))

func ridge(x: float, seed: float, amp: float, base: float) -> float:
	return base + amp * (0.55 * sin(x * 0.045 + seed) + 0.3 * sin(x * 0.11 + seed * 2.3) + 0.15 * sin(x * 0.27 + seed * 4.1))

func build_backdrop() -> void:
	var layers := [
		[-10.0, 1.0, 3.6, 4.2, Color(0.07, 0.17, 0.15)],
		[-30.0, 2.5, 6.0, 6.0, Color(0.26, 0.29, 0.33)],
		[-65.0, 4.0, 11.0, 10.0, Color(0.46, 0.38, 0.47)],
		[-120.0, 6.5, 16.0, 16.0, Color(0.74, 0.50, 0.46)],
	]
	for L in layers:
		var seed: float = L[1]
		var amp: float = L[2]
		var base: float = L[3]
		var f := func(x: float) -> float: return ridge(x, seed, amp, base)
		var m := StandardMaterial3D.new()
		m.albedo_color = L[4]
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var z0: float = L[0]
		inst(self, slab(f, -160.0, 160.0, 1.5, z0, z0 + 4.0, -20.0), m, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)

# ------------------------------------------------------------ tanks
func tank_mat(col: Color, rust: float, gy: float, seed: float, rust_col := Color(0.34, 0.15, 0.07)) -> ShaderMaterial:
	return mk_mat("res://metal.gdshader", {"base_col": col, "rust_amt": rust, "ground_y": gy, "seed": seed, "rust_col": rust_col})

func cyl(r: float, h: float, seg := 24) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	return c

func box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b

func ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	return s

func make_tank(x: float, dir: float, brute: bool, aim_deg: float) -> Node3D:
	var gy := hgt(x)
	var slope := (hgt(x + 0.8) - hgt(x - 0.8)) / 1.6
	var root := Node3D.new()
	root.position = Vector3(x, gy, 0.0)
	root.rotation.y = 0.0 if dir > 0 else PI
	add_child(root)
	var tilt := Node3D.new()
	tilt.rotation.z = atan(slope * dir) * 0.9
	tilt.position.y = -0.04
	root.add_child(tilt)
	var paint: Color = Color(0.19, 0.06, 0.06) if brute else Color(0.66, 0.50, 0.26)
	var sd := 3.0 if brute else 0.0
	var hull_m := tank_mat(paint, 0.22 if brute else 0.14, gy, sd)
	var dark_m := tank_mat(Color(0.12, 0.12, 0.13), 0.22, gy, sd + 5.0)
	var steel_m := tank_mat(Color(0.30, 0.31, 0.33), 0.2, gy, sd + 9.0)
	var trim_m := tank_mat(Color(0.20, 0.21, 0.22) if brute else Color(0.20, 0.30, 0.28), 0.3, gy, sd + 2.0)
	var P := tilt
	for s in [-1.0, 1.0]:
		var z: float = s * 0.98
		inst(P, box(2.5, 0.5, 0.5), dark_m, Vector3(0, 0.30, z))
		for ex in [-1.25, 1.25]:
			inst(P, cyl(0.25, 0.5), dark_m, Vector3(ex, 0.30, z), Vector3(PI / 2, 0, 0))
		for wx in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			inst(P, cyl(0.21, 0.12), steel_m, Vector3(wx, 0.30, z + s * 0.29), Vector3(PI / 2, 0, 0))
			inst(P, cyl(0.085, 0.16), hull_m, Vector3(wx, 0.30, z + s * 0.30), Vector3(PI / 2, 0, 0))
		inst(P, box(3.0, 0.07, 0.62), hull_m, Vector3(0, 0.66, z))
	inst(P, box(2.3, 0.55, 1.5), hull_m, Vector3(0, 0.80, 0))
	var wedge := PrismMesh.new()
	wedge.size = Vector3(0.8, 0.55, 1.5)
	wedge.left_to_right = 0.0
	inst(P, wedge, hull_m, Vector3(1.55, 0.80, 0))
	var rear := PrismMesh.new()
	rear.size = Vector3(0.5, 0.55, 1.5)
	rear.left_to_right = 1.0
	inst(P, rear, hull_m, Vector3(-1.4, 0.80, 0))
	inst(P, box(0.8, 0.08, 1.1), trim_m, Vector3(-0.75, 1.10, 0))
	if brute:
		inst(P, box(1.5, 0.36, 0.08), steel_m, Vector3(0.1, 0.84, 0.80))
		inst(P, box(0.5, 0.3, 0.08), steel_m, Vector3(1.45, 0.76, 0.66))
	for rx in 9:
		inst(P, ball(0.035), steel_m, Vector3(-1.0 + rx * 0.25, 1.05, 0.77), Vector3.ZERO, Vector3.ONE, false)
		inst(P, ball(0.035), steel_m, Vector3(-1.0 + rx * 0.25, 0.60, 0.77), Vector3.ZERO, Vector3.ONE, false)
	var tur_x := 0.05
	inst(P, cyl(0.80, 0.34), hull_m, Vector3(tur_x, 1.24, 0))
	inst(P, ball(0.80), hull_m, Vector3(tur_x, 1.34, 0), Vector3.ZERO, Vector3(1.0, 0.58, 0.92))
	for i in 14:
		var a := i * TAU / 14.0
		inst(P, ball(0.035), steel_m, Vector3(tur_x + cos(a) * 0.805, 1.30, sin(a) * 0.805), Vector3.ZERO, Vector3.ONE, false)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.14
	ring.outer_radius = 0.22
	inst(P, ring, steel_m, Vector3(-0.25, 1.80, 0.0))
	inst(P, cyl(0.15, 0.06), dark_m, Vector3(-0.25, 1.78, 0.0))
	inst(P, cyl(0.07, 0.55), dark_m, Vector3(-1.35, 1.25, -0.5))
	inst(P, cyl(0.1, 0.06), dark_m, Vector3(-1.35, 1.54, -0.5))
	var can_col := Color(0.3, 0.3, 0.3) if brute else Color(0.35, 0.40, 0.18)
	inst(P, box(0.34, 0.42, 0.2), tank_mat(can_col, 0.3, gy, sd + 4.0), Vector3(-1.0, 1.30, 0.42), Vector3(0, 0.2, 0))
	var pivot := Node3D.new()
	pivot.position = Vector3(tur_x + 0.72, 1.40, 0)
	pivot.rotation.z = deg_to_rad(aim_deg) - tilt.rotation.z
	P.add_child(pivot)
	inst(pivot, ball(0.26), steel_m, Vector3.ZERO, Vector3.ZERO, Vector3(0.8, 1.0, 1.1))
	var br := 0.15 if brute else 0.105
	var bl := 1.9 if brute else 1.7
	inst(pivot, cyl(br, bl), steel_m, Vector3(bl * 0.5, 0, 0), Vector3(0, 0, PI / 2))
	inst(pivot, cyl(br + 0.06, 0.26), dark_m, Vector3(bl, 0, 0), Vector3(0, 0, PI / 2))
	if brute:
		inst(pivot, box(0.3, 0.07, 0.4), dark_m, Vector3(bl - 0.25, 0.2, 0))
		inst(pivot, box(0.3, 0.07, 0.4), dark_m, Vector3(bl - 0.25, -0.2, 0))
	var mk := Marker3D.new()
	mk.position = Vector3(bl + 0.15, 0, 0)
	mk.name = "Muzzle"
	pivot.add_child(mk)
	if brute:
		var glow := StandardMaterial3D.new()
		glow.albedo_color = Color(1.0, 0.15, 0.05)
		glow.emission_enabled = true
		glow.emission = Color(1.0, 0.18, 0.05)
		glow.emission_energy_multiplier = 3.5
		inst(P, box(0.1, 0.09, 0.55), glow, Vector3(tur_x + 0.66, 1.52, 0.30), Vector3(0, -0.5, 0), Vector3.ONE, false)
		inst(P, box(0.24, 0.07, 0.62), dark_m, Vector3(tur_x + 0.64, 1.64, 0.30), Vector3(0.0, -0.5, -0.35))
		for sx in [[-0.3, 0.0], [-0.55, 0.45], [-0.55, -0.45], [0.0, 0.5]]:
			var sp := CylinderMesh.new()
			sp.top_radius = 0.0
			sp.bottom_radius = 0.07
			sp.height = 0.38
			inst(P, sp, steel_m, Vector3(tur_x + sx[0], 1.82, sx[1]))
	else:
		var white := StandardMaterial3D.new()
		white.albedo_color = Color(0.97, 0.94, 0.86)
		white.emission_enabled = true
		white.emission = Color(1.0, 0.92, 0.7)
		white.emission_energy_multiplier = 0.5
		var pupil := StandardMaterial3D.new()
		pupil.albedo_color = Color(0.05, 0.04, 0.04)
		pupil.roughness = 0.2
		inst(P, ball(0.17), white, Vector3(tur_x + 0.45, 1.58, 0.58), Vector3.ZERO, Vector3(0.9, 1.0, 0.55), false)
		inst(P, ball(0.075), pupil, Vector3(tur_x + 0.52, 1.57, 0.65), Vector3.ZERO, Vector3(1, 1, 0.5), false)
		inst(P, box(0.34, 0.06, 0.2), hull_m, Vector3(tur_x + 0.45, 1.78, 0.58), Vector3(0, -0.2, 0.18))
		inst(P, cyl(0.012, 1.0, 6), dark_m, Vector3(-0.9, 2.1, -0.52))
		inst(P, box(0.42, 0.2, 0.012), tank_mat(Color(0.9, 0.18, 0.12), 0.0, gy, 1.0), Vector3(-1.1, 2.48, -0.52), Vector3(0, 0, -0.12))
	return root

func build_tanks() -> void:
	bis_node = make_tank(bis_x, 1.0, false, 48.0 if not closeup else 38.0)
	bru_node = make_tank(bru_x, -1.0, true, 28.0)
	bru_node.scale = Vector3(1.5, 1.5, 1.5)
	bis_node.scale = Vector3(1.22, 1.22, 1.22)
	muzzle = bis_node.find_child("Muzzle", true, false).global_position

# ------------------------------------------------------------ shell + explosion
func glow_mat(col: Color, k: float, seed: float) -> ShaderMaterial:
	return mk_mat("res://fire.gdshader", {"col": col, "intensity": k, "seed": seed})

func smoke_mat(tint: Color, heat: float, y0: float, y1: float, op: float) -> ShaderMaterial:
	return mk_mat("res://smoke.gdshader", {"tint": tint, "heat": heat, "seed": rng.randf() * 40.0, "opacity": op, "yrange": Vector2(y0, y1)})

func blob(pos: Vector3, r: float, mat: Material, squash := 1.0) -> void:
	var s := SphereMesh.new()
	s.radial_segments = 28
	s.rings = 14
	inst(self, s, mat, pos, Vector3.ZERO, Vector3(r, r * squash, r), false)

func build_shell_and_explosion() -> void:
	# ballistic arc from Biscuit's muzzle toward Brute
	var theta := deg_to_rad(48.0)
	var p1 := Vector3(4.8, hgt(4.8) + 0.4, 0)
	var dx := p1.x - muzzle.x
	var k := (muzzle.y + dx * tan(theta) - p1.y) / (dx * dx)
	var pos_at := func(t: float) -> Vector3:
		var x := dx * t
		return Vector3(muzzle.x + x, muzzle.y + x * tan(theta) - k * x * x, 0.0)
	var t_shell := 0.5
	var sp: Vector3 = pos_at.call(t_shell)
	var ahead: Vector3 = pos_at.call(t_shell + 0.01)
	var tang := (ahead - sp).normalized()
	# shell body
	var cap := CapsuleMesh.new()
	cap.radius = 0.16
	cap.height = 0.62
	var sh := inst(self, cap, tank_mat(Color(0.75, 0.6, 0.3), 0.0, 0.0, 20.0), sp, Vector3(0, 0, atan2(tang.y, tang.x) - PI / 2))
	sh.name = "Shell"
	blob(sp, 0.42, glow_mat(Color(1.0, 0.7, 0.3), 1.2, 3.0))
	# trail: hot streak near the shell, smoke thickening behind
	var n := 44
	for i in n:
		var t := lerpf(0.03, t_shell, float(i) / n)
		var age := 1.0 - float(i) / n
		var p: Vector3 = pos_at.call(t)
		p += Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.08, 0.14), rng.randf_range(-0.1, 0.1))
		if age < 0.45:
			blob(p, lerpf(0.34, 0.16, age / 0.45), glow_mat(Color(1.0, 0.55, 0.15), lerpf(1.1, 0.3, age / 0.45), float(i)))
		var op := lerpf(0.75, 0.0, pow(age, 1.3))
		var r := lerpf(0.28, 0.75, age)
		blob(p + Vector3(0, 0.1 * age, 0), r, smoke_mat(Color(0.62, 0.58, 0.55), 0.0, p.y - 1.0, p.y + 1.0, op))

	# explosion at the crater
	var e := Vector3(crater_x, hgt(crater_x), 0.0)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.light_energy = 2.2
	light.omni_range = 9.0
	light.omni_attenuation = 1.2
	light.position = e + Vector3(0, 2.4, 2.0)
	add_child(light)
	# dust skirt along the ground
	for i in 9:
		var a := -PI + i * PI / 4.0
		var d := Vector3(cos(a) * 3.0, 0.0, sin(a) * 1.2)
		var ground := hgt(e.x + d.x) + 0.5
		blob(Vector3(e.x + d.x, ground, d.z), rng.randf_range(0.8, 1.3), smoke_mat(Color(0.34, 0.27, 0.22), 0.0, ground - 0.5, ground + 2.0, 0.5), 0.6)
	# dark smoke column, lower puffs still hot
	for i in 22:
		var h := rng.randf_range(0.5, 1.0)
		var up := pow(float(i) / 22.0, 0.8)
		var c := e + Vector3(rng.randf_range(-1.0, 1.0) * (0.7 + up * 1.4), 1.5 + up * 5.2, rng.randf_range(-0.6, 0.6))
		var r := lerpf(0.9, 1.75, up) * rng.randf_range(0.8, 1.2)
		blob(c, r, smoke_mat(Color(0.10, 0.09, 0.10), (1.0 - up) * 0.55, e.y + 0.5, e.y + 7.0, 0.92))
	# fireball: layered additive volumes
	blob(e + Vector3(0, 1.7, 0.3), 1.9, glow_mat(Color(1.0, 0.32, 0.05), 1.7, 1.0))
	blob(e + Vector3(0.2, 1.9, 0.5), 1.35, glow_mat(Color(1.0, 0.62, 0.15), 1.9, 5.0))
	blob(e + Vector3(0.1, 1.8, 0.7), 0.8, glow_mat(Color(1.0, 0.93, 0.6), 2.2, 9.0))
	blob(e + Vector3(-1.1, 1.2, 0.2), 0.9, glow_mat(Color(1.0, 0.4, 0.08), 1.5, 14.0))
	blob(e + Vector3(1.2, 1.0, 0.1), 0.8, glow_mat(Color(1.0, 0.4, 0.08), 1.5, 20.0))
	# sparks
	var spark := StandardMaterial3D.new()
	spark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark.albedo_color = Color(1.0, 0.8, 0.3)
	spark.emission_enabled = true
	spark.emission = Color(1.0, 0.7, 0.2)
	spark.emission_energy_multiplier = 3.0
	for i in 26:
		var ang := rng.randf_range(0.15, PI - 0.15)
		var spd := rng.randf_range(1.8, 6.5)
		var v := Vector3(cos(ang) * spd * 1.1, sin(ang) * spd, rng.randf_range(-0.5, 0.5))
		var tt := 0.55
		var p := e + Vector3(0, 1.0, 0) + v * tt + Vector3(0, -4.0 * tt * tt, 0)
		var cm := CapsuleMesh.new()
		cm.radius = 0.035
		cm.height = 0.5
		var vv := v + Vector3(0, -8.0 * tt, 0)
		inst(self, cm, spark, p, Vector3(0, 0, atan2(vv.y, vv.x) - PI / 2), Vector3.ONE, false)
	# debris: dirt clods with grass tops, stones, a few metal shards
	var dirt := mk_mat("res://matte.gdshader", {"base_col": Color(0.30, 0.18, 0.09), "alt_col": Color(0.16, 0.10, 0.06), "freq": 6.0})
	var stone := mk_mat("res://matte.gdshader", {"base_col": Color(0.45, 0.43, 0.42), "alt_col": Color(0.3, 0.3, 0.3), "freq": 5.0})
	for i in 30:
		var ang := rng.randf_range(0.2, PI - 0.2)
		var spd := rng.randf_range(2.0, 7.5)
		var v := Vector3(cos(ang) * spd * 1.2, sin(ang) * spd, rng.randf_range(-1.0, 1.0))
		var tt := rng.randf_range(0.5, 1.15)
		var p := e + Vector3(0, 0.6, 0) + v * tt + Vector3(0, -4.5 * tt * tt, 0)
		if p.y < hgt(p.x) + 0.15:
			continue
		var s := rng.randf_range(0.1, 0.34)
		inst(self, box(s * rng.randf_range(0.8, 1.6), s, s), dirt if i % 3 else stone, p, Vector3(rng.randf() * 6.0, rng.randf() * 6.0, rng.randf() * 6.0))

# ------------------------------------------------------------ HUD
func lbl(parent: Control, text: String, pos: Vector2, size: int, col := CREAM, w := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.horizontal_alignment = align
	if w > 0.0:
		l.size = Vector2(w, size * 1.4)
	parent.add_child(l)
	return l

func plate(parent: Control, pos: Vector2, size: Vector2, accent := AMBER) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = PLATE
	sb.set_border_width_all(2)
	sb.border_color = EDGE
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(3)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	var strip := ColorRect.new()
	strip.color = accent
	strip.position = Vector2(0, size.y - 4)
	strip.size = Vector2(size.x * 0.35, 4)
	p.add_child(strip)
	return p

func rect(parent: Control, pos: Vector2, size: Vector2, col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = size
	r.color = col
	parent.add_child(r)
	return r

func hp_block(parent: Control, x: float, name_: String, hp: int, mx: int, col: Color, right: bool) -> void:
	var w := 300.0
	plate(parent, Vector2(x, 18), Vector2(w, 74), col)
	lbl(parent, name_, Vector2(x + 16, 24), 20, CREAM, w - 32, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT)
	var bx := x + 16
	var bw := w - 32
	rect(parent, Vector2(bx, 58), Vector2(bw, 18), Color(0.02, 0.02, 0.02, 0.9))
	var fw := bw * float(hp) / mx
	var fx := bx + (bw - fw if right else 0.0)
	rect(parent, Vector2(fx + 2, 60), Vector2(fw - 4, 14), col)
	rect(parent, Vector2(fx + 2, 60), Vector2(fw - 4, 5), Color(1, 1, 1, 0.22))
	for i in range(1, 10):
		rect(parent, Vector2(bx + bw * i / 10.0 - 1, 58), Vector2(2, 18), Color(0.02, 0.02, 0.02, 0.8))
	lbl(parent, "%d / %d" % [hp, mx], Vector2(bx, 76), 12, Color(0.75, 0.75, 0.72), bw, HORIZONTAL_ALIGNMENT_LEFT if right else HORIZONTAL_ALIGNMENT_RIGHT)

func build_hud() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var vg := ColorRect.new()
	vg.set_anchors_preset(Control.PRESET_FULL_RECT)
	vg.material = mk_mat("res://vignette.gdshader")
	vg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(vg)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(root)
	hp_block(root, 24, "BISCUIT", 86, 120, Color(0.35, 0.80, 0.42), false)
	hp_block(root, 956, "BRUTE", 34, 160, Color(0.90, 0.26, 0.18), true)
	# turn banner
	plate(root, Vector2(430, 18), Vector2(420, 66))
	lbl(root, "BISCUIT'S TURN", Vector2(430, 24), 26, CREAM, 420, HORIZONTAL_ALIGNMENT_CENTER)
	lbl(root, "ROUND 3  -  FIRE WHEN READY", Vector2(430, 58), 12, AMBER, 420, HORIZONTAL_ALIGNMENT_CENTER)
	# wind
	plate(root, Vector2(540, 96), Vector2(200, 40), Color(0.45, 0.65, 0.95))
	lbl(root, "WIND", Vector2(552, 104), 13, Color(0.7, 0.72, 0.74))
	lbl(root, "4", Vector2(690, 101), 20, CREAM, 40, HORIZONTAL_ALIGNMENT_RIGHT)
	var arrow := Control.new()
	arrow.position = Vector2(620, 116)
	arrow.size = Vector2(60, 20)
	root.add_child(arrow)
	arrow.draw.connect(func() -> void:
		arrow.draw_colored_polygon(PackedVector2Array([Vector2(0, 4), Vector2(22, 4), Vector2(22, -4), Vector2(40, 8), Vector2(22, 20), Vector2(22, 12), Vector2(0, 12)]), Color(0.55, 0.78, 1.0)))
	# angle + power console
	plate(root, Vector2(24, 560), Vector2(400, 138))
	var dial := Control.new()
	dial.position = Vector2(40, 570)
	dial.size = Vector2(130, 120)
	root.add_child(dial)
	var ang := 48.0
	dial.draw.connect(func() -> void:
		var c := Vector2(20, 112)
		dial.draw_arc(c, 88, -PI / 2, 0, 32, Color(0.25, 0.27, 0.29), 10.0)
		dial.draw_arc(c, 88, -deg_to_rad(ang), 0, 32, Color(0.30, 0.34, 0.36), 10.0)
		dial.draw_arc(c, 88, -deg_to_rad(ang), -deg_to_rad(ang) + 0.001, 4, AMBER, 12.0)
		for i in range(0, 10):
			var a := -deg_to_rad(i * 10.0)
			dial.draw_line(c + Vector2(cos(a), sin(a)) * 74, c + Vector2(cos(a), sin(a)) * 82, Color(0.8, 0.78, 0.7), 2.0)
		var na := -deg_to_rad(ang)
		dial.draw_line(c, c + Vector2(cos(na), sin(na)) * 92, AMBER, 5.0)
		dial.draw_circle(c, 9, Color(0.14, 0.15, 0.16))
		dial.draw_circle(c, 5, AMBER))
	lbl(root, "ANGLE", Vector2(188, 574), 12, Color(0.7, 0.72, 0.74))
	lbl(root, "48", Vector2(186, 590), 44, CREAM)
	lbl(root, "deg", Vector2(272, 612), 14, Color(0.7, 0.72, 0.74))
	lbl(root, "POWER", Vector2(188, 650), 12, Color(0.7, 0.72, 0.74))
	lbl(root, "72", Vector2(372, 640), 22, CREAM, 36, HORIZONTAL_ALIGNMENT_RIGHT)
	rect(root, Vector2(188, 668), Vector2(176, 18), Color(0.02, 0.02, 0.02, 0.9))
	for i in 20:
		var on := i < 14
		var col := Color(0.95, 0.78, 0.25) if i < 12 else Color(0.95, 0.35, 0.15)
		rect(root, Vector2(190 + i * 8.7, 670), Vector2(6.5, 14), col if on else Color(0.16, 0.17, 0.18))
	# fire hint
	plate(root, Vector2(1020, 640), Vector2(236, 58), Color(0.35, 0.80, 0.42))
	lbl(root, "SPACE", Vector2(1036, 650), 16, AMBER)
	lbl(root, "HOLD TO FIRE", Vector2(1036, 674), 12, Color(0.75, 0.75, 0.72))
	# tank markers
	for t in [[bis_node, "BISCUIT", Color(0.35, 0.80, 0.42)], [bru_node, "BRUTE", Color(0.90, 0.26, 0.18)]]:
		var node: Node3D = t[0]
		var sp := cam.unproject_position(node.global_position + Vector3(0, 2.7 * node.scale.y, 0))
		var mark := Control.new()
		mark.position = sp
		root.add_child(mark)
		var col: Color = t[2]
		mark.draw.connect(func() -> void:
			mark.draw_colored_polygon(PackedVector2Array([Vector2(-9, -8), Vector2(9, -8), Vector2(0, 5)]), col)
			mark.draw_polyline(PackedVector2Array([Vector2(-9, -8), Vector2(9, -8), Vector2(0, 5), Vector2(-9, -8)]), Color(0, 0, 0, 0.8), 1.5))
