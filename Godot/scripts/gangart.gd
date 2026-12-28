extends RefCounted
## Gewicht beim Laufen (Paket 2): Anfahren, Bremsen, Kehrtwende, Drehen, Schrittclips im
## Tempo des Bodens, Sprungpose und Bodenhaftung auf Treppen und am Hang.
## spieler.gd ruft es an drei Stellen auf: richte_ein, beschleunige, drehe, animiere.

const ANFAHREN := 14.0          ## m/s² bis zum Gehtempo
const AUFSPRINTEN := 9.0        ## m/s² darueber bis zum Sprint
const BREMSEN := 22.0           ## m/s² beim Loslassen und in der Kehre
const LUFT := 3.0               ## m/s² Lenken in der Luft
const KURVE_GEHEN := 720.0      ## Grad/s, die Laufrichtung dreht im Gehen fast frei
const KURVE_SPRINT := 300.0     ## im Sprint weite Boegen
const KEHRE := 135.0            ## ab diesem Winkel wird erst gebremst, dann umgekehrt
const KOERPER_DREHUNG := 720.0  ## Grad/s, hoechstens so schnell dreht sich der Koerper
## Eigentempo der Clips (Fuss am Boden gleitet so schnell nach hinten), gemessen mit
## pruefung/schrittmass.gd an der erwachsenen Figur.
const EIGEN_GEHEN := 1.07
const EIGEN_JOGGEN := 5.3
const EIGEN_SPRINT := 6.3

var _richtung := Vector3.FORWARD
var _luft := 0.0
var _lande_bis := 0.0
var _gang := "Idle"

## Eingriffe von aussen (nahkampf.gd, deckung.gd), ohne spieler.gd zu aendern:
var pose := ""                  ## dieser Clip statt der Gangart, solange gesetzt (am Boden)
var pose_tempo := 1.0
var pose_gehen := ""            ## Clip, wenn man sich in der Pose bewegt (z. B. Crouch_Fwd)
var pose_eigen := 1.0           ## Eigentempo von pose_gehen in m/s
var bremse := 1.0               ## Anteil des Wunschtempos (Schlag: 0,2; Deckung: 0,4)
var wand := Vector3.ZERO        ## Deckung: Wandnormale, man gleitet nur an der Wand entlang
var zug := Vector3.INF          ## Sollgeschwindigkeit von aussen statt der Eingabe (in Deckung laufen)
var kante := Vector3.ZERO       ## in Deckung: dorthin endet die Wand, nicht weiter
var druck := Vector3.ZERO       ## in Deckung: haelt den Abstand zur Wand
var blick := Vector3.ZERO       ## feste Blickrichtung des Koerpers (Schlag aufs Ziel)


func richte_ein(s: CharacterBody3D) -> void:
	# Treppab und bergab nicht abheben: der Boden haelt bis 45 cm unter den Fuessen.
	s.floor_snap_length = 0.45
	s.floor_max_angle = deg_to_rad(50.0)
	s.floor_constant_speed = true


## Neue waagerechte Geschwindigkeit. soll ist Richtung mal Wunschtempo.
func beschleunige(v: Vector3, soll: Vector3, delta: float, am_boden: bool, gehen: float) -> Vector3:
	var h := Vector3(v.x, 0, v.z)
	if not am_boden:
		h = h.move_toward(Vector3(soll.x, 0, soll.z), LUFT * delta)
		return Vector3(h.x, v.y, h.z)
	if zug != Vector3.INF:
		soll = Vector3(zug.x, 0, zug.z)
	else:
		soll *= bremse
	if wand != Vector3.ZERO:
		# An der Wand: nur seitlich, ein leichter Zug haelt den Ruecken an der Wand.
		soll -= wand * soll.dot(wand)
		if kante != Vector3.ZERO:
			soll -= kante * maxf(soll.dot(kante), 0.0)   # an der Ecke der Deckung endet der Weg
		soll += druck
	var tempo := h.length()
	if tempo > 0.05:
		_richtung = h / tempo
	var ziel_tempo := Vector2(soll.x, soll.z).length()
	if ziel_tempo < 0.05:
		tempo = move_toward(tempo, 0.0, BREMSEN * delta)
	else:
		var ziel_richtung := Vector3(soll.x, 0, soll.z) / ziel_tempo
		if tempo < 0.4:
			_richtung = ziel_richtung
		var winkel := _richtung.signed_angle_to(ziel_richtung, Vector3.UP)
		if absf(winkel) > deg_to_rad(KEHRE):
			# Kehrtwende: erst abbremsen, dann in die neue Richtung anlaufen.
			tempo = move_toward(tempo, 0.0, BREMSEN * delta)
			if tempo < 0.4:
				_richtung = ziel_richtung
		else:
			var schnell := clampf((tempo - gehen) / maxf(gehen, 0.1), 0.0, 1.0)
			var kurve := deg_to_rad(lerpf(KURVE_GEHEN, KURVE_SPRINT, schnell)) * delta
			_richtung = _richtung.rotated(Vector3.UP, clampf(winkel, -kurve, kurve))
			# Scharfes Abbiegen kostet Tempo.
			var soll_tempo := ziel_tempo * (1.0 - 0.3 * clampf(absf(winkel) / deg_to_rad(KEHRE), 0.0, 1.0) * schnell)
			var rate := BREMSEN if tempo > soll_tempo else (ANFAHREN if tempo < gehen else AUFSPRINTEN)
			tempo = move_toward(tempo, soll_tempo, rate * delta)
	h = _richtung * tempo
	return Vector3(h.x, v.y, h.z)


