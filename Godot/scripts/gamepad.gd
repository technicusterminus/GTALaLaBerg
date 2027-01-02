extends CanvasLayer
## Gamepad (Autoload "Gamepad"): Belegung je Lage, Kamera auf dem rechten Stick, Zielhilfe,
## Vibration und die passenden Tastensymbole.
##
## Das Pad haengt an denselben Aktionen wie die Tastatur (InputMap). Welcher Knopf welche
## Aktion ausloest, haengt von der Lage ab: RT schiesst zu Fuss und gibt im Wagen Gas.
## Laeden und Film lesen feste Tasten; dort kommt der Knopf als Tastendruck an.

enum Lage { KEINE, START, FUSS, WAGEN, PANZER, HELI, ZUG, LADEN, WAGEN_LADEN, FILM, MENUE, KARTE }

const Zeile := preload("res://scripts/tastenzeile.gd")
const KUENSTLICH := 77              ## Geraetenummer der Ereignisse, die von hier kommen
const TOTZONE := 0.18
const ZIEL_WEIT := 45.0
const ZIEL_KEGEL := 12.0            ## Grad neben der Bildmitte, in denen die Zielhilfe greift
const AKTIONEN := ["links", "rechts", "vorwaerts", "rueckwaerts", "rennen", "springen", "handbremse", "feuer", "ducken", "schleichen",
	"einsteigen", "ansprechen", "radio", "cockpit", "karte", "menue", "heli_sinken"]

const GEHEN := {"links": ["a", 0, -1], "rechts": ["a", 0, 1], "vorwaerts": ["a", 1, -1], "rueckwaerts": ["a", 1, 1]}
const FAHREN := {"links": ["a", 0, -1], "rechts": ["a", 0, 1], "vorwaerts": ["a", 5, 1], "rueckwaerts": ["a", 4, 1],
	"handbremse": ["b", JOY_BUTTON_RIGHT_SHOULDER]}
const IMMER := {"menue": ["b", JOY_BUTTON_START], "karte": ["b", JOY_BUTTON_BACK]}
const ZU_FUSS := {"ducken": ["b", JOY_BUTTON_LEFT_STICK], "schleichen": ["b", JOY_BUTTON_DPAD_DOWN],
	"rennen": ["b", JOY_BUTTON_A], "springen": ["b", JOY_BUTTON_X], "einsteigen": ["b", JOY_BUTTON_Y],
	"radio": ["b", JOY_BUTTON_B], "feuer": ["a", 5, 1], "ansprechen": ["b", JOY_BUTTON_DPAD_RIGHT]}
const IM_WAGEN := {"einsteigen": ["b", JOY_BUTTON_Y], "radio": ["b", JOY_BUTTON_DPAD_RIGHT], "cockpit": ["b", JOY_BUTTON_DPAD_UP]}

## Beschriftung der Knoepfe: Xbox, PlayStation.
const KNOPF := {
	JOY_BUTTON_A: ["A", "ps_kreuz"], JOY_BUTTON_B: ["B", "ps_kreis"], JOY_BUTTON_X: ["X", "ps_quadrat"], JOY_BUTTON_Y: ["Y", "ps_dreieck"],
	JOY_BUTTON_LEFT_SHOULDER: ["LB", "L1"], JOY_BUTTON_RIGHT_SHOULDER: ["RB", "R1"],
	JOY_BUTTON_BACK: ["bild_ansicht", "Create"], JOY_BUTTON_START: ["bild_menue", "Options"],
	JOY_BUTTON_LEFT_STICK: ["L3", "L3"], JOY_BUTTON_RIGHT_STICK: ["R3", "R3"],
	JOY_BUTTON_DPAD_UP: ["kreuz_hoch", "kreuz_hoch"], JOY_BUTTON_DPAD_DOWN: ["kreuz_runter", "kreuz_runter"],
	JOY_BUTTON_DPAD_LEFT: ["kreuz_links", "kreuz_links"], JOY_BUTTON_DPAD_RIGHT: ["kreuz_rechts", "kreuz_rechts"],
}
const TRIGGER := {4: ["LT", "L2"], 5: ["RT", "R2"]}
const TASTEN := {"ducken": "Strg", "schleichen": "Alt", "einsteigen": "F", "ansprechen": "E", "cockpit": "V", "karte": "M", "radio": "R", "menue": "Esc",
	"rennen": "Shift", "springen": "Leertaste", "heli_sinken": "Strg", "handbremse": "Leertaste", "feuer": "Maus links", "zielen": "Maus rechts",
	"bewegen": "WASD", "schauen": "Maus", "waffe": "1–8", "gas": "W", "bremse": "S", "lenken": "A D",
	"waehlen": "↑ ↓", "ok": "Enter", "zurueck": "Esc", "loeschen": "Maus rechts", "setzen": "Maus links",
	"fuss_radio": "R", "wagen_radio": "R", "nahkampf": "C", "deckung": "Q", "waffenrad": "Tab halten"}
