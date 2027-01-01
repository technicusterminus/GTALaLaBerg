extends CanvasLayer
## Waffenrad (Paket 3): Tab oder LB halten, die Zeit laeuft langsamer, mit der Maus oder dem
## rechten Stick eine Waffe zeigen, loslassen nimmt sie. Tab kurz tippen holt die vorige Waffe
## zurueck, LB kurz tippen schaltet weiter (gamepad.gd). Die Schusswaffen zeigen ihre
## Seitenansicht. Faust und Messer sind direkt gezeichnet, ohne zusätzliche Viewports.

const ZEITLUPE := 0.3
const HALTEN := 0.22          ## so lange halten, dann oeffnet das Rad
const ZEIGER_MAUS := 140.0    ## Mausweg in Pixeln fuer volle Auslenkung
const TOTZONE := 0.35
# Die acht bisherigen Richtungen bleiben spielbar. Die zwei Nahkampffelder
# flankieren das Gewehr unten, rechts und links bleiben eindeutige Treffer.
const REIHE := [0, 1, 2, 3, Waffe.Art.MESSER, 4, Waffe.Art.FAUST, 5, 6, 7]
const WINKEL := [0.0, 40.0, 82.0, 124.0, 153.0, 180.0, 207.0, 236.0, 278.0, 320.0]

var offen := false
var gewaehlt := -1            ## markierte Art, -1: keine
var _zeiger := Vector2.ZERO
var _tab_seit := -1.0
var _pad_seit := -1.0
var _vorige := 0
var _letzte := 0
var _bilder := {}             ## Art -> Texture2D
var _naechste_art := 0
var _silhouette := StandardMaterial3D.new()
var _flaeche := Control.new()
var _zeit_vorher := 1.0


func _ready() -> void:
	layer = 4
	process_mode = Node.PROCESS_MODE_ALWAYS
	_silhouette.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_silhouette.albedo_color = Color.WHITE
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
	var w := _welt()
	# Erst nach dem Stadtaufbau, dann pro Bild genau eine Seitenansicht.
	if _naechste_art < Waffe.NAMEN.size() and w != null and w.get("auto") != null and not get_tree().paused:
		_baue_bild(_naechste_art)
		_naechste_art += 1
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
	if uebernehmen and w != null and gewaehlt >= 0 and gewaehlt != w.spieler.waffe.art and Konto.hat_waffe(gewaehlt):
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


func _winkel(platz: int) -> float:
	return deg_to_rad(WINKEL[platz] - 90.0)


func _waehle() -> void:
	if _zeiger.length() < TOTZONE:
		return
	var beste := -1
	var abstand := INF
	for i in REIHE.size():
		var d := absf(angle_difference(_zeiger.angle(), _winkel(i)))
		if d < abstand:
			abstand = d
			beste = REIHE[i]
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


## Kompakte Faust in Vorderansicht. Die Zwischenräume der Finger bleiben
## auch bei umgekehrten Farben auf dem ausgewählten Feld erkennbar.
func _faust(ton: Color, grund: Color) -> void:
	_flaeche.draw_colored_polygon(PackedVector2Array([
		Vector2(-26, -6), Vector2(-21, -11), Vector2(26, -7), Vector2(26, 6),
		Vector2(16, 19), Vector2(16, 26), Vector2(-16, 26), Vector2(-16, 19),
		Vector2(-27, 8), Vector2(-30, 0)]), ton)
	for i in 4:
		var x := -25.0 + i * 13.0
		var y: float = [-21.0, -26.0, -24.0, -18.0][i]
		_flaeche.draw_rect(Rect2(x - 2, y + 4, 15, 2 - y), grund)
		_flaeche.draw_colored_polygon(PackedVector2Array([
			Vector2(x, y + 3), Vector2(x + 3, y), Vector2(x + 8, y),
			Vector2(x + 11, y + 3), Vector2(x + 11, -4), Vector2(x + 8, -1),
			Vector2(x + 3, -1), Vector2(x, -4)]), ton)
	var daumen := PackedVector2Array([Vector2(-30, 1), Vector2(-26, -9), Vector2(-8, -9),
		Vector2(-5, -6), Vector2(-7, 0), Vector2(-16, 3), Vector2(-13, 11)])
	_flaeche.draw_polyline(daumen, grund, 5.0, true)
	_flaeche.draw_colored_polygon(daumen, ton)


