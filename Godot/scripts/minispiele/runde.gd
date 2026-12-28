extends CanvasLayer
## Eine Runde leiht sich die Kamera der Stadt. Währenddessen läuft nur die Partie.
const Netz := preload("res://scripts/minispiele/platz.gd")
const Feld := preload("res://scripts/minispiele/feld.gd")
const Geraete := preload("res://scripts/minispiele/geraete.gd")
const SPEICHER := "user://platzrekorde.cfg"
var platz
var offen := false
var phase := ""
var modus := 0
var stufe := 1
var ids: Array = [-1]
var feld
var geraete := Geraete.new()
var _welt
@onready var konto := get_node("/root/Konto")
@onready var pad := get_node("/root/Gamepad")
@onready var rad := get_node("/root/Waffenrad")
var _kamera: Camera3D
var _menue: CanvasLayer
var _vorher_pause := false
var _maus := Input.MOUSE_MODE_VISIBLE
var _aus := {}
var _verborgen := []
var _sicht: Camera3D
var _wahl := 0
var _ausgabe := ""
var _tasten := false
var _lernt := false
var _slot := 0
var _aktion := 0
var _brett := Control.new()
var _rekorde := ConfigFile.new()
const Uhr := preload("res://scripts/minispiele/spielzeit.gd")
var _trennung := false
var _stadtfigur_sichtbar := false


func _ready() -> void:
	layer = 65
	_welt = get_parent().get_parent()
	_brett.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_brett.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_brett)
	_brett.draw.connect(_malen)
	_brett.hide()
	geraete.getrennt.connect(_fehlt)
	geraete.aktion.connect(_knopf)
	set_process_input(false)
	if not konto._pruefung and FileAccess.file_exists(SPEICHER):
		_rekorde.load(SPEICHER)


func sektor(id: String) -> void:
	if id != "S_N4_P0": return
	var teil: Node3D = _welt.stadt.wurzel_von(id)
	if not is_instance_valid(teil): return
	if is_instance_valid(platz) and platz.get_parent() == teil: return
	platz = Netz.new()
	teil.add_child(platz)
	platz.baue()


func nah(ort: Vector3) -> bool:
	return is_instance_valid(platz) and (ort.distance_squared_to(Netz.ZUGANG) < 12.25 or
		ort.distance_squared_to(Netz.MITTE) < 115 and absf(platz.to_local(ort).x) < 5.4 and absf(platz.to_local(ort).z) <= 9.9)


func oeffnen(wahl: CanvasLayer = null) -> bool:
	if offen or not is_instance_valid(platz): return false
	if wahl == null and (not nah(_welt.spieler.global_position) or
			not _welt.spieler.kann_interagieren() or get_tree().paused or rad.offen): return false
	_menue = wahl
	offen = true
	_vorher_pause = get_tree().paused
	_maus = Input.mouse_mode
	# Die Figur der offenen Welt steht sonst als unbewegter fünfter
	# Mitspieler auf dem Feld, wenn die Partie an der Mittellinie beginnt.
	_stadtfigur_sichtbar = _welt.spieler.visible
	_welt.spieler.hide()
	_kamera = get_viewport().get_camera_3d()
	Uhr.anhalten()
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for teil in [_welt.karte,pad,rad,wahl]:
		if not is_instance_valid(teil): continue
		_aus[teil] = teil.process_mode
		teil.process_mode = Node.PROCESS_MODE_DISABLED
	for teil in get_tree().root.find_children("*","CanvasLayer",true,false):
		if teil != self and teil.visible:
			_verborgen.append(teil)
			teil.hide()
	_trennung = Input.joy_connection_changed.is_connected(pad._verbindung)
	if _trennung: Input.joy_connection_changed.disconnect(pad._verbindung)
	Input.joy_connection_changed.connect(geraete.verbindung)
	platz.process_mode = Node.PROCESS_MODE_ALWAYS
	if not is_instance_valid(_sicht):
		_sicht = Camera3D.new()
		_sicht.fov = 49
		add_child(_sicht)
	_sicht.global_position = platz.to_global(Vector3(-12.2,8.7,7.3))
	_sicht.look_at(platz.to_global(Vector3(-1.7,1.3,4.0)))
	_sicht.make_current()
	_wahl = 0
	modus = 0
	stufe = 1
	ids = [-1]
	_eingaben(0)
	set_process_input(true)
	_zeige("wahl","")
	return true


