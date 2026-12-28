extends CanvasLayer
## Waffenrad (Paket 3): Tab oder LB halten, die Zeit laeuft langsamer, mit der Maus oder dem
## rechten Stick eine Waffe zeigen, loslassen nimmt sie. Tab kurz tippen holt die vorige Waffe
## zurueck, LB kurz tippen schaltet weiter (gamepad.gd). Die Bilder der Waffen sind die echten
## Modelle, einmal beim Start in kleine Bilder gerendert.

const ZEITLUPE := 0.3
const HALTEN := 0.22          ## so lange halten, dann oeffnet das Rad
const ZEIGER_MAUS := 140.0    ## Mausweg in Pixeln fuer volle Auslenkung
const TOTZONE := 0.35

var offen := false
var gewaehlt := -1            ## markierte Art, -1: keine
var _zeiger := Vector2.ZERO
var _tab_seit := -1.0
var _pad_seit := -1.0
var _vorige := 0
var _letzte := 0
var _bilder := {}             ## Art -> Texture2D
var _bau: Array = []          ## [SubViewport, Art] waehrend die Bilder entstehen
var _flaeche := Control.new()
var _zeit_vorher := 1.0
var _bereit_ab := -1.0


func _ready() -> void:
	layer = 4
	process_mode = Node.PROCESS_MODE_ALWAYS
	_flaeche.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flaeche.draw.connect(_zeichne)
	_flaeche.visible = false
	add_child(_flaeche)
	if not InputMap.has_action("waffenrad"):
		InputMap.add_action("waffenrad")
		var t := InputEventKey.new()
		t.physical_keycode = KEY_TAB
		InputMap.action_add_event("waffenrad", t)


func _welt() -> Node:
	var w := get_tree().current_scene
	return w if w != null and "spieler" in w and w.get("spieler") != null and "kamera" in w else null


func _pad() -> Node:
	return get_node_or_null("/root/Gamepad")


## Darf das Rad jetzt auf? Nur zu Fuss, im Spiel, nicht in Pause, Film, Menue, Karte.
func _erlaubt(w: Node) -> bool:
	if w == null or get_tree().paused:
		return false
	var pad := _pad()
	if pad != null and pad.lage != pad.Lage.FUSS:
		return false
	return w.spieler.kann_interagieren() and w.spieler.get("schwimmt") != true


func _process(_delta: float) -> void:
	_baue_bilder()
	var w := _welt()
	var jetzt := Time.get_ticks_msec() / 1000.0
	if w != null:
		var art: int = w.spieler.waffe.art
		if art != _letzte:
			_vorige = _letzte
			_letzte = art
	if offen and not _erlaubt(w):
		schliesse(false)
		return
	# Tastatur: Tab halten oeffnet, kurz tippen nimmt die vorige Waffe.
	var tab := Input.is_action_pressed("waffenrad")
	if tab and _tab_seit < 0.0:
		_tab_seit = jetzt
	elif not tab and _tab_seit >= 0.0:
		var kurz := jetzt - _tab_seit < HALTEN
		_tab_seit = -1.0
		if offen:
			schliesse(true)
		elif kurz and _erlaubt(w) and _vorige != w.spieler.waffe.art:
			w.spieler.waehle_waffe(_vorige)
	# Pad: LB halten.
	var pad := _pad()
	var lb: bool = pad != null and pad.aktiv and Input.is_joy_button_pressed(pad._geraet, JOY_BUTTON_LEFT_SHOULDER)
	if lb and _pad_seit < 0.0:
		_pad_seit = jetzt
	elif not lb and _pad_seit >= 0.0:
		_pad_seit = -1.0
		if offen:
			schliesse(true)
	if not offen and _erlaubt(w) and ((_tab_seit >= 0.0 and jetzt - _tab_seit >= HALTEN) or (_pad_seit >= 0.0 and jetzt - _pad_seit >= HALTEN)):
		oeffne(w)
	if offen:
		if pad != null and pad.aktiv:
			var s: Vector2 = pad.stick(true)
			if s.length() > 0.5:
				_zeiger = s.normalized()
		_waehle()
		_flaeche.queue_redraw()


## Wurde LB fuer das Rad gehalten? Dann schaltet das Loslassen nicht weiter.
func pad_hielt() -> bool:
	return offen or (_pad_seit >= 0.0 and Time.get_ticks_msec() / 1000.0 - _pad_seit >= HALTEN)


func oeffne(w: Node) -> void:
	if offen:
		return
	offen = true
	_zeiger = Vector2.ZERO
	gewaehlt = w.spieler.waffe.art
	_zeit_vorher = Engine.time_scale
	Engine.time_scale = ZEITLUPE
	_flaeche.visible = true
	_flaeche.queue_redraw()


