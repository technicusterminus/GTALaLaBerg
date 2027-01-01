extends Node
## Kamerafuehrung (Paket 2), Autoload nach der Kamera: Der Federarm springt bei einer Wand
## sofort heran und faehrt danach weich wieder aus. Baumkronen gelten als Hindernis, ihr Laub
## hat keine Kollision. Ist die Kamera der Figur zu nah, blendet die Figur aus.
## Zielen mit LT oder der rechten Maustaste: Schulterblick und engeres Bild, beides nur hier
## geschrieben. Im Sprint weitet sich das Bild etwas.

const AUSFAHREN := 3.0         ## 1/s, so schnell faehrt der Arm nach einem Hindernis wieder aus
const AUSFAHREN_MAX := 6.0     ## m/s, aber nie schneller
const SCHULTER := 0.55
const FOV := 70.0
const FOV_ZIEL := 50.0
const FOV_SPRINT := 75.0
const FOV_FAHRT := 12.0         ## so viel weiter wird das Bild bei hohem Tempo im Wagen
const ARM_FAHRT := 0.18         ## Anteil, um den der Arm bei hohem Tempo laenger wird
const KRONE_RAND := 0.35       ## Abstand zum Laub
const KRONE_INNEN := 1.3       ## Armlaenge, wenn der Kopf schon im Laub steckt
const RASTER := 64.0
const NEUE_JE_BILD := 300     ## so viele neue Netze werden je Bild angesehen

var zielt := false             ## Pad oder Maus: die Figur ist im Anschlag
var laenge := -1.0             ## sichtbare Armlaenge nach Glaettung und Kronen
var krone := INF               ## so weit reicht der Arm bis zum naechsten Laub
var _schulter := 0.0
var _fov := FOV
var _alt_ort := Vector3.INF
var _takt := 0
var _kronen_ort := Vector3.INF
var _letzte_figur: Node
var _figur_alpha := -1.0
var _kamera_alt: Object
var _raumfahrt := -1
# Kronen: alle MultiMesh-Instanzen mit Laubmaterial, je Instanz Mitte und Halbachsen.
var _pruefen: Array = []        ## neu eingehaengte Netze: [Knoten, pruefen ab (ms), Versuche]
var _lese := 0
var _raster := {}               ## Rasterzelle -> Laub-Eintraege
var _gross: Array = []
var _grenzen := {}              ## Netz -> Grenzen der Laubflaeche
var _fluss: Array = []          ## laufende Flussbett-Rechnungen: [Aufgabe, Wasserflaeche, Ergebnis]
const Flussbett := preload("res://scripts/flussbett.gd")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_priority = 1100    # nach Kamera (0) und Gamepad (1000)
	get_tree().node_added.connect(_neu)


func _welt() -> Node:
	var w := get_tree().current_scene
	return w if w != null and "kamera" in w and "spieler" in w and w.get("kamera") != null else null


func _process(delta: float) -> void:
	var w := _welt()
	if w == null:
		return
	var k = w.kamera
	if k != _kamera_alt:
		_kamera_alt = k
		laenge = -1.0
		_raster.clear()
		_gross.clear()
	if k.ziel == null:
		return
	var s = w.spieler
	var pad := get_node_or_null("/root/Gamepad")
	var zu_fuss: bool = pad == null or pad.lage == pad.Lage.FUSS
	_pruefe_neue()
	_flussbetten()
	_ziele(w, s, pad, zu_fuss, delta)
	_arm(k, delta)
	_bild(k, s, zu_fuss, delta)
	if not (k._kamera as Camera3D).current:
		_fernrohr = false
		_setze_alpha(s.get("_figur"), 0.0)
		return
	if _im_fernrohr(k, s, zu_fuss):
		# Durchs Fernrohr: das Auge sitzt am Kopf, die eigene Figur verschwindet ganz.
		# Sonst steht der Hinterkopf mitten im engen Bild.
		k._arm.position.x = 0.0
		(k._kamera as Camera3D).position = Vector3.ZERO
		_setze_alpha(s.get("_figur"), 1.0)
		return
	_figur_blenden(k, s, zu_fuss)


