extends RefCounted
## Nur die aktive Minispielszene leitet Ereignisse an die laufende Partie weiter.
## Die Plätze 0 und 1 sind unabhängig von der Nummerierung der Gamepads.
signal aktion(platz: int, name: String, an: bool)
signal getrennt(platz: int)

const TASTATUR := -1
const TOTZONE := 0.18
const STADTTASTE := 77  # Von gamepad.gd für die Stadt erzeugte Tasten.
const AKTIONEN := {
	"wurf":"Wurf", "pass":"Pass", "sprung":"Sprung", "block":"Block",
	"steal":"Steal", "crossover":"Crossover", "finte":"Wurf-Finte", "dribbling":"Dribbeltrick"
}
# Negative Werte bezeichnen auf dem Pad die Trigger, am Rechner die Maustasten.
const RT := -1
const LT := -2
const TASTEN := {
	"wurf":-MOUSE_BUTTON_LEFT, "pass":KEY_E, "sprung":KEY_SPACE, "block":KEY_Q,
	"steal":KEY_F, "crossover":KEY_C, "finte":-MOUSE_BUTTON_RIGHT, "dribbling":KEY_R
}
const KNOPF := {
	"wurf":RT, "pass":JOY_BUTTON_A, "sprung":JOY_BUTTON_Y, "block":JOY_BUTTON_RIGHT_SHOULDER,
	"steal":JOY_BUTTON_X, "crossover":JOY_BUTTON_B, "finte":LT, "dribbling":JOY_BUTTON_LEFT_SHOULDER
}
const BESCHRIFTUNG := {
	RT:"RT/R2", LT:"LT/L2", JOY_BUTTON_A:"A/×", JOY_BUTTON_B:"B/○", JOY_BUTTON_X:"X/□",
	JOY_BUTTON_Y:"Y/△", JOY_BUTTON_RIGHT_SHOULDER:"RB/R1", JOY_BUTTON_LEFT_SHOULDER:"LB/L1",
	JOY_BUTTON_LEFT_STICK:"L3", JOY_BUTTON_RIGHT_STICK:"R3",
	JOY_BUTTON_DPAD_UP:"↑", JOY_BUTTON_DPAD_DOWN:"↓", JOY_BUTTON_DPAD_LEFT:"←", JOY_BUTTON_DPAD_RIGHT:"→"
}
const LAUF := [KEY_W, KEY_A, KEY_S, KEY_D]


class Eingabeplatz:
	var id: int
	var fehlt := false
	var tasten: Dictionary
	var gedrueckt := {}
	var links := Vector2.ZERO
	var rechts := Vector2.ZERO
	var maus := Vector2.INF

	func _init(nr: int, belegung: Dictionary) -> void:
		id = nr
		tasten = belegung.duplicate()


var _plaetze: Array[Eingabeplatz] = []


## Erst nach erfolgreicher Prüfung wechseln. Ein Wiederanschluss allein
## darf auch dann kein Spiel übernehmen, wenn Godot die alte ID wiederverwendet.
func zuordnen(ids: Array, verfuegbar = Input.get_connected_joypads()) -> bool:
	if ids.is_empty() or ids.size() > 2 or (ids.size() == 2 and ids[0] == ids[1]):
		return false
	var neu: Array[Eingabeplatz] = []
	for i in ids.size():
		var id = ids[i]
		if not id is int or (id != TASTATUR and (id < 0 or id not in verfuegbar)):
			return false
		var tasten := TASTEN if id == TASTATUR else KNOPF
		if i < _plaetze.size() and (id == TASTATUR) == (_plaetze[i].id == TASTATUR):
			tasten = _plaetze[i].tasten
		neu.append(Eingabeplatz.new(id, tasten))
	_plaetze = neu
	return true


func leeren() -> void:
	for p in _plaetze:
		p.gedrueckt.clear()
		p.links = Vector2.ZERO
		p.rechts = Vector2.ZERO
		p.maus = Vector2.INF


func verbindung(id: int, verbunden: bool) -> void:
	if verbunden or id < 0:
		return
	for i in _plaetze.size():
		var p := _plaetze[i]
		if p.id == id and not p.fehlt:
			p.fehlt = true
			leeren()
			getrennt.emit(i)


func hinweis() -> String:
	for i in _plaetze.size():
		if _plaetze[i].fehlt:
			return "Gamepad von Spieler %d getrennt. Bitte neu zuordnen." % (i + 1)
	return ""


func _platz(e: InputEvent) -> int:
	var id := TASTATUR
	if e is InputEventJoypadMotion or e is InputEventJoypadButton:
		if e.device < 0:
			return -1
		id = e.device
	elif e.device == STADTTASTE or not (e is InputEventKey or e is InputEventMouse):
		return -1
	var index := -1
	for i in _plaetze.size():
		if _plaetze[i].fehlt:
			return -1
		if _plaetze[i].id == id:
			index = i
	return index