func schliesse(uebernehmen: bool) -> void:
	if not offen:
		return
	offen = false
	Engine.time_scale = _zeit_vorher if _zeit_vorher > 0.0 else 1.0
	_flaeche.visible = false
	var w := _welt()
	if uebernehmen and w != null and gewaehlt >= 0 and gewaehlt != w.spieler.waffe.art:
		w.spieler.waehle_waffe(gewaehlt)


func _exit_tree() -> void:
	if offen:
		Engine.time_scale = 1.0


func _input(event: InputEvent) -> void:
	if not offen:
		return
	# Solange das Rad offen ist, dreht die Maus nicht die Kamera, sie zeigt auf eine Waffe.
	if event is InputEventMouseMotion:
		_zeiger += (event as InputEventMouseMotion).relative / ZEIGER_MAUS
		_zeiger = _zeiger.limit_length(1.0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("feuer"):
		get_viewport().set_input_as_handled()


func _winkel(i: int, n: int) -> float:
	return -PI / 2.0 + TAU * i / n


func _waehle() -> void:
	if _zeiger.length() < TOTZONE:
		return
	var n := Waffe.NAMEN.size()
	var beste := -1
	var abstand := INF
	for i in n:
		var d := absf(angle_difference(_zeiger.angle(), _winkel(i, n)))
		if d < abstand:
			abstand = d
			beste = i
	gewaehlt = beste


# --- Zeichnen ---------------------------------------------------------------------------

func munitionsstand(waffe: Waffe, typ: int) -> String:
	if waffe == null or typ < 0 or typ >= waffe.magazin.size() or not Konto.hat_waffe(typ):
		return ""
	return "%d/%d" % [waffe.magazin[typ], waffe.kapazitaet(typ)]


func _zeile(ort: Vector2, text: String, grad: float, platz: float, farbe: Color) -> void:
	var schrift := ThemeDB.fallback_font
	var pixel := maxi(1, roundi(grad))
	var breit := schrift.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixel).x
	if breit > platz:
		pixel = maxi(1, floori(pixel * platz / breit))
	var basis := (schrift.get_ascent(pixel) - schrift.get_descent(pixel)) * 0.5
	_flaeche.draw_string(schrift, (ort + Vector2(-platz * 0.5, basis)).round(), text,
			HORIZONTAL_ALIGNMENT_CENTER, platz, pixel, farbe)


func _zeichne() -> void:
	var groesse := _flaeche.size
	var m := groesse / 2.0
	var s := minf(groesse.y / 1080.0, groesse.x / 680.0)
	var aussen := 300.0 * s
	var innen := 120.0 * s
	var n := Waffe.NAMEN.size()
	var w := _welt()
	if w == null:
		return
	var waffe: Waffe = w.spieler.waffe
	var aktuell: int = waffe.art
	_flaeche.draw_rect(Rect2(Vector2.ZERO, groesse), Color(0, 0, 0, 0.35))
	# Die durchgehende Unterlage deckt auch das Fadenkreuz und die Spalten
	# zwischen den Feldern ab. Nachrichten laufen darunter normal weiter.
	_flaeche.draw_circle(m, aussen + 3.0 * s, Color("#0c141d"), true, -1.0, true)
	for i in n:
		var a0 := _winkel(i, n) - PI / n + 0.025
		var a1 := _winkel(i, n) + PI / n - 0.025
		var punkte := PackedVector2Array()
		for k in 25:
			var a := lerpf(a0, a1, k / 24.0)
			punkte.append(m + Vector2(cos(a), sin(a)) * aussen)
		for k in 25:
			var a := lerpf(a1, a0, k / 24.0)
			punkte.append(m + Vector2(cos(a), sin(a)) * innen)
		var stand := munitionsstand(waffe, i)
		var besitzt := not stand.is_empty()
		var hell := i == gewaehlt and besitzt
		var farbe := Color("#23303e") if besitzt else Color("#18212a")
		if i == gewaehlt:
			farbe = Color("#e1f3fc") if besitzt else Color("#683837")
		_flaeche.draw_colored_polygon(punkte, farbe)
		var mitte := m + Vector2(cos(_winkel(i, n)), sin(_winkel(i, n))) * (aussen + innen) / 2.0
		var bild: Texture2D = _bilder.get(i)
		if bild != null:
			# So breit, wie das Feld auf halber Hoehe Bogen hat (abhängig von der Zahl der Plätze).
			var breit := minf(220.0 * s, TAU * (aussen + innen) / 2.0 / n * 0.8)
			var b := Vector2(breit, breit / 2.0)
			var ton := Color("#11202b") if hell else Color(1, 1, 1, 0.95 if besitzt else 0.28)
			var verschiebung := Vector2.UP * 13.0 * s if besitzt else Vector2.ZERO
			_flaeche.draw_texture_rect(bild, Rect2(mitte + verschiebung - b / 2.0, b), false, ton)
		if besitzt:
			var tinte := Color("#11202b") if hell else Color("#d0dfec")
			if waffe.magazin[i] == 0:
				tinte = Color("#a52c1a") if hell else Color("#ff9673")
			_zeile(mitte + Vector2.DOWN * 39.0 * s, stand, 23.0 * s, 90.0 * s, tinte)
		if i == aktuell:
			_flaeche.draw_arc(m, aussen - 5.0 * s, a0 + 0.13, a1 - 0.13, 30,
					Color("#efac35"), 8.0 * s, true)
	# Markierung und tatsächlich gehaltene Waffe sind beim Blättern verschieden.
	if gewaehlt >= 0:
		var stand := munitionsstand(waffe, gewaehlt)
		var zeilenabstand := 22.0 if stand.is_empty() else 36.0
		_zeile(m + Vector2.UP * zeilenabstand * s, Waffe.NAMEN[gewaehlt], 26.0 * s, 205.0 * s, Color.WHITE)
		if stand.is_empty():
			_zeile(m + Vector2.DOWN * 19.0 * s, "Im Laden erhältlich", 21.0 * s, 200.0 * s, Color("#ffb699"))
		else:
			var laedt := aktuell == gewaehlt and waffe.ladeende > 0.0
			var leer: bool = waffe.magazin[gewaehlt] == 0
			var status := "Wird nachgeladen" if laedt else ("Magazin leer" if leer else "Im Magazin")
			var akzent := Color("#ff9673") if leer else Color("#9bdfff")
			_zeile(m + Vector2.DOWN * 7.0 * s, stand, 40.0 * s, 198.0 * s, akzent)
			_zeile(m + Vector2.DOWN * 49.0 * s, status, 20.0 * s, 190.0 * s, Color("#c7d7e6"))