## Vibration je Waffe: schwacher und starker Motor, Dauer.
const RUECKSTOSS := [[0.35, 0.15, 0.09], [0.25, 0.12, 0.07], [0.6, 0.85, 0.17], [0.8, 1.0, 0.30], [0.5, 0.9, 0.2],
	[0.35, 0.25, 0.08], [0.5, 0.55, 0.13], [0.24, 0.14, 0.06]]

## Einstellungen (Pausenmenue, Steuerung).
var kamera_tempo := 5.0             ## 1 bis 10
var umkehren := false
var vibration := true
var zielhilfe := true

var aktiv := false                  ## das Pad ist das zuletzt benutzte Geraet
var wechsel := 0                    ## zaehlt jeden Geraete- oder Lagewechsel (fuer Tastenzeile)
var lage := Lage.KEINE
var playstation := false
var letzte_vibration := [0.0, 0.0, 0.0]

var pfad := "user://steuerung_test.cfg" if "--testkonto" in OS.get_cmdline_user_args() else "user://steuerung.cfg"
var _geraet := 0
var _b_schlag := false             ## B hat geschlagen statt nachzuladen
var _lb_rad := false               ## LB wurde fuers Waffenrad gehalten
var _ziel: Node3D                   ## eingerastetes Ziel
var _zielt := false
var _voll_seit := 0.0
var _rueckblick := false
var _stick_takt := 0.0
var _schuesse := -1
var _leben := -1.0
var _wagentempo := Vector3.INF
var _wagen: Node
var _wagenort := Vector3.INF
var _figurort := Vector3.INF
var _besuche := -1
var _reibung := false
var _reibung_takt := 0.0
var _lt_sperre := false             ## nach Tod, Festnahme, Versetzen: erst LT loslassen
var _hinweis := Zeile.new()
var _meldung := Zeile.new()
var _punkt := Control.new()
var _muster := RegEx.create_from_string("(^|   )([FEVMR])  (?=\\S)")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000         # nach Kamera und HUD
	layer = 3
	lade()
	var blick := Blick.new()
	blick.pad = self
	blick.process_priority = -1000  # vor der Kamera, sonst hinkt das Bild eins nach
	add_child(blick)
	for z: Control in [_hinweis, _meldung]:
		z.anchor_left = 0.5
		z.anchor_right = 0.5
		z.anchor_top = 1.0
		z.anchor_bottom = 1.0
		z.offset_left = -500
		z.offset_right = 500
		z.visible = false
		add_child(z)
	_hinweis.offset_top = -226
	_hinweis.offset_bottom = -190
	_meldung.offset_top = -272
	_meldung.offset_bottom = -236
	_punkt.set_anchors_preset(Control.PRESET_CENTER)
	_punkt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_punkt.visible = false
	_punkt.draw.connect(_zeichne_punkt)
	add_child(_punkt)
	# Menues bedient man mit Steuerkreuz oder Stick, von jedem angeschlossenen Pad aus.
	for paar: Array in [["ui_accept", ["b", JOY_BUTTON_A]], ["ui_up", ["b", JOY_BUTTON_DPAD_UP]], ["ui_up", ["a", 1, -1]],
			["ui_down", ["b", JOY_BUTTON_DPAD_DOWN]], ["ui_down", ["a", 1, 1]],
			["ui_left", ["b", JOY_BUTTON_DPAD_LEFT]], ["ui_left", ["a", 0, -1]],
			["ui_right", ["b", JOY_BUTTON_DPAD_RIGHT]], ["ui_right", ["a", 0, 1]]]:
		for e in InputMap.action_get_events(paar[0]):
			if (e is InputEventJoypadButton and paar[1][0] == "b" and e.button_index == paar[1][1]) \
					or (e is InputEventJoypadMotion and paar[1][0] == "a" and e.axis == paar[1][1]):
				InputMap.action_erase_event(paar[0], e)
		InputMap.action_add_event(paar[0], _ereignis(paar[1]))
	Input.joy_connection_changed.connect(_verbindung)


# --- Einstellungen ------------------------------------------------------------------

func lade() -> void:
	var c := ConfigFile.new()
	if c.load(pfad) != OK:
		return
	kamera_tempo = clampf(float(c.get_value("pad", "kamera_tempo", 5.0)), 1.0, 10.0)
	umkehren = bool(c.get_value("pad", "umkehren", false))
	vibration = bool(c.get_value("pad", "vibration", true))
	zielhilfe = bool(c.get_value("pad", "zielhilfe", true))