## Zielen: LT (Gamepad) oder die rechte Maustaste. Die Figur geht in den Anschlag.
func _ziele(w: Node, s: Node, pad: Node, zu_fuss: bool, delta: float) -> void:
	var maus := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var vom_pad: bool = pad != null and pad.get("_zielt") == true
	zielt = zu_fuss and Nahkampf.schlag < 0 and (vom_pad or (maus and s.kann_interagieren() and s.get("schwimmt") != true))
	if zielt:
		s._zielt_bis = maxf(s._zielt_bis, Time.get_ticks_msec() / 1000.0 + 0.15)
	var k = w.kamera
	var soll := 0.0
	if zielt:
		var kopf: Vector3 = k.global_position
		var q := PhysicsRayQueryParameters3D.create(kopf, kopf + k.rechts() * (SCHULTER + 0.35), 1, [s.get_rid()])
		var t := (s as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
		soll = SCHULTER if t.is_empty() else maxf(kopf.distance_to(t["position"]) - 0.35, 0.0)
	_schulter = lerpf(_schulter, soll, 1.0 - exp(-24.0 * delta))
	if _schulter < 0.002 and soll == 0.0:
		_schulter = 0.0
	k._arm.position.x = _schulter


## Der Wagen, dem die Kamera folgt (Auto mit tempo_ms), sonst null.
func _wagen(k: Node) -> Node:
	var z = k.ziel
	return z if z != null and z is VehicleBody3D and "tempo_ms" in z else null


## Der Abstand ist auf dem Weg zum Eingang bereits weich abgestuft.
## Die normale Federung würde beim Verlassen ein zweites Mal verzögern.
func raumabstand(k: Node, meter: float) -> void:
	k.abstand_setzen(meter)
	_raumfahrt = Engine.get_process_frames()


## Der Federarm misst das Hindernis; die Kamera steht nie dahinter, faehrt aber weich aus.
func _arm(k: Node, delta: float) -> void:
	var arm: SpringArm3D = k._arm
	var cam: Camera3D = k._kamera
	if is_zero_approx(arm.spring_length):
		laenge = 0.0
		_arm_basis = 0.0
		return
	# Wer die Armlaenge setzt (welt.gd beim Ein- und Aussteigen), bestimmt die Grundlaenge;
	# im Wagen waechst sie mit dem Tempo, die Kamera bleibt so bei Fahrt etwas zurueck.
	if absf(arm.spring_length - _arm_gesetzt) > 0.001:
		_arm_basis = arm.spring_length
	var wagen := _wagen(k)
	var faktor := 1.0
	if wagen != null:
		faktor += ARM_FAHRT * smoothstep(6.0, 40.0, float(wagen.tempo_ms))
	_arm_faktor = lerpf(_arm_faktor, faktor, 1.0 - exp(-1.5 * delta))
	arm.spring_length = _arm_basis * _arm_faktor
	_arm_gesetzt = arm.spring_length
	var hit := arm.get_hit_length()
	# Laub bewegt sich nicht: jedes dritte Bild genuegt, ausser die Kamera springt.
	_takt += 1
	if _takt % 3 == 0 or arm.global_position.distance_to(_kronen_ort) > 1.0:
		_kronen_ort = arm.global_position
		krone = _kronen_abstand(arm.global_position, arm.global_basis.z, arm.spring_length)
	var soll := minf(hit, krone)
	var ort: Vector3 = k.global_position
	if laenge < 0.0 or (_alt_ort != Vector3.INF and ort.distance_to(_alt_ort) > 10.0):
		laenge = soll
	elif soll < laenge:
		laenge = soll
	elif _raumfahrt == Engine.get_process_frames():
		# Das aktuelle Hindernis und die Höchstgeschwindigkeit gelten weiter.
		laenge = minf(soll,laenge + AUSFAHREN_MAX * delta)
	else:
		laenge = minf(lerpf(laenge, soll, 1.0 - exp(-AUSFAHREN * delta)), laenge + AUSFAHREN_MAX * delta)
	_alt_ort = ort
	cam.position = Vector3(0, 0, laenge)


## Bildwinkel: enger im Anschlag (ausser mit Fernrohr), weiter im Sprint.
func _bild(k: Node, s: Node, zu_fuss: bool, delta: float) -> void:
	var cam: Camera3D = k._kamera
	var fernrohr: bool = s.waffe.art == Waffe.Art.PRAEZISION
	if fernrohr and zielt:
		_aus_fernrohr = true
		return
	if _aus_fernrohr:
		# Aus dem Fernrohr heraus: vom engen Winkel zurueck, schnell wie beim Zielen.
		_aus_fernrohr = false
		_fov = cam.fov
	var lauf: float = Vector2(s.velocity.x, s.velocity.z).length()
	var sprint := clampf((lauf - 6.5) / 2.0, 0.0, 1.0) if zu_fuss and s.is_on_floor() else 0.0
	var soll := FOV_ZIEL if zielt else lerpf(FOV, FOV_SPRINT, sprint)
	# Im Wagen: je schneller, desto weiter das Bild (bis +12 Grad ab gut 140 km/h).
	var wagen := _wagen(k)
	if wagen != null and not zu_fuss:
		soll = FOV + FOV_FAHRT * smoothstep(8.0, 40.0, float(wagen.tempo_ms))
	# Ins Ziel und aus dem Ziel zurueck schnell, die Sprint- und Fahrtweite langsam.
	var rasch := zielt or _fov < FOV - 0.05
	_fov = lerpf(_fov, soll, 1.0 - exp(-(12.0 if rasch else 3.0) * delta))
	if absf(_fov - soll) < 0.05:
		_fov = soll
	# Nur schreiben, wenn wir den Winkel fuehren; Fernrohr und Filme setzen ihren eigenen.
	if absf(_fov - FOV) > 0.01 or absf(cam.fov - FOV) < 6.0:
		cam.fov = _fov


## Fernrohr im Anschlag: Waffe mit Zielfernrohr und enger Bildwinkel (kamera.gd zoomt).
func im_fernrohr() -> bool:
	return _fernrohr


var _fernrohr := false
var _arm_basis := 0.0
var _arm_gesetzt := -1.0
var _arm_faktor := 1.0
var _aus_fernrohr := false

func _im_fernrohr(k: Node, s: Node, zu_fuss: bool) -> bool:
	_fernrohr = zu_fuss and zielt and s.waffe.art == Waffe.Art.PRAEZISION and (k._kamera as Camera3D).fov < 45.0
	return _fernrohr


## Steht die Kamera im Kopf der Figur, sieht man sie von innen: dann ausblenden.
func _figur_blenden(k: Node, s: Node, zu_fuss: bool) -> void:
	var f = s.get("_figur")
	if f == null or not zu_fuss:
		_setze_alpha(f, 0.0)
		return
	var kopf: Vector3 = (s as Node3D).global_position + Vector3(0, float(s.get("augenhoehe")) if s.get("augenhoehe") != null else 1.5, 0)
	# Schon ein kleiner Zwischenwert zwingt Haut und Kleidung in den
	# Transparenzpass. An engen Stellen sähe man dann das Innere des Kopfes.
	# Unterschiedliche Schwellen vermeiden Flackern an einer Wand.
	var cam: Camera3D = k._kamera
	var grenze := maxf(0.58, cam.near + 0.25)
	if _figur_alpha == 1.0:
		grenze += 0.15
	_setze_alpha(f, 1.0 if cam.global_position.distance_squared_to(kopf) < grenze * grenze else 0.0)


func _setze_alpha(f: Node, a: float) -> void:
	if f == null or (f == _letzte_figur and a == _figur_alpha):
		return
	_letzte_figur = f
	_figur_alpha = a
	for mi in f.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).transparency = a


