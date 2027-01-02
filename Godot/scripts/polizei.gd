class_name Polizei
extends Node
## Fahndung und Streifenwagen. Taten sammeln Punkte, die Punkte ergeben 0 bis 5
## Sterne (1, 4, 9, 16, 25 Punkte; jeder weitere Stern verlangt mehr). Je Stern
## ein Streifenwagen, der ueber den Strassengraphen (netz.json) faehrt; die Route
## wird bei Sichtkontakt je nach Fahndung öfter neu geplant. Sieht eine Streife den Spieler, fahren alle zu
## ihm; sonst zu dem Ort, an dem er zuletzt gesehen wurde, und suchen dort die
## Strassen ab. Wer ungesehen bleibt, ist die Fahndung nach einer Weile los,
## ausserhalb des Suchgebiets dreimal so schnell wie mittendrin. Am Auto muss
## die Fußstreife erst die Fahrertür erreichen. Ab drei Sternen baut die
## Polizei eine Strassensperre voraus.

const Brueckenplan := preload("res://scripts/brueckenplan.gd")
const B17 := preload("res://scripts/b17.gd")
const LAND := 2360.0        ## südlich davon Landstraße: Z-Wert, Ende des Stadtnetzes
const FUNK_LAND := 6.0      ## so lange melden andere Fahrer dort noch, wohin die Flucht geht
const SICHT_LAND := 480.0   ## auf freier Strecke sieht eine Streife weiter
const SICHT_WEIT := 150.0   ## weiter weg sieht sie den Spieler gar nicht
const DIREKT := 35.0        ## ab hier geradewegs auf den Spieler zu, nicht ueber Knoten
const VERLOREN := 900.0     ## weiter weg: die Streife hat verloren und wird abgezogen
const FESTNAHME_ABSTAND := 5.0
const FESTNAHME_DAUER := 2.5
const HAENGT_S := 5.0         ## so lange steht eine Streife fest, dann steigt die Besatzung aus
## Polizeiinspektion (orte.json "marken"): dort kommt man nach einer Festnahme frei.
const INSPEKTION := Vector3(-425.9, 0.0, 461.5)
## Östlicher Gehweg, rund 15 m vom Revier. Der nördliche Routenpunkt
## schneidet die Dachkante und würde beim Aufsetzen den First treffen.
const GEHWEG := Vector3(-411.91, 0.0, 456.90)
const Festnahme := preload("res://scripts/festnahme.gd")
## Gewicht der Taten, in der Reihenfolge von Schaden.Tat.
const GEWICHT := [1.0, 2.0, 2.0, 4.0, 1.0]
const TAT_NAMEN := ["passant_beschossen", "passant_angefahren", "auto_gestohlen",
		"polizei_beschossen", "passant_bedroht"]
const STREIFE_LACK := Color(0.66, 0.68, 0.74)

var fokus: Node3D           ## wer gerade gesteuert wird: Figur oder Wagen
var sterne := 0
var festnahmen := 0
var pausiert := false       ## im Film: keine Fahndungslogik
var sperre_steht := false
var sperr_ort := Vector3.ZERO
## Wo neue Streifen einsetzen (Meter vom Spieler); der Rauchtest verkuerzt das.
var einsatz_min_m := 250.0
var einsatz_max_m := 450.0

const KNOTENRASTER := 64.0
var _knotenfelder := {}
var _knoten := PackedVector3Array()
var _kanten := PackedInt32Array()   ## Knotenpaare (a < b), ungerichtet und ohne Doppelte
var _astar := AStar3D.new()
var _punkte := 0.0
var _gesehen := false
var _ungesehen := 0.0
var _letzter_ort := Vector3.ZERO
var _festnahme_uhr := 0.0
var _uebergabe: Festnahme
var _fall := 0
var _letzte_festnahme := -1
var fahrerzugriff := preload("res://scripts/fahrerzugriff.gd").new()
var fusswege := preload("res://scripts/fusswege.gd").new()   ## Wege der Streife zu Fuß (Recast)
var _naechster_einsatz := 0.0
var _streifen: Array = []   # je Streife ein Dictionary (siehe _neue_streife)
var _sperrwagen: Array[Verkehrsauto] = []
var _baken: Array[MeshInstance3D] = []
var _sperre_seit := 0.0
var _naechste_sperrsuche := 0.0
var _fuss_bis := 0.0
var _letzte_tat := [-10.0, -10.0, -10.0, -10.0, -10.0]
var _takt := 0.0


func _ready() -> void:
	add_to_group("polizei")
	add_child(fusswege)
	Passant.wegenetz = fusswege
	_lade_netz()


## So viele Knoten hatte das Netz vor der Ergänzung im Osten (Tools/netz_osten.py).
var netz_alt := 0


func _lade_netz() -> void:
	var d: Dictionary = preload("res://scripts/strassennetz.gd").lade()
	if d.is_empty():
		return
	var p: Array = d["p"]
	var e: Array = d["e"]
	netz_alt = d.alt
	for i in range(0, p.size() - 2, 3):
		var pos := Vector3(p[i], p[i + 2], p[i + 1]) / 100.0
		pos = Brueckenplan.netzpunkt(pos)
		var feld := _knotenfeld(pos)
		if not _knotenfelder.has(feld):
			_knotenfelder[feld] = []
		_knotenfelder[feld].append(_knoten.size())
		_knoten.append(pos)
		_astar.add_point(_knoten.size() - 1, pos)
	var kanten := 0
	var gesehen := {}
	for i in range(0, e.size() - 2, 3):
		# Gerichtete Kanten: Einbahnstrassen bleiben Einbahnstrassen.
		_astar.connect_points(int(e[i]), int(e[i + 1]), false)
		kanten += 1
		var lo := mini(int(e[i]), int(e[i + 1]))
		var hi := maxi(int(e[i]), int(e[i + 1]))
		if not gesehen.has(lo * 100000 + hi):
			gesehen[lo * 100000 + hi] = true
			_kanten.append(lo)
			_kanten.append(hi)
	netz_stadt = _knoten.size()
	_lade_b17()
	print("LALABERG_POLIZEI netz knoten=%d kanten=%d b17=%d" % [netz_stadt, kanten, _knoten.size() - netz_stadt])


## Ab diesem Knoten folgen die B 17 und ihre Rampen. Sie gelten nur für Wege, nicht für
## Laternen und Schilder: netz_kanten() bleibt das Stadtnetz.
var netz_stadt := 0


