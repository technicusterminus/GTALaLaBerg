extends "res://scripts/regionalbahn.gd"
## Bedarfsfahrt auf Gleis 2. Die Spielwelt hält den Sonderzug zum Einsteigen
## bereit. Der Zug verlässt den Bahnsteig erst, wenn der Spieler an Bord ist.
const PLAN := preload("res://strecke/fuchstalbahn.json")
const KANTE := 1.67
const BREITE := 3.74
const NIVEAU := 0.49
var damm := preload("res://scripts/bahndamm.gd").new()
var _welt
var _anfrage := 0.0
var _steige: Array[StaticBody3D] = []
var _halt_z := PackedFloat32Array()
const Trasse := preload("res://scripts/gleisbau.gd")
const Uebergang := preload("res://scripts/bahnuebergang.gd")
## Sicherung nach OpenStreetMap: Z-Lage und Art der Schranke. Bei Z 2711 kreuzt die B 17: In Wirklichkeit
## taucht sie dort unter dem Gleis durch, hier liegt sie ebenerdig. Dazu Straßenrichtung und halbe Breite.
const SICHERUNG := [[332.0,"full"],[691.94,"no"],[1535.56,"no"],[1683.63,"half"],[1701.12,"yes"],
	[2356.2,"no"],[2711.6,"half",[Vector2(-1.9,-3.7),Vector2(1.9,3.7)],3.9],[4365.98,"yes"],[6516.22,"no"],[7612.32,"no"]]
const LANDTEMPO := 40.0
## Voller Bremsweg zuzüglich einer Wagenlänge zum Einblenden.
const VORLAUF := LANDTEMPO*LANDTEMPO/(2.0*BREMSUNG)+22.0
var uebergaenge: Array[Uebergang] = []
var spult := false
var _gepfiffen := -1


func _ready() -> void:
	name = "Fuchstalbahn"
	hoechsttempo = LANDTEMPO
	_welt = get_parent().welt
	linie = "Fuchstalbahn"
	wagenanschrift = "Fuchstalbahn   ·   Sonderfahrt"
	bahnsteigseite = -1
	radhoehe = 0.0
	var plan: Dictionary = PLAN.data
	add_child(damm)
	damm.baue(plan)
	# Die Achse ist bereits in Abständen kleiner 3 m abgetastet.
	gleis.bake_interval = 3.0
	for punkt: Array in plan.achse:
		gleis.add_point(Vector3(punkt[0], punkt[1], punkt[2]))
	bahnsteige = plan.halte.size()
	streckenplan.clear()
	for halt: Dictionary in plan.halte:
		streckenplan.append(halt.name)
		var punkt := gleis.get_point_position(int(halt.index))
		_halt_z.append(punkt.z)
		halte.append(gleis.get_closest_offset(punkt))
	for i in halte.size():
		_bahnsteig(i)
	for u: Array in SICHERUNG:
		var i := Trasse.index_bei(u[0])
		var neu := Uebergang.new()
		add_child(neu)
		neu.baue(i,u[1],u[2] if u.size()>2 else damm.WEGE.get(u[0],[]),u[3] if u.size()>3 else Uebergang.HALB)
		neu.bei = gleis.get_closest_offset(gleis.get_point_position(i))
		uebergaenge.append(neu)
	_bereitstellen(0)
	_dichtung = _fensterrahmen()
	_zug_bauen()


func _bereitstellen(nr: int) -> void:
	letztes_ziel = nr
	richtung = -1 if nr == halte.size()-1 else 1
	station = nr + richtung
	strecke = halte[nr]
	tempo = 0
	wartezeit = AUFENTHALT
	for gruppe in gruppen:
		gruppe.halt = -1
	_beschriften()


func _physics_process(delta: float) -> void:
	_sichere(delta)
	# Nach dem Fahrgastwechsel steht der Sonderzug mit offenen Türen bereit.
	# Keine laufenden Transformationsupdates am abgestellten Zug.
	if wartezeit >= 2.0 and wartezeit <= 3.5 and _welt.zugtuer.get("zug") != self:
		_anfrage -= delta
		if _anfrage > 0.0 or not is_instance_valid(_welt.spieler) or not _welt.spieler.is_inside_tree():
			return
		_anfrage = 0.5
		var p: Vector3 = _welt.spieler.global_position
		var kamera := get_viewport().get_camera_3d()
		if kamera and kamera.global_position.distance_squared_to(wagen[0].global_position) < 650*650:
			return
		for i in halte.size():
			if i != letztes_ziel and p.distance_squared_to(gleis.sample_baked(halte[i])) < 520*520:
				_bereitstellen(i)
				break
		if wartezeit <= 3.5:
			return
	super._physics_process(delta)


