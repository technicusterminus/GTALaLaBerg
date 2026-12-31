extends SkeletonModifier3D
## Koerpersprache der Passanten (Paket 5), ueber die laufende Animation gelegt:
##  - Blick: Hals und Kopf drehen sich zu einem Ort (dem Spieler, der nah vorbeigeht), hoechstens
##    75 Grad zur Seite und 25 Grad hoch oder runter, weich ein und aus.
##  - Haende hoch: Oberarme zur Seite und leicht nach oben, Unterarme senkrecht, wie bei
##    vorgehaltener Waffe. Die Beine laufen mit ihrem Clip weiter.
## Alles im Skelettraum; Knochen zeigen (Blender-Konvention) entlang ihrer lokalen +Y-Achse.

const BLICK_SEITE := deg_to_rad(75.0)
const BLICK_HOCH := deg_to_rad(25.0)
const HALS_ANTEIL := 0.4

var blick_ort := Vector3.INF      ## Weltort, zu dem der Kopf schaut; INF = geradeaus
var vorn := Vector3.FORWARD       ## Blickrichtung des Koerpers in der Welt (vom Passanten)
var haende := 0.0                 ## Ziel: 1 = Haende hoch
var arbeit := -1
const Arbeitsmittel := preload("res://scripts/arbeitsmittel.gd")
var _werkzeug: Arbeitsmittel
var _schreiben := 0.0
var _takt := 0.0