func _lade_b17() -> void:
	var ende := -1
	for i in netz_stadt:
		if _knoten[i].z > 2300.0 and absf(_knoten[i].x + 1090.0) < 40.0 and (ende < 0 or _knoten[i].z > _knoten[ende].z):
			ende = i
	if ende < 0:
		push_warning("Kein Stadtnetz an der Schongauer Straße, die Polizei bleibt in der Stadt")
		return
	var d := B17.netz(_knoten[ende])
	if d.stadt < 0:
		return
	_haenge_an(d.p, d.e)
	_astar.connect_points(ende, netz_stadt + d.stadt)
	var o := B17.ort()
	if o.is_empty():
		return
	var ort := PackedVector3Array()
	for i in range(0, o.p.size(), 3):
		ort.append(Vector3(o.p[i], o.p[i + 2], o.p[i + 1]) * 0.01)
	var rand := ort[int(o.b17)]
	var anschluss := _naechster_knoten(rand)
	if _abstand2(_knoten[anschluss], rand) > 6.0:
		push_warning("Unterdießen hängt nicht an der LL 18: Tools/baue_ortsnetz.py ausführen")
		return
	var ab := _knoten.size()
	_haenge_an(ort, PackedInt32Array(o.e))
	_astar.connect_points(anschluss, ab + int(o.b17))


func _haenge_an(punkte: PackedVector3Array, kanten: PackedInt32Array) -> void:
	var ab := _knoten.size()
	for p in punkte:
		var feld := _knotenfeld(p)
		if not _knotenfelder.has(feld):
			_knotenfelder[feld] = []
		_knotenfelder[feld].append(_knoten.size())
		_astar.add_point(_knoten.size(), p)
		_knoten.append(p)
	for i in range(0, kanten.size(), 2):
		_astar.connect_points(ab + kanten[i], ab + kanten[i + 1], false)


## Lohnt sich eine Route über Straßen? Nicht, wenn Start oder Ziel weitab im Feld liegen:
## Der nächste Knoten ergäbe dort eine kilometerlange Scheinroute.
func fuehrt(von: Vector3, nach: Vector3) -> bool:
	if _knoten.is_empty():
		return false
	var umweg := _abstand2(_knoten[_naechster_knoten(von)], von) + _abstand2(_knoten[_naechster_knoten(nach)], nach)
	return umweg < minf(300.0, _abstand2(von, nach) * 0.6)


# --- Auskunft ---------------------------------------------------------------

## Die Strassenabschnitte als Knotenpaare (Indizes in netz_knoten()), jeder nur einmal.
func netz_kanten() -> PackedInt32Array:
	return _kanten


## Die Knoten des Strassennetzes (Meter, Godot-Achsen), z. B. zum Verteilen von Sammelstuecken.
func netz_knoten() -> PackedVector3Array:
	return _knoten.slice(0, netz_stadt)


func hole_sterne() -> int:
	return sterne


## Sieht gerade ein Streifenwagen den Spieler? Sonst laeuft die Suche ab.
func wird_gesehen() -> bool:
	return _gesehen


## 0 bis 1: wie weit man die Verfolger schon abgeschuettelt hat.
func such_anteil() -> float:
	if sterne == 0 or _gesehen:
		return 0.0
	return clampf(_ungesehen / _suchdauer(), 0.0, 1.0)


## 0 bis 1: wie weit eine Festnahme schon ist.
func festnahme_anteil() -> float:
	if _uebergabe != null:
		return 1.0
	if fokus is Auto:
		return fahrerzugriff.zeit / fahrerzugriff.DAUER
	return _festnahme_uhr / FESTNAHME_DAUER


## Aktive Streifenwagen, fuer die Karte.
func hole_streifen() -> PackedVector3Array:
	var orte := PackedVector3Array()
	for s in _streifen:
		var a: Verkehrsauto = s["auto"]
		if is_instance_valid(a) and not a.ist_geparkt():
			orte.append(a.position_jetzt())
	return orte


## Naechster Punkt des Strassengraphen, mit Hoehe: fuer Marken und Laeden, die
## auf einer Fahrbahn stehen sollen.
func naechster_punkt(ort: Vector3) -> Vector3:
	var k := _naechster_knoten(ort)
	return _knoten[k] if k >= 0 else ort


## Zustand der Streifen als Text, fuer Diagnose im Rauchtest.
func debug_streifen() -> String:
	var teile: Array[String] = []
	for s in _streifen:
		var a: Verkehrsauto = s["auto"]
		if not is_instance_valid(a):
			teile.append("(weg)")
			continue
		var d := _abstand2(a.position_jetzt(), fokus.global_position) if fokus != null else -1.0
		teile.append("[einsatz=%s geparkt=%s route=%d idx=%d ende=%s abstand=%.0fm tempo=%.1f]" % [
			s["im_einsatz"], a.ist_geparkt(), a.weg.route.size(), a.weg.index,
			a.weg.am_ende, d, a.geschwindigkeit_ms().length()])
	return " ".join(teile)


## Kuerzester Weg ueber denselben Strassengraphen, den die Streifen fahren, mit
## Einbahnregel; leer ohne Netz oder ohne Weg.
func route(von: Vector3, nach: Vector3) -> PackedVector3Array:
	var weg := PackedVector3Array()
	var pfad := _pfad(_naechster_knoten(von), _naechster_knoten(nach))
	if pfad.is_empty():
		return weg
	weg.append(von)
	for k in pfad:
		weg.append(_knoten[k])
	weg.append(nach)
	# Liegt der nächste Knoten schon hinter einem, zeigte die Linie erst zurück. Am Ziel ebenso.
	if weg.size() > 4:
		if _dazwischen(von, weg[1], weg[2]):
			weg.remove_at(1)
		if _dazwischen(nach, weg[-2], weg[-3]):
			weg.remove_at(weg.size() - 2)
	return weg


## Steht der Ort auf der Straße zwischen a und b, und nicht nur neben a?
static func _dazwischen(ort: Vector3, a: Vector3, b: Vector3) -> bool:
	var s := Vector2(b.x - a.x, b.z - a.z)
	var d := Vector2(ort.x - a.x, ort.z - a.z)
	return s.length() > 0.5 and d.dot(s) > s.length() * 0.5 and absf(d.cross(s)) < s.length() * 9.0


func _suchdauer() -> float:
	return (14.0 if fokus != null and _auf_land(fokus.global_position) else 6.0) + 4.0 * sterne


func _suchradius() -> float:
	return (400.0 if _auf_land(_letzter_ort) else 150.0) + 50.0 * sterne


# --- Taten ------------------------------------------------------------------

