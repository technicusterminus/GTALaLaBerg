extends SceneTree
## Auf demselben freien Platz wie die vorhandene Festnahmeprüfung.
## --vorher fotografiert auch die frühere, unbewaffnete Fußstreife.


func _initialize() -> void:
	_lauf.call_deferred()


func _lauf() -> void:
	if not "--testkonto" in OS.get_cmdline_user_args():
		quit(1)
		return
	var bild := ""
	for arg in OS.get_cmdline_user_args():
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
	# Die Platzmitte grenzt an vier Sektoren. Ein vorhandener Boden unter
	# der Figur genügt für den Bildvergleich der gegenüberliegenden Häuser nicht.
	frist = Time.get_ticks_msec() + 90000
	while not welt.stadt.umgebung_geladen() and Time.get_ticks_msec() < frist:
		await process_frame
	if not welt.stadt.umgebung_geladen():
		print("EINSATZ Platzansicht unvollständig")
		quit(1)
		return
	welt.hud.hide()
	welt.karte.hide()
	welt.wetter.minuten_je_sekunde = 0.0
	welt.wetter.stunde = 14.0
	welt.wetter._regen_ziel = 0.0
	welt.wetter.regen = 0.0
	welt.wetter._regen_uhr = INF
	welt.wetter._stelle()
	var werte := await pruefe(welt, bild, true, "--vorher" in OS.get_cmdline_user_args())
	for name in werte:
		print("EINSATZ ", name, " ok=", werte[name])
	for i in 300:
		await physics_frame
		if i > 24 and welt.stadt._in_arbeit.is_empty():
			break
	print("EINSATZ Ende ok=", not werte.values().has(false))
	quit(1 if werte.values().has(false) else 0)


static func _platz(s) -> Vector3:
	var start: Vector3 = s.global_position
	var raum: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state
	for i in 16:
		var ort := start + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0) * 13.0
		var q := PhysicsRayQueryParameters3D.create(ort + Vector3.UP, ort - Vector3.UP, 1)
		var boden := raum.intersect_ray(q)
		if boden.is_empty() or not boden.collider is StaticBody3D or absf(boden.position.y - start.y) > 0.4:
			continue
		q.from = boden.position + Vector3.UP * 1.34
		q.to = start + Vector3.UP
		q.collision_mask = 17
		if raum.intersect_ray(q).get("collider") == s:
			return boden.position + Vector3.UP * 0.03
	return Vector3.INF


static func _beamter(welt, ort: Vector3):
	var p = load("res://scripts/polizist.gd").new()
	p.polizei = welt.polizei
	welt.add_child(p)
	p.global_position = ort
	p.look_at(Vector3(welt.spieler.global_position.x, ort.y, welt.spieler.global_position.z))
	return p


static func _foto(k: Camera3D, p, datei: String, fern := false) -> bool:
	var seitlich: Vector3 = p.global_basis.x
	var vor: Vector3 = -p.global_basis.z
	var brust: Vector3 = p.global_position + Vector3.UP * 1.23
	k.position = brust + seitlich * 1.55 + vor * 1.05
	k.look_at(brust + vor * 0.31)
	if fern:
		k.position = brust + seitlich * 1.62 - vor * 2.45 + Vector3.UP * 0.48
		k.look_at(brust + vor * 2.4)
	k.make_current()
	await RenderingServer.frame_post_draw
	return k.get_viewport().get_texture().get_image().save_png(datei + ".png") == OK


static func pruefe(welt, bild := "", voll := false, vorher := false) -> Dictionary:
	var baum: SceneTree = welt.get_tree()
	if not baum.root.get_node("Konto")._pruefung:
		return {"testkonto": false}
	var s = welt.spieler
	var ort := _platz(s)
	if not ort.is_finite():
		return {"pruefort": false}
	var start: Vector3 = s.global_position
	var l = welt.polizei
	var leitstelle: bool = l.is_physics_processing()
	# Vorherige Prüfungen hinterlassen eine angeschlagene Figur. Schon der erste Treffer
	# wäre dann tödlich und das Krankenhaus räumt den Beamten mitten in der Messung weg.
	s.leben = 100.0
	var leben: float = s.leben
	var patronen: Array = s.waffe.magazin.duplicate()
	var werte := {}
	l.set_physics_process(false)
	l.setze_sterne(2)
	var p = _beamter(welt, ort)
	var k: Camera3D
	if not bild.is_empty():
		k = Camera3D.new()
		k.fov = 49
		welt.add_child(k)
	for i in 29:
		await baum.physics_frame
	werte.warnzeit = s.leben == leben
	if k:
		werte.nah = await _foto(k, p, bild + "Anschlag")
		werte.fern = await _foto(k, p, bild + "Abstand", true)
	if not vorher:
		var hand: Vector3 = p._figur.hand_ort()
		werte.waffenhaltung = p.pistole.is_visible_in_tree() and hand.distance_to(p.pistole.global_position) < 0.16 and p._figur.clip() == "Idle_Gun_Pointing"
	for i in 48:
		await baum.physics_frame
		if s.leben < leben:
			break
	print("EINSATZ Ort ", ort, " Leben ", leben, " nach Streifeneinsatz ", s.leben)
	if not vorher:
		werte.beschuss = s.leben < leben and p.pistole.schuesse == 1
		werte.munition = s.waffe.magazin == patronen and l._punkte == 4.0
		werte.huelse = is_instance_valid(p.pistole.huelsen) and p.pistole.huelsen.anzahl == 1
		if k:
			werte.schuss = await _foto(k, p, bild + "Schuss")
	p.queue_free()
	await baum.physics_frame
	if not vorher:
		await _nahprobe(welt, ort, werte, k, bild)
	if voll and not vorher:
		await _schutz(welt, ort, werte)
		await baum.physics_frame
		_einsatz(welt, ort, werte)
	if k:
		k.queue_free()
	l.verwische()
	l.set_physics_process(leitstelle)
	s.leben = leben
	await baum.physics_frame
	werte.stand = s.global_position.distance_to(start) < 0.5
	return werte


