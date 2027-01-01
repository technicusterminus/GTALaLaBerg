extends Node
## Hält den Verkehr dort, wo die Spielfigur ist. 70 Wagen verteilen sich sonst auf 160 km
## Rundkurse. Wer weit weg und unsichtbar fährt, wechselt auf einen Kurs in der Nähe und
## kommt von außerhalb des Blickfelds angefahren. Die Zahl der Wagen bleibt gleich. Wo kein
## Rundkurs verläuft, gibt es Durchfahrten: Am Ende hält der Wagen und zieht unbeobachtet weiter.
const DURCHFAHRTEN := preload("res://strecke/fahrkurse.json")
const SPUREN := preload("res://strecke/strassenparker.json")
const ZELLE := 64.0
const ERSTE_DURCHFAHRT := 70  ## Nummer der ersten Durchfahrt in strassenparker.json
const SCHRITT := 15.0        ## Abstand der möglichen Einfahrstellen auf einem Kurs (m)
const UMKREIS := 210.0       ## hier wird gezählt und gefüllt
const FERN := 320.0          ## ab hier darf ein Wagen umziehen
const SICHER := 150.0        ## im Blickfeld erscheint keiner näher
const NAH := 60.0            ## auch hinter der Figur nicht näher
const LUECKE := 22.0         ## Abstand zu jedem anderen Fahrzeug beim Einfahren (m)
const MAX_WAGEN := 12
const SCHWER := ["bus", "stadtbus", "lkw"]

var spieler: Node3D
var verkehr: Verkehr
var wetter: Wetter
var aktiv := true
var bereit := false          ## erst wenn die Figur freigegeben ist: der Startverkehr bleibt unberührt
var umgezogen := 0
var _kurse := []
var _zellen := {}
var _pool: Array[Verkehrsauto] = []
var _uhr := 0.0
var _letzter_ort := Vector3.INF
var _schub := 0


func _ready() -> void:
	aktiv = not "--ohne-verkehrsnaehe" in OS.get_cmdline_user_args()
	var fest := {}
	for gruppe: Array in verkehr.startverkehr.values():
		for e: Dictionary in gruppe:
			fest[e.nr] = true
	for nr in verkehr.autos.size():
		var a: Verkehrsauto = verkehr.autos[nr]
		# Auf der Kraftfahrstraße fahren nur ihre eigenen Wagen, keine Räder aus der Stadt.
		if a.has_meta("b17") or a.has_meta("b17nord"):
			continue
		if a.get_script() != Verkehrsauto or a.polizei or not a.weg.rund or a.breiten.is_empty():
			continue
		var kurs := {"route": a.weg.route, "breiten": a.breiten, "klassen": a.klassen, "klasse": a.klasse,
				"kreuzungen": a.kreuzungen, "sp": a.spurversatz, "rr": a.spurrand,
				"sg": a.spurversatz_gegen, "rg": a.spurrand_gegen}
		_merke_stellen(_kurse.size(), a.weg.route)
		_kurse.append(kurs)
		# Wagen 0 dient dem Rauchtest als Messpunkt, ob der Verkehr überhaupt fährt.
		# Die Wagen aus Unterdießen bleiben im Ort; ihre Kurse stehen trotzdem allen offen.
		if nr > 0 and not fest.has(nr) and not a.modell in SCHWER and not a.has_meta("dorf"):
			_pool.append(a)


	for i in DURCHFAHRTEN.data.kurse.size():
		var k: Dictionary = DURCHFAHRTEN.data.kurse[i]
		var sp: Dictionary = SPUREN.data.spuren.get(str(ERSTE_DURCHFAHRT + i), {})
		var kurs := {"route": verkehr._route(k.p), "breiten": PackedFloat32Array(k.bp), "klassen": PackedInt32Array(k.kp),
				"klasse": int(k.klasse), "kreuzungen": PackedInt32Array(k.kreuzungen), "offen": true,
				"sp": PackedFloat32Array(sp.get("sp", [])), "rr": PackedFloat32Array(sp.get("rr", [])),
				"sg": PackedFloat32Array(sp.get("sg", [])), "rg": PackedFloat32Array(sp.get("rg", []))}
		# Auf einer Hauptstraße hält niemand mitten auf der Spur. Führt auch ein Kurs zurück, ist sie
		# in beiden Richtungen frei: Dann wendet der Wagen und pendelt. Sonst entfällt der Kurs.
		if kurs.klassen.is_empty() or kurs.klassen[-1] <= 1:
			if not _hat_rueckweg(i):
				continue
			_pendle(kurs)
		else:
			_parke_am_ende(kurs)
		_merke_stellen(_kurse.size(), kurs.route)
		_kurse.append(kurs)


