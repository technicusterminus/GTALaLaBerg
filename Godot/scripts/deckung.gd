extends Node
## Deckung (Paket 3): Q (am Pad RB) sucht die naechste Wand in Blickrichtung, die Figur laeuft
## hin und geht dahinter in die Hocke (niedrige Deckung) oder bleibt stehen (hohe Deckung).
## In Deckung geht es nur an der Wand entlang, an ihrem Ende ist Schluss. Zielen richtet die
## Figur auf, loslassen bringt sie zurueck. Q, Springen oder eine verschwundene Wand beenden.

const SUCHWEITE := 4.5         ## so weit sucht die Deckung eine Wand
const ABSTAND := 0.42          ## Koerpermitte zur Wand
const HOCH := 1.45             ## ab dieser Wandhoehe bleibt die Figur stehen
const HINLAUF := 6.0           ## m/s auf dem Weg in die Deckung
const SEITLICH := 0.4          ## Anteil des Gehtempos an der Wand

var in_deckung := false
var hoch := false
var normale := Vector3.ZERO
var _hin := false
var _hin_ziel := Vector3.ZERO
var _hin_bis := 0.0
var _seite := Vector3.ZERO     ## Blickrichtung entlang der Wand
var _ohne_wand := 0
var _spieler: Node


func _ready() -> void:
	process_physics_priority = -10
	if not InputMap.has_action("deckung"):
		InputMap.add_action("deckung")
		var t := InputEventKey.new()
		t.physical_keycode = KEY_Q
		InputMap.action_add_event("deckung", t)


func aktiv() -> bool:
	return in_deckung or _hin


func _jetzt() -> float:
	return Time.get_ticks_msec() / 1000.0


func _welt_spieler() -> Node:
	var w := get_tree().current_scene
	if w == null or not "spieler" in w:
		return null
	return w.get("spieler")


func _darf(s: Node) -> bool:
	if s == null or get_tree().paused or not s.kann_interagieren() or not s.is_on_floor():
		return false
	var pad := get_node_or_null("/root/Gamepad")
	if pad != null and pad.lage != pad.Lage.FUSS:
		return false
	var rad := get_node_or_null("/root/Waffenrad")
	return rad == null or not rad.offen


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("deckung") and not e.is_echo():
		umschalten()


func umschalten() -> void:
	if aktiv():
		verlasse()
		return
	var s := _welt_spieler()
	if not _darf(s):
		return
	var nk := get_node_or_null("/root/Nahkampf")
	if nk != null and nk.schlag >= 0:
		return
	var fund := suche(s)
	if fund.is_empty() or not s.ducke(false):
		return
	_spieler = s
	normale = fund["normale"]
	hoch = fund["hoch"]
	_hin_ziel = fund["ort"]
	_hin = true
	_hin_bis = _jetzt() + (_hin_ziel - (s as Node3D).global_position).length() / HINLAUF + 0.9
	var k = s.get("kamera")
	var rechts: Vector3 = k.rechts() if k != null else Vector3.RIGHT
	var t := normale.cross(Vector3.UP).normalized()
	_seite = t if t.dot(rechts) >= 0.0 else -t
	if not s.wird_versetzt.is_connected(verlasse):
		s.wird_versetzt.connect(verlasse)


## Wand in Blickrichtung (und leicht daneben): Ort der Deckung, Normale, Hoehe.
func suche(s: Node) -> Dictionary:
	var raum: PhysicsDirectSpaceState3D = (s as Node3D).get_world_3d().direct_space_state
	var fuss: Vector3 = s.global_position
	var k = s.get("kamera")
	var vor: Vector3
	if k != null:
		vor = k.vorwaerts()
	else:
		var y: float = s._koerper.rotation.y
		vor = Vector3(-sin(y), 0, -cos(y))
	vor.y = 0.0
	vor = vor.normalized()
	var bestes := {}
	var bester := INF
	for grad in [0.0, -22.0, 22.0, -45.0, 45.0, -70.0, 70.0]:
		var r := vor.rotated(Vector3.UP, deg_to_rad(grad))
		var von := fuss + Vector3(0, 0.6, 0)
		var q := PhysicsRayQueryParameters3D.create(von, von + r * SUCHWEITE, Spieler.FUSS_MASKE, [s.get_rid()])
		var t := raum.intersect_ray(q)
		if t.is_empty():
			continue
		var n: Vector3 = t["normal"]
		if absf(n.y) > 0.35 or t["collider"] is CharacterBody3D or t["collider"] is AnimatableBody3D or t["collider"] is VehicleBody3D:
			continue
		n.y = 0.0
		n = n.normalized()
		var weit: float = von.distance_to(t["position"])
		var wert := weit + absf(grad) / 30.0
		if wert >= bester:
			continue
		var ort: Vector3 = t["position"] + n * ABSTAND
		ort.y = fuss.y
		# Hoch genug als Deckung (mindestens Huefthoehe)? Und ist sie hoeher als der Kopf?
		var oben := _wand(raum, ort + Vector3(0, 0.95, 0), n, s)
		# Eine Mauer hinter einem Motorrad macht dieses noch nicht zur Deckung.
		var parker: bool = t.collider.has_meta("parkplatz")
		if oben.is_empty() or (parker and oben.collider != t.collider):
			continue
		var kopf := _wand(raum, ort + Vector3(0, HOCH, 0), n, s)
		bester = wert
		var hoch_genug: bool = not kopf.is_empty() and (not parker or kopf.collider == t.collider)
		bestes = {"ort": ort, "normale": n, "hoch": hoch_genug, "parker": parker}
	return bestes


