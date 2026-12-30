class_name Kamera
extends Node3D
## Schulterkamera an einem Federarm. Zu Fuss und im Wagen dieselbe Kamera,
## nur das Ziel und der Abstand wechseln.

const EMPFINDLICHKEIT := 0.0025
const BILDWINKEL := [23.0, 13.0, 7.0]
const NORMALSTUFE := 1
## Erschuetterung (Explosionen): klingt in gut einer Sekunde ab, wirkt nur auf den Bildversatz.
static var _beben := 0.0

var zoomstufe := NORMALSTUFE

var ziel: Node3D
var hoehe := 1.5
var yaw := 0.0
var pitch := -0.25
var folge_yaw := NAN    ## gesetzt: Kamera schwenkt hinter diese Blickrichtung
var _ruhe := 0.0

var _arm := SpringArm3D.new()
var _kamera := Camera3D.new()
# Der Raum legt die normale Nahgrenze fest. Der Wandschutz darf sie
# für ein einzelnes Bild weiter verringern.
var nahgrenze := 0.5:
	set(wert):
		nahgrenze = wert
		_kamera.near = wert


static func mausfang(aktiv: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if aktiv and not "--kein-mausfang" in OS.get_cmdline_user_args() else Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	top_level = true
	_arm.spring_length = 4.5
	_arm.margin = 0.3
	_arm.collision_mask = 1
	_arm.add_child(_kamera)
	add_child(_arm)
	# Strassen liegen nur Zentimeter ueber dem Boden: eine enge Near-Plane
	# macht den Tiefenpuffer dort zu grob (Ringe durch Z-Fighting).
	_kamera.near = nahgrenze
	_kamera.far = 3000.0
	_kamera.fov = 70.0
	add_child(preload("res://scripts/kamerawand.gd").new())
	_kamera.current = true


## Nach einem Film wieder die Kamera der Spielfigur einschalten.
func aktivieren() -> void:
	_kamera.current = true


func abstand_setzen(a: float) -> void:
	_arm.spring_length = a


func ausnehmen(koerper: CollisionObject3D) -> void:
	_arm.clear_excluded_objects()
	_arm.add_excluded_object(koerper.get_rid())


func _fernrohr() -> bool:
	return ziel is Spieler and Kamerafuehrung.zielt and ziel.waffe.art == Waffe.Art.PRAEZISION


## Der gleiche Weg mit Maus oder Stick soll im engen Bild nicht quer
## durch den ganzen Ausschnitt springen. Auch beim Einzoomen weich folgen.
func zoomempfindlichkeit() -> float:
	if not _fernrohr():
		return 1.0
	return clampf(tan(deg_to_rad(_kamera.fov * 0.5)) / tan(deg_to_rad(Kamerafuehrung.FOV_ZIEL * 0.5)), 0.1, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var tempo := EMPFINDLICHKEIT * zoomempfindlichkeit()
		yaw -= event.relative.x * tempo
		pitch = clampf(pitch - event.relative.y * tempo, -1.2, 0.6)
		_ruhe = 0.0
		return
	if not event.is_pressed() or not _fernrohr() or not _kamera.current:
		return
	if not Gamepad.zu_fuss() or not ziel.kann_interagieren() or Waffenrad.offen:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		zoomstufe = mini(zoomstufe + 1, BILDWINKEL.size() - 1)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		zoomstufe = maxi(zoomstufe - 1, 0)
	elif event is InputEventJoypadButton and event.button_index == JOY_BUTTON_DPAD_UP:
		zoomstufe = (zoomstufe + 1) % BILDWINKEL.size()
	else:
		return
	get_viewport().set_input_as_handled()


## Eine Explosion bei ort mit staerke (1 = direkt daneben) laesst das Bild beben; mit dem Abstand
## nimmt es ab, ab 60 m spuert man nichts mehr.
static func erschuettere(ort: Vector3, staerke: float, kamera: Camera3D) -> void:
	if kamera == null:
		return
	var nah := 1.0 - clampf(kamera.global_position.distance_to(ort) / 60.0, 0.0, 1.0)
	_beben = maxf(_beben, staerke * nah * nah)


func _process(delta: float) -> void:
	if _beben > 0.001:
		var t := Time.get_ticks_msec() * 0.001
		_kamera.h_offset = _beben * 0.35 * sin(t * 47.0) * cos(t * 13.0)
		_kamera.v_offset = _beben * 0.28 * sin(t * 59.0 + 1.3)
		_beben = maxf(_beben - delta * 0.9, 0.0)
	elif _kamera.h_offset != 0.0 or _kamera.v_offset != 0.0:
		_kamera.h_offset = 0.0
		_kamera.v_offset = 0.0
	if ziel == null:
		return
	# Die Kameraführung übernimmt sofort wieder, sobald der Anschlag endet.
	if _fernrohr():
		_kamera.fov = lerpf(_kamera.fov, BILDWINKEL[zoomstufe], 1.0 - exp(-16.0 * delta))
	elif not ziel is Spieler or ziel.waffe.art != Waffe.Art.PRAEZISION:
		zoomstufe = NORMALSTUFE
	_ruhe += delta
	if not is_nan(folge_yaw) and _ruhe > 1.0:
		yaw = lerp_angle(yaw, folge_yaw, minf(2.0 * delta, 1.0))
	var soll := ziel.global_position + Vector3(0, hoehe, 0)
	# Am Fensterplatz bewegt sich der Innenraum mit. Eine nachlaufende Kamera
	# würde beim Beschleunigen durch die Sitzlehne wandern.
	var versetzt := ziel is Spieler and global_position.distance_squared_to(soll) > 4.5 * 4.5
	if versetzt or is_zero_approx(_arm.spring_length):
		global_position = soll
	else:
		global_position = global_position.lerp(soll, minf(20.0 * delta, 1.0))
	rotation = Vector3(0, yaw, 0)
	_arm.rotation = Vector3(pitch, 0, 0)


## Strahl durch die Bildmitte: Ursprung und Richtung in Weltkoordinaten.
func blick_strahl() -> Dictionary:
	return {"von": _kamera.global_position, "richtung": -_kamera.global_basis.z}


## Blickrichtung waagerecht, fuer Bewegung relativ zur Kamera.
func vorwaerts() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func rechts() -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))