## Erst die normale Annäherung, danach die drei möglichen Ausgänge
## desselben Schlags. Der Spieler bleibt am ursprünglichen Prüfort.
static func _nahprobe(welt, ort: Vector3, werte: Dictionary, k: Camera3D, bild: String) -> void:
	var baum: SceneTree = welt.get_tree()
	var s = welt.spieler
	var l = welt.polizei
	var start: Vector3 = s.global_position
	var leben: float = s.leben
	var richtung := (ort - start).slide(Vector3.UP).normalized()
	l.setze_sterne(3)
	var p = _beamter(welt, start + richtung * 1.55 + Vector3.UP * 0.025)
	for i in 16:
		await baum.physics_frame
		if p._schlag > 0.0:
			break
	p.set_physics_process(false)
	werte.ausholen = p._schlag > 0.0 and p._figur != null and p._figur.clip() == "Punch_Right" and s.leben == leben
	var nah: Vector3 = p.global_position
	p._bis = p._jetzt() + 1.0
	werte.sichtkontakt = p.meldet_sicht(s) and p._bis > p._jetzt() + 28.0
	p.global_position += richtung * 1.3
	p._zuschlagen(0.28, start - p.global_position)
	werte.ausweichen = s.leben == leben
	p._zuschlagen(0.32, start - p.global_position)
	p.global_position = nah
	var begonnen: bool = p._zuschlagen(0.08, start - nah)
	var wand := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var kasten := BoxShape3D.new()
	kasten.size = Vector3(1.5, 2.2, 0.04)
	form.shape = kasten
	wand.add_child(form)
	welt.add_child(wand)
	wand.global_transform = Transform3D(Basis.looking_at(richtung), start.lerp(nah, 0.5) + Vector3.UP)
	await baum.physics_frame
	p._zuschlagen(0.21, start - nah)
	werte.schlagschutz = begonnen and not p.meldet_sicht(s) and s.leben == leben
	l.kontakt(p)
	werte.griffschutz = l._uebergabe == null and not s.in_gewahrsam
	p._zuschlagen(0.31, start - nah)
	wand.queue_free()
	p._figur.spiele("Idle")
	p.set_physics_process(true)
	for i in 24:
		await baum.physics_frame
		if s.leben < leben:
			break
	werte.faust = s.leben == leben - 10.0 and p.pistole.schuesse == 0 and p.kontakte == 0
	if k:
		werte.schlagbild = await _foto(k, p, bild + "Faust")
	var fall: int = l._fall
	var besuche: int = s.krankenhausbesuche
	var vorher_fest: int = l.festnahmen
	l.kontakt(p)
	if l._uebergabe != null:
		var u = l._uebergabe
		l.kontakt(p)
		s.verletze(200.0, richtung, load("res://scripts/schaden.gd").Art.BESCHUSS)
		werte.ein_zugriff = l._uebergabe == u and s.krankenhausbesuche == besuche and l.festnahmen == vorher_fest
		u.weiter(0.65)
		werte.haende = s.in_gewahrsam and s.gesperrt and not s.waffe.visible and is_instance_valid(u._haende) \
				and u._haende.haende == 1.0 and p._greifarm.active and p._greifarm.influence > 0.9
		if k:
			for i in 20:
				await baum.physics_frame
			werte.griffbild = await _foto(k, p, bild + "Festnahme")
		werte.blende = u.weiter(0.60) and u._blende.modulate.a > 0.99
	else:
		werte.haende = false
	l.setze_sterne(0)
	l._funkruf(start, fall)
	werte.freigabe = not s.gesperrt and not s.in_gewahrsam and l.sterne == 0 and l._uebergabe == null
	p.queue_free()
	s.leben = leben
	await baum.physics_frame
	l.setze_sterne(5)
	var deckung = _beamter(welt, ort)
	for i in 18:
		await baum.physics_frame
		if deckung._anschlag > 0.0:
			break
	werte.eskalation = deckung._anschlag > 0.0 and deckung._warnzeit < 0.6 and deckung._reichweite() > 33.0
	var vorher: float = deckung.global_position.distance_to(start)
	deckung._pause = 1.0
	for i in 5:
		await baum.physics_frame
	werte.nachsetzen = deckung.global_position.distance_to(start) < vorher - 0.2 and deckung.pistole.schuesse == 0
	deckung.queue_free()
	l.setze_sterne(2)
	await baum.physics_frame