## Von ueberall gerufen, wo etwas passiert; dieselbe Tat zaehlt hoechstens einmal
## je Sekunde, sonst brachte ein Feuerstoss aus der MP gleich drei Sterne.
func melde(tat: int) -> void:
	var jetzt := _jetzt()
	if jetzt - _letzte_tat[tat] < 1.0:
		return
	_letzte_tat[tat] = jetzt
	print("LALABERG_TAT %s" % TAT_NAMEN[tat])
	_erhoehe(GEWICHT[tat])


func _erhoehe(gewicht: float) -> void:
	if _uebergabe != null:
		return
	var vorher := sterne
	_punkte += gewicht
	# Stern n ab n*n Punkten: der erste kommt sofort, der fuenfte erst nach einer
	# ganzen Reihe von Taten.
	sterne = clampi(floori(sqrt(_punkte)), 1, 5)
	# Eine Tat ist immer auch gesehen worden: die Suche beginnt am Tatort von vorn.
	_gesehen = true
	_ungesehen = 0.0
	if fokus != null:
		_letzter_ort = fokus.global_position
	if sterne != vorher:
		print("LALABERG_FAHNDUNG sterne=%d punkte=%.0f" % [sterne, _punkte])
	if vorher == 0:
		_naechster_einsatz = _jetzt() + 1.0


## Neu lackiert und dabei ungesehen (Lackiererei) oder zusammengebrochen: die
## Fahndung endet, die Streifen fahren ab.
func verwische() -> void:
	_fall += 1
	if sterne > 0:
		_einstellen("lackiert")


## Ladenszenen liegen oberhalb der Spielkarte. Die Streifen fahren
## zum Eingang auf Straßenhöhe, die laufende Fahndung bleibt bestehen.
func ladenalarm(eingang: Vector3) -> void:
	_erhoehe(4.0)
	_letzter_ort = eingang


func setze_sterne(anzahl: int) -> void:
	if anzahl <= 0:
		_fall += 1
		if _uebergabe != null:
			_raeume_fuss()
	_punkte = float(anzahl * anzahl)
	var vorher := sterne
	sterne = clampi(anzahl, 0, 5)
	_gesehen = sterne > 0
	_ungesehen = 0.0
	if fokus != null:
		_letzter_ort = fokus.global_position
	if vorher == 0:
		_naechster_einsatz = _jetzt()
	print("LALABERG_FAHNDUNG sterne=%d punkte=%.0f" % [sterne, _punkte])


func _jetzt() -> float:
	return preload("res://scripts/minispiele/spielzeit.gd").jetzt()


# --- Graph ------------------------------------------------------------------

## Naechster Knoten in der Ebene. Mit "vorwaerts" nur Knoten voraus: sonst dreht
## der Wagen bei jeder Neuplanung zu dem Knoten um, an dem er gerade vorbei ist.
static func _knotenfeld(ort: Vector3) -> Vector2i:
	return Vector2i(floori(ort.x/KNOTENRASTER),floori(ort.z/KNOTENRASTER))


func _naechster_knoten(ort: Vector3, vorwaerts := Vector3.ZERO) -> int:
	# Das Navi fragt beide Enden bei jeder Neuberechnung ab. Außerhalb
	# der neun Felder kann kein Punkt näher als eine Feldbreite sein.
	var mitte := _knotenfeld(ort)
	var treffer := -1
	var grenze := KNOTENRASTER*KNOTENRASTER
	for x in range(-1,2):
		for z in range(-1,2):
			var feld := mitte+Vector2i(x,z)
			if not _knotenfelder.has(feld):
				continue
			for i: int in _knotenfelder[feld]:
				var d := _knoten[i]-ort
				var d2 := d.x*d.x+d.z*d.z
				if d2 > grenze or (d2 == grenze and i >= treffer):
					continue
				if vorwaerts != Vector3.ZERO and d2 > 25.0 and d.dot(vorwaerts)<0.0:
					continue
				grenze = d2
				treffer = i
	if treffer>=0:
		return treffer
	# Freies Gelände oder kein Kandidat in Fahrtrichtung.
	return _knoten_gesamt(ort,vorwaerts)


func _knoten_gesamt(ort: Vector3, vorwaerts: Vector3) -> int:
	var beste := -1
	var beste_d := INF
	var filter := vorwaerts != Vector3.ZERO
	for i in _knoten.size():
		var d := _knoten[i] - ort
		var d2 := d.x * d.x + d.z * d.z
		if filter and d2 > 25.0 and d.dot(vorwaerts) < 0.0:
			continue
		if d2 < beste_d:
			beste_d = d2
			beste = i
	return beste


func _pfad(von: int, nach: int) -> PackedInt32Array:
	var pfad := PackedInt32Array()
	if von < 0 or nach < 0:
		return pfad
	for id in _astar.get_id_path(von, nach):
		pfad.append(int(id))
	return pfad


