extends SceneTree
## Staubfahnen hinter fahrenden Wagen im Bild pruefen, ohne die Stadt zu laden:
##   godot --path Godot -s ../Tools/dunstschau.gd -- --bild=<Pfad ohne Endung> [--zeit=17] [--nass=1]

class Testwagen extends Node3D:
	var tempo_ms := 16.0
	func _process(delta: float) -> void:
		position.z -= tempo_ms * delta
		if position.z < -24.0:
			position.z += 60.0


func _initialize() -> void:
	_lauf()


func _lauf() -> void:
	await process_frame
	var pfad := "user://dunst"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--bild="):
			pfad = a.substr(7)
	var env := Environment.new()
	var himmel := ShaderMaterial.new()
	himmel.shader = load("res://shader/himmel.gdshader")
	himmel.set_shader_parameter("wolkenfeld", load("res://texturen/wolkenfeld.png"))
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = himmel
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.fog_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sonne := DirectionalLight3D.new()
	sonne.shadow_enabled = true
	root.add_child(sonne)
	var boden := MeshInstance3D.new()
	var ebene := PlaneMesh.new()
	ebene.size = Vector2(400, 400)
	boden.mesh = ebene
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.20, 0.19, 0.18)
	boden.material_override = m
	root.add_child(boden)
	var kam := Camera3D.new()
	root.add_child(kam)
	kam.look_at_from_position(Vector3(5.5, 2.0, 6.0), Vector3(0, 0.7, -4.0))
	kam.make_current()
	# Uhrzeit steht nur mit --zeit still; die Klasse liest die Schalter selbst.
	var wetter: Node = load("res://scripts/wetter.gd").new()
	root.add_child(wetter)
	wetter.call("richte_ein", sonne, env, himmel)
	var dunst: Node3D = load("res://scripts/strassendunst.gd").new()
	root.add_child(dunst)
	dunst.call("richte_ein", wetter)
	var mesh_klasse: GDScript = load("res://scripts/wagenmesh.gd")
	for k in 2:
		var w := Testwagen.new()
		w.position = Vector3(-3.2 * k, 0, -2.0 + 22.0 * k)
		var netz := MeshInstance3D.new()
		netz.mesh = mesh_klasse.call("netz", Color(0.55, 0.08, 0.06), false, ["kombi", "bus"][k])
		netz.rotation.y = PI / 2.0
		w.add_child(netz)
		w.add_to_group("auto")
		root.add_child(w)
	for i in 4:
		await create_timer(0.9).timeout
		root.get_texture().get_image().save_png("%s_%d.png" % [pfad, i])
	print("DUNSTSCHAU fertig")
	quit(0)