func _vorschlaege() -> Array:
	var pads := Input.get_connected_joypads()
	var liste := []
	if modus in [0,2]:
		liste.append([-1])
		for p in pads: liste.append([p])
	else:
		for p in pads:
			liste.append([-1,p])
			for q in pads:
				if q != p: liste.append([p,q])
	return liste


func _eingaben(schritt: int) -> void:
	var liste := _vorschlaege()
	if liste.is_empty():
		ids = []
		return
	var i := liste.find(ids)
	ids = liste[posmod(i + schritt, liste.size()) if i >= 0 else 0]
	geraete.zuordnen(ids)


func _geraetenamen() -> String:
	if ids.is_empty(): return "Bitte Gamepad verbinden"
	var namen := PackedStringArray()
	for id in ids:
		namen.append("Tastatur + Maus" if id == -1 else "Pad %d" % (id+1))
	return "   /   ".join(namen)


func _zeige(neu: String, text: String) -> void:
	phase = neu
	_ausgabe = text
	_tasten = false
	_lernt = false
	_brett.visible = phase != "spiel"
	_brett.queue_redraw()
	if is_instance_valid(feld):
		feld.process_mode = Node.PROCESS_MODE_ALWAYS if neu == "spiel" else Node.PROCESS_MODE_DISABLED
		feld.anzeige.visible = neu == "spiel"


func _weg() -> void:
	if not is_instance_valid(feld): return
	feld.anzeige.hide()
	feld.anzeige.queue_free()
	feld.process_mode = Node.PROCESS_MODE_DISABLED
	feld.hide()
	feld.queue_free()
	feld = null


func starten() -> bool:
	if not offen: return false
	if ids.is_empty(): _eingaben(0)
	if not geraete.zuordnen(ids):
		_zeige(phase,"Zum Spielen zu zweit ein Gamepad anschließen.")
		return false
	_weg()
	feld = Feld.new()
	add_child(feld)
	if not feld.aufbauen(platz,geraete,self,modus,stufe):
		feld.queue_free()
		feld = null
		_zeige("wahl","Geräte und Modus prüfen.")
		return false
	feld.fertig.connect(_ende)
	_zeige("spiel","")
	return true


func _knopf(i: int, name: String, an: bool) -> void:
	if phase == "spiel": feld.taste(i,name,an)


func pause() -> void:
	if phase != "spiel": return
	geraete.leeren()
	feld.spiel.abbrechen()
	_zeige("pause","")


func _fehlt(_i: int) -> void:
	if phase == "spiel": pause()
	if phase in ["wahl","pause"]:
		_zeige(phase,geraete.hinweis())


func weiter() -> void:
	if phase != "pause": return
	if not geraete.hinweis().is_empty():
		_eingaben(0)
		if ids.is_empty() or not geraete.hinweis().is_empty():
			_zeige("pause","Gerät wieder verbinden und mit Enter bestätigen.")
			return
	geraete.leeren()
	_zeige("spiel","")


func _ende(team: int) -> void:
	if phase != "spiel": return
	var punkte: Array = feld.spiel.punkte
	var titel := "Türkis gewinnt" if team == 0 else "Orange gewinnt"
	if modus != 1 and team == 0:
		var rekord := _rekorde.get_value("streetball",str(modus)+"_"+str(stufe),INF) as float
		if feld.spiel.spielzeit < rekord:
			_rekorde.set_value("streetball",str(modus)+"_"+str(stufe),feld.spiel.spielzeit)
			if not konto._pruefung: _rekorde.save(SPEICHER)
			titel += "  ·  Bestzeit"
	_zeige("ende","%s    %d – %d" % [titel,punkte[0],punkte[1]])