func _code(e: InputEvent) -> int:
	if e is InputEventKey:
		return e.physical_keycode if e.physical_keycode != KEY_NONE else e.keycode
	if e is InputEventMouseButton:
		return -e.button_index
	if e is InputEventJoypadMotion:
		return RT if e.axis == JOY_AXIS_TRIGGER_RIGHT else LT
	return e.button_index


## Die Kombination wird im Belegungsmenü gedrückt. Ist die Taste schon
## belegt, tauschen beide Aktionen. Bewegung und Menü bleiben erreichbar.
func umbelegen(i: int, name: String, e: InputEvent) -> bool:
	if i < 0 or i != _platz(e) or name not in AKTIONEN:
		return false
	if e is InputEventJoypadMotion:
		if e.axis not in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] or e.axis_value < 0.6:
			return false
	elif e is InputEventMouseMotion or e.is_echo() or not e.is_pressed():
		return false
	var code := _code(e)
	var p := _plaetze[i]
	if p.id == TASTATUR:
		if code in LAUF or code in [KEY_NONE, KEY_ESCAPE, KEY_ENTER, KEY_TAB] or code < -MOUSE_BUTTON_MIDDLE:
			return false
	elif code not in BESCHRIFTUNG:
		return false
	var vorher: Variant = p.tasten.find_key(code)
	if vorher != null:
		p.tasten[vorher] = p.tasten[name]
	p.tasten[name] = code
	p.gedrueckt.clear()
	return true


func ereignis(e: InputEvent) -> bool:
	var i := _platz(e)
	if i < 0 or e.is_echo():
		return false
	var p := _plaetze[i]
	if e is InputEventMouseMotion:
		p.maus = e.position
		return true
	if e is InputEventMouseButton:
		p.maus = e.position
	if e is InputEventJoypadMotion:
		match e.axis:
			JOY_AXIS_LEFT_X: p.links.x = e.axis_value
			JOY_AXIS_LEFT_Y: p.links.y = e.axis_value
			JOY_AXIS_RIGHT_X: p.rechts.x = e.axis_value
			JOY_AXIS_RIGHT_Y: p.rechts.y = e.axis_value
			JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT:
				if e.axis_value > 0.35 and e.axis_value < 0.6:
					return true
			_: return false
		if e.axis not in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			return true
	var code := _code(e)
	var an: bool = e.axis_value >= 0.6 if e is InputEventJoypadMotion else e.is_pressed()
	if e is InputEventKey and code in LAUF:
		p.gedrueckt[code] = an
		return true
	var name: Variant = p.tasten.find_key(code)
	if name == null:
		return false
	if p.gedrueckt.get(name, false) != an:
		p.gedrueckt[name] = an
		aktion.emit(i, name, an)
	return true


func haelt(i: int, name: String) -> bool:
	return i >= 0 and i < _plaetze.size() and _plaetze[i].gedrueckt.get(name, false)


func _stick(v: Vector2) -> Vector2:
	var staerke := clampf((v.length() - TOTZONE) / (1.0 - TOTZONE), 0.0, 1.0)
	return v.normalized() * staerke


func bewegung(i: int) -> Vector2:
	if i < 0 or i >= _plaetze.size():
		return Vector2.ZERO
	var p := _plaetze[i]
	if p.id != TASTATUR:
		return _stick(p.links)
	var t: Dictionary = p.gedrueckt
	return Vector2(int(t.get(KEY_D, false)) - int(t.get(KEY_A, false)),
			int(t.get(KEY_S, false)) - int(t.get(KEY_W, false))).normalized()


func ziel(i: int, figur_im_bild := Vector2.ZERO) -> Vector2:
	if i < 0 or i >= _plaetze.size():
		return Vector2.ZERO
	var p := _plaetze[i]
	if p.id != TASTATUR:
		return _stick(p.rechts)
	return (p.maus - figur_im_bild).normalized() if p.maus.is_finite() else Vector2.ZERO


func belegung(i: int) -> String:
	if i < 0 or i >= _plaetze.size():
		return ""
	var p := _plaetze[i]
	var tastatur: bool = p.id == TASTATUR
	var zeilen := PackedStringArray(["WASD laufen · Maus zielen" if tastatur else "Linker Stick laufen · Rechter Stick zielen"])
	for name in AKTIONEN:
		var code: int = p.tasten[name]
		var text: String
		if not tastatur:
			text = BESCHRIFTUNG[code]
		elif code < 0:
			text = ["Maus links", "Maus rechts", "Maus Mitte"][-code - 1]
		else:
			text = "Leertaste" if code == KEY_SPACE else OS.get_keycode_string(code)
		zeilen.append("%s   %s" % [text, AKTIONEN[name]])
	return "\n".join(zeilen)
