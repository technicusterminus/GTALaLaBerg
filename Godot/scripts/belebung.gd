extends Node
## Belebt jedes Viertel, in dem die Spielfigur gerade ist. Die Stadt hat fest verteilte
## Passanten, in Wohnvierteln einen je Kilometer. Wer weit weg und unsichtbar unterwegs ist,
## bekommt deshalb eine Gehroute in der Nähe. Die Zahl der Figuren bleibt gleich.
const ROUTEN := preload("res://strecke/gehrouten.json")
## Neben Wagen, die halb auf dem Gehweg stehen, macht die Gehroute einen Bogen.
const PARKER := preload("res://strecke/strassenparker.json")
const Tagesplan := preload("res://scripts/stadtalltag.gd")
const ZELLE := 40.0
const UMKREIS := 130.0       ## so weit um die Spielfigur wird belebt
const FERN := 190.0          ## ab hier darf eine Figur umziehen
const SICHER := 105.0        ## näher erscheint niemand im Blickfeld
const MAX_LEUTE := 24
const PLATZ := Rect2(-150, -170, 330, 330)   ## Altstadtkern: hat eigenes Leben

var spieler: Node3D
var verkehr: Verkehr
var wetter: Wetter
var aktiv := true
var umgezogen := 0
var _zellen := {}
var _hoehen := {}       ## Route -> gemessene Punkte; leer, wenn unbrauchbar
var _pool: Array[Passant] = []
var _belegt := {}       ## Passant -> Routennummer
var _uhr := 0.0
var _letzter_ort := Vector3.INF
var _schub := 0         ## nach einem Ortswechsel zügig füllen, auch im Blickfeld


func _ready() -> void:
	aktiv = not "--ohne-belebung" in OS.get_cmdline_user_args()
	var boegen: Dictionary = PARKER.data.get("gehrouten", {})
	for nr: String in boegen:
		ROUTEN.data.routen[int(nr)].p = boegen[nr]
	# Die Datei bleibt beim Neuladen der Welt im Speicher: Dorfrouten nur einmal anhängen.
	var alle: Array = ROUTEN.data.routen
	var dorf: Array = preload("res://scripts/unterdiessen_leben.gd").gehrouten()
	if not is_same(alle[-1], dorf[-1]):
		alle.append_array(dorf)
	for nr in ROUTEN.data.routen.size():
		var p: Array = ROUTEN.data.routen[nr].p
		for i in range(0, p.size(), 2):
			var z := Vector2i(floori(p[i] / 100.0 / ZELLE), floori(p[i + 1] / 100.0 / ZELLE))
			if not _zellen.has(z):
				_zellen[z] = []
			_zellen[z].append(Vector2i(nr, i / 2))
	for p in verkehr.passanten:
		if p.weg.gueltig():
			p.weg_frei.connect(_besetze_weg)
		# Nur gewöhnliche Fußgänger: keine Paare, Tagespläne, Nachbarn oder Szenenfiguren.
		if p.get_script() == Passant and p.begleitung == null and p.tagesplan == null and p.weg.gueltig() \
				and p.halt_am_ziel == Vector2.ZERO and not PLATZ.has_point(Vector2(p.weg.ort.x, p.weg.ort.z)):
			_pool.append(p)


## Nur der Straßenverkehr gibt seine Plätze ab. Eine neue Person bekommt den
## Gehweg, aber weder Namen, Erledigungen noch Gesprächspartner der alten.
func _besetze_weg(alt: Passant) -> void:
	if not alt.tot or alt.is_queued_for_deletion() or not alt.weg.gueltig() or spieler == null:
		return
	var platz := verkehr.passanten.find(alt)
	if platz < 0:
		return
	var kamera := get_viewport().get_camera_3d()
	var route := alt.weg.route
	var raum := verkehr.get_world_3d().direct_space_state
	var frei := PhysicsShapeQueryParameters3D.new()
	var kapsel := CapsuleShape3D.new()
	kapsel.height = 1.75
	kapsel.radius = 0.32
	frei.shape = kapsel
	frei.collision_mask = 1 | Verkehr.PARK_EBENE
	for i: int in [0, route.size() - 1, route.size() / 2, alt.weg.index]:
		var ort := route[i]
		if not Passant.ausser_sicht(kamera, ort) or spieler.global_position.distance_squared_to(ort) < 28.0 * 28.0:
			continue
		frei.transform = Transform3D(Basis.IDENTITY, ort + Vector3.UP * 0.96)
		if not raum.intersect_shape(frei, 1).is_empty():
			continue
		var neu := Passant.new()
		neu.farbe = alt.farbe + 5
		if (neu.farbe * 7 + 3) % Figur.MENSCHEN.size() == alt.modellwunsch:
			neu.farbe += 1
		neu.tempo_ms = randf_range(4.2, 5.6) / 3.6
		neu.halt_am_ziel = alt.halt_am_ziel
		neu.weg.setze(route, alt.weg.rund)
		neu.weg.ort = ort
		neu.weg.index = i
		if alt.tagesplan != null:
			neu.tagesplan = Tagesplan.new(neu.weg, neu.farbe, wetter)
		neu.add_to_group("stadtspaziergang")
		neu.weg_frei.connect(_besetze_weg)
		verkehr.passanten[platz] = neu
		var poolplatz := _pool.find(alt)
		if poolplatz >= 0:
			_pool[poolplatz] = neu
		if _belegt.has(alt):
			_belegt[neu] = _belegt[alt]
			_belegt.erase(alt)
		# Der erste Physiktakt darf die Figur nicht kurz am Kartenursprung zeigen.
		neu.position = verkehr.to_local(ort)
		verkehr.add_child(neu)
		neu.reset_physics_interpolation()
		alt.queue_free()
		return