# --- Baumkronen --------------------------------------------------------------------------

## Laufende Berechnungen beim Beenden abwarten, sonst rechnen sie in abgebauten Skripten weiter.
func _exit_tree() -> void:
	for e: Array in _fluss:
		WorkerThreadPool.wait_for_task_completion(e[0])
	_fluss.clear()


## Fertig gerechnete Flussbetten einhaengen.
func _flussbetten() -> void:
	for i in range(_fluss.size() - 1, -1, -1):
		var e: Array = _fluss[i]
		if WorkerThreadPool.is_task_completed(e[0]):
			WorkerThreadPool.wait_for_task_completion(e[0])
			if is_instance_valid(e[1]):
				Flussbett.setze(e[1], e[2][0])
			_fluss.remove_at(i)


## Neue Knoten meldet der Baum selbst; geprueft wird spaeter, denn ein Sektor fuellt seine
## Baeume und Netze oft erst nach dem Einhaengen. Kein Durchsuchen der ganzen Welt.
func _neu(n: Node) -> void:
	if (n is MultiMeshInstance3D or n is MeshInstance3D) and n.name != &"Flussbett":
		_pruefen.append([n, Time.get_ticks_msec() + 500, 0])


func _pruefe_neue() -> void:
	var jetzt := Time.get_ticks_msec()
	var bis := Time.get_ticks_usec() + 700
	var n := 0
	while _lese < _pruefen.size() and n < NEUE_JE_BILD:
		# Bei Sektorwechseln kommen tausende Knoten auf einmal. Teure
		# Prüfungen auf mehrere Bilder verteilen, ohne Knoten zu verwerfen.
		if n > 0 and n % 16 == 0 and Time.get_ticks_usec() >= bis:
			break
		var e: Array = _pruefen[_lese]
		if e[1] > jetzt:
			break
		_lese += 1
		n += 1
		if not is_instance_valid(e[0]):
			continue
		var knoten: Node = e[0]
		if not knoten.is_inside_tree():
			continue
		if knoten is MultiMeshInstance3D:
			var mm := (knoten as MultiMeshInstance3D).multimesh
			if (mm == null or mm.instance_count == 0) and e[2] < 6:
				_pruefen.append([knoten, jetzt + 1500, e[2] + 1])   # noch leer: spaeter nochmal
			elif _ist_laub(knoten):
				var eintrag := [knoten, AABB(), [], -1]   # Netz, Weltgrenzen, Kronen, Anzahl
				_einordnen(eintrag)
		elif not knoten.has_meta("flussbett") and Flussbett.ist_wasser(knoten):
			knoten.set_meta("flussbett", true)
			var ergebnis := [null]
			var flaechen := Flussbett.daten(knoten)
			var aufgabe := WorkerThreadPool.add_task(func(): ergebnis[0] = Flussbett.rechne(flaechen), false, "Flussbett")
			_fluss.append([aufgabe, knoten, ergebnis])
	if _lese > 4096:
		_pruefen = _pruefen.slice(_lese)
		_lese = 0