func _hat_rueckweg(nr: int) -> bool:
	var p: Array = DURCHFAHRTEN.data.kurse[nr].p
	var n := p.size()
	for k: Dictionary in DURCHFAHRTEN.data.kurse:
		var q: Array = k.p
		var m := q.size()
		if Vector2(p[0] - q[m - 3], p[1] - q[m - 2]).length() < 1200.0 and Vector2(p[n - 3] - q[0], p[n - 2] - q[1]).length() < 1200.0:
			return true
	return false


## Aus einer Durchfahrt wird ein Umlauf: hin, im Halbkreis wenden, auf der anderen Spur zurück.
## Die Spurlage steckt im Pfad, daher kein weiterer Versatz und kein Überholen (Breite unter 5,5 m).
func _pendle(kurs: Dictionary) -> void:
	var p: PackedVector3Array = kurs.route
	var n := p.size()
	var pfad := PackedVector3Array()
	var breiten := PackedFloat32Array()
	var klassen := PackedInt32Array()
	var rand := PackedFloat32Array()
	for seite in 2:
		for j in n:
			var i := j if seite == 0 else n - 1 - j
			var vor := p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)]
			vor = vor.slide(Vector3.UP).normalized() * (1.0 if seite == 0 else -1.0)
			var rechts := Vector3(-vor.z, 0, vor.x)
			var breite: float = kurs.breiten[i]
			var liste: PackedFloat32Array = kurs.sp if seite == 0 else kurs.sg
			var spur: float = liste[i] if liste.size() == n else breite * 0.25
			var punkte := [p[i] + rechts * spur]
			if j == n - 1:
				var halb := maxf(spur, 2.2)
				for w in range(1, 8):
					var a := PI * w / 8.0
					punkte.append(p[i] + halb * (rechts * cos(a) + vor * sin(a)))
			for q: Vector3 in punkte:
				pfad.append(q)
				breiten.append(minf(breite, 5.4))
				klassen.append(kurs.klassen[i])
				rand.append(maxf(0.0, breite * 0.5 - Verkehrsauto.HALBE_WAGENBREITE - spur))
	var null_spur := PackedFloat32Array()
	null_spur.resize(pfad.size())
	kurs.erase("offen")
	kurs.merge({"route": pfad, "breiten": breiten, "klassen": klassen, "sp": null_spur, "rr": rand,
			"sg": null_spur, "rg": rand}, true)


## In Nebenstraßen rückt der Wagen auf den letzten Metern an den Bordstein und steht dort geparkt.
func _parke_am_ende(kurs: Dictionary) -> void:
	var n: int = kurs.route.size()
	if kurs.sp.size() != n or kurs.rr.size() != n:
		kurs.sp = PackedFloat32Array()
		kurs.rr = PackedFloat32Array()
		for b: float in kurs.breiten:
			kurs.sp.append(b * 0.25)
			kurs.rr.append(maxf(b * 0.25, b * 0.5 - Verkehrsauto.HALBE_WAGENBREITE))
	var weit := 0.0
	for i in range(n - 1, 0, -1):
		kurs.sp[i] = lerpf(kurs.rr[i], kurs.sp[i], smoothstep(6.0, 22.0, weit))
		weit += kurs.route[i].distance_to(kurs.route[i - 1])
		if weit > 22.0:
			break


