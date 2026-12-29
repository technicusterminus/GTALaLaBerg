extends SceneTree
## Godot --path Godot -s res://pruefung/zeitanteile.gd -- --testkonto [--ort=x,z,zx,zz]
## Was kostet welcher Teil des Spiels? Ruft je Skript die Physik- bzw. Bildschleife selbst auf
## und stoppt ihre Rechenzeit: Mittel und Spitze je Takt (ms). Bilder schwanken um ±2 ms und
## taugen für so kleine Anteile nicht.
const TAKTE := 60


func _initialize() -> void:
	_los.call_deferred()


func _los() -> void:
	var szene := Node3D.new()
	root.add_child(szene)
	current_scene = szene
	var welt: Node3D = load("res://szenen/welt.tscn").instantiate()
	szene.add_child(welt)
	welt.drehbuch.automatisch = false
	var frist := Time.get_ticks_msec() + 150000
	while not welt.drehbuch.bereit and Time.get_ticks_msec() < frist:
		await process_frame
	print("STADT_BEREIT %s nach %.0f s" % [welt.drehbuch.bereit, Time.get_ticks_msec() / 1000.0])
	if not welt.drehbuch.bereit:   # langsamer Rechner: lieber abbrechen als eine leere Stadt messen
		quit(2)
		return
	var ort := PackedFloat32Array([-694, 194, -660, 150])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ort="):
			ort = PackedFloat32Array(Array(a.trim_prefix("--ort=").split_floats(",")))
	welt.versetze_spieler(Vector3(ort[0], 40, ort[1]))
	await create_timer(3.0).timeout
	var blick := Camera3D.new()
	blick.far = 4000.0
	szene.add_child(blick)
	blick.global_position = welt._boden(Vector3(ort[0], 0, ort[1])) + Vector3.UP * 1.7
	blick.look_at(welt._boden(Vector3(ort[2], 0, ort[3])) + Vector3.UP * 3.5)
	blick.make_current()
	await create_timer(9.0).timeout
	var physik := {}
	var bild := {}
	_sammle(root, physik, bild)
	var teile := []
	for art in [["physik", physik], ["bild", bild]]:
		var namen: Array = art[1].keys()
		namen.sort_custom(func(a, b): return art[1][a].size() > art[1][b].size())
		for n: String in namen:
			teile.append([art[0], n, art[1][n]])
	var liste := []
	for t: Array in teile:
		_schalte(t, false)
		var summe := 0
		var spitze := 0
		for i in TAKTE:
			if t[0] == "physik": await physics_frame
			else: await process_frame
			var dt := 1.0 / 60.0 if t[0] == "physik" else root.get_process_delta_time()
			var von := Time.get_ticks_usec()
			for k in t[2]:
				if is_instance_valid(k):
					if t[0] == "physik": k._physics_process(dt)
					else: k._process(dt)
			var d := Time.get_ticks_usec() - von
			summe += d
			spitze = maxi(spitze, d)
		_schalte(t, true)
		liste.append([summe / 1000.0 / TAKTE, spitze / 1000.0, t])
	liste.sort_custom(func(a, b): return a[0] > b[0])
	for l: Array in liste:
		print("ZEITANTEILE %-7s %-20s %4d Knoten  Mittel %6.3f ms  Spitze %6.2f ms" % [l[2][0], l[2][1], l[2][2].size(), l[0], l[1]])
	quit(0)


func _sammle(k: Node, physik: Dictionary, bild: Dictionary) -> void:
	var s: Script = k.get_script()
	if s != null and s != get_script():
		var n := s.resource_path.get_file().get_basename()
		if k.is_physics_processing():
			if not physik.has(n): physik[n] = []
			physik[n].append(k)
		if k.is_processing():
			if not bild.has(n): bild[n] = []
			bild[n].append(k)
	for c in k.get_children():
		_sammle(c, physik, bild)


func _schalte(t: Array, an: bool) -> void:
	for k in t[2]:
		if is_instance_valid(k):
			if t[0] == "physik": k.set_physics_process(an)
			else: k.set_process(an)
