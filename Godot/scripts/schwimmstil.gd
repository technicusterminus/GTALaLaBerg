extends SkeletonModifier3D
## Schwimmbewegung als Skelettaufsatz: Kraul (schnell, mit "rennen") und Brust (ruhig), dazu
## Wassertreten im Stand. Dieselbe Schnittstelle wie schwimmzug.gd (active, phase, bewegt), dazu
## "kraul". Der Wechsel zwischen den Stilen blendet weich ueber, wie Gehen und Rennen.
##
## Richtungen sind in Koerperkoordinaten der liegenden Figur gemeint (Kopf voraus):
## y = vom Ruecken weg zur Wasseroberflaeche, -y = zum Grund, z = Richtung Fuesse, -z = voraus.
## Das Skelett steht aufrecht im Modell; die Figur wird vom Spieler um x gekippt. Deshalb
## werden die Zielrichtungen hier im aufrechten Skelett gerechnet: "voraus" ist dort oben (+y),
## "zum Grund" ist vorn (+z der Figur) und "Fuesse" ist unten (-y).

const KRAUL_TAKT := 0.95       ## Armzuege je Sekunde und Arm beim Kraulen
const BRUST_TAKT := 0.72       ## Zyklen je Sekunde beim Brustschwimmen
const TRETEN_TAKT := 0.55

var phase := 0.0               ## aus schwimmzug.gd uebernommen, wird nicht gebraucht
var bewegt := false
var kraul := false
## 0 = Brust, 1 = Kraul; folgt "kraul" weich.
var mischung := 0.0
## Wie stark die Figur im Wasser liegt (fuer den Spieler): Kraul flach, Brust schraeg.
var neigung := 0.0

