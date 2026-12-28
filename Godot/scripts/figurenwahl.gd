extends CanvasLayer
## Die Auswahl merkt sich einen Namen. Modellnummern allein unterscheiden die Kinder nicht.
const NAMEN := ["Susn", "Tobi", "Bini", "Basti"]
const ROLLEN := ["Frau", "Mann", "Kind 1", "Kind 2"]
const PROFILE := [1, 0, 10, 10]
const HOEHEN := [1.62, 1.80, 1.19, 1.33]
const FARBEN := ["ffca82", "90d4ec", "ff98a7", "80e6bc"]

var spieler: Spieler
var index := 0
var kamera := Camera3D.new()
var zeilen: Array[Label] = []
var hilfe := Label.new()
var _ausgeblendet: Array[Node] = []
var _bestaetigt := false
var _achse_ruhig := true

func zeigen(p: Spieler) -> void:
	layer = 34
	process_mode = Node.PROCESS_MODE_ALWAYS
	spieler = p
	index = maxi(0, NAMEN.find(Konto._stand.get("startfigur", "")))
	add_child(kamera)
	kamera.current = true
	kamera.fov = 46.0
	for element in [get_parent().hud,get_parent().karte,get_parent().auftraege._start_marke]:
		if element.visible:
			_ausgeblendet.append(element)
			element.hide()
	var licht := OmniLight3D.new()
	kamera.add_child(licht)
	licht.light_color = Color("fff3dc")
	licht.omni_range = 5.0
	licht.light_energy = 2.45
	licht.position = Vector3(-0.56,0.42,0.0)
	spieler._koerper.rotation.y = -1.25
	spieler.waffe.hide()
	var rahmen := PanelContainer.new()
	add_child(rahmen)
	var stil := StyleBoxFlat.new()
	stil.bg_color = Color("101e2df5")
	stil.set_corner_radius_all(12)
	stil.set_content_margin_all(22)
	stil.border_width_top = 3
	stil.border_color = Color("f6c373")
	rahmen.add_theme_stylebox_override("panel", stil)
	var liste := VBoxContainer.new()
	liste.add_theme_constant_override("separation", 9)
	rahmen.add_child(liste)
	var ort := Label.new()
	ort.text = "L A L A B E R G    /    START"
	ort.add_theme_color_override("font_color", Color("f6c373"))
	liste.add_child(ort)
	var titel := Label.new()
	titel.text = "Wen spielst du?"
	titel.add_theme_font_size_override("font_size", 28)
	liste.add_child(titel)
	for i in NAMEN.size():
		var zeile := Label.new()
		zeile.add_theme_font_size_override("font_size", 21)
		zeile.custom_minimum_size = Vector2(247, 43)
		zeile.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		liste.add_child(zeile)
		zeilen.append(zeile)
	liste.add_child(HSeparator.new())
	liste.add_child(hilfe)
	rahmen.custom_minimum_size.x = 291.0
	var ausrichten := func() -> void:
		var groesse := get_viewport().get_visible_rect().size
		var mass := minf(1.0, minf((groesse.y-32.0)/rahmen.size.y,groesse.x*0.36/rahmen.size.x))
		rahmen.scale = Vector2.ONE*mass
		rahmen.position = Vector2(0.035*groesse.x,(groesse.y-rahmen.size.y*mass)*0.5)
	rahmen.resized.connect(ausrichten)
	get_viewport().size_changed.connect(ausrichten)
	ausrichten.call_deferred()
	get_tree().paused = true
	_zeige(false)

func _zeige(pad: bool) -> void:
	for i in NAMEN.size():
		var aktiv := i == index
		var zeile := zeilen[i]
		var stil := StyleBoxFlat.new()
		stil.set_corner_radius_all(6)
		stil.bg_color = Color(FARBEN[i]) if aktiv else Color("203245")
		zeile.add_theme_stylebox_override("normal", stil)
		zeile.add_theme_color_override("font_color", Color("112131") if aktiv else Color("c8d7e5"))
		zeile.text = ("  ›  " if aktiv else "     ") + NAMEN[i] + "    ·    " + ROLLEN[i]
	hilfe.text = "Steuerkreuz   Wechseln     A   Start" if pad else "←  →   Wechseln    Enter   Start"
	if is_instance_valid(get_parent().innen.sport.platz):
		hilfe.text += "\n" + ("Y / △   Streetball" if pad else "F8   Streetball")
	spieler._koerper.rotation.y = -1.08 if index==0 else -1.25
	spieler.waehle_modell(PROFILE[index], HOEHEN[index], index)
	if index == 0:
		preload("res://scripts/susn.gd").gestalten(spieler._figur)
		spieler.kamera.hoehe = 1.41
		spieler.augenhoehe = 1.41
	var h: float = maxf(1.45,HOEHEN[index])
	kamera.global_position = spieler.global_position + Vector3(1.66*h, 0.75*h, -0.53*h)
	kamera.look_at(spieler.global_position + Vector3.UP*HOEHEN[index]*0.55)
	if spieler._figur != null and spieler._figur._anim != null:
		spieler._figur._anim.advance(0.18)

func _input(e: InputEvent) -> void:
	if _bestaetigt:
		return
	if (e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F8) or \
			(e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_Y):
		if get_parent().innen.sport.oeffnen(self):
			get_viewport().set_input_as_handled()
		return
	var schritt := 0
	var start := false
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_LEFT, KEY_UP, KEY_A, KEY_W]:
			schritt = -1
		elif e.keycode in [KEY_RIGHT, KEY_DOWN, KEY_D, KEY_S]:
			schritt = 1
		start = e.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	elif e is InputEventJoypadButton and e.pressed:
		if e.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT]:
			schritt = -1
		elif e.button_index in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT]:
			schritt = 1
		start = e.button_index == JOY_BUTTON_A
	elif e is InputEventJoypadMotion and e.axis == JOY_AXIS_LEFT_X:
		if absf(e.axis_value) < 0.32:
			_achse_ruhig = true
		if _achse_ruhig and absf(e.axis_value) > 0.64:
			schritt = int(signf(e.axis_value))
			_achse_ruhig = false
	else:
		return
	get_viewport().set_input_as_handled()
	if schritt:
		index = posmod(index+schritt, NAMEN.size())
		_zeige(not e is InputEventKey)
	elif start:
		_bestaetigt = true
		Konto._stand.startfigur = NAMEN[index]
		Konto._stand.figur = PROFILE[index]
		Konto.speichere()
		for element in _ausgeblendet:
			element.show()
		spieler.kamera.aktivieren()
		spieler.waffe.show()
		get_tree().paused = false
		queue_free()