func speichere() -> void:
	var c := ConfigFile.new()
	c.set_value("pad", "kamera_tempo", kamera_tempo)
	c.set_value("pad", "umkehren", umkehren)
	c.set_value("pad", "vibration", vibration)
	c.set_value("pad", "zielhilfe", zielhilfe)
	c.save(pfad)


# --- Geraet und Lage ----------------------------------------------------------------

func _welt() -> Node:
	var w := get_tree().current_scene
	return w if w != null and "spieler" in w and "karte" in w and w.get("hud") != null else null


func zu_fuss() -> bool:
	return lage == Lage.FUSS and _bestimme_lage(_welt()) == Lage.FUSS


func _bestimme_lage(w: Node) -> Lage:
	if w == null or not InputMap.has_action("feuer"):
		return Lage.KEINE
	if w.karte.menue_offen:
		return Lage.MENUE
	if w.karte.voll:
		return Lage.KARTE
	if w.auto == null:
		return Lage.START
	if w.drehbuch.kino.nimmt_eingaben():
		return Lage.FILM
	var zug = w.get("zugtuer")
	if zug != null and not zug.is_empty():
		return Lage.ZUG
	if w.aktuelles_sonder != null:
		return Lage.PANZER if w.aktuelles_sonder.art == Sonderfahrzeug.Art.PANZER else Lage.HELI
	var im_laden: bool = w.laeden.offen >= 0
	if w.aktuelles_auto != null:
		return Lage.WAGEN_LADEN if im_laden else Lage.WAGEN
	return Lage.LADEN if im_laden else Lage.FUSS


func _belegung(l: Lage) -> Dictionary:
	var b := {}
	b.merge(IMMER)
	match l:
		Lage.FUSS:
			b.merge(GEHEN)
			b.merge(ZU_FUSS)
			b.erase("radio")   # B zu Fuss: Schlag, wenn jemand nah ist, sonst nachladen (_knopf)
		Lage.WAGEN:
			b.merge(FAHREN)
			b.merge(IM_WAGEN)
		Lage.PANZER:
			b.merge(GEHEN)
			b["feuer"] = ["a", 5, 1]
			b["einsteigen"] = ["b", JOY_BUTTON_Y]
		Lage.HELI:
			b.merge(GEHEN)
			b["springen"] = ["a", JOY_AXIS_TRIGGER_RIGHT, 1]
			b["heli_sinken"] = ["a", JOY_AXIS_TRIGGER_LEFT, 1]
			b["feuer"] = ["b", JOY_BUTTON_RIGHT_SHOULDER]
			b["einsteigen"] = ["b", JOY_BUTTON_Y]
		Lage.ZUG:
			b["einsteigen"] = ["b", JOY_BUTTON_Y]
		Lage.LADEN:
			b.merge(GEHEN)
			b["ansprechen"] = ["b", JOY_BUTTON_DPAD_RIGHT]
		Lage.WAGEN_LADEN:
			b.merge(FAHREN)
			b["einsteigen"] = ["b", JOY_BUTTON_Y]
	return b


## Tauscht die Pad-Ereignisse aller Spielaktionen aus; Tasten und Maus bleiben stehen.
func _belege(l: Lage, vorher := Lage.KEINE) -> void:
	var neu := _belegung(l)
	var tresen := vorher in [Lage.FUSS,Lage.LADEN] and l in [Lage.FUSS,Lage.LADEN]
	for aktion: String in AKTIONEN:
		# Beim Verlassen der Kasse bleibt der linke Stick ein Gehstick.
		# Ein künstliches Loslassen stoppt die Figur mitten im Durchgang.
		if tresen and GEHEN.has(aktion):
			continue
		if not InputMap.has_action(aktion):
			continue
		for e in InputMap.action_get_events(aktion):
			if e is InputEventJoypadButton or e is InputEventJoypadMotion:
				# Eine gehaltene Taste der alten Lage darf nicht haengen bleiben.
				if aktiv and Input.is_action_pressed(aktion):
					Input.action_release(aktion)
				InputMap.action_erase_event(aktion, e)
		if neu.has(aktion):
			var d: Array = neu[aktion]
			InputMap.action_add_event(aktion, _ereignis(d))
			if d[0] == "a":
				InputMap.action_set_deadzone(aktion, TOTZONE if int(d[1]) < 2 else (0.35 if aktion == "feuer" else 0.06))
	if l == Lage.MENUE or l == Lage.KARTE:
		InputMap.action_add_event("menue", _ereignis(["b", JOY_BUTTON_B]))


static func _ereignis(d: Array) -> InputEvent:
	if d[0] == "b":
		var k := InputEventJoypadButton.new()
		k.button_index = d[1]
		k.device = -1
		return k
	var a := InputEventJoypadMotion.new()
	a.axis = d[1]
	a.axis_value = d[2]
	a.device = -1
	return a


