extends SceneTree
## Godot --path Godot -s res://pruefung/streife_fest.gd -- --testkonto
## Eine Streife, die in Sichtweite festsitzt, darf nicht ewig stehen: Die Besatzung steigt
## aus und nimmt zu Fuß fest.

func _initialize() -> void:
	_los.call_deferred()


func _los() -> void:
	var szene := Node3D.new()
	root.add_child(szene)
	current_scene = szene
	var welt: Node3D = load("res://szenen/welt.tscn").instantiate()
	szene.add_child(welt)
	welt.drehbuch.automatisch = false
	var frist := Time.get_ticks_msec() + 70000
	while not (welt.drehbuch.bereit and welt.spieler.is_on_floor()) and Time.get_ticks_msec() < frist:
		await process_frame
	var pol: Node = welt.polizei
	pol.einsatz_min_m = 25.0
	pol.einsatz_max_m = 60.0
	pol.setze_sterne(2)
	frist = Time.get_ticks_msec() + 8000
	while pol._streifen.is_empty() and Time.get_ticks_msec() < frist:
		await physics_frame
	var ausgestiegen := false
	var start := Time.get_ticks_msec()
	while pol.festnahmen == 0 and Time.get_ticks_msec() - start < 45000:
		# Beide Wagen kommen nicht vom Fleck, wie hinter einem liegengebliebenen Auto.
		for s: Dictionary in pol._streifen:
			if is_instance_valid(s["auto"]):
				s["auto"]._rollfaktor = 0.0
		if not get_nodes_in_group("fusspolizei").is_empty() and not ausgestiegen:
			ausgestiegen = true
			print("STREIFE_FEST ausgestiegen nach %.1f s" % ((Time.get_ticks_msec() - start) / 1000.0))
		await physics_frame
	var ok: bool = ausgestiegen and pol.festnahmen == 1 and pol.hole_sterne() == 0
	print("STREIFE_FEST ok=%s ausgestiegen=%s festnahmen=%d %s" % [ok, ausgestiegen, pol.festnahmen, pol.debug_streifen()])
	quit(0 if ok else 1)
