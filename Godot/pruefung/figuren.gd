extends SceneTree
## Godot --path Godot -s res://pruefung/figuren.gd
## Belebter Hauptplatz: Wer nahe vor der Kamera steht, muss ein echtes Modell tragen,
## auch wenn schon alle Figuren vergeben sind. Die Obergrenze gilt weiter.

const ORTE := [Vector2(-30,-28), Vector2(30,-20), Vector2(-32,14), Vector2(-14,-42), Vector2(6,-14), Vector2(-20,-8)]


func _initialize() -> void:
	_pruefe.call_deferred()


func _pruefe() -> void:
	var szene := Node3D.new()
	root.add_child(szene)
	current_scene = szene
	var welt: Node3D = load("res://szenen/welt.tscn").instantiate()
	szene.add_child(welt)
	welt.drehbuch.automatisch = false
	var kamera := Camera3D.new()
	szene.add_child(kamera)
	kamera.position = Vector3(-4, 12, -12)
	kamera.make_current()
	welt.stadt.fokus = kamera
	var frist := Time.get_ticks_msec() + 45000
	while not welt.hauptplatz_leben._gestellt and Time.get_ticks_msec() < frist:
		await process_frame
	await create_timer(9.0).timeout
	var nah := 0
	var silhouetten := 0
	var spitze := 0
	for ort: Vector2 in ORTE:
		kamera.position = Vector3(ort.x, 10.0, ort.y)
		await create_timer(4.0).timeout
		var figuren := 0
		var hier := 0
		var ohne := 0
		for p: Node3D in get_nodes_in_group("passanten"):
			if not p.has_method("hat_figur"):
				continue
			figuren += int(p.hat_figur())
			if p.global_position.distance_to(kamera.position) < 20.0:
				hier += 1
				ohne += int(not p.hat_figur())
		print("FIGUREN_TEST ort=%s nah=%d silhouetten=%d figuren=%d" % [ort, hier, ohne, figuren])
		nah += hier
		silhouetten += ohne
		spitze = maxi(spitze, figuren)
	var ok := nah >= 20 and silhouetten == 0 and spitze <= 30
	print("FIGUREN_TEST ok=%s nah=%d silhouetten=%d spitze=%d" % [ok, nah, silhouetten, spitze])
	quit(0 if ok else 1)
