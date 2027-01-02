extends Node
## Nahkampf (Paket 3): C (am Pad B, wenn jemand in Reichweite ist) schlaegt zu. Bis zu drei
## Schlaege in Folge: Gerade, Haken, dann ein harter Schlag, der umwirft. Die Figur sucht
## sich das naechste Gegenueber vor sich, dreht sich hin und macht einen halben Schritt
## heran. Getroffen wird im Moment des Schlags, nicht beim Druecken der Taste.

const REICHWEITE := 2.4        ## so weit sucht der Schlag ein Ziel
const TREFFWEITE := 1.35       ## so nah muss es im Moment des Schlags sein
const KEGEL := 75.0            ## Grad zur Seite, in denen ein Ziel noch zaehlt
const SCHLAEGE := [            # Clip, Tempo, Treffzeitpunkt (Anteil), Schaden, wirft um
	["Punch_Jab", 1.5, 0.38, 9.0, false],
	["Punch_Cross", 1.35, 0.42, 13.0, false],
	["Punch_Cross", 1.1, 0.45, 22.0, true],
]
const FOLGE_FENSTER := 0.55    ## so lange nach einem Schlag geht der naechste in die Folge
# Kurze Bewegungen der rechten Hand. Der Treffer bleibt an die Animation gebunden.
const MESSER := [
	["Punch_Cross", 1.55, 0.42, 27.0, false],
	["Punch_Cross", 1.32, 0.43, 32.0, false],
	["Punch_Cross", 1.2, 0.46, 39.0, true],
]
var _messer := false

var schlag := -1               ## laufender Schlag (Index in SCHLAEGE), -1: keiner
var treffer := 0               ## Treffer seit dem Start (fuer Pruefung und Anzeige)
var ziel: Node3D
var _beginn := 0.0
var _dauer := 0.0
var _getroffen := false
var _vorgemerkt := false
var _ende := -10.0
var _ton: AudioStreamWAV


func _ready() -> void:
	process_physics_priority = -10   # vor dem Spieler: Pose und Bremse gelten im selben Bild
	if not InputMap.has_action("nahkampf"):
		InputMap.add_action("nahkampf")
		var t := InputEventKey.new()
		t.physical_keycode = KEY_C
		InputMap.action_add_event("nahkampf", t)
	_ton = _baue_ton()


func _jetzt() -> float:
	return Time.get_ticks_msec() / 1000.0


func _spieler() -> Node:
	var w := get_tree().current_scene
	if w == null or not "spieler" in w:
		return null
	return w.get("spieler")


func _darf(s: Node) -> bool:
	if s == null or get_tree().paused or not s.kann_interagieren():
		return false
	var pad := get_node_or_null("/root/Gamepad")
	if pad != null and pad.lage != pad.Lage.FUSS:
		return false
	var rad := get_node_or_null("/root/Waffenrad")
	var deckung := get_node_or_null("/root/Deckung")
	return (rad == null or not rad.offen) and (deckung == null or not deckung.aktiv())


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("nahkampf") and not e.is_echo():
		schlage()


## Ist jemand in Schlagweite vor dem Spieler? (Pad: B schlaegt dann statt nachzuladen.)
func ziel_in_reichweite() -> bool:
	var s := _spieler()
	return s != null and _darf(s) and _suche(s) != null


func schlage() -> void:
	var s := _spieler()
	if not _darf(s):
		return
	if not s.ducke(false):
		return
	if schlag >= 0:
		_vorgemerkt = true   # im Fenster gedrueckt: der naechste Schlag folgt
		return
	var naechster := 0
	if _jetzt() - _ende < FOLGE_FENSTER and _letzter < SCHLAEGE.size() - 1:
		naechster = _letzter + 1
	_beginne(s, naechster)


var _letzter := -1


func _beginne(s: Node, i: int) -> void:
	var f = s.get("_figur")
	schlag = i
	_messer = s.waffe.art == Waffe.Art.MESSER and not s._weggesteckt
	s.waffe.visible = _messer
	_letzter = i
	_getroffen = false
	_vorgemerkt = false
	_beginn = _jetzt()
	ziel = _suche(s)
	var d: Array = MESSER[i] if _messer else SCHLAEGE[i]
	_dauer = 0.6
	if f != null and f._anim != null:
		var name := String(f.CLIPS.get(d[0], d[0])) if f.echt else "CharacterArmature|" + String(d[0])
		if f._anim.has_animation(name):
			var a: Animation = f._anim.get_animation(name)
			a.loop_mode = Animation.LOOP_NONE
			_dauer = a.length / float(d[1])
		# Derselbe Clip zweimal hintereinander: neu ansetzen.
		f._aktuell = ""
	var g = s._gang
	g.pose = d[0]
	g.pose_tempo = d[1]
	g.pose_gehen = ""
	g.bremse = 0.15
	s._zielt_bis = 0.0
	if ziel != null:
		var r: Vector3 = ziel.global_position - s.global_position
		r.y = 0.0
		g.blick = r.normalized()
		# Wendung sofort, sonst geht der erste Schlag ins Leere. Steht das Ziel weiter weg,
		# springt die Figur gleich mit Schwung an, statt erst langsam anzulaufen.
		s._koerper.rotation.y = atan2(-r.x, -r.z)
		if r.length() > 0.95 and s.is_on_floor():
			var h: Vector3 = r.normalized() * minf(4.5, (r.length() - 0.8) * 7.0)
			s.velocity = Vector3(h.x, s.velocity.y, h.z)
	else:
		g.blick = _vorne(s)