func ausstieg() -> void:
	if not offen: return
	offen = false
	set_process_input(false)
	geraete.leeren()
	_weg()
	if is_instance_valid(_kamera): _kamera.make_current()
	if is_instance_valid(platz): platz.process_mode = Node.PROCESS_MODE_INHERIT
	for teil in _aus:
		if is_instance_valid(teil): teil.process_mode = _aus[teil]
	_aus.clear()
	for teil in _verborgen:
		if is_instance_valid(teil): teil.show()
	_verborgen.clear()
	Input.joy_connection_changed.disconnect(geraete.verbindung)
	if _trennung: Input.joy_connection_changed.connect(pad._verbindung)
	_welt.spieler.visible = _stadtfigur_sichtbar
	Input.mouse_mode = _maus
	phase = ""
	_brett.hide()
	_menue = null
	process_mode = Node.PROCESS_MODE_INHERIT
	Uhr.fortsetzen()
	get_tree().paused = _vorher_pause


func _notification(was: int) -> void:
	if was == NOTIFICATION_APPLICATION_FOCUS_OUT and offen: pause()

func _input(e: InputEvent) -> void:
	if not offen: return
	get_viewport().set_input_as_handled()
	if e.is_echo(): return
	var t := 0
	if e is InputEventKey and e.pressed: t = e.keycode if e.keycode else e.physical_keycode
	if e is InputEventJoypadButton and e.pressed:
		t = {JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,
			JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_O,
			JOY_BUTTON_Y:KEY_R,JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_X:KEY_TAB}.get(e.button_index,0)
		if phase != "spiel" and t == KEY_O: t = KEY_ESCAPE
	if phase == "spiel":
		if t == KEY_ESCAPE and (not e is InputEventJoypadButton or e.device in ids):
			pause()
		else: geraete.ereignis(e)
		return
	if _lernt:
		if e is InputEventKey and t == KEY_ESCAPE:
			_lernt = false
		elif geraete.umbelegen(_slot,Geraete.AKTIONEN.keys()[_aktion],e):
			_lernt = false
		_brett.queue_redraw()
		return
	if t == 0: return
	var schritt := int(t == KEY_RIGHT) - int(t == KEY_LEFT)
	var zeile := int(t == KEY_DOWN) - int(t == KEY_UP)
	var bestaetigt := t in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]
	if _tasten:
		if t in [KEY_TAB,KEY_ESCAPE]:
			_tasten = false
		elif bestaetigt: _lernt = true
		else:
			_slot = posmod(_slot + schritt,ids.size())
			_aktion = posmod(_aktion + zeile,Geraete.AKTIONEN.size())
	elif t == KEY_ESCAPE:
		ausstieg()
		return
	elif phase == "wahl":
		if bestaetigt:
			starten()
			return
		if t == KEY_TAB and not ids.is_empty():
			_tasten = true
			_slot = 0
			_aktion = 0
		_wahl = posmod(_wahl+zeile,3)
		if schritt:
			_ausgabe = ""
			match _wahl:
				0:
					modus = posmod(modus+schritt,Feld.MODI.size())
					_eingaben(0)
				1: stufe = posmod(stufe+schritt,Feld.STUFEN.size())
				2: _eingaben(schritt)
	elif t == KEY_R: starten()
	elif phase == "pause" and bestaetigt: weiter()
	elif phase == "ende" and bestaetigt: starten()
	_brett.queue_redraw()


const WARM := Color("ffb564")
const HELL := Color("f6f9ff")
const SEE := Color("66e8d5")
const GRAU := Color("b4c6d9")
const FOND := Color("0d1925f5")


func _text(t: String,x: int,y: int,grad: int,farbe: Color = HELL,fett := false) -> void:
	var font: Font = ThemeDB.fallback_font
	if fett: font = _brett.get_theme_font("bold_font","RichTextLabel")
	_brett.draw_string(font,Vector2(x,y),t,HORIZONTAL_ALIGNMENT_LEFT,-1,grad,farbe)


