extends SceneTree
## Zielen im Gehen: drei Figuren gehen auf der Stelle, zwei davon im Anschlag (eine rueckwaerts).


func _initialize() -> void:
	_lauf.call_deferred()


func _lauf() -> void:
	await process_frame
	var welt := Node3D.new()
	root.add_child(welt)
	var umg := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.6, 0.65)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.72, 0.75)
	e.ambient_light_energy = 0.6
	umg.environment = e
	welt.add_child(umg)
	var sonne := DirectionalLight3D.new()
	sonne.rotation_degrees = Vector3(-35, 25, 0)
	sonne.light_energy = 1.6
	welt.add_child(sonne)
	var boden := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 20)
	boden.mesh = pm
	welt.add_child(boden)
	var figuren: Array = []
	for i in 3:
		var f: Figur = Figur.mensch([0, 1, 8][i])
		welt.add_child(f)
		f.position = Vector3(i * 1.4, 0, 0)
		f.rotation.y = PI / 2      # schaut nach -X: von +Z aus im Profil
		figuren.append(f)
	await process_frame
	figuren[0].spiele("Walk")
	figuren[1].spiele("Walk")
	figuren[1].ziele_im_gehen(true)
	figuren[2].spiele("Walk", -1.0)
	figuren[2].ziele_im_gehen(true)
	var kam := Camera3D.new()
	welt.add_child(kam)
	kam.fov = 40
	var pfad := "user://ziel.png"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--bild="):
			pfad = a.substr(7)
	for k in 40:
		await process_frame
	var nr := 0
	for blick in [Vector3(1.4, 1.1, 5.2), Vector3(-3.6, 1.4, 1.2)]:
		kam.position = blick
		kam.look_at(Vector3(1.4, 1.0, 0))
		for k in 7:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(pfad.replace(".png", "_%d.png" % nr))
		nr += 1
	print("LALABERG_ZIELPROBE anschlag=", figuren[1]._oberkoerper != null and figuren[1]._oberkoerper.im_anschlag())
	quit()
