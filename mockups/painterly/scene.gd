extends Node2D
# Layer stack: painted world (code strokes), additive light pass, foreground, HUD, then the brush/canvas screen shader.
# Handles `-- --capture [--closeup]`.

const Art := preload("res://art.gd")

var closeup := false

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	closeup = "--closeup" in args
	if closeup:
		Art.player_x = 485.0
		Art.enemy_x = 805.0
		Art.crater_x = -1.0
		Art.player_ang = 38.0
		Art.enemy_ang = 22.0
	build()
	if "--capture" in args:
		for i in 8:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("res://shot2.png" if closeup else "res://shot.png")
		get_tree().quit()

func layer(kind: String, parent: Node, additive := false) -> void:
	var n := Art.new()
	n.kind = kind
	if additive:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		n.material = m
	parent.add_child(n)

func build() -> void:
	var cam := Camera2D.new()
	cam.position = Vector2(640, 360)
	if closeup:
		cam.position = Vector2(642, 420)
		cam.zoom = Vector2(2.0, 2.0)
	add_child(cam)
	layer("world", self)
	layer("light", self, true)
	if not closeup:
		layer("foreground", self)
	# brush + canvas pass over the whole painting
	var cl := CanvasLayer.new()
	cl.layer = 1
	add_child(cl)
	var r := ColorRect.new()
	r.size = Vector2(1280, 720)
	var m := ShaderMaterial.new()
	m.shader = load("res://paint.gdshader")
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.012
	nz.fractal_octaves = 3
	m.set_shader_parameter("noise_tex", ImageTexture.create_from_image(nz.get_seamless_image(512, 512)))
	var nf := FastNoiseLite.new()
	nf.noise_type = FastNoiseLite.TYPE_CELLULAR
	nf.frequency = 0.25
	m.set_shader_parameter("grain_tex", ImageTexture.create_from_image(nf.get_seamless_image(256, 256)))
	r.material = m
	cl.add_child(r)
	if not closeup:
		var hl := CanvasLayer.new()
		hl.layer = 2
		add_child(hl)
		layer("hud", hl)