static func _schutz(welt, ort: Vector3, werte: Dictionary) -> void:
	var baum: SceneTree = welt.get_tree()
	var l = welt.polizei
	var s = welt.spieler
	var leben: float = s.leben
	var start: Vector3 = s.global_position
	var richtung := (ort - start).slide(Vector3.UP).normalized()
	var quer := Basis.looking_at(richtung)
	for art in ["wand", "parkauto"]:
		var deckung: StaticBody3D
		if art == "wand":
			deckung = StaticBody3D.new()
			var form := CollisionShape3D.new()
			var mauer := BoxShape3D.new()
			mauer.size = Vector3(3.0, 2.4, 0.16)
			form.shape = mauer
			deckung.add_child(form)
			welt.add_child(deckung)
			deckung.global_transform = Transform3D(quer, start + richtung * 2.5 + Vector3.UP)
		else:
			s.ducke(true)
			var wagen := {"modell": "klein", "lage": Transform3D(quer.rotated(Vector3.UP, PI/2), start + richtung * 2.5)}
			welt.verkehr._parkhuelle(wagen)
			deckung = wagen.ziel
		var p = _beamter(welt, ort)
		for i in 64:
			await baum.physics_frame
		werte[art] = s.leben == leben and p.pistole.schuesse == 0 and p._anschlag == 0.0
		deckung.queue_free()
		p.queue_free()
		await baum.physics_frame
	s.ducke(false, true)
	var nah = _beamter(welt, start + richtung * 1.65 + Vector3.UP * 0.1)
	for i in 41:
		await baum.physics_frame
	var abstand: float = nah.global_position.distance_to(s.global_position)
	print("EINSATZ Abstand nach 41 Takten ", abstand)
	werte.nahbereich = abstand >= 2.35 and nah._anschlag > 0.0 and s.leben == leben
	nah.queue_free()
	l.setze_sterne(1)
	var streife = _beamter(welt, ort)
	for i in 63:
		await baum.physics_frame
	werte.ein_stern = s.leben == leben and streife.pistole.schuesse == 0
	streife.queue_free()
	l.setze_sterne(3)
	var beamter = _beamter(welt, ort)
	for i in 36:
		await baum.physics_frame
	werte.bereit = beamter._anschlag > 0.0
	beamter.verletze(5, richtung, load("res://scripts/schaden.gd").Art.BESCHUSS)
	for i in 24:
		await baum.physics_frame
	werte.unterbrochen = s.leben == leben and beamter.pistole.schuesse == 0
	beamter.verletze(140, richtung, load("res://scripts/schaden.gd").Art.BESCHUSS)
	for i in 60:
		await baum.physics_frame
	werte.ausfall = beamter.ist_ausgeschaltet() and s.leben == leben and beamter.pistole.schuesse == 0
	beamter.queue_free()
	var ende = _beamter(welt, ort)
	for i in 36:
		await baum.physics_frame
	l.setze_sterne(0)
	for i in 35:
		await baum.physics_frame
	werte.ende = s.leben == leben and ende.pistole.schuesse == 0 and ende._anschlag == 0.0
	ende.queue_free()


## Derselbe Weg von der stehenden Streife zur Fußbesatzung wie im Spiel.
static func _einsatz(welt, ort: Vector3, werte: Dictionary) -> void:
	var baum: SceneTree = welt.get_tree()
	var l = welt.polizei
	var voriger_funk: float = l._fuss_bis
	var streifen: Array = l._streifen
	var auto = load("res://scripts/verkehrsauto.gd").new()
	auto.polizei = true
	auto.modell = "limousine"
	welt.add_child(auto)
	var start: Vector3 = welt.spieler.global_position
	auto.setze_lage(ort, start - ort)
	l._streifen = [{"auto": auto, "im_einsatz": true}]
	l.setze_sterne(2)
	l._pflege_fussstreife(start, voriger_funk + 1.0)
	var leute := baum.get_nodes_in_group("fusspolizei")
	werte.zwei_sterne = leute.size() == 1 and not leute[0].zugriff
	l.setze_sterne(3)
	l._pflege_fussstreife(start, voriger_funk + 27.0)
	leute = baum.get_nodes_in_group("fusspolizei")
	werte.drei_sterne = leute.size() == 2 and leute[0].zugriff != leute[1].zugriff
	for p in leute:
		p.queue_free()
	l._streifen = streifen
	l._fuss_bis = voriger_funk
	l.setze_sterne(0)
	auto.queue_free()