## Wunschzahl im Umkreis: nach Gehweglänge, Tageszeit und Wetter.
func ziel(punkte: int) -> int:
	var tag := 1.0
	if wetter != null:
		var h := wetter.stunde
		tag = lerpf(0.18, 1.0, smoothstep(5.5, 8.5, h) * (1.0 - smoothstep(20.0, 23.5, h)))
		tag *= 1.0 - 0.45 * wetter.regen
	return clampi(roundi(punkte * 7.5 / 60.0 * tag), 1, MAX_LEUTE) if punkte > 3 else 0


func _physics_process(delta: float) -> void:
	if not aktiv or spieler == null:
		return
	_uhr -= delta
	if _uhr > 0.0:
		return
	_uhr = 0.35
	# In Filmszenen und freien Blicken zählt der Ort der Kamera.
	var hier := spieler.global_position
	var kamera := get_viewport().get_camera_3d()
	if kamera != null and kamera.global_position.distance_squared_to(hier) > 3600.0:
		hier = kamera.global_position
	if _letzter_ort.distance_to(hier) > 120.0:
		_schub = MAX_LEUTE
	_letzter_ort = hier
	if _schub > 0:
		_schub -= 1
		_uhr = 0.05
	var stellen := _stellen(hier)
	if _zahl(hier) >= ziel(stellen.size()) or stellen.is_empty():
		return
	var p := _freier(hier)
	if p == null:
		return
	for versuch in 6:
		var s: Vector2i = stellen[randi() % stellen.size()]
		if _setze(p, s, hier):
			umgezogen += 1
			return


func _stellen(hier: Vector3) -> Array:
	var gefunden := []
	var r := ceili(UMKREIS / ZELLE)
	var m := Vector2i(floori(hier.x / ZELLE), floori(hier.z / ZELLE))
	for x in range(-r, r + 1):
		for y in range(-r, r + 1):
			if Vector2(x, y).length() <= UMKREIS / ZELLE + 0.5:
				gefunden.append_array(_zellen.get(m + Vector2i(x, y), []))
	return gefunden


func _zahl(hier: Vector3) -> int:
	var zahl := 0
	for p in verkehr.passanten:
		if is_instance_valid(p) and not p.tot and p.global_position.distance_squared_to(hier) < UMKREIS * UMKREIS:
			zahl += 1
	return zahl


func _freier(hier: Vector3) -> Passant:
	var kamera := get_viewport().get_camera_3d()
	var auge := kamera.global_position if kamera != null else hier
	for versuch in 14:
		if _pool.is_empty():
			return null
		var p: Passant = _pool[randi() % _pool.size()]
		if not is_instance_valid(p):
			_pool.erase(p)
			continue
		var weit := minf(p.global_position.distance_to(hier), p.global_position.distance_to(auge))
		if weit < FERN or p._figur != null or p.ist_ausgeschaltet() or p.im_gespraech() or p.in_panik() \
				or p.platzstation >= 0 or not p.ist_unterwegs() or not p.is_in_group("passanten"):
			continue
		if weit < 260.0 and kamera != null and kamera.is_position_in_frustum(p.global_position):
			continue
		return p
	return null


