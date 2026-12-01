extends SceneTree
## Nahaufnahme der Gesichter: je Figur ein Gefuehl, zwei Bilder (offen / blinzelnd-sprechend).

const GEFUEHLE := ["", "Laecheln", "Wut", "Angst", "Traurig", "Staunen", "Lachen", ""]
const NUMMERN := [0, 1, 4, 6, 3, 13, 2, 15]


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
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	umg.environment = e
	welt.add_child(umg)
	var sonne := DirectionalLight3D.new()
	sonne.rotation_degrees = Vector3(-35, 25, 0)
	sonne.light_energy = 1.6
	welt.add_child(sonne)
	var figuren: Array = []
	for i in NUMMERN.size():
		var f: Figur = Figur.mensch(NUMMERN[i])
		welt.add_child(f)
		f.position = Vector3(i * 0.5, 0, 0)
		if i >= 4:
			f.position.y -= 0.0
		figuren.append(f)
	await process_frame
	await process_frame
	var mimik_zahl := 0
	for f: Figur in figuren:
		mimik_zahl += f._mimik.size()
	print("LALABERG_MIMIKPROBE netze_mit_mimik=", mimik_zahl)
	var kam := Camera3D.new()
	welt.add_child(kam)
	kam.fov = 22
	for i in figuren.size():
		var f: Figur = figuren[i]
		f.spiele("Stehen")
		f.setze_gefuehl(GEFUEHLE[i], 1.0)
	var bild := OS.get_cmdline_user_args()
	var pfad := "user://mimik.png"
	for a: String in bild:
		if a.begins_with("--bild="):
			pfad = a.substr(7)
	# Kopfhoehe aus dem Skelett
	var kopf_y := 1.6
	for sk: Skeleton3D in figuren[0].find_children("*", "Skeleton3D", true, false):
		var b := sk.find_bone("head")
		if b >= 0:
			kopf_y = (sk.global_transform * sk.get_bone_global_pose(b)).origin.y + 0.08
	for k in 90:
		await process_frame
	for teil in 2:
		var mx := teil * 2.0 + 0.75
		kam.position = Vector3(mx, kopf_y - 0.05, -1.9)
		kam.look_at(Vector3(mx, kopf_y - 0.07, 0))
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(pfad.replace(".png", "_a%d.png" % teil))
	# Augen zu und sprechen
	for f: Figur in figuren:
		f.augen_zu(true)
		f.setze_gefuehl("")
		f.spreche(5.0)
	for k in 37:
		await process_frame
	for teil in 2:
		var mx := teil * 2.0 + 0.75
		kam.position = Vector3(mx, kopf_y - 0.05, -1.9)
		kam.look_at(Vector3(mx, kopf_y - 0.07, 0))
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(pfad.replace(".png", "_b%d.png" % teil))
	quit()
