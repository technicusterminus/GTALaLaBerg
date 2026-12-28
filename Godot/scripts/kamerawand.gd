extends Node
## Letzte Sichtprüfung vor dem Zeichnen. Der Federarm prüft im Physikschritt,
## die Maus kann seine Achse bis zum nächsten Bild bereits herumgedreht haben.
const RAND := 0.24

var _k
var _arm: SpringArm3D
var _cam: Camera3D
var _fuehrung
var _frage := PhysicsRayQueryParameters3D.new()
var _ausnahme := RID()
var _verkuerzt := false


func _ready() -> void:
	process_priority = 1101 # erst nach Kameraführung und Schulterversatz
	_k = get_parent()
	_arm = _k._arm
	_cam = _k._kamera
	_fuehrung = get_node_or_null("/root/Kamerafuehrung")
	_frage.collision_mask = _arm.collision_mask
	_frage.hit_from_inside = true


func _abstand(raum: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> float:
	if a.distance_squared_to(b) < 0.000001:
		return INF
	_frage.from = a
	_frage.to = b
	var hit := raum.intersect_ray(_frage)
	return INF if hit.is_empty() else a.distance_to(hit.position)


func _process(_delta: float) -> void:
	var s = _k.ziel
	if not _cam.current or _fuehrung == null or not s is CharacterBody3D or not "augenhoehe" in s or is_zero_approx(_arm.spring_length):
		if _verkuerzt:
			_cam.near = _k.nahgrenze
			_verkuerzt = false
		return
	if _ausnahme != s.get_rid():
		_ausnahme = s.get_rid()
		_frage.exclude = [_ausnahme]
	var raum := _cam.get_world_3d().direct_space_state
	var kopf: Vector3 = s.global_position + Vector3.UP * _k.hoehe
	# Beim Abbiegen darf auch der weich nachgezogene Drehpunkt nicht hinter
	# einer Ecke zurückbleiben. Die Figur selbst bleibt unangetastet.
	if is_finite(_abstand(raum, kopf, _k.global_position)):
		_k.global_position = kopf
	var korrigiert := false
	if _arm.position.x > 0.0:
		var rechts: Vector3 = _k.global_basis.x
		var schulter: Vector3 = _k.global_position + rechts * (_arm.position.x + RAND)
		var frei := _abstand(raum, _k.global_position, schulter)
		if is_finite(frei):
			_arm.position.x = maxf(0.0, frei - RAND)
			_fuehrung._schulter = _arm.position.x
			korrigiert = true
	if _cam.position.z > 0.0:
		var achse := _arm.global_basis.z
		var grenze := _abstand(raum, _arm.global_position, _cam.global_position + achse * RAND) - RAND
		# Bei Schulterblick reicht ein freier Federarm allein nicht aus.
		var versatz := kopf.distance_to(_arm.global_position)
		if versatz > 0.02 and is_finite(_abstand(raum, kopf, _cam.global_position)):
			_k.global_position = kopf
			_arm.position.x = 0.0
			_fuehrung._schulter = 0.0
			grenze = _abstand(raum, kopf, _cam.global_position + achse * RAND) - RAND
			korrigiert = true
		if grenze < _cam.position.z:
			_cam.position.z = maxf(0.0, grenze)
			_fuehrung.laenge = _cam.position.z
			korrigiert = true
	_bildebene(raum)
	if korrigiert and not _fuehrung.im_fernrohr():
		_fuehrung._figur_blenden(_k, s, true)


# Bei seitlichem Blick entlang einer Fassade kann die Bildmitte frei sein
# und trotzdem eine Ecke hinter der Wand liegen. Die hohe Tiefengenauigkeit
# auf der Straße bleibt erhalten, solange die normale Bildebene frei ist.
func _bildebene(raum: PhysicsDirectSpaceState3D) -> void:
	var bild := _cam.get_viewport().get_visible_rect().size
	var nah: float = _k.nahgrenze
	var y := nah * tan(deg_to_rad(_cam.fov * 0.5))
	var x := y * bild.x / maxf(1.0, bild.y)
	var ort := _cam.global_position
	var grenze := nah
	for i in 4:
		var ecke := Vector3(x if i % 2 else -x, y if i < 2 else -y, -nah)
		var abstand := _abstand(raum, ort, ort + _cam.global_basis * ecke)
		if is_finite(abstand):
			grenze = minf(grenze, maxf(0.05, nah * abstand / ecke.length() - 0.018))
	if not is_equal_approx(_cam.near, grenze):
		_cam.near = grenze
	_verkuerzt = grenze < nah