func _ist_laub(mmi: MultiMeshInstance3D) -> bool:
	var mm := mmi.multimesh
	if mm == null or mm.mesh == null or mm.mesh.get_aabb().size.y < 3.0:
		return false
	for f in mm.mesh.get_surface_count():
		var m := mm.mesh.surface_get_material(f)
		if m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.resource_path.contains("laub"):
			return true
	return false


func _einordnen(e: Array) -> void:
	var mmi: MultiMeshInstance3D = e[0]
	var g: AABB = mmi.global_transform * mmi.get_aabb()
	e[1] = g
	if g.size.x > 512.0 or g.size.z > 512.0:
		_gross.append(e)
		return
	for x in range(floori(g.position.x / RASTER), floori(g.end.x / RASTER) + 1):
		for z in range(floori(g.position.z / RASTER), floori(g.end.z / RASTER) + 1):
			var zelle := Vector2i(x, z)
			if not _raster.has(zelle):
				_raster[zelle] = []
			_raster[zelle].append(e)


## Kronen als Ellipsoide im oberen Teil des Baums, je Instanz Mitte und Halbachsen.
func _kronen(e: Array) -> Array:
	var mmi: MultiMeshInstance3D = e[0]
	var mm := mmi.multimesh
	var anzahl := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
	if anzahl == e[3]:
		return e[2]
	var g := _laubgrenzen(mm.mesh)
	var mitte := g.get_center()
	var halb := g.size * 0.45
	var kronen := []
	for i in anzahl:
		var t := mmi.global_transform * mm.get_instance_transform(i)
		kronen.append([t * mitte, halb * t.basis.get_scale()])
	e[2] = kronen
	e[3] = anzahl
	e[1] = mmi.global_transform * mmi.get_aabb()
	return kronen