func _malen() -> void:
	var groesse := get_viewport().get_visible_rect().size
	var mass := minf(groesse.x/1280.0,groesse.y/800.0)
	var pos := Vector2(0.045*groesse.x,(groesse.y-648*mass)*0.5)
	_brett.draw_set_transform(pos,0,Vector2.ONE*mass)
	var panel := StyleBoxFlat.new()
	panel.bg_color = FOND
	panel.set_corner_radius_all(20)
	panel.border_width_top = 4
	panel.border_color = WARM
	_brett.draw_style_box(panel,Rect2(0,0,577,648))
	_text("L A L A B E R G    /    A M   K L I N I K U M",30,46,16,SEE,true)
	_text("Streetball",28,108,52,HELL,true)
	_brett.draw_arc(Vector2(507,78),37,0,TAU,48,WARM,3,true)
	_brett.draw_line(Vector2(481,52),Vector2(533,104),WARM,2,true)
	_brett.draw_line(Vector2(481,104),Vector2(533,52),WARM,2,true)
	for seite in [-1,1]:
		var mitte := Vector2(507+seite*45,78)
		var d := PI if seite == 1 else 0.0
		_brett.draw_arc(mitte,29,d-0.91,d+0.91,24,WARM,2,true)
	if _tasten:
		_text("‹  Spieler %d    ·    Belegung  ›" % (_slot+1),32,167,24,WARM,true)
		var zeilen := geraete.belegung(_slot).split("\n")
		for i in zeilen.size():
			_text(("›    " if i == _aktion+1 else "     ")+zeilen[i],32,208+i*38,20,SEE if i == _aktion+1 else HELL)
		_text("Neue Taste drücken …" if _lernt else "↑ ↓   Wählen      Enter / A   Ändern",32,585,20,WARM,true)
		_text("← →   Spieler wechseln        Esc / B   Zurück",32,620,17,GRAU)
		return
	if phase == "wahl":
		var titel := ["Modus","KI","Geräte"]
		var wert := [Feld.MODI[modus],Feld.STUFEN[stufe] if modus != 1 else "Ohne KI",_geraetenamen()]
		for i in 3:
			var y := 144 + i*63
			if _wahl == i: _brett.draw_rect(Rect2(24,y,529,55),Color("223f50"))
			_text(titel[i],40,y+35,17,SEE if _wahl == i else GRAU,true)
			_text(wert[i],158,y+36,21,HELL,true)
			_text("‹    ›",494,y+34,19,WARM if _wahl == i else GRAU)
		_text("Bis 11 Punkte",32,380,24,WARM,true)
		_text("Außerhalb des Bogens zählt ein Korb doppelt.",32,415,19)
		_text("Wurf halten und im grünen Bereich loslassen.",32,444,19)
		_text("WASD / Stick     Laufen       Maus links / RT     Wurf",32,485,17,GRAU)
		_text("E / A   Pass      Q / RB   Block      F / X   Ball erobern",32,514,17,GRAU)
		if not _ausgabe.is_empty(): _text(_ausgabe,32,552,18,WARM,true)
		_text("Enter / A   Spielen",32,591,24,SEE,true)
		_text("Tab / X   Belegung      ↑ ↓ ← →   Auswahl      Esc / B   Zurück",32,622,16,GRAU)
	else:
		_text("Pause" if phase == "pause" else "Abpfiff",32,191,34,WARM,true)
		_text(_ausgabe,32,241,20)
		_text("Türkis     %d    –    %d     Orange" % feld.spiel.punkte,32,331,30,HELL,true)
		_text(Feld.MODI[modus]+"   ·   %d s" % int(feld.spiel.spielzeit),32,376,20,GRAU)
		_text("R / Y   Neue Partie",32,487,22,SEE,true)
		if phase == "pause": _text("Enter / A   Weiterspielen",32,531,22,HELL)
		_text("Esc / B   "+("Zur Figurenwahl" if _menue != null else "Zurück in die Stadt"),32,597,21,GRAU)