func _abstand2(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- Streifen ---------------------------------------------------------------

func _sieht(auto: Verkehrsauto) -> bool:
	var von := auto.position_jetzt() + Vector3(0, 1.8, 0)
	var nach := fokus.global_position
	var d := von.distance_to(nach)
	if auto.ist_ausgeschaltet(): return false
	if d > (SICHT_LAND if _auf_land(von) and _auf_land(nach) else SICHT_WEIT):
		return false
	# Beim Ducken kann die Kopfposition hinter einer niedrigen Mauer verschwinden.
	var hoehe := (fokus as Spieler).augenhoehe if fokus is Spieler else 1.0
	var abfrage := PhysicsRayQueryParameters3D.create(von, nach + Vector3.UP * hoehe)
	abfrage.exclude = _ausnahmen(auto)
	abfrage.collision_mask = 25
	return fokus.get_world_3d().direct_space_state.intersect_ray(abfrage).is_empty()


## Streifenwagen und Spieler stehen einem Sichtstrahl nicht im Weg.
func _ausnahmen(auto: Verkehrsauto) -> Array[RID]:
	var liste: Array[RID] = [auto.get_rid()]
	if fokus is CollisionObject3D:
		liste.append((fokus as CollisionObject3D).get_rid())
	return liste


func _neue_streife() -> Dictionary:
	return {"auto": null, "naechste_planung": 0.0, "im_einsatz": false,
			"suchziel": Vector3.ZERO, "sucht": false, "pfad": PackedInt32Array()}


func _entsende(s: Dictionary, ziel: Vector3) -> bool:
	var auto: Verkehrsauto = s["auto"]
	# Faehrt der Wagen noch vom letzten Einsatz davon, dreht er einfach um.
	if is_instance_valid(auto) and not auto.ist_geparkt():
		s["im_einsatz"] = true
		_plane(s, ziel)
		return true
	var kandidaten := PackedInt32Array()
	for i in _knoten.size():
		var d := _abstand2(_knoten[i], ziel)
		if d >= einsatz_min_m and d <= einsatz_max_m:
			kandidaten.append(i)
	var land := _auf_land(ziel)
	if land:
		kandidaten = _hinter_der_figur(ziel, kandidaten)
	if kandidaten.is_empty():
		return false
	var k := kandidaten[randi() % kandidaten.size()]
	if land:
		# Nicht auf einer Rampe einsetzen, die erst einmal in die Gegenrichtung führt.
		var nah := _naechster_knoten(ziel)
		for versuch in 12:
			var weg := _pfad(k, nah)
			var lang := 0.0
			for i in range(1, weg.size()):
				lang += _abstand2(_knoten[weg[i]], _knoten[weg[i - 1]])
			if not weg.is_empty() and lang < 1.3 * _abstand2(_knoten[k], ziel) + 40.0:
				break
			k = kandidaten[randi() % kandidaten.size()]
	var ort := _knoten[k]
	# Blick auf den ersten Nachbarn, sonst faehrt der Wagen die erste Neuplanung
	# quer aus dem Stand an.
	var blick := ziel - ort
	var nachbarn := _astar.get_point_connections(k)
	if nachbarn.size() > 0:
		blick = _knoten[nachbarn[0]] - ort
	if land:
		# In Richtung der Flucht, sonst wendet der Wagen auf offener Strecke.
		for n in nachbarn:
			if (_knoten[n] - ort).normalized().dot((ziel - ort).normalized()) > blick.normalized().dot((ziel - ort).normalized()):
				blick = _knoten[n] - ort
	if not is_instance_valid(auto):
		auto = Verkehrsauto.new()
		auto.modell="kombi" if sterne>=4 else "limousine"
		auto.polizei = true
		auto.lack = STREIFE_LACK
		get_tree().current_scene.add_child(auto)
		s["auto"] = auto
	auto.setze_lage(ort, blick)
	auto.tempo_ms = clampf(fokus.geschwindigkeit_ms().length(), 14.0, _landtempo()) if land else 10.0
	s["im_einsatz"] = true
	s["naechste_planung"] = 0.0
	_plane(s, ziel)
	print("LALABERG_STREIFE einsatz bei %s abstand=%.0fm" % [ort, _abstand2(ort, ziel)])
	return true


func _plane(s: Dictionary, ziel: Vector3) -> void:
	var auto: Verkehrsauto = s["auto"]
	var ort := auto.route_ort()
	var vor := auto.vorwaerts()
	# Mit jedem Stern etwas schneller: 58 km/h bei einem, 90 km/h bei fuenf.
	var tempo := 50.0 + 8.0 * maxi(1, sterne)
	var route_punkte := PackedVector3Array([ort])
	var alter_pfad: PackedInt32Array = s["pfad"]
	s["pfad"] = PackedInt32Array()
	var land := _landfahrt(ort)
	var jagd := false
	if land and _gesehen:
		# Ein fahrendes Ziel dort anfahren, wo es gleich ist. Sonst ist der Wagen vor der
		# nächsten Planung am alten Ort und bleibt stehen.
		var v: Vector3 = fokus.geschwindigkeit_ms().slide(Vector3.UP)
		jagd = v.length() > 8.0
		if jagd:
			ziel += v * 2.5
	if _abstand2(ort, ziel) >= DIREKT or jagd:
		# Am Knoten weiter, den der Wagen gerade ansteuert. Nach der Blickrichtung
		# allein gewaehlt, drehte ein Wagen mitten in der Kurve bei jeder
		# Neuplanung zu einem anderen Knoten und kreiste auf der Stelle.
		var von := -1
		var ziel_index := auto.weg_index() - 1
		if ziel_index >= 0 and ziel_index < alter_pfad.size() \
				and _abstand2(_knoten[alter_pfad[ziel_index]], ort) < 60.0:
			von = alter_pfad[ziel_index]
		if von < 0:
			von = _naechster_knoten(ort + vor * 4.0, vor)
		if von < 0:
			von = _naechster_knoten(ort)
		var pfad := _pfad(von, _naechster_knoten(ziel))
		if pfad.is_empty():
			print("LALABERG_STREIFE parkt: kein Weg von=%d nach=%d" % [von, _naechster_knoten(ziel)])
			auto.parke()
			s["im_einsatz"] = false
			return
		for k in pfad:
			route_punkte.append(_knoten[k])
		s["pfad"] = pfad
	# Querfeldein nur auf den letzten 150 m; weiter weg vom Netz bleibt die Streife
	# am letzten Knoten stehen.
	# In voller Fahrt auf der Straße bleiben: Der vorausgerechnete Ort liegt in Kurven im Feld.
	var neben := _abstand2(route_punkte[route_punkte.size() - 1], ziel)
	if neben < 150.0 and not (jagd and neben < 30.0 and route_punkte.size() > 1):
		route_punkte.append(_haltepunkt(route_punkte[route_punkte.size() - 1], ziel, auto))
	# Auf den letzten 40 m nur noch Schritttempo bis 25 km/h: anhalten, nicht rammen.
	if _abstand2(ort, ziel) < 40.0:
		tempo = minf(tempo, 25.0)
	if land:
		tempo = auto.tempo_ms * 3.6   # regelt _fahre_land laufend
	elif ort.z > 1900.0:
		tempo = maxf(tempo, auto.tempo_ms * 3.6 - 25.0)   # vom Landstraßentempo herunter
	auto.folge_weg(Brueckenplan.verdichtet(route_punkte), tempo)
	if land:
		auto.breiten.resize(auto.weg.route.size())
		auto.breiten.fill(7.4)


## 2,5 m vor dem Ziel anhalten: wer neben der Strasse steht, soll trotzdem
## erreicht werden.
func _haltepunkt(von: Vector3, ziel: Vector3, auto: Verkehrsauto) -> Vector3:
	var richtung := Vector3(ziel.x - von.x, 0, ziel.z - von.z).normalized()
	var halt := ziel - richtung * 2.5
	var abfrage := PhysicsRayQueryParameters3D.create(
			halt + Vector3(0, 3, 0), halt - Vector3(0, 15, 0))
	abfrage.exclude = _ausnahmen(auto)
	abfrage.collision_mask = 25
	var treffer := auto.get_world_3d().direct_space_state.intersect_ray(abfrage)
	halt.y = treffer["position"].y if not treffer.is_empty() else von.y
	return halt


# --- Landstraße -------------------------------------------------------------

## Das letzte Stück der Schongauer Straße gehört dazu. Begänne die Landstraße erst am
## Stadtrand, wäre jede Flucht nach Süden dort schon abgehängt.
func _auf_land(ort: Vector3) -> bool:
	return _knoten.size() > netz_stadt and (ort.z > LAND or (ort.z > 1950.0 and ort.x > -1130.0 and ort.x < -930.0))


## Ein Streifenwagen fährt nach Landstraßenregeln, auch wenn er der Flucht aus der Stadt nacheilt.
func _landfahrt(ort: Vector3) -> bool:
	return _auf_land(ort) or (ort.z > 1300.0 and fokus != null and _auf_land(fokus.global_position))


## Höchsttempo auf der B 17 in m/s: 127 km/h bei einem Stern, 175 bei fünf.
func _landtempo() -> float:
	return (115.0 + 12.0 * maxi(1, sterne)) / 3.6


## Auf offener Strecke sähe man einen Wagen entstehen. Neue Streifen kommen deshalb von
## hinten, bei stehendem Ziel aus größerer Entfernung.
func _hinter_der_figur(ziel: Vector3, sonst: PackedInt32Array) -> PackedInt32Array:
	var v: Vector3 = fokus.geschwindigkeit_ms().slide(Vector3.UP)
	var faehrt := v.length() > 8.0
	var kamera := fokus.get_viewport().get_camera_3d()
	var wahl := PackedInt32Array()
	for i in _knoten.size():
		var d := _knoten[i] - ziel
		d.y = 0.0
		var weit := d.length()
		if weit < (220.0 if faehrt else 350.0) or weit > (420.0 if faehrt else 750.0):
			continue
		if faehrt and d.dot(v) > -0.5 * weit * v.length():
			continue
		if not faehrt and kamera != null and weit < 600.0 and d.dot(-kamera.global_basis.z) > 0.4 * weit:
			continue
		wahl.append(i)
	return wahl if not wahl.is_empty() else sonst


## Tempo auf der Landstraße, bei jedem Takt: auf das Ziel aufschließen, vor Kurven und
## langsameren Wagen bremsen, bei freier Gegenspur überholen.
func _fahre_land(auto: Verkehrsauto, wo: Vector3, dt: float) -> void:
	var ort := auto.position_jetzt()
	var vor := auto.vorwaerts()
	var soll := _landtempo() * (1.0 if _gesehen else 0.8)
	if not _auf_land(ort):
		soll = minf(soll, 25.0)   # in der Stadt höchstens 90
	elif ort.x < -2850.0 and ort.z > 7000.0:
		soll = minf(soll, 22.0)   # Ortsdurchfahrt Unterdießen
	var ziel := wo if _gesehen else _letzter_ort
	var v: float = fokus.geschwindigkeit_ms().length() if _gesehen else 8.0
	soll = minf(soll, sqrt(v * v + 8.0 * maxf(_abstand2(ort, ziel) - (12.0 if v > 8.0 else 4.0), 0.0)))
	# Kurven: höchstens 6 m/s² quer, rechtzeitig vorher mit 5 m/s² bremsen.
	var r := auto.weg.route
	var weit := auto.weg.ort.distance_to(r[auto.weg.index]) if auto.weg.index < r.size() else 0.0
	for i in range(maxi(1, auto.weg.index), r.size() - 1):
		if weit > 170.0:
			break
		var a := (r[i] - r[i - 1]).slide(Vector3.UP)
		var b := (r[i + 1] - r[i]).slide(Vector3.UP)
		var lang := (a.length() + b.length()) * 0.5
		if a.length() > 0.5 and b.length() > 0.5:
			var enge := maxf(a.angle_to(b) / lang, 0.0001)
			soll = minf(soll, sqrt(6.0 / enge + 10.0 * weit))
		weit += b.length()
	var vorn: Verkehrsauto = null
	var luecke := 110.0
	for w: Verkehrsauto in Verkehrsauto.umgebung(ort, luecke):
		if w == auto or w.geparkt or w == auto._ueberholt:
			continue
		var d := w.position_jetzt() - ort
		var voraus := d.dot(vor)
		if voraus > 0.0 and voraus < luecke and absf(d.dot(Vector3(-vor.z, 0, vor.x))) < 2.4 + voraus * 0.02 \
				and vor.dot(w.vorwaerts()) > -0.5:
			luecke = voraus
			vorn = w
	if vorn != null:
		var tempo := vorn.geschwindigkeit_ms().length()
		if not vorn.polizei and auto._ueberholt == null and luecke < 75.0 and auto.tempo_ms > tempo + 2.0 \
				and not Verkehrsbremse.gegenverkehr(auto, 240.0):
			auto._ueberholt = vorn
			auto._ueberhol_bis = Time.get_ticks_msec() / 1000.0 + 9.0
		else:
			soll = minf(soll, sqrt(tempo * tempo + 8.0 * maxf(luecke - 13.0, 0.0)))
	auto.tempo_ms = move_toward(auto.tempo_ms, maxf(soll, 4.0), (4.5 if soll > auto.tempo_ms else 8.0) * dt)


func _einstellen(grund: String) -> void:
	print("LALABERG_FAHNDUNG sterne=0 grund=%s" % grund)
	_fall += 1
	_raeume_fuss()
	if sperre_steht:
		_raeume_sperre()
	sterne = 0
	_punkte = 0.0
	_festnahme_uhr = 0.0
	_gesehen = false
	# Die Streifen fahren ab, irgendwohin weit weg, und verschwinden ausser Sicht.
	var wo := fokus.global_position if fokus != null else Vector3.ZERO
	for s in _streifen:
		s["im_einsatz"] = false
		var auto: Verkehrsauto = s["auto"]
		if not is_instance_valid(auto) or auto.ist_geparkt():
			continue
		var weit := -1
		for versuch in 40:
			var k := randi() % _knoten.size()
			if _abstand2(_knoten[k], wo) > 600.0:
				weit = k
				break
		var pfad := _pfad(_naechster_knoten(auto.position_jetzt(), auto.vorwaerts()), weit)
		if weit < 0 or pfad.is_empty():
			auto.parke()
			continue
		var r := PackedVector3Array([auto.route_ort()])
		for k in pfad:
			r.append(_knoten[k])
		auto.folge_weg(Brueckenplan.verdichtet(r), 50.0)


func _festnahme() -> void:
	if _letzte_festnahme == Engine.get_physics_frames() or (fokus is Spieler and fokus.ist_ausgeschaltet()):
		return
	_letzte_festnahme = Engine.get_physics_frames()
	if _uebergabe != null:
		_uebergabe.beende()
		_uebergabe = null
	_fall += 1
	festnahmen += 1
	_raeume_fuss()
	if sperre_steht:
		_raeume_sperre()
	# Laufender Auftrag ist hinfaellig, dazu eine Strafe.
	get_tree().call_group("auftraege", "abbrechen")
	var strafe := Konto.strafe(100 + Konto.geld() / 10)
	# Aus dem Wagen und zur Polizeiinspektion: dort geht es weiter.
	get_tree().call_group("welt", "aussteigen_erzwingen")
	get_tree().call_group("welt", "versetze_spieler", GEHWEG)
	for s in _streifen:
		s["im_einsatz"] = false
		if is_instance_valid(s["auto"]):
			s["auto"].parke()
	sterne = 0
	_punkte = 0.0
	_festnahme_uhr = 0.0
	_gesehen = false
	Schaden.rueckmeldung(get_tree(),
			"Festgenommen – %d € Strafe. Wieder frei an der Polizeiinspektion" % strafe)
	print("LALABERG_FESTNAHME strafe=%d ort=%s" % [strafe, GEHWEG])


# --- Strassensperre ---------------------------------------------------------

## Knoten ein Stueck voraus in Fahrtrichtung plus die Strassenrichtung dort.
## Nicht Kante fuer Kante nach der Fahrtrichtung tasten (das scheitert an Einbahn,
## Kurve und Sackgasse), sondern derselbe A*: vom Knoten beim Spieler zu dem
## Knoten, der dort liegt, wo er in dieser Richtung hinkaeme.
func _knoten_voraus(von: Vector3, richtung: Vector3, weite: float) -> Dictionary:
	var start := _naechster_knoten(von, richtung)
	var ende := _naechster_knoten(von + richtung * weite)
	var pfad := _pfad(start, ende)
	if start < 0 or ende < 0 or pfad.size() < 2:
		return {}
	for i in range(1, pfad.size()):
		if _abstand2(_knoten[pfad[i]], von) < weite * 0.6:
			continue
		var strasse := _knoten[pfad[i]] - _knoten[pfad[i - 1]]
		strasse.y = 0.0
		return {"knoten": pfad[i], "strasse": strasse.normalized()}
	return {}


func _raeume_sperre() -> void:
	for w in _sperrwagen:
		if is_instance_valid(w):
			w.setze_sperre(false)
			w.parke()
	_sperrwagen.clear()
	for b in _baken:
		if is_instance_valid(b):
			b.queue_free()
	_baken.clear()
	sperre_steht = false


## Ein Stueck voraus stellen sich zwei Streifenwagen quer, dazwischen stehen
## rot-weisse Baken. Wer trotzdem durch die Mitte faehrt, kommt durch: es ist
## eine Sperre, keine Wand.
func _stelle_sperre(wo: Vector3, fahrt: Vector3) -> void:
	var treffer := _knoten_voraus(wo, fahrt, 700.0 if _auf_land(wo) else 280.0)
	if treffer.is_empty() or _abstand2(wo,_knoten[treffer.knoten]) > VERLOREN:
		return
	_raeume_sperre()
	var ort: Vector3 = _knoten[treffer["knoten"]]
	var strasse: Vector3 = treffer["strasse"]
	var quer := Vector3.UP.cross(strasse).normalized()
	for i in 2:
		var w := Verkehrsauto.new()
		w.polizei = true
		w.lack = STREIFE_LACK
		get_tree().current_scene.add_child(w)
		w.setze_lage(ort + quer * (-2.6 if i == 0 else 2.6), quer)
		w.setze_sperre(true)
		_sperrwagen.append(w)
	for i in 5:
		var b := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.12, 0.9, 1.0)
		b.mesh = box
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.85, 0.85, 0.82) if i % 2 else Color(0.75, 0.06, 0.05)
		b.material_override = m
		get_tree().current_scene.add_child(b)
		b.global_position = ort + quer * (i - 2) * 1.1 + Vector3(0, 0.45, 0)
		b.rotation.y = -atan2(strasse.z, strasse.x)
		_baken.append(b)
	sperr_ort = ort
	sperre_steht = true
	_sperre_seit = _jetzt()
	Schaden.rueckmeldung(get_tree(), "Straßensperre voraus")
	print("LALABERG_SPERRE bei %s wagen=%d baken=%d" % [ort, _sperrwagen.size(), _baken.size()])