func _setze(p: Passant, stelle: Vector2i, hier: Vector3) -> bool:
	var flach := _punkt(stelle)
	var d := flach.distance_to(Vector2(hier.x, hier.z))
	if d > UMKREIS or d < 14.0:
		return false
	var kamera := get_viewport().get_camera_3d()
	if _schub <= 0 and d < SICHER and kamera != null and kamera.is_position_in_frustum(Vector3(flach.x, hier.y + 1.0, flach.y)):
		return false
	for anderer in verkehr.passanten:
		if is_instance_valid(anderer) and Vector2(anderer.global_position.x, anderer.global_position.z).distance_squared_to(flach) < 144.0:
			return false
	var route := _route(stelle.x, hier.y)
	if route.size() < 2:
		return false
	var index := 0
	for i in route.size():
		if Vector2(route[i].x, route[i].z).distance_squared_to(flach) < Vector2(route[index].x, route[index].z).distance_squared_to(flach):
			index = i
	p._flucht_ende()
	p.weg.setze(route, false)
	p.weg.ort = route[index]
	p.weg.index = index
	p.weg.richtung = 1 if randf() < 0.5 else -1
	p.wecke_sofort()
	p._versatz = Vector3.ZERO
	p._pause_bis = 0.0
	p._setze_lage(route[index])
	p.reset_physics_interpolation()
	_belegt[p] = stelle.x
	return true


func _punkt(s: Vector2i) -> Vector2:
	var p: Array = ROUTEN.data.routen[s.x].p
	return Vector2(p[s.y * 2], p[s.y * 2 + 1]) / 100.0


## Gehroute mit gemessener Höhe. An Hindernissen (Mauer, geparkter Wagen, Mast) wird sie
## geteilt und das längste freie Stück genommen. Ungeladene Sektoren später noch einmal.
func _route(nr: int, hoehe: float) -> PackedVector3Array:
	if _hoehen.has(nr):
		return _hoehen[nr]
	var raum := spieler.get_world_3d().direct_space_state
	var form := SphereShape3D.new()
	form.radius = 0.27
	var stoss := PhysicsShapeQueryParameters3D.new()
	stoss.shape = form
	stoss.collision_mask = 1 | Verkehr.PARK_EBENE
	var leute: Array[RID] = []
	var start := _punkt(Vector2i(nr, 0))
	var ursprung := Vector3(start.x, hoehe, start.y)
	for p in verkehr.passanten:
		if is_instance_valid(p) and p.global_position.distance_squared_to(ursprung) < 40000.0:
			leute.append(p.get_rid())
	if spieler is CollisionObject3D:
		leute.append((spieler as CollisionObject3D).get_rid())
	stoss.exclude = leute
	var bestes := PackedVector3Array()
	var stueck := PackedVector3Array()
	var boden_fehlt := false
	var zahlen: Array = ROUTEN.data.routen[nr].p
	var vorige := hoehe
	# Auf einer Route bleiben Maske und ausgeschlossene Personen gleich.
	var strahl := PhysicsRayQueryParameters3D.new()
	strahl.collision_mask = 1
	strahl.exclude = leute
	for i in zahlen.size() / 2:
		var q := _punkt(Vector2i(nr, i))
		strahl.from = Vector3(q.x, vorige + (40.0 if i == 0 else 3.0), q.y)
		strahl.to = Vector3(q.x, vorige - 40.0, q.y)
		var t := raum.intersect_ray(strahl)
		if t.is_empty():
			boden_fehlt = true
			break
		var ort: Vector3 = t.position
		var frei: bool = t.normal.y > 0.85 and t.collider is StaticBody3D
		if frei and not stueck.is_empty():
			var von := stueck[stueck.size() - 1]
			frei = absf(ort.y - von.y) < von.distance_to(ort) * 0.2
			if frei:
				stoss.transform = Transform3D(Basis.IDENTITY, von + Vector3.UP * 0.75)
				stoss.motion = ort - von
				frei = raum.cast_motion(stoss)[0] > 0.99
		if not frei:
			if _laenge(stueck) > _laenge(bestes):
				bestes = stueck
			stueck = PackedVector3Array()
		if t.normal.y > 0.85:
			stueck.append(ort)
			vorige = ort.y
	if boden_fehlt:
		return PackedVector3Array()
	if _laenge(stueck) > _laenge(bestes):
		bestes = stueck
	if _laenge(bestes) < 15.0:
		bestes = PackedVector3Array()
	_hoehen[nr] = bestes
	return bestes


static func _laenge(p: PackedVector3Array) -> float:
	var summe := 0.0
	for i in range(1, p.size()):
		summe += p[i - 1].distance_to(p[i])
	return summe