## Grenzen nur der Laubflaeche (ohne Stamm), einmal je Netz.
func _laubgrenzen(netz: Mesh) -> AABB:
	if _grenzen.has(netz):
		return _grenzen[netz]
	# Ohne Stammfläche deckt die vorhandene Hülle exakt das ganze Laub ab.
	if netz is ArrayMesh and netz.get_surface_count() == 1 and netz.custom_aabb == AABB():
		_grenzen[netz] = netz.get_aabb()
		return _grenzen[netz]
	var g := AABB()
	var erst := true
	for f in netz.get_surface_count():
		var m := netz.surface_get_material(f)
		if not (m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.resource_path.contains("laub")):
			continue
		for v: Vector3 in netz.surface_get_arrays(f)[Mesh.ARRAY_VERTEX]:
			if erst:
				g = AABB(v, Vector3.ZERO)
				erst = false
			else:
				g = g.expand(v)
	if erst:
		g = netz.get_aabb()
	_grenzen[netz] = g
	return g


## Wie weit der Arm von p in Richtung r reicht, bevor er in eine Krone faehrt.
func _kronen_abstand(p: Vector3, r: Vector3, weit: float) -> float:
	var best := INF
	var such := AABB(p, Vector3.ZERO).expand(p + r * weit).grow(6.0)
	var kandidaten := {}
	for x in range(floori(such.position.x / RASTER), floori(such.end.x / RASTER) + 1):
		for z in range(floori(such.position.z / RASTER), floori(such.end.z / RASTER) + 1):
			var zelle := Vector2i(x, z)
			if not _raster.has(zelle):
				continue
			var liste: Array = _raster[zelle]
			for k in range(liste.size() - 1, -1, -1):
				if not is_instance_valid(liste[k][0]):
					liste.remove_at(k)   # Sektor entladen
				else:
					kandidaten[liste[k][0]] = liste[k]
	_gross = _gross.filter(func(e): return is_instance_valid(e[0]))
	for e in _gross:
		kandidaten[e[0]] = e
	for e in kandidaten.values():
		if not is_instance_valid(e[0]) or not (e[1] as AABB).intersects(such):
			continue
		for kr in _kronen(e):
			var m: Vector3 = kr[0]
			var h: Vector3 = kr[1]
			if absf(m.x - p.x) > weit + h.x or absf(m.z - p.z) > weit + h.z or absf(m.y - p.y) > weit + h.y:
				continue
			# Im Einheitsraum der Krone: Strahl gegen Kugel.
			var o := (p - m) / h
			var d := r / h
			var a := d.dot(d)
			var b := o.dot(d)
			var c := o.dot(o) - 1.0
			if c < 0.0:
				# Der Kopf steckt im tief haengenden Laub: nah an die Schulter, dann liegen
				# die Blaetter vor der Kamera innerhalb der Nahebene und verschwinden.
				best = minf(best, KRONE_INNEN + KRONE_RAND)
				continue
			var disk := b * b - a * c
			if disk < 0.0:
				continue
			var t := (-b - sqrt(disk)) / a
			if t > 0.0 and t < weit:
				best = minf(best, t)
	return maxf(best - KRONE_RAND, 0.6) if best < INF else INF