func _physics_process(delta: float) -> void:
	if schlag < 0:
		return
	var s := _spieler()
	if s == null or not s.kann_interagieren():
		_beende(s)
		return
	var g = s._gang
	var t := _jetzt() - _beginn
	var d: Array = MESSER[schlag] if _messer else SCHLAEGE[schlag]
	# Halber Schritt heran, solange das Ziel noch zu weit steht.
	g.zug = Vector3.INF
	if is_instance_valid(ziel) and t < _dauer * float(d[2]):
		var r: Vector3 = ziel.global_position - s.global_position
		r.y = 0.0
		g.blick = r.normalized()
		if r.length() > 0.95:
			g.zug = r.normalized() * minf(4.5, (r.length() - 0.8) * 7.0)
	if not _getroffen and t >= _dauer * float(d[2]):
		_getroffen = true
		_treffe(s, d)
	if t >= _dauer:
		_ende = _jetzt()
		if _vorgemerkt and schlag < SCHLAEGE.size() - 1:
			_beginne(s, schlag + 1)
		else:
			_beende(s)


func _beende(s: Node) -> void:
	schlag = -1
	_vorgemerkt = false
	ziel = null
	if s != null:
		s.waffe.visible = not s._weggesteckt and not s.schwimmt
		var g = s._gang
		g.pose = ""
		g.bremse = 1.0
		g.blick = Vector3.ZERO
		g.zug = Vector3.INF


func _treffe(s: Node, d: Array) -> void:
	if not is_instance_valid(ziel) or ziel.call("ist_ausgeschaltet"):
		return
	var r: Vector3 = ziel.global_position - s.global_position
	if absf(r.y) > 1.2 or not Polizist.freier_zugriff(s as Spieler, ziel as PhysicsBody3D):
		return
	r.y = 0.0
	if r.length() > TREFFWEITE + (0.17 if _messer else 0.0):
		return
	var richtung := r.normalized()
	treffer += 1
	var art := Schaden.Art.ANPRALL if d[4] else Schaden.Art.BESCHUSS
	ziel.verletze(float(d[3]), richtung + Vector3.UP * 0.2, art)
	if d[4] and ziel is Polizist:
		Schaden.melde(get_tree(), Schaden.Tat.POLIZEI_BESCHOSSEN, false)
	elif d[4]:
		Schaden.melde(get_tree(), Schaden.Tat.PASSANT_BESCHOSSEN, false)
	var p := AudioStreamPlayer3D.new()
	p.stream = _ton
	p.volume_db = -2.0 if d[4] else -6.0
	p.pitch_scale = randf_range(0.85, 1.1) * (0.8 if d[4] else 1.0)
	get_tree().current_scene.add_child(p)
	p.global_position = ziel.global_position + Vector3(0, 1.3, 0)
	p.finished.connect(p.queue_free)
	p.play()


## Blickrichtung der Kamera, flach; ohne Kamera die des Koerpers.
func _vorne(s: Node) -> Vector3:
	var k = s.get("kamera")
	if k != null:
		var v: Vector3 = k.vorwaerts()
		v.y = 0.0
		if v.length_squared() > 0.001:
			return v.normalized()
	var y: float = s._koerper.rotation.y
	return Vector3(-sin(y), 0, -cos(y))


## Naechstes Gegenueber vor dem Spieler: Passanten und Polizisten, wer noch steht.
func _suche(s: Node) -> Node3D:
	var von: Vector3 = s.global_position
	var vor := _vorne(s)
	var bester: Node3D = null
	var wert := INF
	for n in get_tree().get_nodes_in_group("verletzbar"):
		if not (n is Passant or n is Polizist):
			continue
		if n.call("ist_ausgeschaltet"):
			continue
		var r: Vector3 = (n as Node3D).global_position - von
		if absf(r.y) > 1.2:
			continue
		r.y = 0.0
		var l := r.length()
		if l > REICHWEITE or l < 0.05:
			continue
		var winkel := rad_to_deg(vor.angle_to(r))
		if winkel > KEGEL:
			continue
		var w := l + winkel / 60.0
		if w < wert and Polizist.freier_zugriff(s as Spieler, n as PhysicsBody3D):
			wert = w
			bester = n
	return bester


## Dumpfer Schlag, selbst erzeugt: kurzes, tiefes Rauschen mit schnellem Abklingen.
func _baue_ton() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.16)
	var daten := PackedByteArray()
	daten.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tief := 0.0
	for i in n:
		var t := float(i) / rate
		tief = lerpf(tief, rng.randf_range(-1.0, 1.0), 0.18)
		var huelle := exp(-t * 38.0)
		var wert := (tief * 0.8 + sin(TAU * 85.0 * t) * 0.6 * exp(-t * 25.0)) * huelle
		daten.encode_s16(i * 2, int(clampf(wert, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = daten
	return w