# --- Takt -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _uebergabe != null:
		if _uebergabe.weiter(delta):
			_festnahme()
		return
	var begleiter := fahrerzugriff.beamter
	if pausiert or sterne == 0:
		if fahrerzugriff.beamter != null or fahrerzugriff.zeit > 0.0:
			fahrerzugriff.abbrechen()
	elif fahrerzugriff.weiter(delta, fokus):
		# Beim Abmelden aus dem Auto bleibt die bereits animierte Position
		# neben der Fahrertür erhalten, auch beim Wechsel der Kamera.
		var fahrer := (fokus as Auto).fahrer as Spieler
		var stand := fahrer.global_position
		get_tree().call_group("welt", "aussteigen_erzwingen")
		fahrer.global_position = stand
		_uebernehmen(fahrer, begleiter)
		return
	if pausiert:
		return
	_takt += delta
	if _takt < 0.1:
		return
	var dt := _takt
	_takt = 0.0
	fusswege.fokus = fokus
	# Schon bestellen, wenn jemand zu Fuß gesucht wird: Bis die Streife aussteigt, liegt das Netz bereit.
	if sterne > 0 and fokus is Spieler: fusswege.bestelle()
	if fokus == null or _knoten.is_empty():
		return
	var jetzt := _jetzt()
	var wo := fokus.global_position
	# Gestohlene Streifenwagen sind weg.
	_streifen = _streifen.filter(func(s: Dictionary) -> bool: return is_instance_valid(s["auto"]))
	if sterne == 0:
		if sperre_steht:
			_raeume_sperre()
		# Nach der Fahndung verschwinden abziehende Wagen ausser Sicht.
		for s in _streifen:
			var a: Verkehrsauto = s["auto"]
			if not a.ist_geparkt() and (a.am_ziel() or _abstand2(a.position_jetzt(), wo) > 250.0):
				a.parke()
		return
	# Die Fußstreife kann den Flüchtenden auch hinter der nächsten Ecke
	# noch sehen. Jeder Beamte mit Sichtkontakt bleibt im Einsatz.
	_gesehen = false
	if fokus is Spieler:
		for p: Polizist in get_tree().get_nodes_in_group("fusspolizei"):
			if p.polizei == self and p.meldet_sicht(fokus):
				_gesehen = true
	for s in _streifen:
		if _gesehen:
			break
		if s["im_einsatz"] and _sieht(s["auto"]):
			_gesehen = true
			break
	if _gesehen:
		_letzter_ort = wo
		_ungesehen = 0.0
	else:
		if _ungesehen < FUNK_LAND and _auf_land(wo):
			_letzter_ort = wo
		var im_gebiet := _abstand2(wo, _letzter_ort) < _suchradius()
		_ungesehen += dt * (1.0 / 3.0 if im_gebiet else 1.0)
		if _ungesehen > _suchdauer():
			_einstellen("abgehaengt")
			Schaden.rueckmeldung(get_tree(), "Abgehängt – die Fahndung ist eingestellt")
			return
	_pflege_sperre(wo, jetzt)
	_pflege_streifen(wo, jetzt)
	for s in _streifen:
		if s["im_einsatz"] and is_instance_valid(s["auto"]) and _landfahrt(s["auto"].route_ort()):
			_fahre_land(s["auto"], wo, dt)
	_pflege_fussstreife(wo, jetzt, dt)
	_pruefe_festnahme(wo, dt)


