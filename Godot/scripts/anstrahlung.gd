class_name Anstrahlung
extends Node3D
## Nachts angestrahlte Wahrzeichen: Tuerme, Tore und Kirchen stehen wie in echten Altstaedten
## im warmen Licht von Bodenstrahlern, statt im Dunkel zu verschwinden. Ein fester Vorrat an
## Strahlern ohne Schatten wird alle zwei Sekunden den naechsten Wahrzeichen zugeteilt.

const VORRAT := 12           ## Strahler insgesamt
const WEIT := 700.0          ## so weit um die Kamera werden Wahrzeichen angestrahlt (m)
const FARBE := Color("ffd7a0")   ## Natriumdampf-warm, wie in Landsberg ueblich

## Mitte (x, z), Hoehe, halbe Breite am Fuss, Strahler, Blick (Vector2.ZERO: rundum).
const BAUTEN := [
	[Vector2(49.74, -18.59), 43.0, 4.5, 3, Vector2.ZERO],          # Schmalzturm
	[Vector2(376.35, 111.04), 34.0, 5.0, 3, Vector2.ZERO],         # Bayertor
	[Vector2(-439.6, -62.5), 30.0, 4.0, 3, Vector2.ZERO],          # Mutterturm am Lech
	[Vector2(12.0, -160.0), 55.0, 7.0, 3, Vector2.ZERO],           # Stadtpfarrkirche Mariae Himmelfahrt
	[Vector2(-49.8, -30.6), 19.0, 9.0, 2, Vector2(61.8, 6.6)],     # Historisches Rathaus, zum Platz
	[Vector2(241.0, 9.0), 32.0, 7.0, 2, Vector2.ZERO],             # Heilig-Kreuz-Kirche
	[Vector2(-40.0, -285.0), 16.0, 6.0, 2, Vector2.ZERO],          # Johanniskirche
	[Vector2(-171.0, -234.0), 20.0, 4.0, 2, Vector2.ZERO],         # Faerbertor
	[Vector2(-58.0, 123.0), 28.0, 7.0, 2, Vector2.ZERO],           # Klosterkirche
]

var bauten: Array = BAUTEN.duplicate()   ## der Rauchtest setzt einen eigenen Bau dazu
var _strahler: Array[SpotLight3D] = []
var _uhr := 0.0
var _gemeldet := -1
var _zuletzt := Vector3(INF, INF, INF)   ## Kamera bei der letzten Zuteilung


func _ready() -> void:
	for i in VORRAT:
		var s := SpotLight3D.new()
		s.light_color = FARBE
		s.shadow_enabled = false
		s.light_specular = 0.2
		s.spot_attenuation = 0.35   # wenig Abfall: auch Giebel und Turmspitze bekommen Licht
		s.spot_angle_attenuation = 1.6
		s.visible = false
		add_child(s)
		_strahler.append(s)


## Wie viele Strahler gerade leuchten (fuer den Rauchtest).
func leuchtend() -> int:
	return _strahler.filter(func(s: SpotLight3D) -> bool: return s.visible).size()


func _process(delta: float) -> void:
	var nacht := Wetter.nachtwert
	_uhr -= delta
	# Nach einem Sprung der Kamera (Neustart, Zwischensequenz, Fotoblick) sofort neu zuteilen
	# und ohne Einblenden: sonst stehen die Tuerme die ersten Sekunden dunkel.
	var kam_jetzt := get_viewport().get_camera_3d()
	var sprung := kam_jetzt != null and kam_jetzt.global_position.distance_to(_zuletzt) > 50.0
	if sprung:
		_uhr = 0.0
	if _uhr > 0.0:
		for s in _strahler:
			if s.visible:
				s.light_energy = move_toward(s.light_energy, float(s.get_meta("kraft", 0.0)) * nacht, delta * 4.0)
		return
	_uhr = 2.0
	var kam := kam_jetzt
	if kam != null:
		_zuletzt = kam.global_position
	if nacht < 0.02 or kam == null:
		for s in _strahler:
			s.visible = false
		return
	verteile(Vector2(kam.global_position.x, kam.global_position.z))
	if sprung:
		for s in _strahler:
			if s.visible:
				s.light_energy = float(s.get_meta("kraft", 0.0)) * nacht


