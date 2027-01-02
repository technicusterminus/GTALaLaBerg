extends RefCounted
## Wer zu Fuß auf ein Ziel zuläuft, geht um Mauern, Hecken und Wagen herum, statt davor stehen
## zu bleiben: an der Kante entlang, bis der gerade Weg frei ist und das Ziel näher liegt als
## beim Auftreffen. Führt eine Seite in 7 s nicht weiter, kommt die andere dran.

const TAKT := 0.1
const BLICK := 1.1        ## so weit voraus muss Platz sein (m)
const STUFE := 0.35       ## Bordsteine und Stufen gelten nicht als Hindernis (m)
const ABSTURZ := 1.6      ## tiefer geht niemand hinunter (m)
const WECHSEL_S := 7.0
const WINKEL := [20.0, 45.0, 70.0, 90.0, 115.0, 140.0, 165.0]

var umwege := 0
var _seite := 0.0
var _auftreffen := INF
var _seit := 0.0
var _in := 0.0
var _weg := Vector3.ZERO


func lenke(wer: CharacterBody3D, richtung: Vector3, abstand: float, delta: float) -> Vector3:
	if richtung == Vector3.ZERO or abstand < 2.0:
		_seite = 0.0
		return richtung
	_seit += delta
	_in -= delta
	if _in > 0.0:
		return _weg if _seite != 0.0 else richtung
	_in = TAKT
	if _frei(wer, richtung) and (_seite == 0.0 or abstand < _auftreffen - 0.3):
		_seite = 0.0
		return richtung
	if _seite == 0.0:
		# Neue Kante: die Seite nehmen, auf der weniger ausgewichen werden muss.
		var links := _winkel(wer, richtung, 1.0)
		var rechts := _winkel(wer, richtung, -1.0)
		_seite = 1.0 if links <= rechts else -1.0
		_auftreffen = abstand
		_seit = 0.0
		umwege += 1
	elif _seit > WECHSEL_S:
		_seite = -_seite
		_seit = 0.0
	var w := _winkel(wer, richtung, _seite)
	if w > 180.0:
		_seite = -_seite
		w = _winkel(wer, richtung, _seite)
	_weg = richtung.rotated(Vector3.UP, deg_to_rad(w) * _seite) if w <= 180.0 else Vector3.ZERO
	return _weg


func _winkel(wer: CharacterBody3D, richtung: Vector3, seite: float) -> float:
	for w: float in WINKEL:
		if _frei(wer, richtung.rotated(Vector3.UP, deg_to_rad(w) * seite)):
			return w
	return 999.0


func _frei(wer: CharacterBody3D, richtung: Vector3) -> bool:
	var ort := wer.global_position + richtung * BLICK
	var q := PhysicsRayQueryParameters3D.create(ort + Vector3.UP * 0.9, ort - Vector3.UP * ABSTURZ,
			wer.collision_mask, [wer.get_rid()])
	var boden := wer.get_world_3d().direct_space_state.intersect_ray(q)
	if boden.is_empty():
		return false
	# Bergauf mit dem Hang prüfen, sonst gilt schon eine steile Straße als Mauer.
	var hub := maxf(0.0, boden.position.y - wer.global_position.y) if boden.normal.y > 0.72 else 0.0
	return not wer.test_move(wer.global_transform.translated(Vector3.UP * STUFE), richtung * BLICK + Vector3.UP * hub)


## Vor move_and_slide: Eine Kapsel prallt an einem Bordstein ab, dessen Kante sie frontal trifft.
## Ist der Schritt unten versperrt und eine Stufe höher frei, steht sie danach auf der Stufe.
static func steige(wer: CharacterBody3D, schritt: Vector3) -> void:
	if schritt.length_squared() < 0.0001:
		return
	# Am Hang klemmt die Kapsel zwischen Kante und Boden und gilt dann nicht als stehend.
	if not wer.is_on_floor() and not (wer.is_on_wall() and wer.test_move(wer.global_transform, Vector3.DOWN * 0.3)):
		return
	var vor := schritt.normalized() * maxf(schritt.length(), 0.06)
	if not wer.test_move(wer.global_transform, vor):
		return
	var oben := wer.global_transform.translated(Vector3.UP * STUFE)
	if wer.test_move(wer.global_transform, Vector3.UP * STUFE) or wer.test_move(oben, vor):
		return
	var treffer := KinematicCollision3D.new()
	if not wer.test_move(oben.translated(vor), Vector3.DOWN * STUFE, treffer):
		return
	var hoehe := STUFE + treffer.get_travel().y
	if hoehe > 0.01:
		wer.global_position += vor + Vector3.UP * hoehe