func _verbindung(nummer: int, da: bool) -> void:
	if da or nummer != _geraet or not aktiv:
		return
	_setze_aktiv(false)
	var w := _welt()
	if w != null and lage not in [Lage.KEINE, Lage.START, Lage.FILM, Lage.MENUE]:
		w.karte.oeffne_menue()
		Schaden.rueckmeldung(get_tree(), "Gamepad getrennt")


func _setze_aktiv(an: bool) -> void:
	if aktiv == an:
		return
	aktiv = an
	wechsel += 1
	if not an:
		_ziel_aus()
		_rueckblick_aus()


func _input(event: InputEvent) -> void:
	if event.device == KUENSTLICH:
		return
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.3):
		_geraet = event.device
		if not aktiv:
			var name := Input.get_joy_name(_geraet).to_lower()
			playstation = false
			for wort: String in ["ps4", "ps5", "dualsense", "dualshock", "sony", "playstation"]:
				playstation = playstation or name.contains(wort)
		_setze_aktiv(true)
		# Im regulären Spiel auch beim Wechsel zum Pad die Kamera übernehmen.
		if lage in [Lage.FUSS, Lage.WAGEN, Lage.PANZER, Lage.HELI] and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Kamera.mausfang(true)
	elif event is InputEventKey or event is InputEventMouseButton \
			or (event is InputEventMouseMotion and event.relative.length() > 3.0):
		_setze_aktiv(false)
	if event is InputEventJoypadButton:
		_knopf(event)


## Was keine Aktion des Spiels ist: Menuetasten, Waffenwechsel, Radio zurueck, Rueckblick.
func _knopf(e: InputEventJoypadButton) -> void:
	if lage in [Lage.START, Lage.FILM, Lage.LADEN, Lage.WAGEN_LADEN]:
		var taste: int = {JOY_BUTTON_A: KEY_ENTER, JOY_BUTTON_DPAD_UP: KEY_UP, JOY_BUTTON_DPAD_DOWN: KEY_DOWN}.get(e.button_index, 0)
		if taste != 0:
			_taste(taste, e.pressed)
			get_viewport().set_input_as_handled()
			return
	if e.button_index == JOY_BUTTON_RIGHT_STICK and not get_tree().paused:
		if e.pressed and lage in [Lage.FUSS, Lage.WAGEN, Lage.PANZER, Lage.HELI] and not _rueckblick:
			_rueckblick = true
			_welt().kamera.yaw += PI
		elif not e.pressed:
			_rueckblick_aus()
	# LB kurz tippen: naechste Waffe. Gehalten oeffnet es das Waffenrad (waffenrad.gd).
	if lage == Lage.FUSS and e.button_index == JOY_BUTTON_LEFT_SHOULDER:
		var rad := get_node_or_null("/root/Waffenrad")
		if e.pressed:
			_lb_rad = false
		elif rad == null or not (_lb_rad or rad.pad_hielt()):
			_wechsle_waffe(1)
		return
	# B zu Fuss: steht jemand in Schlagweite, schlaegt die Figur zu, sonst laedt sie nach.
	if lage == Lage.FUSS and e.button_index == JOY_BUTTON_B and not get_tree().paused:
		var nk := get_node_or_null("/root/Nahkampf")
		if e.pressed:
			_b_schlag = nk != null and (nk.schlag >= 0 or nk.ziel_in_reichweite())
			if _b_schlag:
				nk.schlage()
				return
		elif _b_schlag:
			_b_schlag = false
			return
		var a := InputEventAction.new()
		a.action = "radio"
		a.pressed = e.pressed
		Input.parse_input_event(a)
		return
	# RB zu Fuss: in Deckung und wieder heraus (deckung.gd).
	if lage == Lage.FUSS and e.button_index == JOY_BUTTON_RIGHT_SHOULDER:
		var deckung := get_node_or_null("/root/Deckung")
		if e.pressed and deckung != null:
			deckung.umschalten()
		return
	if not e.pressed:
		return
	if lage == Lage.FUSS and e.button_index == JOY_BUTTON_DPAD_LEFT:
		_wechsle_waffe(-1)
	elif lage == Lage.WAGEN and e.button_index == JOY_BUTTON_DPAD_LEFT:
		var radio := get_tree().get_first_node_in_group("radio")
		# Der aeltere Stand des Radios kennt nur vorwaerts.
		if radio != null and radio.get_method_argument_count("weiter") > 0:
			radio.weiter(-1)


func _taste(code: int, gedrueckt: bool) -> void:
	var t := InputEventKey.new()
	t.device = KUENSTLICH
	t.keycode = code as Key
	t.physical_keycode = code as Key
	t.pressed = gedrueckt
	Input.parse_input_event(t)


func _rueckblick_aus() -> void:
	if _rueckblick:
		_rueckblick = false
		var w := _welt()
		if w != null:
			w.kamera.yaw -= PI