## Ab drei Sternen wird der Weg gesperrt. Eine neue Sperre erst, wenn die alte
## passiert ist (naeher als 60 m) oder eine Minute ungenutzt stand.
func _pflege_sperre(wo: Vector3, jetzt: float) -> void:
	# Ein weit entfernter Abschnitt der B 17 liegt weder vor dem Flugzeug
	# noch auf dem Fluchtweg durch die Felder.
	var flug := fokus is Sonderfahrzeug and (fokus as Sonderfahrzeug).art != Sonderfahrzeug.Art.PANZER
	if sterne < 3 or flug:
		if sperre_steht:
			_raeume_sperre()
		return
	var tempo: Vector3 = fokus.geschwindigkeit_ms()
	var fahrt := Vector3(tempo.x, 0, tempo.z)
	if fahrt.length_squared() > 4.0:
		fahrt = fahrt.normalized()
	else:
		fahrt = Vector3(-fokus.global_basis.z.x, 0, -fokus.global_basis.z.z).normalized()
	var verbraucht := sperre_steht and (
			_abstand2(wo, sperr_ort) < 60.0 or jetzt - _sperre_seit > 60.0)
	if sperre_steht and _auf_land(wo):
		# Hier sieht man die Sperre von weitem. Sie bleibt, bis man vorbei ist.
		var hin := sperr_ort - wo
		verbraucht = hin.length() > 900.0 or (hin.dot(fahrt) < 0.0 and hin.length() > 150.0)
	if (not sperre_steht or verbraucht) and jetzt>=_naechste_sperrsuche:
		_naechste_sperrsuche = jetzt + 1.5
		if verbraucht: _raeume_sperre()
		_stelle_sperre(wo, fahrt)


