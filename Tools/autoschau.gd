extends SceneTree
## Alle Fahrzeugtypen einzeln im Spiellicht, von vorn und hinten, als eine Bildtafel.
## python Tools/teste_godot_verdeckt.py GODOT --path Godot -s ../Tools/autoschau.gd
##   -- --bild=C:/.../autos [--nur=klein,kombi] [--licht] [--nacht]
const ALLE := ["klein","limousine","kombi","bus","sport","renn","super","city","transporter","lkw","stadtbus"]
const LACKE := {"klein":"b3262b","limousine":"26303c","kombi":"8f979c","bus":"e4e2da","sport":"d8a515",
	"renn":"1f5fa8","super":"c9461c","city":"5b9c8c","transporter":"e8e8e4","lkw":"3f6b94","stadtbus":"c8ccce"}

func _initialize() -> void:
	_ablauf()


func _wert(name: String, sonst: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(name + "="):
			return a.substr(name.length() + 1)
	return sonst


func _ablauf() -> void:
	await process_frame
	var licht := "--licht" in OS.get_cmdline_user_args()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1100, 640)
	root.msaa_3d = Viewport.MSAA_4X
	var buehne := Node3D.new()
	root.add_child(buehne)
	var himmel := ShaderMaterial.new()
	himmel.shader = load("res://shader/himmel.gdshader")
	himmel.set_shader_parameter("wolkenfeld", load("res://texturen/wolkenfeld.png"))
	var sky := Sky.new()
	sky.sky_material = himmel
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.60, 0.55, 0.48)
	env.ambient_light_energy = 0.55
	env.ambient_light_sky_contribution = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	buehne.add_child(we)
	var sonne := DirectionalLight3D.new()
	sonne.rotation_degrees = Vector3(-38, 140, 0)
	sonne.light_color = Color(1.0, 0.96, 0.90)
	sonne.light_energy = 1.75
	sonne.shadow_enabled = true
	sonne.directional_shadow_max_distance = 40.0
	buehne.add_child(sonne)
	if "--nacht" in OS.get_cmdline_user_args():
		# Werte wie wetter.gd bei tag = 0.
		RenderingServer.global_shader_parameter_set("nacht", 1.0)
		sonne.light_energy = 0.12
		sonne.light_color = Color(0.6, 0.7, 1.0)
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.02, 0.025, 0.05)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.22, 0.27, 0.40)
		env.ambient_light_energy = 0.09
		env.tonemap_exposure = 1.45
	var boden := MeshInstance3D.new()
	var platte := PlaneMesh.new()
	platte.size = Vector2(200, 200)
	boden.mesh = platte
	var teer := StandardMaterial3D.new()
	teer.albedo_color = Color(0.16, 0.16, 0.17)
	teer.roughness = 0.95
	boden.material_override = teer
	buehne.add_child(boden)
	var kam := Camera3D.new()
	kam.fov = 34.0
	buehne.add_child(kam)
	kam.make_current()
	var ziel := _wert("--bild", "user://autos")
	var nur := _wert("--nur", "")
	var liste: Array = Array(nur.split(",")) if nur != "" else ALLE
	var dreiecke := {}
	for modell: String in liste:
		var m := MeshInstance3D.new()
		var start := Time.get_ticks_usec()
		m.mesh = Wagenmesh.netz(Color(LACKE.get(modell, "808080")), false, modell, false)
		print("AUTOSCHAU bauzeit ", modell, " ms ", (Time.get_ticks_usec() - start) / 1000)
		buehne.add_child(m)
		if Wagenmesh.Flotte.TYPEN.has(modell):
			Wagenmesh.Flotte.kennzeichen(m, modell, 27)
		# Raeder und Bremsen einzeln wie beim fahrenden Wagen (verkehrsauto.gd).
		var lagen := Wagenmesh.radlagen(modell)
		for k in lagen.size():
			for netz: ArrayMesh in [Wagenmesh.rad_netz(modell, k / 2, k % 2 == 0), Wagenmesh.bremse_netz(modell, k / 2, k % 2 == 0)]:
				var rad := MeshInstance3D.new()
				rad.mesh = netz
				rad.position = Vector3(lagen[k].x, lagen[k].y, lagen[k].z)
				m.add_child(rad)
		if licht:
			for n in ["licht", "bremse"]:
				m.set_instance_shader_parameter(n, 1.0)
		var n := 0
		for s in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(s)
			n += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
		dreiecke[modell] = [n, m.mesh.get_surface_count()]
		var box := m.mesh.get_aabb()
		var mitte := box.get_center() * Vector3(1, 0.92, 0)
		var weit := box.size.x * 1.02 + box.size.y * 0.75
		for seite: Array in [["vorn", Vector3(0.80, 0.25, 0.62)], ["hinten", Vector3(-0.80, 0.27, 0.62)]]:
			kam.global_position = mitte + (seite[1] as Vector3).normalized() * weit
			kam.look_at(mitte)
			for k in 10:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s_%s_%s.png" % [ziel, modell, seite[0]])
		m.free()
	print("AUTOSCHAU ", dreiecke)
	quit(0)