func _wechsle_waffe(schritt: int) -> void:
	var s: Spieler = _welt().spieler
	if s.gesperrt:
		return
	var zahl := Waffe.RAD.size()
	var vorher: int = s.waffe.art
	for i in range(1, zahl):
		var platz := posmod(vorher + schritt * i, zahl)
		if not Konto.hat_waffe(platz): continue
		s.waehle_waffe(platz)
		if s.waffe.art != vorher:
			return


# --- Sticks -------------------------------------------------------------------------

## Stick mit runder Totzone, 0 bis 1 dahinter.
func stick(rechts: bool) -> Vector2:
	if not aktiv:
		return Vector2.ZERO
	var v := Vector2(Input.get_joy_axis(_geraet, JOY_AXIS_RIGHT_X if rechts else JOY_AXIS_LEFT_X),
			Input.get_joy_axis(_geraet, JOY_AXIS_RIGHT_Y if rechts else JOY_AXIS_LEFT_Y))
	var l := v.length()
	if l <= TOTZONE:
		return Vector2.ZERO
	return v / l * clampf((l - TOTZONE) / (0.97 - TOTZONE), 0.0, 1.0)


## Laeuft vor der Kamera: Blick drehen, Ziel halten.
func blicke(delta: float) -> void:
	var w := _welt()
	if w == null or not aktiv or get_tree().paused:
		return
	if lage not in [Lage.FUSS, Lage.LADEN, Lage.WAGEN, Lage.WAGEN_LADEN, Lage.PANZER, Lage.HELI, Lage.ZUG]:
		return
	var rad := get_node_or_null("/root/Waffenrad")
	if rad != null and rad.offen:
		_lb_rad = true      # der rechte Stick zeigt jetzt auf eine Waffe
		return
	var kamera: Kamera = w.kamera
	var s := stick(true)
	var kraft := s.length()
	if _ziel != null:
		if not is_instance_valid(_ziel) or kraft > 0.35 or not _ziel_gut(_ziel, w):
			_ziel = null
		else:
			var f := _abweichung(kamera, _zielpunkt(_ziel))
			var zug := 1.0 - exp(-28.0 * delta)
			kamera.yaw += f.x * zug
			kamera.pitch = clampf(kamera.pitch + f.y * zug, -1.2, 0.6)
			kamera._ruhe = 0.0
			return
	if kraft <= 0.0:
		_voll_seit = 0.0
		return
	# Nah der Mitte fein, aussen schnell; wer voll durchdrueckt, dreht nach kurzer Zeit schneller.
	_voll_seit = _voll_seit + delta if kraft > 0.95 else 0.0
	var tempo := lerpf(1.1, 4.3, (kamera_tempo - 1.0) / 9.0) * (kraft * kraft * 0.75 + kraft * 0.25)
	tempo *= 1.0 + 0.35 * smoothstep(0.15, 0.5, _voll_seit)
	if _zielt:
		tempo *= 0.5 * kamera.zoomempfindlichkeit()
		# Die Suche kostet in der Menge eine halbe Millisekunde: zehnmal je Sekunde genuegt.
		_reibung_takt -= delta
		if _reibung_takt <= 0.0:
			_reibung_takt = 0.1
			_reibung = zielhilfe and _naechstes(w, 3.0) != null
		if _reibung:
			tempo *= 0.55        # ueber einem Ziel wird der Stick zaeher
	var d := s / kraft * tempo * delta
	kamera.yaw -= d.x
	kamera.pitch = clampf(kamera.pitch - d.y * 0.62 * (-1.0 if umkehren else 1.0), -1.2, 0.6)
	kamera._ruhe = 0.0


# --- Zielen -------------------------------------------------------------------------

static func _zielpunkt(z: Node3D) -> Vector3:
	return z.global_position + Vector3.UP * (0.9 if z is Verkehrsauto else 1.25)


## Wie weit (Gier, Nick) die Kamera bis zum Punkt drehen muss.
static func _abweichung(kamera: Kamera, punkt: Vector3) -> Vector2:
	var strahl := kamera.blick_strahl()
	var d: Vector3 = (punkt - strahl["von"]).normalized()
	var r: Vector3 = strahl["richtung"]
	return Vector2(angle_difference(atan2(-r.x, -r.z), atan2(-d.x, -d.z)), asin(clampf(d.y, -1, 1)) - asin(clampf(r.y, -1, 1)))


func _ziel_gut(z: Node3D, w: Node) -> bool:
	return z.is_inside_tree() and z.is_visible_in_tree() \
			and not (z.has_method("ist_ausgeschaltet") and z.ist_ausgeschaltet()) \
			and z.global_position.distance_to(w.spieler.global_position) < ZIEL_WEIT * 1.15