## Ab zwei Sternen sichert eine Fußstreife. Hängt der Wagen fünf
## Sekunden fest, übernimmt auch bei niedriger Fahndung ein Beamter den Zugriff.
func _pflege_fussstreife(wo: Vector3, jetzt: float, dt: float = 0.0) -> void:
	var sitzt_fest := false
	var vor_ort_gehalten := false
	for s in _streifen:
		var wagen: Verkehrsauto = s["auto"]
		if s["im_einsatz"] and is_instance_valid(wagen) and fokus is Spieler and _gesehen \
				and wagen.geschwindigkeit_ms().length_squared() < 1.0 and _abstand2(wagen.position_jetzt(), wo) <= FESTNAHME_ABSTAND:
			vor_ort_gehalten = true
		var fest: bool = s["im_einsatz"] and is_instance_valid(wagen) and _gesehen and fokus is Spieler \
				and wagen.geschwindigkeit_ms().length() < 0.6 and _abstand2(wagen.position_jetzt(), wo) > FESTNAHME_ABSTAND
		s["haengt"] = float(s.get("haengt", 0.0)) + dt if fest else 0.0
		if s["haengt"]>=HAENGT_S:
			sitzt_fest = true
	if sterne<1:
		_raeume_fuss()
		return
	if _auf_land(wo) and fokus.geschwindigkeit_ms().length() > 6.0:
		# In voller Fahrt steigt niemand aus. Wer noch von einem Halt übrig ist, bleibt zurück.
		for p: Node3D in get_tree().get_nodes_in_group("fusspolizei"):
			if not p.is_in_group("militaer") and p.global_position.distance_to(wo) > 60.0:
				p.queue_free()
		return
	var halt: bool = fokus is Auto and fokus.geschwindigkeit_ms().length_squared() <= 0.81
	# Der erste Beamte sichert die Annäherung. Hält der Wagen direkt am
	# Verdächtigen, kann der zweite aussteigen, auch während der Funkpause.
	var zugriff_vor_ort := sterne == 2 and vor_ort_gehalten
	if jetzt < _fuss_bis and not halt and not zugriff_vor_ort and not (sterne<=2 and sitzt_fest and get_tree().get_nodes_in_group("fusspolizei").size()==1):
		return
	var vor_ort := get_tree().get_nodes_in_group("fusspolizei")
	if sterne == 1 and not sitzt_fest and not halt and not vor_ort_gehalten:
		return
	var bedarf := 2*maxi(1,sterne-2) if sterne>=3 or sitzt_fest or zugriff_vor_ort else 1
	var anzahl := mini(2,bedarf-vor_ort.size())
	if anzahl <= 0:
		return
	# Bei einer Eskalation kommt nur die fehlende zweite Rolle hinzu.
	var gedeckt := vor_ort.any(func(beamter): return not beamter.zugriff)
	for s in _streifen:
		var a: Verkehrsauto = s["auto"]
		if not s["im_einsatz"] or not is_instance_valid(a) or a.ist_geparkt():
			continue
		if zugriff_vor_ort and _abstand2(a.position_jetzt(), wo) > FESTNAHME_ABSTAND:
			continue
		if sterne<3 and sitzt_fest and not zugriff_vor_ort and s["haengt"]<HAENGT_S and not halt:
			continue
		if _abstand2(a.position_jetzt(), wo) > 60.0 or a.geschwindigkeit_ms().length() > 4.0:
			continue
		if sterne == 1 and halt and _abstand2(a.position_jetzt(), wo) > 15.0:
			continue
		_fuss_bis = jetzt + (25.0 if sterne<=3 else (16.0 if sterne==4 else 10.0))
		var seite := a.vorwaerts().cross(Vector3.UP).normalized()
		for i in anzahl:
			var p := Polizist.new()
			p.polizei = self
			p.zugriff = sterne==1 or i == 1 or (anzahl == 1 and gedeckt)
			get_tree().current_scene.add_child(p)
			p.global_position = a.position_jetzt() + seite * (2.2 if i == 0 else -2.2) + Vector3(0, 0.3, 0)
		print("LALABERG_FUSSSTREIFE Besatzung=%d Ort=%s" % [anzahl, a.position_jetzt()])
		return