func _merke_stellen(nr: int, route: PackedVector3Array) -> void:
	var rest := 0.0
	for i in route.size() - 1:
		var laenge := route[i].distance_to(route[i + 1])
		while rest < laenge:
			var ort := route[i].lerp(route[i + 1], rest / laenge)
			var z := Vector2i(floori(ort.x / ZELLE), floori(ort.z / ZELLE))
			if not _zellen.has(z):
				_zellen[z] = []
			_zellen[z].append([nr, i, ort])
			rest += SCHRITT
		rest -= laenge


## Wunschzahl: nach Länge der befahrbaren Straßen im Umkreis, Tageszeit und Wetter.
func ziel(stellen: Array) -> int:
	var felder := {}
	for s: Array in stellen:
		felder[Vector2i(floori(s[2].x / SCHRITT), floori(s[2].z / SCHRITT))] = true
	var tag := 1.0
	if wetter != null:
		var h := wetter.stunde
		tag = lerpf(0.25, 1.0, smoothstep(5.0, 7.5, h) * (1.0 - smoothstep(20.0, 23.5, h)))
	return mini(roundi(felder.size() * SCHRITT / 120.0 * tag), MAX_WAGEN)


func _physics_process(delta: float) -> void:
	if not aktiv or spieler == null or not bereit:
		return
	_uhr -= delta
	if _uhr > 0.0:
		return
	_uhr = 0.7
	var hier := spieler.global_position
	var kamera := get_viewport().get_camera_3d()
	if kamera != null and kamera.global_position.distance_squared_to(hier) > 3600.0:
		hier = kamera.global_position
	# Nach einem Sprung über die Karte zügig füllen, dann nur noch von außerhalb des Bildes.
	if _letzter_ort.distance_to(hier) > 150.0:
		_schub = MAX_WAGEN
	_letzter_ort = hier
	if _schub > 0:
		_schub -= 1
		_uhr = 0.1
	_ziehe_weiter(hier, kamera)
	var stellen := _stellen(hier)
	if stellen.is_empty() or zahl(hier) >= ziel(stellen):
		return
	var a := _freier(hier, kamera)
	if a == null:
		return
	for versuch in 6:
		var s: Array = stellen[randi() % stellen.size()]
		if _passt(s, hier, kamera):
			_setze(a, s)
			umgezogen += 1
			return


## Wer am Ende einer Durchfahrt steht und nicht gesehen wird, fährt anderswo weiter.
func _ziehe_weiter(hier: Vector3, kamera: Camera3D) -> void:
	for a in _pool:
		if is_instance_valid(a) and a.weg.am_ende:
			a.am_strassenrand = true   # andere fahren daran vorbei wie an jedem Parker
		if not is_instance_valid(a) or not a.weg.am_ende or a.ist_ausgeschaltet() or a.geparkt:
			continue
		var ort := a.position_jetzt()
		if ort.distance_squared_to(hier) < 35.0 * 35.0 or (kamera != null and kamera.is_position_in_frustum(ort) \
				and ort.distance_to(kamera.global_position) < 500.0 and not _verdeckt(kamera, ort + Vector3.UP * 0.9)):
			continue
		for versuch in 8:
			var feld: Array = _zellen[_zellen.keys()[randi() % _zellen.size()]]
			var s: Array = feld[randi() % feld.size()]
			if s[2].distance_squared_to(hier) > FERN * FERN and _passt(s, hier, kamera):
				_setze(a, s)
				return


func _stellen(hier: Vector3) -> Array:
	var gefunden := []
	var r := ceili(UMKREIS / ZELLE)
	var m := Vector2i(floori(hier.x / ZELLE), floori(hier.z / ZELLE))
	for x in range(-r, r + 1):
		for y in range(-r, r + 1):
			for s: Array in _zellen.get(m + Vector2i(x, y), []):
				if Vector2(s[2].x - hier.x, s[2].z - hier.z).length_squared() < UMKREIS * UMKREIS:
					gefunden.append(s)
	return gefunden


## Fahrende Wagen im Umkreis.
func zahl(hier: Vector3) -> int:
	var n := 0
	for a in verkehr.autos:
		if is_instance_valid(a) and not a.geparkt and a.weg.gueltig() \
				and a.position_jetzt().distance_squared_to(hier) < UMKREIS * UMKREIS:
			n += 1
	return n