func _frei(z: Node3D, w: Node) -> bool:
	var von: Vector3 = w.spieler.global_position + Vector3.UP * 1.5
	var q := PhysicsRayQueryParameters3D.create(von, _zielpunkt(z), 17, [w.spieler.get_rid()])
	var t: Dictionary = w.spieler.get_world_3d().direct_space_state.intersect_ray(q)
	return t.is_empty() or t["collider"] == z or z.is_ancestor_of(t["collider"]) \
			or (t["position"] as Vector3).distance_to(_zielpunkt(z)) < 0.7


## Das naechste freie Ziel im Kegel um die Bildmitte. Wer mich verfolgt, geht vor.
func _naechstes(w: Node, kegel: float) -> Node3D:
	var liste: Array = []
	# Einmal je Suche: Blickstrahl und Reichweite. Erst der billige Abstand, dann der Rest;
	# in der Menge (700 Passanten) bleibt die Suche so unter einer Millisekunde.
	var strahl: Dictionary = w.kamera.blick_strahl()
	var von: Vector3 = strahl["von"]
	var r: Vector3 = strahl["richtung"]
	var gier := atan2(-r.x, -r.z)
	var nick := asin(clampf(r.y, -1, 1))
	var mitte: Vector3 = w.spieler.global_position
	var weit2 := (ZIEL_WEIT * 1.15) * (ZIEL_WEIT * 1.15)
	var kegel_rad := deg_to_rad(kegel)
	for gruppe: String in ["fusspolizei", "streifenwagen", "passanten"]:
		if gruppe == "streifenwagen" and w.polizei.hole_sterne() == 0:
			continue
		var auto := gruppe == "streifenwagen"
		for z: Node3D in get_tree().get_nodes_in_group(gruppe):
			var ort := z.global_position
			if ort.distance_squared_to(mitte) >= weit2:
				continue
			var p := ort + Vector3.UP * (0.9 if auto or z is Verkehrsauto else 1.25)
			var d := (p - von).normalized()
			if d.dot(r) < 0.0:
				continue
			var ab := Vector2(angle_difference(gier, atan2(-d.x, -d.z)), asin(clampf(d.y, -1, 1)) - nick).length()
			if ab >= kegel_rad or not _ziel_gut(z, w):
				continue
			liste.append([rad_to_deg(ab) + (6.0 if gruppe == "passanten" else 0.0), z])
	liste.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e: Array in liste.slice(0, 5):
		if _frei(e[1], w):
			return e[1]
	return null


func _ziel_aus() -> void:
	_ziel = null
	if _zielt:
		_zielt = false
		_maus_rechts(false)


func _maus_rechts(an: bool) -> void:
	# Kamera und Visier fragen fuer das Zielfernrohr die rechte Maustaste ab.
	var m := InputEventMouseButton.new()
	m.device = KUENSTLICH
	m.button_index = MOUSE_BUTTON_RIGHT
	m.pressed = an
	Input.parse_input_event(m)


func _zielen(w: Node, delta: float) -> void:
	var s: Spieler = w.spieler
	var lt := Input.get_joy_axis(_geraet, JOY_AXIS_TRIGGER_LEFT)
	# Wird die Figur versetzt (Klinikum, Inspektion, Mission), endet das Zielen; wer LT weiter
	# haelt, zielt erst nach erneutem Druecken. Sonst stuende man am neuen Ort im Anschlag.
	var ort: Vector3 = s.global_position
	if _figurort != Vector3.INF and ort.distance_to(_figurort) > 12.0:
		_lt_sperre = true
	# Umgehauen: das Klinikum kann gleich nebenan liegen, also auch am Zaehler erkennen.
	var besuche: int = s.get("krankenhausbesuche") if s.get("krankenhausbesuche") != null else 0
	if _besuche >= 0 and besuche != _besuche:
		_lt_sperre = true
	_besuche = besuche
	_figurort = ort
	if lt < 0.25:
		_lt_sperre = false
	var will: bool = aktiv and lage == Lage.FUSS and s.kann_interagieren() and s.get("schwimmt") != true and not _lt_sperre \
			and lt > (0.25 if _zielt else 0.4)
	if will and not _zielt:
		_zielt = true
		_maus_rechts(true)
		if zielhilfe:
			_ziel = _naechstes(w, ZIEL_KEGEL)
	elif not will and _zielt:
		_ziel_aus()
	if _zielt:
		s._zielt_bis = maxf(s._zielt_bis, Time.get_ticks_msec() / 1000.0 + 0.15)
	# Schulterblick und Bildwinkel fuehrt kamerafuehrung.gd, fuer Pad und Maus gemeinsam.
	# Hat das HUD ein eigenes Visier, zeichnet es selbst.
	var fuehrung := get_node_or_null("/root/Kamerafuehrung")
	var im_anschlag: bool = _zielt or (fuehrung != null and fuehrung.zielt)
	_punkt.visible = im_anschlag and not "_visier" in w.hud
	if _punkt.visible:
		_punkt.queue_redraw()