## Ein Beamter hat den Gesuchten erreicht: Das ist die Festnahme.
func kontakt(beamter: Polizist = null) -> void:
	if sterne < 1 or pausiert or _uebergabe != null or fokus is Auto or fokus is Sonderfahrzeug:
		return
	if not fokus is Spieler:
		_festnahme()
		return
	var s := fokus as Spieler
	if not s.kann_interagieren() or not is_instance_valid(beamter) or beamter.ist_ausgeschaltet() \
			or beamter.global_position.distance_squared_to(s.global_position) > 2.1 * 2.1 \
			or not Polizist.freier_zugriff(s, beamter):
		return
	_uebernehmen(s, beamter)


func _uebernehmen(s: Spieler, beamter: Polizist) -> void:
	for p: Polizist in get_tree().get_nodes_in_group("fusspolizei"):
		if p.polizei != self:
			continue
		p.set_physics_process(false)
		p._anschlag = 0.0
		p._fuehre_waffe()
		if p._figur != null:
			p._figur.spiele("Idle")
	_uebergabe = Festnahme.new()
	add_child(_uebergabe)
	_uebergabe.beginne(s, beamter)
	print("LALABERG_KONTAKT festnahme")


func _raeume_fuss() -> void:
	_fuss_bis = 0.0
	if _uebergabe != null:
		_uebergabe.beende(true)
		_uebergabe = null
	fahrerzugriff.abbrechen()
	for p in get_tree().get_nodes_in_group("fusspolizei"):
		p.queue_free()


## Je Stern eine Streife; neue kommen nicht alle auf einmal.
func _pflege_streifen(wo: Vector3, jetzt: float) -> void:
	var aktiv := 0
	for s in _streifen:
		if s["im_einsatz"]:
			aktiv += 1
	if aktiv < sterne and jetzt >= _naechster_einsatz:
		var frei := {}
		for s in _streifen:
			if not s["im_einsatz"]:
				frei = s
				break
		if frei.is_empty():
			frei = _neue_streife()
			_streifen.append(frei)
		_entsende(frei, wo if _gesehen else _letzter_ort)
		_naechster_einsatz = jetzt + maxf(1.35,5.4-0.95*sterne)
	for s in _streifen:
		if not s["im_einsatz"]:
			continue
		var a: Verkehrsauto = s["auto"]
		if _abstand2(a.position_jetzt(), wo) > VERLOREN:
			print("LALABERG_STREIFE parkt: verloren bei %s, spieler %s" % [a.position_jetzt(), wo])
			a.parke()
			s["im_einsatz"] = false
			continue
		if jetzt < s["naechste_planung"]:
			continue
		var takt := 1.5
		if _gesehen:
			takt = 0.7 if _landfahrt(a.route_ort()) else 1.5 - 0.18 * (sterne - 1)
		s["naechste_planung"] = jetzt + takt
		if _gesehen:
			s["sucht"] = false
			_plane(s, wo)
			continue
		_suche(s, a)


## Ungesehen: erst zum letzten bekannten Ort, dort dann von Knoten zu Knoten im
## Suchgebiet.
func _suche(s: Dictionary, a: Verkehrsauto) -> void:
	var hier := a.position_jetzt()
	if not s["sucht"] and _abstand2(hier, _letzter_ort) > 40.0:
		_plane(s, _letzter_ort)
		return
	if not s["sucht"] or _abstand2(hier, s["suchziel"]) < 15.0 or a.am_ziel():
		# Im weiten Netz träfe man Knoten an der B 17 zu selten.
		var ab := netz_stadt if _letzter_ort.z > LAND and netz_stadt < _knoten.size() else 0
		for versuch in 200 if ab > 0 else 30:
			var k := _knoten[randi_range(ab, _knoten.size() - 1)]
			if _abstand2(k, _letzter_ort) < _suchradius() and _abstand2(k, hier) > 50.0:
				s["suchziel"] = k
				s["sucht"] = true
				break
		if not s["sucht"]:
			s["suchziel"] = _letzter_ort
		s["sucht"] = true
	_plane(s, s["suchziel"])


## Auch zu Fuß reicht die Nähe eines Streifenwagens nicht zur Festnahme.
func _pruefe_festnahme(wo: Vector3, dt: float) -> void:
	if fokus is Spieler:
		_festnahme_uhr = 0.0
		for p: Polizist in get_tree().get_nodes_in_group("fusspolizei"):
			if p.polizei == self:
				_festnahme_uhr = maxf(_festnahme_uhr, p._griff / Polizist.GRIFF_DAUER * FESTNAHME_DAUER)
		return
	if fokus is Auto or fokus is Sonderfahrzeug:
		_festnahme_uhr = 0.0
		return
	var naechste := INF
	for s in _streifen:
		if s["im_einsatz"] and _sieht(s["auto"]):
			naechste = minf(naechste, _abstand2(s["auto"].position_jetzt(), wo))
	# Auf der Landstraße hält die Streife in der Spur dahinter: Stoßstange an Stoßstange sind
	# es von Wagenmitte zu Wagenmitte schon mehr als fünf Meter.
	var griff := 7.5 if _auf_land(wo) else FESTNAHME_ABSTAND
	if naechste < griff and fokus.geschwindigkeit_ms().length() < 3.0:
		_festnahme_uhr += dt
		if _festnahme_uhr >= FESTNAHME_DAUER:
			_festnahme()
	else:
		_festnahme_uhr = maxf(0.0, _festnahme_uhr - dt * 2.0)

var _funk := -10.0
func schussmeldung(ort:Vector3) -> void:
	if _jetzt()-_funk<3 or pausiert: return
	if _gesehen and sterne>0:
		_funk=_jetzt()
		_erhoehe(0.65)
		return
	for p:Passant in get_tree().get_nodes_in_group("passanten"):
		if p.ist_ausgeschaltet() or p.global_position.distance_squared_to(ort)>52*52: continue
		_funk=_jetzt()
		var meldung := get_tree().create_timer(2.2)
		meldung.timeout.connect(_funkruf.bind(ort, _fall))
		break

func _funkruf(ort:Vector3, fall: int) -> void:
	if pausiert or _gesehen or fall != _fall or _uebergabe != null: return
	_erhoehe(0.8)
	_letzter_ort=ort
	_gesehen=false
	Schaden.rueckmeldung(get_tree(),"Notruf · Schüsse gemeldet, Streife unterwegs")