func _messer(ton: Color, grund: Color) -> void:
	# Gefaste Klinge mit geschwungener Schneide, Handschutz und zwei Nieten.
	_flaeche.draw_colored_polygon(PackedVector2Array([
		Vector2(-6, -8), Vector2(25, -8), Vector2(38, -7), Vector2(50, -4),
		Vector2(40, 4), Vector2(29, 9), Vector2(16, 11), Vector2(-4, 11), Vector2(-6, 8)]), ton)
	_flaeche.draw_polyline(PackedVector2Array([Vector2(-2, 6), Vector2(17, 6),
		Vector2(29, 4), Vector2(39, 0)]), grund, 2.5, true)
	_flaeche.draw_colored_polygon(PackedVector2Array([
		Vector2(-48, -7), Vector2(-42, -8), Vector2(-15, -6), Vector2(-15, 6),
		Vector2(-37, 6), Vector2(-45, 9), Vector2(-48, 7)]), ton)
	_flaeche.draw_rect(Rect2(-13, -12, 5, 29), ton)
	for x in [-41, -21]:
		_flaeche.draw_circle(Vector2(x, 0), 2.3, grund, true, -1.0, true)


func _zeichne() -> void:
	var groesse := _flaeche.size
	var m := groesse / 2.0
	var s := minf(groesse.y / 1080.0, groesse.x / 680.0)
	var aussen := 300.0 * s
	var innen := 120.0 * s
	var n := REIHE.size()
	var w := _welt()
	if w == null:
		return
	var waffe: Waffe = w.spieler.waffe
	var aktuell: int = waffe.art
	_flaeche.draw_rect(Rect2(Vector2.ZERO, groesse), Color(0, 0, 0, 0.35))
	# Die durchgehende Unterlage deckt auch das Fadenkreuz und die Spalten
	# zwischen den Feldern ab. Nachrichten laufen darunter normal weiter.
	_flaeche.draw_circle(m, aussen + 3.0 * s, Color("#0c141d"), true, -1.0, true)
	for platz in n:
		var i: int = REIHE[platz]
		var winkel := _winkel(platz)
		var a0 := winkel + angle_difference(winkel, _winkel(platz - 1)) * 0.5 + 0.025
		var a1 := winkel + angle_difference(winkel, _winkel((platz + 1) % n)) * 0.5 - 0.025
		var punkte := PackedVector2Array()
		for k in 25:
			var a := lerpf(a0, a1, k / 24.0)
			punkte.append(m + Vector2(cos(a), sin(a)) * aussen)
		for k in 25:
			var a := lerpf(a1, a0, k / 24.0)
			punkte.append(m + Vector2(cos(a), sin(a)) * innen)
		var stand := munitionsstand(waffe, i)
		var besitzt := Konto.hat_waffe(i)
		var nah := i == Waffe.Art.FAUST or i == Waffe.Art.MESSER
		var hell := i == gewaehlt and besitzt
		var farbe := Color("#23303e") if besitzt else Color("#18212a")
		if i == gewaehlt:
			farbe = Color("#e1f3fc") if besitzt else Color("#683837")
		_flaeche.draw_colored_polygon(punkte, farbe)
		var richtung := Vector2.from_angle(winkel)
		var mitte := m + richtung * (aussen + innen) / 2.0
		var beschriftung := mitte + Vector2(richtung.x * 11.0, 36.0) * s
		var bild: Texture2D = _bilder.get(i)
		var ton := Color("#11202b") if hell else Color(1, 1, 1, 0.95 if besitzt else 0.45)
		if nah:
			var breite := 0.83 if i == Waffe.Art.MESSER else 1.0
			_flaeche.draw_set_transform(mitte + Vector2.UP * 9.0 * s,
					-0.49 if i == Waffe.Art.MESSER else 0.0, Vector2.ONE * s * breite)
			if i == Waffe.Art.MESSER:
				_messer(ton, farbe)
			else:
				_faust(ton, farbe)
			_flaeche.draw_set_transform(Vector2.ZERO)
			_zeile(beschriftung, Waffe.RAD[i], 21.0 * s, 76.0 * s, ton)
		elif bild != null:
			# So breit, wie das Feld auf halber Hoehe Bogen hat (abhängig von der Zahl der Plätze).
			var breit := minf(220.0 * s, (a1 - a0) * (aussen + innen) / 2.0 * 0.79)
			var b := bild.get_size() * (breit*.5/bild.get_height())
			var verschiebung := Vector2.UP * 13.0 * s if besitzt else Vector2.ZERO
			_flaeche.draw_texture_rect(bild, Rect2(mitte + verschiebung - b / 2.0, b), false, ton)
		if not stand.is_empty():
			var tinte := Color("#11202b") if hell else Color("#d0dfec")
			if waffe.magazin[i] == 0:
				tinte = Color("#a52c1a") if hell else Color("#ff9673")
			_zeile(beschriftung, stand, 23.0 * s, 75.0 * s, tinte)
		if i == aktuell:
			_flaeche.draw_arc(m, aussen - 5.0 * s, a0 + 0.13, a1 - 0.13, 30,
					Color("#efac35"), 8.0 * s, true)
	# Markierung und tatsächlich gehaltene Waffe sind beim Blättern verschieden.
	if gewaehlt >= 0:
		var stand := munitionsstand(waffe, gewaehlt)
		var zeilenabstand := 22.0 if stand.is_empty() else 36.0
		_zeile(m + Vector2.UP * zeilenabstand * s, Waffe.RAD[gewaehlt], 26.0 * s, 205.0 * s, Color.WHITE)
		if not Konto.hat_waffe(gewaehlt):
			var hinweis := "Finden oder kaufen" if gewaehlt == Waffe.Art.MESSER else "Im Laden erhältlich"
			_zeile(m + Vector2.DOWN * 19.0 * s, hinweis, 21.0 * s, 200.0 * s, Color("#ffb699"))
		elif stand.is_empty():
			_zeile(m + Vector2.DOWN * 19.0 * s, "Nahkampf", 24.0 * s, 200.0 * s, Color("#9bdfff"))
		else:
			var laedt := aktuell == gewaehlt and waffe.ladeende > 0.0
			var leer: bool = waffe.magazin[gewaehlt] == 0
			var status := "Wird nachgeladen" if laedt else ("Magazin leer" if leer else "Im Magazin")
			var akzent := Color("#ff9673") if leer else Color("#9bdfff")
			_zeile(m + Vector2.DOWN * 7.0 * s, stand, 40.0 * s, 198.0 * s, akzent)
			_zeile(m + Vector2.DOWN * 49.0 * s, status, 20.0 * s, 190.0 * s, Color("#c7d7e6"))


