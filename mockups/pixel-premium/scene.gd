extends Node2D
# Renders the baked 640x360 pixel scene in a SubViewport, shown at 2x nearest (integer scale).
# `-- --capture [--closeup]` saves shot.png / shot2.png and quits.

const Gen := preload("res://gen.gd")
const Hud := preload("res://hud.gd")

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var closeup := "--closeup" in args
	var g := Gen.new()
	g.closeup = closeup
	if closeup:
		g.player_x = 236
		g.enemy_x = 406
		g.crater_x = -999
		g.player_ang = 34.0
		g.enemy_ang = 24.0
	g.build()
	var sub := SubViewport.new()
	sub.size = Vector2i(640, 360)
	sub.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sub)
	var spr := Sprite2D.new()
	spr.texture = ImageTexture.create_from_image(g.to_image())
	spr.centered = false
	sub.add_child(spr)
	var cam := Camera2D.new()
	cam.position = Vector2(320, 180)
	if closeup:
		cam.zoom = Vector2(2, 2)
		cam.position = Vector2(321, g.player_pos.y - 34)
	sub.add_child(cam)
	if not closeup:
		var hud := Hud.new()
		hud.player_pos = g.player_pos
		hud.enemy_pos = g.enemy_pos
		hud.angle_deg = g.player_ang
		var cl := CanvasLayer.new()
		sub.add_child(cl)
		cl.add_child(hud)
	var view := TextureRect.new()
	view.texture = sub.get_texture()
	view.size = Vector2(1280, 720)
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(view)
	if "--capture" in args:
		for i in 8:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("res://shot2.png" if closeup else "res://shot.png")
		get_tree().quit()
