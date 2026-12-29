extends SceneTree
## Godot --path Godot -s res://pruefung/zeitanteile.gd -- --testkonto [--ort=x,z,zx,zz]
## Was kostet welcher Teil des Spiels? Schaltet je Skript die Physik- bzw. Bildschleife im
## selben Lauf abwechselnd aus und ein und nennt die eingesparte Zeit je Bild (ms).
const RUNDEN := 5
const DAUER_MS := 700


func _initialize() -> void:
	_los.call_deferred()


func _los() -> void:
	var szene := Node3D.new()
	root.add_child(szene)
	current_scene = szene
	var welt: Node3D = load("res://szenen/welt.tscn").instantiate()
	szene.add_child(welt)
	welt.drehbuch.automatisch = false
	var frist := Time.get_ticks_msec() + 60000
	while not welt.drehbuch.bereit and Time.get_ticks_msec() < frist:
		await process_frame
	var ort := PackedFloat32Array([-694, 194, -660, 150])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ort="):
			ort = a.trim_prefix("--ort=").split_floats(",")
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
		var rest := []
		for n: String in namen:
			if art[1][n].size() >= 20 or n in ["stadtklang", "hauptplatz_leben", "stadt", "belebung", "verkehrsnaehe", "spieler", "hud", "karte", "verkehr"]:
				teile.append([art[0], n, art[1][n]])
			else:
				rest.append_array(art[1][n])
		teile.append([art[0], "uebrige", rest])
	print("ZEITANTEILE Bild gesamt %.1f ms" % await _miss())
	for t: Array in teile:
		var summe := {true: 0.0, false: 0.0}
		for r in RUNDEN * 2 + 2:
			# Reihenfolge an-aus-aus-an, damit ein Trend sich heraushebt.
			var an := r % 4 in [0, 3]
			_schalte(t, an)
			summe[an] += await _miss()
		_schalte(t, true)
		print("ZEITANTEILE %-7s %-18s %4d Knoten  %5.2f ms je Bild" % [t[0], t[1], t[2].size(), (summe[false] - summe[true]) / -(RUNDEN + 1)])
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


func _miss() -> float:
	for i in 3:
		await process_frame
	var von := Time.get_ticks_usec()
	var n := 0
	while Time.get_ticks_usec() - von < DAUER_MS * 1000:
		await process_frame
		n += 1
	return (Time.get_ticks_usec() - von) / 1000.0 / n