## Die Textur bleibt auf der Grafikkarte. Nur ihr Viewport bleibt nach dem Zeichnen erhalten.
func _baue_bild(i: int) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(352, 176)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)

	# _ready baut gleich das gewählte Modell. Das weiße Material betrifft nur diese Vorschau.
	var waffe := Waffe.new()
	waffe.art = i as Waffe.Art
	vp.add_child(waffe)
	var box := AABB()
	for teil: MeshInstance3D in waffe._modell.find_children("*", "MeshInstance3D", true, false):
		teil.material_override = _silhouette
		var grenzen := teil.global_transform * teil.get_aabb()
		box = box.merge(grenzen) if box.has_surface() else grenzen

	var mitte := box.get_center()
	# Bei hoch bauenden Griffen die Seitenränder beschneiden, ohne das
	# Seitenverhältnis der Silhouette oder die Pixeldichte zu ändern.
	vp.size.x = clampi(ceili(176.0*box.size.z*1.1/(box.size.y*1.15)),1,352)
	var kam := Camera3D.new()
	kam.projection = Camera3D.PROJECTION_ORTHOGONAL
	kam.size = maxf(box.size.z * 1.1 * vp.size.y / vp.size.x, box.size.y * 1.15)
	vp.add_child(kam)
	kam.look_at_from_position(mitte + Vector3(2.0, 0, 0), mitte)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	_bilder[i] = vp.get_texture()
	waffe.queue_free()
	kam.queue_free()
