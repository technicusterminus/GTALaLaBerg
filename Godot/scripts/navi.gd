extends RefCounted
## Eine Route für Innenansicht, Minikarte und große Karte. karte.gd hält sie aktuell.
const Netz := preload("res://scripts/polizei.gd")
const NAH := 12.0              ## Ab hier gilt das Ziel als erreicht.
const PAUSE_MS := 700          ## Abseits der Straße nicht öfter neu rechnen.
const HOEHE := 15.0            ## Wer so hoch über der Straße fliegt, braucht keine.
var netz: Netz
var route := PackedVector3Array()   ## beginnt am Standort, leer bei Luftlinie
var ziel := Vector3.INF
var berechnet := 0                  ## zählt die Neuberechnungen
var _weg := PackedVector3Array()    ## die berechnete Route ohne den Startpunkt
var _stelle := 0                    ## Abschnitt von _weg, auf dem man gerade ist
var _start := Vector3.INF
var _zuletzt := -PAUSE_MS
var _ankunft := -10000


## stadt: Start und Ziel liegen in der Stadt, dort führt das Navi immer über Straßen.
## Liefert wahr, wenn das Ziel gerade erreicht ist.
func aktualisiere(ort: Vector3, neu: Vector3, stadt: bool) -> bool:
	if not neu.is_finite():
		loesche()
		return false
	var direkt := _flach(neu, ort)
	if direkt < NAH:
		loesche()
		ziel = neu
		return true
	# Ein flüchtender Wagen verschiebt das Ziel ständig. Aus der Ferne genügt es grob.
	var anderes := not ziel.is_finite() or _flach(ziel, neu) > clampf(direkt*0.1, 5.0, 40.0)
	if not anderes and _start.is_finite() and _flach(ort, _start) <= NAH:
		return false
	if not anderes and _folgt(ort):
		_start = ort
		return false
	var jetzt := Time.get_ticks_msec()
	if jetzt-_zuletzt < PAUSE_MS and ziel.is_finite() and _flach(ziel, neu) < 100.0:
		return false
	_zuletzt = jetzt
	_start = ort
	ziel = neu
	route.clear()
	if netz != null and not netz._knoten.is_empty() and not _fliegt(ort) and (stadt or netz.fuehrt(ort, neu)):
		route = netz.route(ort, neu)
	_weg = route.slice(1)
	_stelle = 0
	berechnet += 1
	return false


func loesche() -> void:
	route.clear()
	_weg.clear()
	ziel = Vector3.INF
	_start = Vector3.INF


func angekommen() -> void:
	_ankunft = Time.get_ticks_msec()


func gerade_angekommen() -> bool:
	return Time.get_ticks_msec()-_ankunft < 2500


## Meter bis zum Ziel, ohne Route die Luftlinie.
func rest(ort: Vector3) -> float:
	if route.size() < 2:
		return _flach(ziel, ort) if ziel.is_finite() else 0.0
	var m := 0.0
	var von := ort
	for i in range(1, route.size()):
		m += _flach(route[i], von)
		von = route[i]
	return m


## Solange man auf der Route bleibt, wird sie nur gekürzt. Sonst spränge sie an
## getrennten Richtungsspuren auf die Gegenspur. Wer abbiegt oder wendet, bekommt eine neue.
func _folgt(ort: Vector3) -> bool:
	var p := Vector2(ort.x, ort.z)
	var nah := 100.0
	var treffer := -1
	for i in range(_stelle, mini(_stelle+8, _weg.size()-1)):
		var q := Geometry2D.get_closest_point_to_segment(p, Vector2(_weg[i].x,_weg[i].z), Vector2(_weg[i+1].x,_weg[i+1].z))
		var d := q.distance_squared_to(p)
		if d < nah:
			nah = d
			treffer = i
	if treffer < 0 or ort.y-maxf(_weg[treffer].y, _weg[treffer+1].y) > HOEHE:
		return false
	_stelle = treffer
	route = PackedVector3Array([ort])+_weg.slice(treffer+1)
	return true


func _fliegt(ort: Vector3) -> bool:
	return ort.y-netz._knoten[netz._naechster_knoten(ort)].y > HOEHE


static func _flach(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x-b.x, a.z-b.z).length()