## Jede Waffe einmal von der Seite in ein Bild rendern, in einer eigenen kleinen Welt.
func _baue_bilder() -> void:
	if _bilder.size() == Waffe.NAMEN.size():
		return
	if _bau.is_empty():
		# Erst wenn die Welt fertig geladen ist: das Laden der Modelle mitten im
		# Ladevorgang der Sektoren kann den Ladefaden blockieren.
		var w := _welt()
		if w == null or w.get("auto") == null or get_tree().paused:
			_bereit_ab = -1.0
			return
		if _bereit_ab < 0.0:
			_bereit_ab = Time.get_ticks_msec() / 1000.0 + 2.0
		if Time.get_ticks_msec() / 1000.0 < _bereit_ab:
			return
		for i in Waffe.NAMEN.size():
			var vp := SubViewport.new()
			vp.size = Vector2i(352, 176)
			vp.own_world_3d = true
			vp.transparent_bg = true
			vp.msaa_3d = Viewport.MSAA_4X
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			add_child(vp)
			var waffe := Waffe.new()
			vp.add_child(waffe)
			waffe.setze_art(i)
			var kam := Camera3D.new()
			kam.projection = Camera3D.PROJECTION_ORTHOGONAL
			vp.add_child(kam)
			_bau.append([vp, i, waffe, kam, 0])
		return
	for e in _bau:
		var vp: SubViewport = e[0]
		var waffe: Waffe = e[2]
		var kam: Camera3D = e[3]
		e[4] += 1
		if e[4] == 2:
			# Die Huelle erst jetzt: das Modell haengt nun in der Welt.
			var box: AABB = waffe._huelle(waffe._modell)
			var mitte := box.get_center()
			# Die Groesse gilt fuer die Hoehe; das Bild ist doppelt so breit wie hoch.
			kam.size = maxf(box.size.z * 1.1 / 2.0, box.size.y * 1.15)
			kam.position = mitte + Vector3(2.0, 0, 0)
			kam.look_at(mitte)
			# Weisse Silhouette wie im Spielmenue; die Farbe kommt beim Zeichnen dazu.
			var weiss := StandardMaterial3D.new()
			weiss.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			weiss.albedo_color = Color.WHITE
			for mi in waffe.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = weiss
		elif e[4] == 5:
			_bilder[e[1]] = ImageTexture.create_from_image(vp.get_texture().get_image())
	if _bilder.size() == Waffe.NAMEN.size():
		for e in _bau:
			(e[0] as Node).queue_free()
		_bau.clear()