## Schranken laufen auch bei stehendem Zug weiter, sonst bliebe eine nach dem
## Umsetzen des Zuges geschlossen.
func _sichere(delta: float) -> void:
	for i in uebergaenge.size():
		var u := uebergaenge[i]
		u.aktualisiere(delta, strecke, HALB*2, richtung*tempo, ANZUG, absf(halte[station]-strecke))
		var entfernt := (u.bei-strecke)*richtung
		if not u.gesichert and _gepfiffen != i and tempo > 5.0 and entfernt > HALB*2 \
				and entfernt < minf(absf(halte[station]-strecke),maxf(170.0,tempo*7.0)):
			_gepfiffen = i
			Ton.einmal(get_tree(), "SFX_Hupe", wagen[0].global_position+Vector3.UP*3, 5.0, 0.72)


func besetzt() -> bool:
	return _welt.zugtuer.get("zug") == self


func kann_spulen() -> bool:
	return besetzt() and not spult and wartezeit <= 0.0 and absf(halte[station]-strecke) > VORLAUF+270.0


## Abblenden, kurz vor den nächsten Halt setzen, Boden laden, aufblenden.
func spulen() -> void:
	if not kann_spulen():
		return
	spult = true
	var ebene := CanvasLayer.new()
	ebene.layer = 6
	var blende := ColorRect.new()
	blende.color = Color(0,0,0,0)
	blende.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blende.set_anchors_preset(Control.PRESET_FULL_RECT)
	ebene.add_child(blende)
	add_child(ebene)
	var zu := create_tween()
	zu.tween_property(blende, "color:a", 1.0, 0.45)
	await zu.finished
	# Während des Abblendens kann der Zug schon angekommen sein.
	if besetzt() and wartezeit <= 0.0 and absf(halte[station]-strecke) > VORLAUF:
		var lief := is_physics_processing()
		set_physics_process(false)
		strecke = halte[station]-richtung*VORLAUF
		tempo = hoechsttempo
		_setze_wagen()
		_sichere(0.0)
		var hier := gleis.sample_baked(strecke)
		var dort := gleis.sample_baked(halte[station])
		damm.lade_bei(hier)
		damm.lade_bei(dort)
		var frist := Time.get_ticks_msec()+12000
		while Time.get_ticks_msec() < frist and not (boden_bereit(hier) and boden_bereit(dort)):
			await get_tree().process_frame
		set_physics_process(lief)
	var auf := create_tween()
	auf.tween_property(blende, "color:a", 0.0, 0.6)
	await auf.finished
	ebene.queue_free()
	spult = false


## Östlich von X -1355 trägt südlich der Stadt der Bahndamm, sonst Stadt oder Flur.
func boden_bereit(p: Vector3) -> bool:
	if p.z < damm.GRENZE:
		return _welt.stadt.ist_geladen(String(_welt.stadt.eintrag_fuer(p).get("id","")))
	return p.x > damm.RAND or _welt.sued.aktiv.has(_welt.sued._ecke(Vector2(p.x,p.z)))


func ausgang(tuer: Dictionary) -> Vector3:
	if not offen() or tuer.get("zug") != self:
		return Vector3.INF
	var p: Vector3 = tuer.wagen.to_global(Vector3(tuer.seite*2.85, NIVEAU, tuer.z))
	# Beide südlichen Halte liegen außerhalb der 90 Stadtsektoren.
	# Der Ausstieg braucht die tatsächlich geladene begehbare Bahnsteigfläche.
	var probe := PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.4, p-Vector3.UP*0.4, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(probe)
	return hit.position+Vector3.UP*0.07 if hit.get("collider") == _steige[letztes_ziel] else Vector3.INF


func fahrtziel() -> String:
	return "Unterdießen" if richtung > 0 else "Landsberg (Lech)"


func haltestelle() -> String:
	return streckenplan[letztes_ziel]


func _beschriften() -> void:
	for anzeige in _innenanzeigen:
		anzeige.text = "Nächster Halt   ·   " + streckenplan[station]
	for anzeige in _anzeigen:
		anzeige.text = "S  " + fahrtziel()


func _material(ton: String) -> StandardMaterial3D:
	match ton:
		"#285488", "#285491", "#2e5793", "#30558d", "#345888":
			return super._material("#246353")
		"#769caf":
			return super._material("#bd8940")
	return super._material(ton)


func lichte_flur(ecke: Vector2i, daten: PackedFloat32Array) -> PackedFloat32Array:
	# Auf 400 m Länge weicht die Kurve höchstens 200 m vom Mittelpunkt ab.
	# Die meisten Kacheln werden daher ohne Kopie direkt an die GPU gegeben.
	if ecke.y > 7720 or absf(damm._bei(ecke.y+200).x-ecke.x-200) > 420.0:
		return daten
	var behalten := 0
	for i in range(0,daten.size(),16):
		# 3 Transformationszeilen mit Verschiebung, danach die Instanzfarbe.
		var z := daten[i+11]
		if z <= 7720.0:
			var spur := damm._bei(z)
			var dx := daten[i+3]-spur.x
			var am_halt := false
			for h in _halt_z:
				am_halt = am_halt or absf(z-h) < 28.0
			if dx < 5.0 and dx > (-8.0 if am_halt else -5.0):
				continue
		if behalten < i:
			for j in 16:
				daten[behalten+j] = daten[i+j]
		behalten += 16
	if behalten != daten.size():
		daten.resize(behalten)
	return daten