func _wand(raum: PhysicsDirectSpaceState3D, von: Vector3, n: Vector3, s: Node) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(von, von - n * (ABSTAND + 0.5), Spieler.FUSS_MASKE, [s.get_rid()])
	var treffer := raum.intersect_ray(q)
	if treffer.is_empty() or treffer.collider is CharacterBody3D or treffer.collider is AnimatableBody3D or treffer.collider is VehicleBody3D:
		return {}
	return treffer


func verlasse() -> void:
	var s := _spieler
	in_deckung = false
	_hin = false
	if is_instance_valid(s):
		s.deckungshaltung(false)
		var g = s._gang
		g.pose = ""
		g.pose_gehen = ""
		g.wand = Vector3.ZERO
		g.kante = Vector3.ZERO
		g.druck = Vector3.ZERO
		g.zug = Vector3.INF
		g.bremse = 1.0
		g.blick = Vector3.ZERO
		if s.wird_versetzt.is_connected(verlasse):
			s.wird_versetzt.disconnect(verlasse)
	_spieler = null


func _physics_process(_delta: float) -> void:
	if not aktiv():
		return
	var s := _spieler
	if not is_instance_valid(s) or not s.kann_interagieren() or s.get("schwimmt") == true \
			or Input.is_action_just_pressed("springen"):
		verlasse()
		return
	var pad := get_node_or_null("/root/Gamepad")
	if pad != null and pad.lage != pad.Lage.FUSS:
		verlasse()
		return
	var g = s._gang
	if _hin:
		var r: Vector3 = _hin_ziel - s.global_position
		r.y = 0.0
		if r.length() < 0.12 or _jetzt() > _hin_bis:
			# Nicht angekommen (Hindernis im Weg): keine Deckung, statt mitten im Raum zu hocken.
			if r.length() > 0.45:
				verlasse()
				return
			_hin = false
			in_deckung = true
			_ohne_wand = 0
		else:
			g.zug = r.normalized() * minf(HINLAUF, r.length() * 9.0)
			g.blick = r.normalized()
			return
	g.zug = Vector3.INF
	g.bremse = SEITLICH
	var raum: PhysicsDirectSpaceState3D = (s as Node3D).get_world_3d().direct_space_state
	var mitte: Vector3 = s.global_position + Vector3(0, 0.6, 0)
	var t := _wand(raum, mitte, normale, s)
	if t.is_empty() or absf((t["normal"] as Vector3).y) > 0.35:
		_ohne_wand += 1
		if _ohne_wand > 6:
			verlasse()
		return
	_ohne_wand = 0
	# Der Wand folgen (leicht gebogene Mauern), Abstand halten.
	var n: Vector3 = t["normal"]
	n.y = 0.0
	normale = normale.slerp(n.normalized(), 0.3).normalized()
	var weit: float = mitte.distance_to(t["position"])
	g.wand = normale
	g.druck = -normale * clampf((weit - ABSTAND) * 6.0, -2.0, 2.0)
	# Laufrichtung an der Wand bestimmt die Blickrichtung; am Ende der Wand ist Schluss.
	var v: Vector3 = s.velocity
	v.y = 0.0
	var tang := normale.cross(Vector3.UP).normalized()
	if v.length() > 0.3:
		_seite = tang if v.dot(tang) > 0.0 else -tang
	elif _seite.dot(tang) < 0.0:
		_seite = -tang
	else:
		_seite = tang
	g.blick = _seite
	g.kante = Vector3.ZERO
	for seite in [tang, -tang]:
		var vorn := _wand(raum, mitte + seite * 0.4, normale, s)
		if vorn.is_empty():
			g.kante = seite
	setze_pose()


func setze_pose() -> void:
	if not is_instance_valid(_spieler):
		return
	var g = _spieler._gang
	_spieler.deckungshaltung(not hoch and not _spieler._zielt())
	if hoch:
		g.pose = "Idle"
		g.pose_gehen = "Walk"
		g.pose_eigen = 1.07
	else:
		g.pose = "Crouch_Idle"
		g.pose_gehen = "Crouch_Fwd"
		g.pose_eigen = 1.3
	g.pose_tempo = 1.0