## Teilt die Strahler den Wahrzeichen um hier (x, z) zu, die naechsten zuerst.
func verteile(hier: Vector2) -> void:
	var nah := []
	for b: Array in bauten:
		var d := hier.distance_to(b[0])
		if d < WEIT:
			nah.append([d, b])
	nah.sort_custom(func(a, c): return a[0] < c[0])
	var raum := get_world_3d().direct_space_state
	var frei := 0
	for paar in nah:
		var b: Array = paar[1]
		for ort: Array in _standorte(b, raum):
			if frei >= _strahler.size():
				break
			var s := _strahler[frei]
			frei += 1
			s.global_position = ort[0]
			s.look_at(ort[1], Vector3.UP)
			var hoehe: float = b[1]
			s.spot_range = hoehe * 1.35 + 8.0
			s.spot_angle = clampf(rad_to_deg(atan2(float(b[2]) * 1.4, hoehe * 0.6)) + 8.0, 14.0, 40.0)
			# Hohe Tuerme brauchen mehr Licht, damit die Spitze nicht absaeuft.
			s.set_meta("kraft", 2.4 + hoehe * 0.1)
			if not s.visible:
				s.light_energy = 0.0
				s.visible = true
	for i in range(frei, _strahler.size()):
		_strahler[i].visible = false
	if frei != _gemeldet:
		_gemeldet = frei
		print("LALABERG_ANSTRAHLUNG strahler=%d bauten=%d erster=%s" % [frei, nah.size(),
				_strahler[0].global_position if frei > 0 else Vector3.ZERO])


## Fuer jeden Strahler: Standort am Boden und Zielpunkt am Bau. Ohne geladenen Boden
## (Sektor noch nicht da) keine Strahler.
func _standorte(b: Array, raum: PhysicsDirectSpaceState3D) -> Array:
	var mitte: Vector2 = b[0]
	var hoehe: float = b[1]
	var breite: float = b[2]
	var anzahl: int = b[3]
	var blick: Vector2 = b[4]
	var aus := []
	var abstand := breite + 9.0
	# Kandidaten rundum (oder vor der Fassade); der Strahl von oben trifft auch Nachbardaecher,
	# also nur Stellen auf der Hoehe der tiefsten, das ist die Strasse.
	var kandidaten := []
	var tiefste := INF
	var vorn := blick.normalized()
	for i in 8:
		var richtung := Vector2.from_angle(TAU * i / 8.0 + 0.4) if blick == Vector2.ZERO \
				else (vorn + vorn.orthogonal() * (i / 7.0 - 0.5) * 1.8).normalized()
		var p := mitte + richtung * abstand
		var boden := _boden(raum, p)
		if not is_nan(boden):
			kandidaten.append([p, boden])
			tiefste = minf(tiefste, boden)
	var gut := kandidaten.filter(func(k: Array) -> bool: return k[1] < tiefste + 2.5)
	if gut.is_empty():
		return aus
	for j in anzahl:
		var k: Array = gut[int(float(j) * gut.size() / anzahl)]
		var p: Vector2 = k[0]
		aus.append([Vector3(p.x, float(k[1]) + 0.4, p.y), Vector3(mitte.x, tiefste + hoehe * 0.65, mitte.y)])
	return aus


func _boden(raum: PhysicsDirectSpaceState3D, p: Vector2) -> float:
	var frage := PhysicsRayQueryParameters3D.create(Vector3(p.x, 400, p.y), Vector3(p.x, -200, p.y))
	frage.collision_mask = 1
	var treffer := raum.intersect_ray(frage)
	return NAN if treffer.is_empty() else (treffer["position"] as Vector3).y