## Punkt in der Bildmitte; ein eingerastetes Ziel faerbt ihn.
func _zeichne_punkt() -> void:
	var fest := is_instance_valid(_ziel)
	var farbe := Color("ff6a4d") if fest else Color.WHITE
	_punkt.draw_circle(Vector2.ZERO, 4.0, Color(0, 0, 0, 0.6), true, -1, true)
	_punkt.draw_circle(Vector2.ZERO, 2.5, farbe, true, -1, true)
	if fest:
		_punkt.draw_arc(Vector2.ZERO, 13.0, 0, TAU, 40, Color(0, 0, 0, 0.6), 4.0, true)
		_punkt.draw_arc(Vector2.ZERO, 13.0, 0, TAU, 40, farbe, 2.0, true)


# --- Vibration ----------------------------------------------------------------------

func ruettle(schwach: float, stark: float, dauer: float) -> void:
	if not aktiv or not vibration:
		return
	letzte_vibration = [schwach, stark, dauer]
	Input.start_joy_vibration(_geraet, clampf(schwach, 0, 1), clampf(stark, 0, 1), dauer)


func _spueren(w: Node) -> void:
	var s: Spieler = w.spieler
	if _schuesse >= 0 and s.waffe.schuesse > _schuesse:
		var r: Array = RUECKSTOSS[mini(s.waffe.art, RUECKSTOSS.size() - 1)]
		ruettle(r[0], r[1], r[2])
	_schuesse = s.waffe.schuesse
	if _leben >= 0.0 and s.leben < _leben - 0.5:
		var h := clampf((_leben - s.leben) / 40.0, 0.25, 1.0)
		ruettle(h * 0.7, h, 0.15 + 0.25 * h)
	_leben = s.leben


func _physics_process(_delta: float) -> void:
	# Aufprall: so viel Tempo verliert kein Wagen in einem Physikschritt durch Bremsen.
	var w := _welt()
	var wagen: Node = w.aktuelles_auto if w != null and not get_tree().paused else null
	if wagen == null or wagen != _wagen:
		_wagen = wagen
		_wagentempo = wagen.linear_velocity if wagen != null else Vector3.INF
		_wagenort = wagen.global_position if wagen != null else Vector3.INF
		return
	var stoss: float = (wagen.linear_velocity - _wagentempo).length()
	_wagentempo = wagen.linear_velocity
	# Versetzt (Mission, Bergung): der Sprung im Tempo ist kein Aufprall.
	var sprung: float = wagen.global_position.distance_to(_wagenort)
	_wagenort = wagen.global_position
	if sprung > maxf(_wagentempo.length() * _delta * 3.0, 2.0):
		return
	if stoss > 1.6:
		var h := clampf(stoss / 9.0, 0.2, 1.0)
		ruettle(h * 0.6, h, 0.12 + 0.3 * h)


# --- Jedes Bild ---------------------------------------------------------------------

func _process(delta: float) -> void:
	var w := _welt()
	var neu := _bestimme_lage(w)
	if neu != lage:
		var vorher := lage
		lage = neu
		wechsel += 1
		_rueckblick_aus()
		if neu != Lage.KEINE:
			_belege(neu,vorher)
		if neu != Lage.FUSS:
			_ziel_aus()
	if w == null:
		_hinweis.visible = false
		_meldung.visible = false
		return
	if not get_tree().paused:
		_zielen(w, delta)
		_spueren(w)
	if lage == Lage.FILM:
		_stick_als_tasten(delta)
	_schreibe_hinweise(w)


## Im Film waehlt auch der linke Stick; gehalten wiederholt er sich.
func _stick_als_tasten(delta: float) -> void:
	var y := stick(false).y
	if absf(y) < 0.5:
		_stick_takt = 0.0
		return
	_stick_takt -= delta
	if _stick_takt <= 0.0:
		_stick_takt = 0.28
		var t := KEY_DOWN if y > 0.0 else KEY_UP
		_taste(t, true)
		_taste(t, false)


# --- Symbole ------------------------------------------------------------------------