var _blick := 0.0
var _hoch := 0.0
var _gier := 0.0
var _nick := 0.0
var _k := {}                      ## Knochenname -> Index


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for n in ["neck_01", "head", "spine_03", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
			"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]:
		_k[n] = sk.find_bone(n)


func ruht() -> bool:
	return arbeit < 0 and _schreiben <= 0.0 and _blick <= 0.0 and _hoch <= 0.0 and haende <= 0.0 and not blick_ort.is_finite()


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or _k.is_empty():
		return
	_hoch = move_toward(_hoch, haende, delta * 3.5)
	_blick = move_toward(_blick, 1.0 if blick_ort.is_finite() else 0.0, delta * 2.5)
	_schreiben = move_toward(_schreiben, 1.0 if arbeit >= 0 else 0.0, delta * 4.0)
	if _werkzeug != null:
		_werkzeug.visible = arbeit >= 0 and _schreiben > 0.84
	if _blick <= 0.0 and _hoch <= 0.0 and _schreiben <= 0.0:
		return
	var inv := sk.global_basis.inverse()
	var oben := (inv * Vector3.UP).normalized()
	var vor := (inv * vorn).slide(oben).normalized()
	if vor.length_squared() < 0.5:
		return
	if _schreiben > 0.0 and haende == 0.0:
		_dienst(sk, oben, vor, delta)
	if _hoch > 0.0:
		var w := smoothstep(0.0, 1.0, _hoch)
		_arm(sk, "l", oben, vor, w)
		_arm(sk, "r", oben, vor, w)
	if _blick > 0.0:
		_kopf(sk, oben, vor, delta)


func _dienst(sk: Skeleton3D, oben: Vector3, vor: Vector3, delta: float) -> void:
	if _k.hand_r < 0 or _k.hand_l < 0: return
	_takt = fmod(_takt + delta, 48.0)
	var rechts := vor.cross(oben).normalized()
	var hub := sin(_takt * (1.7 if arbeit == 0 else 3.8))
	var strich := sin(_takt * (5.0 if arbeit == 0 else 11.0))
	var gewicht := smoothstep(0.0, 1.0, _schreiben)
	for s: String in ["l","r"]:
		var schreibt := s == "r"
		var aussen := rechts if schreibt else -rechts
		var hoch := (0.50 if arbeit == 0 else 0.35) + 0.095*hub if schreibt else 0.11
		_richte(sk, _k["upperarm_"+s], -oben + vor*0.49 + aussen*0.11, gewicht)
		_richte(sk, _k["lowerarm_"+s], vor + oben*hoch - aussen*(0.39+0.07*strich if schreibt else 0.22), gewicht)
		_richte(sk, _k["hand_"+s], vor - aussen*0.63 - oben*(0.32 if schreibt else 0.02), gewicht)
	if arbeit < 0 or _schreiben < 0.85: return
	if _werkzeug == null:
		_werkzeug = Arbeitsmittel.new()
		add_child(_werkzeug)
		_werkzeug.einrichten(arbeit)
	var links := sk.global_transform * _global(sk, _k.hand_l)
	var hand := sk.global_transform * _global(sk, _k.hand_r)
	_werkzeug.halte(links.origin + links.basis.y.normalized()*0.06, hand.origin + hand.basis.y.normalized()*0.06, vorn, arbeit)


## Lage eines Knochens im Skelettraum aus den aktuellen Posen.
func _global(sk: Skeleton3D, i: int) -> Transform3D:
	var t := Transform3D()
	while i >= 0:
		t = sk.get_bone_pose(i) * t
		i = sk.get_bone_parent(i)
	return t


## Knochen i so drehen, dass seine Laengsachse (lokal +Y) nach ziel zeigt; Gewicht w.
func _richte(sk: Skeleton3D, i: int, ziel: Vector3, w: float) -> void:
	if i < 0:
		return
	var g := _global(sk, i)
	var achse := g.basis.y.normalized()
	if achse.length_squared() < 0.5:
		return
	var dreh := Quaternion(achse, ziel.normalized())
	_setze_global(sk, i, Basis(dreh) * g.basis, w)


## Neue Drehung im Skelettraum fuer Knochen i, umgerechnet in seine lokale Pose.
func _setze_global(sk: Skeleton3D, i: int, neu: Basis, w: float) -> void:
	var eltern := sk.get_bone_parent(i)
	var eb := _global(sk, eltern).basis if eltern >= 0 else Basis()
	var lokal := (eb.orthonormalized().inverse() * neu.orthonormalized()).get_rotation_quaternion()
	var jetzt := sk.get_bone_pose_rotation(i)
	sk.set_bone_pose_rotation(i, jetzt.slerp(lokal, w))


func _arm(sk: Skeleton3D, s: String, oben: Vector3, vor: Vector3, w: float) -> void:
	var ober: int = _k.get("upperarm_" + s, -1)
	var unter: int = _k.get("lowerarm_" + s, -1)
	var hand: int = _k.get("hand_" + s, -1)
	var brust: int = _k.get("spine_03", -1)
	if ober < 0 or unter < 0 or brust < 0:
		return
	# Nach aussen: von der Brustmitte zur Schulter, waagerecht.
	var aussen := (_global(sk, ober).origin - _global(sk, brust).origin).slide(oben).slide(vor)
	if aussen.length_squared() < 0.0001:
		return
	aussen = aussen.normalized()
	_richte(sk, ober, aussen * 0.85 + oben * 0.45 + vor * 0.2, w)
	var hoch := oben * 0.95 + vor * 0.15 - aussen * 0.05
	_richte(sk, unter, hoch, w)
	_richte(sk, hand, hoch, w)


func _kopf(sk: Skeleton3D, oben: Vector3, vor: Vector3, delta: float) -> void:
	var kopf: int = _k.get("head", -1)
	var hals: int = _k.get("neck_01", -1)
	if kopf < 0 or hals < 0:
		return
	var soll_gier := 0.0
	var soll_nick := 0.0
	if blick_ort.is_finite():
		var ziel := sk.global_transform.affine_inverse() * blick_ort
		var rel := ziel - _global(sk, kopf).origin
		var flach := rel.slide(oben)
		if flach.length_squared() > 0.01:
			soll_gier = clampf(vor.signed_angle_to(flach, oben), -BLICK_SEITE, BLICK_SEITE)
			soll_nick = clampf(atan2(rel.dot(oben), flach.length()), -BLICK_HOCH, BLICK_HOCH)
	# Weich nachfuehren wie ein echter Kopf, nicht ruckartig.
	var k := 1.0 - exp(-7.0 * delta)
	_gier = lerpf(_gier, soll_gier, k)
	_nick = lerpf(_nick, soll_nick, k)
	var w := smoothstep(0.0, 1.0, _blick)
	var seite := vor.cross(oben).normalized()
	for paar in [[hals, HALS_ANTEIL], [kopf, 1.0 - HALS_ANTEIL]]:
		var i: int = paar[0]
		var anteil: float = paar[1]
		var dreh := Basis(oben, _gier * anteil) * Basis(seite, _nick * anteil)
		_setze_global(sk, i, dreh * _global(sk, i).basis, w)