func _lage(s: float) -> Transform3D:
	var achse := gleis.sample_baked(s-0.8).direction_to(gleis.sample_baked(s+0.8))
	return Transform3D(Basis.looking_at(achse, Vector3.UP), gleis.sample_baked(s))


func _kante(s: float, d: float) -> Vector3:
	var t := _lage(s+d)
	# Die mit der Plattform verbundenen Rampen laufen über 8 m bis ins Gelände.
	return t * Vector3(KANTE+BREITE/2, NIVEAU-0.78*clampf((absf(d)-17.0)/8.0,0,1), 0)


func _bahnsteig(nr: int) -> void:
	var steiger := StaticBody3D.new()
	steiger.name = "Bahnsteig%d" % nr
	add_child(steiger)
	_steige.append(steiger)
	var s := halte[nr]
	var teile := {}
	var a := _kante(s, -25.0)
	for i in 25:
		var b := _kante(s, -23.0+2.0*i)
		var lage := Transform3D(Basis.looking_at(a.direction_to(b), Vector3.UP), (a+b)*0.5)
		var laenge := a.distance_to(b)+0.012
		var form := CollisionShape3D.new()
		var kasten := BoxShape3D.new()
		kasten.size = Vector3(BREITE, 0.9, laenge)
		form.shape = kasten
		form.transform = lage.translated_local(Vector3.DOWN*0.45)
		steiger.add_child(form)
		# Beton, weiße Sicherheitslinie, taktiler Plattenstreifen und Fugen.
		for zeile: Array in [
				["#99978e", Vector3(0,-0.45,0), kasten.size],
				["#e5e3d1", Vector3(-1.72,0.008,0), Vector3(0.13,0.018,laenge)],
				["#cfc9b4", Vector3(-1.22,0.008,0), Vector3(0.29,0.018,laenge)],
				["#706f69", Vector3(0.17,0.004,0.985), Vector3(3.35,0.009,0.014)]]:
			var ton: String = zeile[0]
			if not teile.has(ton):
				teile[ton] = []
			teile[ton].append(Transform3D(lage.basis*Basis.from_scale(zeile[2]), lage*zeile[1]))
		a = b
	for ton: String in teile:
		var gruppe := MultiMesh.new()
		gruppe.transform_format = MultiMesh.TRANSFORM_3D
		gruppe.mesh = _wuerfel
		gruppe.instance_count = teile[ton].size()
		for i in gruppe.instance_count:
			gruppe.set_instance_transform(i, teile[ton][i])
		var feld := MultiMeshInstance3D.new()
		feld.multimesh = gruppe
		feld.material_override = _material(ton)
		feld.visibility_range_end = 490
		steiger.add_child(feld)
	for d: float in [-13.7, 13.7]:
		var schild := Node3D.new()
		steiger.add_child(schild)
		schild.transform = _lage(s+d).translated_local(Vector3(5.05, NIVEAU, 0))
		for z: float in [-1.4,1.4]:
			_teil(schild, Vector3(0,1.25,z), Vector3(0.075,2.50,0.075), "#676f70")
		_teil(schild, Vector3(0,2.24,0), Vector3(0.12,0.55,3.54), "#203e65")
		for seite: int in [-1,1]:
			_anzeige(schild, Vector3(seite*0.066,2.24,0), seite*PI/2,
					streckenplan[nr], 0.24, Color.WHITE)
	var dach := Node3D.new()
	steiger.add_child(dach)
	dach.transform = _lage(s).translated_local(Vector3(4.98, NIVEAU, 0))
	for z: float in [-2.2,0.0,2.2]:
		_teil(dach,Vector3(0,1.31,z),Vector3(0.085,2.62,0.085),"#4b565a")
		_teil(dach,Vector3(-0.61,2.56,z),Vector3(1.33,0.10,0.10),"#4b565a")
	for z: float in [-1.1,1.1]:
		_teil(dach,Vector3(0,1.4,z),Vector3(0.025,2.26,2.11),GLAS)
		_teil(dach,Vector3(-0.30,0.46,z),Vector3(0.52,0.11,2.07),"#916647")
		for fuss: float in [-0.74,0.74]:
			_teil(dach,Vector3(-0.30,0.19,z+fuss),Vector3(0.33,0.41,0.08),"#4b565a")
	_teil(dach,Vector3(-0.62,2.67,0),Vector3(1.75,0.13,4.92),"#415155")
	_teil(dach,Vector3(-0.63,2.52,0),Vector3(0.11,0.04,3.96),"#fff1ce")
	_teil(dach,Vector3(-0.48,2.26,0),Vector3(0.06,0.38,3.47),"#283333")
	_anzeige(dach,Vector3(-0.52,2.26,0),-PI/2,"Fuchstalbahn   ·   Sonderfahrt",0.17,Color("#f7ca61"))