## Das Symbol einer Aktion fuer das Geraet in der Hand, in der jetzigen Lage.
func zeichen(aktion: String) -> String:
	if not aktiv:
		return TASTEN.get(aktion, aktion)
	var art := 1 if playstation else 0
	match aktion:
		"bewegen", "lenken": return "stick_L"
		"schauen": return "stick_R"
		"zielen", "bremse", "heli_sinken": return TRIGGER[4][art]
		"gas": return TRIGGER[5][art]
		"waffe": return KNOPF[JOY_BUTTON_LEFT_SHOULDER][art]
		"waehlen": return "kreuz_hoch_runter"
		"ok", "setzen": return KNOPF[JOY_BUTTON_A][art]
		"zurueck": return KNOPF[JOY_BUTTON_B][art]
		"loeschen": return KNOPF[JOY_BUTTON_X][art]
		"rueckblick": return "R3"
		"waffe_zurueck": return "kreuz_links"
		"fuss_radio", "nahkampf": return KNOPF[JOY_BUTTON_B][art]
		"deckung": return KNOPF[JOY_BUTTON_RIGHT_SHOULDER][art]
		"waffenrad": return KNOPF[JOY_BUTTON_LEFT_SHOULDER][art] + " halten"
		"wagen_radio": return "kreuz_links_rechts"
	for quelle: Dictionary in [_belegung(lage), ZU_FUSS, FAHREN, IM_WAGEN]:
		if quelle.has(aktion):
			var d: Array = quelle[aktion]
			return KNOPF[d[1]][art] if d[0] == "b" else TRIGGER.get(d[1], ["stick_L", "stick_L"])[art]
	return aktion


## "F  aussteigen   V  Ansicht" -> "{einsteigen} aussteigen   {cockpit} Ansicht"
func uebersetze(text: String) -> String:
	var aus := ""
	var ab := 0
	for t in _muster.search_all(text):
		aus += text.substr(ab, t.get_start() - ab) + t.get_string(1)
		aus += "{%s} " % {"F": "einsteigen", "E": "ansprechen", "V": "cockpit", "M": "karte", "R": "radio"}[t.get_string(2)]
		ab = t.get_end()
	return aus + text.substr(ab)


## Meldungen, die Tasten nennen, in der Fassung fuers Pad; sonst leer.
func meldung_fuer_pad(text: String) -> String:
	if text.begins_with("Eingestiegen –"):
		return "{gas} Gas   {bremse} bremsen   {handbremse} Handbremse   {einsteigen} aussteigen"
	if text.begins_with("Panzer –"):
		return "Panzer   {bewegen} fahren   {schauen} Turm   {feuer} feuern   {einsteigen} aussteigen"
	if text.begins_with("Milan –"):
		return "Milan   {gas} steigen   {heli_sinken} sinken   {bewegen} fliegen   {feuer} Bordkanone"
	if text.begins_with("Hubschrauber –"):
		return "Hubschrauber   {gas} steigen   {heli_sinken} sinken   {bewegen} fliegen   {einsteigen} aussteigen"
	if text.begins_with("Zum Landen Strg"):
		return "Zum Landen {heli_sinken} halten und anhalten."
	if text.ends_with(" – Taste F"):
		return text.trim_suffix(" – Taste F") + "   {einsteigen} einsteigen"
	var stelle := text.find(" gekauft – Taste ")
	return text.left(stelle) + " gekauft   {waffe} Waffe wechseln" if stelle > 0 else ""


func _schreibe_hinweise(w: Node) -> void:
	var hud: Hud = w.hud
	hud._l_hinweis.self_modulate.a = 0.0
	_hinweis.text = uebersetze(hud.hinweis)
	_hinweis.visible = hud.visible and hud.hinweis != "" and lage not in [Lage.FILM, Lage.MENUE, Lage.KARTE]
	var fuer_pad := meldung_fuer_pad(hud._l_rueck.text) if aktiv else ""
	hud._l_rueck.self_modulate.a = 0.0 if fuer_pad != "" else 1.0
	_meldung.text = fuer_pad
	_meldung.modulate.a = hud._l_rueck.modulate.a
	_meldung.visible = hud.visible and fuer_pad != "" and _meldung.modulate.a > 0.0
	# Nennt die Meldung schon die Taste zum Ein- und Aussteigen, waere der Hinweis doppelt.
	_hinweis.visible = _hinweis.visible and not (_meldung.visible and _meldung.text.contains("{einsteigen}"))
	var ok := "Kreuz" if playstation else "A"
	if aktiv and hud.laden_text != "":
		hud._l_laden.text = hud.laden_text.replace("↑ ↓ wählen   Enter kaufen", "Steuerkreuz wählen   %s kaufen" % ok)
	if aktiv and hud._l_drehbuch.text.contains("Taste F"):
		hud._l_drehbuch.text = hud._l_drehbuch.text.replace("Taste F", "Dreieck-Taste" if playstation else "Taste Y")
	var leben = w.get("hauptplatz_leben")
	if leben != null:
		var soll := "Steuerkreuz rechts  Ansprechen" if aktiv else "E  Ansprechen"
		if leben._hinweis.text != soll:
			leben._hinweis.text = soll
	if lage == Lage.START and aktiv:
		for l in hud.get_children():
			if l is Label and l.text.ends_with("Enter zum Loslegen"):
				l.text = l.text.replace("Enter zum", ok + " zum")


class Blick extends Node:
	var pad: Node

	func _process(delta: float) -> void:
		pad.blicke(delta)