func _freier(hier: Vector3, kamera: Camera3D) -> Verkehrsauto:
	for versuch in 12:
		if _pool.is_empty():
			return null
		var a: Verkehrsauto = _pool[randi() % _pool.size()]
		if not is_instance_valid(a):
			_pool.erase(a)
			continue
		var ort := a.position_jetzt()
		if ort.distance_squared_to(hier) < FERN * FERN or a.geparkt or a.gesperrt or a.gestuerzt or a.polizei \
				or a.ist_ausgeschaltet() or not a.visible or not a.is_physics_processing():
			continue
		if kamera != null and ort.distance_to(kamera.global_position) < 500.0 and kamera.is_position_in_frustum(ort):
			continue
		return a
	return null


func _passt(s: Array, hier: Vector3, kamera: Camera3D) -> bool:
	var ort: Vector3 = s[2]
	var d := ort.distance_to(hier)
	if d < NAH or _kurse[s[0]].breiten[s[1] + 1] < 3.6:
		return false
	if _schub <= 0 and kamera != null and kamera.is_position_in_frustum(ort + Vector3.UP) \
			and (d < SICHER or not _verdeckt(kamera, ort + Vector3.UP * 0.9)):
		return false
	for anderer: Node3D in Verkehrsauto.umgebung(ort, LUECKE + 8.0):
		if anderer.position_jetzt().distance_squared_to(ort) < LUECKE * LUECKE:
			return false
	for g in get_tree().get_nodes_in_group("auto") + get_tree().get_nodes_in_group("sonderfahrzeug"):
		if g is Node3D and g.global_position.distance_squared_to(ort) < LUECKE * LUECKE:
			return false
	return true


## Auf langen geraden Straßen sieht man weit: Dort fährt nur ein, wen ein Haus verdeckt.
func _verdeckt(kamera: Camera3D, ort: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(kamera.global_position, ort, 1)
	return not kamera.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _setze(a: Verkehrsauto, s: Array) -> void:
	var kurs: Dictionary = _kurse[s[0]]
	for k in a.kreuzungen:
		if Verkehrsauto.kreuzung_autos.has(k):
			Verkehrsauto.kreuzung_autos[k].erase(a)
	var route: PackedVector3Array = kurs.route
	a.weg.setze(route, not kurs.has("offen"))
	a.weg.halten = kurs.has("offen")
	a.am_strassenrand = false
	a.eng_zeit = 0.0
	a.breiten = kurs.breiten
	a.klassen = kurs.klassen
	a.klasse = kurs.klasse
	a.kreuzungen = kurs.kreuzungen
	a.spurversatz = kurs.sp
	a.spurrand = kurs.rr
	a.spurversatz_gegen = kurs.sg
	a.spurrand_gegen = kurs.rg
	for k in a.kreuzungen:
		if not Verkehrsauto.kreuzung_autos.has(k):
			Verkehrsauto.kreuzung_autos[k] = []
		Verkehrsauto.kreuzung_autos[k].append(a)
	var i: int = s[1] + 1
	var blick := (route[i] - route[i - 1]).slide(Vector3.UP).normalized()
	var breite: float = a.breiten[i]
	var spur := breite * 0.25
	var rand := breite * 0.5 - Verkehrsauto.HALBE_WAGENBREITE
	if i < a.spurversatz.size():
		spur = a.spurversatz[i]
		rand = maxf(spur, a.spurrand[i])
	spur = clampf(spur, 0.0, maxf(0.0, rand - a.mehrbreite))
	a.setze_lage(s[2] + Vector3(-blick.z, 0, blick.x) * spur, blick)
	# setze_lage nimmt den Wagenort als Wegort; der Weg bleibt die Straßenmitte.
	a.weg.ort = s[2]
	a.weg.index = i
	a.weg.blick = blick
	a._seitversatz = spur
	a._kurve_index = -1
	a._ueberholt = null
	a._blockiert = 0.0
	a._fern_schritte = 1
	a._fern_zeit = 0.0
	a.reset_physics_interpolation()