var _kraul_phase := 0.0
var _brust_phase := 0.0
var _treten_phase := 0.0
var _bewegt_anteil := 0.0
var _zuletzt := -1


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var jetzt := Time.get_ticks_usec()
	var dt := 0.0 if _zuletzt < 0 else clampf((jetzt - _zuletzt) / 1000000.0, 0.0, 0.1)
	_zuletzt = jetzt
	mischung = move_toward(mischung, 1.0 if kraul else 0.0, dt * 2.5)
	_bewegt_anteil = move_toward(_bewegt_anteil, 1.0 if bewegt else 0.0, dt * 3.0)
	_kraul_phase = fposmod(_kraul_phase + dt * TAU * KRAUL_TAKT, TAU)
	_brust_phase = fposmod(_brust_phase + dt * BRUST_TAKT, 1.0)
	_treten_phase = fposmod(_treten_phase + dt * TAU * TRETEN_TAKT, TAU)
	neigung = lerpf(-0.21, lerpf(-1.36, -1.47, mischung), _bewegt_anteil)

	var ziele := {}
	var treten := _treten()
	var schwimmen := _kraul() if mischung >= 1.0 else (_brust() if mischung <= 0.0 else _mische(_brust(), _kraul(), mischung))
	for k: String in treten:
		ziele[k] = (treten[k] as Vector3).lerp(schwimmen[k], _bewegt_anteil) if schwimmen.has(k) else treten[k]
	for k: String in schwimmen:
		if not ziele.has(k):
			ziele[k] = schwimmen[k]
	# Eltern vor Kindern drehen, sonst wirkt die Drehung des Oberarms nicht auf den Unterarm.
	for k: String in ["spine_03", "neck_01", "upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r",
			"hand_r", "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]:
		if ziele.has(k):
			_richte(sk, k, ziele[k])


static func _mische(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var m := {}
	for k: String in a:
		m[k] = (a[k] as Vector3).slerp(b[k], t) if b.has(k) else a[k]
	return m


## Kraul: die Arme wechseln sich ab. Unter Wasser zieht der Arm gestreckt bis zur Huefte,
## ueber Wasser kommt er mit hohem Ellbogen nach vorn. Die Beine schlagen sechsmal je Zyklus.
## Jeder dritte Zug ein Atemzug zur Seite.
func _kraul() -> Dictionary:
	var z := {}
	for s: int in [-1, 1]:
		var n := "_l" if s < 0 else "_r"
		var w := fposmod(_kraul_phase + (PI if s < 0 else 0.0), TAU)
		var oben: Vector3        # Oberarm
		var unten: Vector3       # Unterarm
		if w < PI:
			# Zug: von voraus (oben) unter dem Koerper (vorn) bis zur Huefte (unten).
			var t := w / PI
			var a := lerpf(0.0, PI, t)
			oben = Vector3(s * 0.12, cos(a), sin(a) * 0.95)
			# Ellbogen leicht gebeugt in der Mitte des Zuges.
			unten = Vector3(s * 0.05, cos(a + 0.35 * sin(a)), sin(a + 0.35 * sin(a)) * 1.05)
		else:
			# Rueckholen ueber Wasser: Ellbogen hoch (nach hinten = -z der stehenden Figur),
			# Hand haengt locker.
			var t := (w - PI) / PI
			var a := lerpf(PI, TAU, t)
			oben = Vector3(s * (0.55 + 0.35 * sin(t * PI)), cos(a), -sin(t * PI) * 0.55)
			unten = Vector3(s * 0.25, cos(a) * 0.6 - 0.25 * sin(t * PI), -sin(t * PI) * 0.15 + 0.2)
		z["upperarm" + n] = oben
		z["lowerarm" + n] = unten
		z["hand" + n] = unten + Vector3(0, 0, 0.12)
		var schlag := sin(_kraul_phase * 3.0 + (0.0 if s < 0 else PI))
		z["thigh" + n] = Vector3(s * 0.06, -1.0, schlag * 0.16)
		z["calf" + n] = Vector3(s * 0.04, -1.0, sin(_kraul_phase * 3.0 + (0.0 if s < 0 else PI) - 0.7) * 0.22 - 0.06)
		z["foot" + n] = Vector3(0, -1.0, -0.12)        # Fuesse gestreckt, Zehen nach hinten
	# Atmen: alle drei Armzuege den Kopf zur Seite drehen.
	var atem := clampf(sin(_kraul_phase / 3.0 * 2.0) * 2.0 - 1.2, 0.0, 1.0)
	z["neck_01"] = Vector3(atem * 0.6, 1.0, -0.15)
	z["spine_03"] = Vector3(sin(_kraul_phase) * 0.18, 1.0, 0.0)     # Rollen um die Laengsachse
	return z


## Brust: Arme ziehen gleichzeitig herzfoermig nach aussen und zur Brust, dann schiessen sie
## nach vorn; die Beine holen an (Fersen zum Gesaess) und schlagen grätschend zusammen.
## Danach gleitet die Figur gestreckt. Beim Zug hebt sich der Kopf zum Atmen.
func _brust() -> Dictionary:
	var z := {}
	var p := _brust_phase
	# Abschnitte: 0-0.35 Armzug, 0.35-0.55 Arme vor + Beine anziehen, 0.55-0.75 Beinschlag, Rest Gleiten
	var zug := smoothstep(0.0, 0.35, p) * (1.0 - smoothstep(0.35, 0.5, p))
	var vor := smoothstep(0.35, 0.55, p)
	var anziehen := smoothstep(0.3, 0.55, p) * (1.0 - smoothstep(0.55, 0.72, p))
	for s: int in [-1, 1]:
		var n := "_l" if s < 0 else "_r"
		# Arme: gestreckt voraus, beim Zug nach aussen-unten, Ellbogen beugen, Haende zur Brust.
		var aus := sin(clampf(p / 0.35, 0.0, 1.0) * PI) * (1.0 - vor)
		# Gestreckt liegen die Arme knapp unter der Oberflaeche (etwas zum Grund, +z).
		z["upperarm" + n] = Vector3(s * (0.15 + 0.85 * aus), 1.0 - 0.75 * zug, 0.22 + 0.35 * zug)
		z["lowerarm" + n] = Vector3(s * (0.1 + 0.3 * aus) - s * 0.6 * zug * (1.0 - aus), 1.0 - 1.1 * zug, 0.25 + 0.55 * zug)
		z["hand" + n] = Vector3(s * 0.05, 1.0 - 1.2 * zug, 0.35)
		# Beine: anziehen (Knie nach unten-vorn, Unterschenkel nach oben), Fuesse nach aussen,
		# dann gestreckt zusammenschlagen.
		var schlag := smoothstep(0.55, 0.68, p) * (1.0 - smoothstep(0.68, 0.8, p))
		z["thigh" + n] = Vector3(s * (0.12 + 0.25 * anziehen + 0.3 * schlag), -1.0 + 0.45 * anziehen, 0.65 * anziehen)
		z["calf" + n] = Vector3(s * (0.1 + 0.55 * anziehen + 0.25 * schlag), -1.0 + 1.6 * anziehen, -0.35 * anziehen)
		z["foot" + n] = Vector3(s * 0.45 * anziehen, -1.0 + 0.4 * anziehen, -0.12 - 0.5 * anziehen)
	# Kopf zum Atmen heben, beim Gleiten zwischen die Arme senken.
	var atem := smoothstep(0.08, 0.3, p) * (1.0 - smoothstep(0.42, 0.6, p))
	z["neck_01"] = Vector3(0, 1.0, -0.1 - 0.6 * atem)
	z["spine_03"] = Vector3(0, 1.0, -0.2 * atem)
	return z


## Wassertreten im Stand: Arme kreisen flach vor dem Koerper, Beine radeln langsam.
func _treten() -> Dictionary:
	var z := {}
	for s: int in [-1, 1]:
		var n := "_l" if s < 0 else "_r"
		var w := _treten_phase + (PI if s < 0 else 0.0)
		z["upperarm" + n] = Vector3(s * 0.85, -0.45, 0.35 + 0.12 * sin(w))
		z["lowerarm" + n] = Vector3(s * (0.45 + 0.2 * cos(w)), -0.05, 0.85)
		z["hand" + n] = Vector3(s * 0.4, -0.1, 0.9)
		z["thigh" + n] = Vector3(s * 0.12, -1.0, 0.3 + 0.25 * sin(w))
		z["calf" + n] = Vector3(s * 0.05, -1.0, -0.15 + 0.3 * sin(w - 1.0))
		z["foot" + n] = Vector3(0, -0.6, 0.6)
	z["neck_01"] = Vector3(0, 1.0, 0.0)
	z["spine_03"] = Vector3(0, 1.0, 0.0)
	return z


## Dreht den Knochen so, dass seine Laengsachse (zum ersten Kind) in die Zielrichtung zeigt.
## Ziel in Koordinaten des Skeletts; nur die Richtung zaehlt.
func _richte(sk: Skeleton3D, name: String, ziel: Vector3) -> void:
	var i := sk.find_bone(name)
	if i < 0 or ziel.is_zero_approx():
		return
	var kinder := sk.get_bone_children(i)
	if kinder.is_empty():
		return
	var pose := sk.get_bone_global_pose(i)
	var achse := (sk.get_bone_global_pose(kinder[0]).origin - pose.origin).normalized()
	if achse.is_zero_approx():
		return
	var dreh := Quaternion(achse, ziel.normalized())
	pose.basis = Basis(dreh) * pose.basis
	sk.set_bone_global_pose(i, pose)