## Der Koerper dreht in die Laufrichtung, nie schneller als KOERPER_DREHUNG.
func drehe(koerper: Node3D, v: Vector3, eingabe: Vector3, delta: float) -> void:
	var h := Vector3(v.x, 0, v.z)
	var sicht := h if h.length() > 0.6 else eingabe
	if blick != Vector3.ZERO:
		sicht = blick
	if sicht.length_squared() < 0.01:
		return
	var ziel := atan2(-sicht.x, -sicht.z)
	var rest := angle_difference(koerper.rotation.y, ziel)
	var weich := rest * minf(14.0 * delta, 1.0)
	var grenze := deg_to_rad(KOERPER_DREHUNG) * delta
	koerper.rotation.y += clampf(weich if absf(weich) > 0.002 else rest, -grenze, grenze)


## Eigentempo eines Clips (m/s bei Abspieltempo 1) fuer eine Figur der Groesse mass.
static func eigentempo(clip: String, mass: float) -> float:
	match clip:
		"Walk": return EIGEN_GEHEN * mass
		"Run": return EIGEN_JOGGEN * mass
		"Sprint": return EIGEN_SPRINT * mass
	return 0.0


## Clip und Abspieltempo passend zum Tempo ueber Grund; Sprungpose in der Luft.
func animiere(f: Figur, am_boden: bool, v: Vector3, vor: Vector3, zielt: bool, groesse: float, delta: float, geduckt := false) -> void:
	if f == null:
		return
	var jetzt := Time.get_ticks_msec() / 1000.0
	if not am_boden:
		_luft += delta
		if v.y > 0.5 and _luft < 0.45:
			f.spiele("Jump_Start", 2.4)
		elif _luft > 0.2 or v.y < -2.5:
			f.spiele("Jump", 1.0)
		return
	if _luft > 0.0:
		# Nach einem richtigen Fall kurz in die Knie, aus dem Lauf heraus gleich weiter.
		var hart := _luft > 0.55
		_luft = 0.0
		if hart:
			_lande_bis = jetzt + 0.3
			f.spiele("Jump_Land", 2.6)
			f._anim.seek(0.35, true)
	var lauf := Vector2(v.x, v.z).length()
	if geduckt:
		# Beim Zielen bleibt die Hüfte tief. Nur der Oberkörper wechselt
		# in den Anschlag, die Beine folgen der Bewegungsrichtung.
		f.ziele_im_gehen(zielt)
		if lauf > 0.18:
			var vorzeichen := -1.0 if zielt and v.dot(vor) < -0.35 * lauf else 1.0
			f.spiele("Crouch_Fwd", clampf(lauf / (1.3 * groesse), 0.25, 1.9) * vorzeichen)
		else:
			f.spiele("Crouch_Idle")
		_gang = "Idle"
		return
	if pose != "" and not zielt:
		f.ziele_im_gehen(false)
		if pose_gehen != "" and lauf > 0.4:
			f.spiele(pose_gehen, lauf / maxf(pose_eigen * maxf(groesse, 0.4), 0.1))
		else:
			f.spiele(pose, pose_tempo)
		_gang = "Idle"
		return
	f.ziele_im_gehen(zielt and lauf >= 0.4)
	if jetzt < _lande_bis and lauf < 3.0:
		return
	# Rueckwaerts gehen im Anschlag: der Clip laeuft rueckwaerts.
	var rueck := zielt and Vector3(v.x, 0, v.z).dot(vor) < -0.35 * lauf
	var richtung := -1.0 if rueck else 1.0
	var mass := maxf(groesse, 0.4)
	# Grenzen mit Abstand, damit der Clip an der Schwelle nicht flackert.
	match _gang:
		"Idle", "Zielen":
			if lauf >= 0.5:
				_gang = "Walk" if lauf < 2.6 else ("Run" if lauf < 7.0 else "Sprint")
		"Walk":
			if lauf < 0.3:
				_gang = "Idle"
			elif lauf > 2.6:
				_gang = "Run"
		"Run":
			if lauf < 0.3:
				_gang = "Idle"
			elif lauf < 2.2:
				_gang = "Walk"
			elif lauf > 7.0:
				_gang = "Sprint"
		"Sprint":
			if lauf < 0.3:
				_gang = "Idle"
			elif lauf < 6.3:
				_gang = "Run"
	match _gang:
		"Idle":
			f.spiele("Zielen" if zielt else "Idle")
		"Walk":
			f.spiele("Walk", clampf(lauf / (EIGEN_GEHEN * mass), 0.5, 2.2) * richtung)
		"Run":
			f.spiele("Run", clampf(lauf / (EIGEN_JOGGEN * mass), 0.45, 1.35) * richtung)
		"Sprint":
			f.spiele("Sprint", clampf(lauf / (EIGEN_SPRINT * mass), 0.8, 1.5) * richtung)
