extends SceneTree
## Direkter Spielertreffer und die Folgen für eine Fußstreife. Die gleiche
## Probe läuft am freien Platz innerhalb von welt_rauchtest.gd.

func _initialize() -> void:
	_lauf.call_deferred()


func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--testkonto" in args:
		quit(1)
		return
	var bild := ""
	for arg in args:
		if arg.begins_with("--bild="):
			bild = arg.trim_prefix("--bild=")
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	var welt = current_scene
	welt.drehbuch.automatisch = false
	var frist := Time.get_ticks_msec() + 100000
	while welt.auto == null and Time.get_ticks_msec() < frist:
		await physics_frame
	if welt.auto == null:
		quit(1)
		return
	await welt._gehe_zu(Vector3(-10.0, 8.5, 1.0))
	var werte := await pruefe(welt, bild)
	for eintrag in werte:
		print("STREIFE ", eintrag, " ok=", werte[eintrag])
	# Erst die laufenden Sektoranfragen und die Kameraübergabe auslaufen lassen.
	for i in 300:
		await physics_frame
		if i > 24 and welt.stadt._in_arbeit.is_empty(): break
	quit(1 if werte.values().has(false) else 0)


static func _bereit(waffe) -> void:
	# Die Schussfolge wird von der echten Uhr der Waffe begrenzt.
	var frist := Time.get_ticks_msec() + 3500
	while Time.get_ticks_msec() < frist:
		if waffe.ladeende == 0.0 and Time.get_ticks_msec() * 0.001 - waffe._letzter_schuss >= 0.29:
			return
		await waffe.get_tree().physics_frame


static func _beamter(welt, ort: Vector3):
	var p = load("res://scripts/polizist.gd").new()
	p.polizei = welt.polizei
	welt.add_child(p)
	p.global_position = ort
	p.look_at(welt.spieler.global_position)
	return p


static func _funken(welt) -> int:
	var anzahl := 0
	for kind in welt.get_children():
		if kind is CPUParticles3D and kind.one_shot and kind.amount == 14:
			anzahl += 1
	return anzahl


static func pruefe(welt, bild := "") -> Dictionary:
	var baum: SceneTree = welt.get_tree()
	if not baum.root.get_node("Konto")._pruefung:
		return {"testkonto": false}
	var s = welt.spieler
	var l = welt.polizei
	var w = s.waffe
	var werte := {}
	var alt: int = w.art
	var vorher: int = l.festnahmen
	var leitstelle: bool = l.is_physics_processing()
	# Nur die nachrückenden Fahrzeuge pausieren. Die beiden Beamten bewegen
	# sich selbst und prüfen weiter, ob ein ungestörter Zugriff möglich ist.
	l.set_physics_process(false)
	l.setze_sterne(3)
	s.waehle_waffe(w.Art.PISTOLE)
	if w.magazin[w.art] < 4:
		w.nachladen()
	await _bereit(w)
	var start: Vector3 = s.global_position
	var wand := StaticBody3D.new()
	wand.collision_layer = load("res://scripts/verkehr.gd").PARK_EBENE
	wand.collision_mask = 0
	var form := CollisionShape3D.new()
	var kasten := BoxShape3D.new()
	kasten.size = Vector3(2.0, 2.4, 0.10)
	form.shape = kasten
	wand.add_child(form)
	welt.add_child(wand)
	wand.global_position = start + Vector3(0, 1.2, -0.55)
	var p = _beamter(welt, start + Vector3.FORWARD * 1.4)
	var leben: float = p.leben
	var kamera := Camera3D.new()
	if not bild.is_empty():
		welt.add_child(kamera)
		kamera.global_position = start + Vector3(-2.6, 1.27, 0.25)
		kamera.look_at(start + Vector3(0, 0.93, -0.8))
		kamera.make_current()
	for i in 3:
		await baum.physics_frame
	var schuss: bool = s.feuere_auf(p.global_position + Vector3.UP)
	werte.wandschutz = schuss and p.leben == leben and p._griff == 0.0 and l._punkte == 9.0
	await _bereit(w)
	wand.queue_free()
	for i in 8:
		await baum.physics_frame
		if p._griff > 0.0:
			break
	var griff: float = p._griff
	var ort: Vector3 = p.global_position
	var funken := _funken(welt)
	schuss = s.feuere_auf(ort + Vector3.UP)
	var rest: float = p.leben
	werte.erster_treffer = schuss and rest > 0.0 and rest < leben and p.is_physics_processing()
	werte.griff_geloest = griff > 0.0 and p._griff == 0.0
	werte.fahndung = l._punkte > 9.0 and l.sterne >= 3
	werte.reaktion = p._figur != null and p._figur.clip() in ["HitRecieve", "HitRecieve_2"] and _funken(welt) == funken
	for i in 6:
		await baum.physics_frame
	werte.ausfallschritt = p.global_position.z < ort.z - 0.02 and p._griff == 0.0
	if not bild.is_empty():
		await RenderingServer.frame_post_draw
		werte.bild = baum.root.get_texture().get_image().save_png(bild + "Reaktion.png") == OK
	await _bereit(w)
	var zweiter = _beamter(welt, start + Vector3.FORWARD * 3.2)
	var ort2: Vector3 = zweiter.global_position
	var partnerleben: float = zweiter.leben
	schuss = s.feuere_auf(p.global_position + Vector3.UP)
	werte.ausfall = schuss and p.ist_ausgeschaltet() and not p.is_physics_processing() and p._figur != null and p._figur.clip() == "Death"
	for i in 3:
		await baum.physics_frame
	werte.kein_zugriff = p.kontakte == 0 and l.festnahmen == vorher and not p.is_in_group("fusspolizei") and not p.is_in_group("verletzbar")
	werte.keine_kollision = p.collision_layer == 0 and p.collision_mask == 0
	werte.partner = zweiter.is_in_group("fusspolizei") and zweiter.leben == partnerleben and zweiter.global_position.z > ort2.z + 0.05
	# Eine echte Strahlabfrage durch die alte Position muss beim Partner enden.
	var strahl := PhysicsRayQueryParameters3D.create(start + Vector3.UP, zweiter.global_position + Vector3.UP, 17, [s.get_rid()])
	werte.trefferweg_frei = s.get_world_3d().direct_space_state.intersect_ray(strahl).get("collider") == zweiter
	print("STREIFE Leben ", [leben, rest, p.leben], " Griff ", griff, " Fahndung ", l._punkte, " Partner ", zweiter.leben)
	p.queue_free()
	zweiter.queue_free()
	if kamera.is_inside_tree():
		kamera.queue_free()
	else:
		kamera.free()
	l.verwische()
	l.set_physics_process(leitstelle)
	s.waehle_waffe(alt)
	await baum.physics_frame
	return werte
