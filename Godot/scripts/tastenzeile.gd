extends Control
## Eine Textzeile mit gezeichneten Tastensymbolen: "{einsteigen} aussteigen   {karte} Navi".
## Die Symbole kommen von Gamepad.zeichen(): Tastenkappe, Xbox- oder PlayStation-Knopf, je nach
## Geraet in der Hand. Alles gezeichnet, keine Bilder.

const FARBEN := {"A": Color("6cc04a"), "B": Color("e0473c"), "X": Color("3f8fe0"), "Y": Color("f0b428"),
	"ps_kreuz": Color("8db4ee"), "ps_kreis": Color("ee7f86"), "ps_quadrat": Color("e39ad0"), "ps_dreieck": Color("62d0b0")}

var text := "":
	set(wert):
		if wert != text:
			text = wert
			_zerlege()
var groesse := 20
var mittig := true
var _teile: Array = []          ## [istSymbol, Text, Breite]
var _breite := 0.0
var _stand := -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	# Geraetewechsel: dieselbe Zeile mit anderen Symbolen.
	if _stand != Gamepad.wechsel:
		_zerlege()


func _zerlege() -> void:
	_stand = Gamepad.wechsel
	_teile.clear()
	_breite = 0.0
	var rest := text
	while rest != "":
		var auf := rest.find("{")
		var zu := rest.find("}", auf)
		if auf < 0 or zu < 0:
			_fuege(false, rest)
			break
		if auf > 0:
			_fuege(false, rest.left(auf))
		_fuege(true, Gamepad.zeichen(rest.substr(auf + 1, zu - auf - 1)))
		rest = rest.substr(zu + 1)
	custom_minimum_size = Vector2(_breite, groesse * 1.6)
	queue_redraw()


func _fuege(symbol: bool, wort: String) -> void:
	var b := _textbreite(wort, groesse)
	if symbol:
		var rund := FARBEN.has(wort) or wort.begins_with("stick_") or wort.begins_with("kreuz_") or wort.begins_with("bild_")
		b = groesse * 1.45 if rund else maxf(groesse * 1.45, _textbreite(wort, int(groesse * 0.82)) + groesse * 0.8)
	_teile.append([symbol, wort, b])
	_breite += b


static func _textbreite(wort: String, g: int) -> float:
	return ThemeDB.fallback_font.get_string_size(wort, HORIZONTAL_ALIGNMENT_LEFT, -1, g).x


func _draw() -> void:
	var schrift := ThemeDB.fallback_font
	var x := (size.x - _breite) * 0.5 if mittig else 0.0
	var mitte := size.y * 0.5
	var grund := mitte + (schrift.get_ascent(groesse) - schrift.get_descent(groesse)) * 0.5
	for t: Array in _teile:
		if t[0]:
			_symbol(t[1], Vector2(x + t[2] * 0.5, mitte), t[2])
		else:
			draw_string_outline(schrift, Vector2(x, grund), t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, groesse, 6, Color(0, 0, 0, 0.85))
			draw_string(schrift, Vector2(x, grund), t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, groesse, Color.WHITE)
		x += t[2]


func _symbol(wort: String, m: Vector2, b: float) -> void:
	var r := groesse * 0.64
	if FARBEN.has(wort):
		draw_circle(m, r + 1.5, Color(0, 0, 0, 0.75), true, -1, true)
		draw_circle(m, r, Color("20242c"), true, -1, true)
		draw_arc(m, r - 1.0, 0, TAU, 32, (FARBEN[wort] as Color).darkened(0.15), 1.6, true)
		_knopfbild(wort, m, r * 0.46)
	elif wort.begins_with("stick_"):
		draw_circle(m, r + 1.5, Color(0, 0, 0, 0.75), true, -1, true)
		draw_circle(m, r, Color("3a404b"), true, -1, true)
		draw_arc(m, r * 0.96, 0, TAU, 32, Color(1, 1, 1, 0.75), 1.5, true)
		draw_circle(m, r * 0.66, Color("555d6b"), true, -1, true)
		_mittig(wort.trim_prefix("stick_"), m, int(groesse * 0.72))
	elif wort.begins_with("kreuz_"):
		_kreuz(wort.trim_prefix("kreuz_"), m, r)
	elif wort.begins_with("bild_"):
		# Xbox: "Ansicht" (zwei Fenster) und "Menue" (drei Striche) tragen Bilder statt Woerter.
		draw_circle(m, r + 1.5, Color(0, 0, 0, 0.75), true, -1, true)
		draw_circle(m, r, Color("3a404b"), true, -1, true)
		draw_arc(m, r * 0.96, 0, TAU, 32, Color(1, 1, 1, 0.75), 1.5, true)
		if wort == "bild_menue":
			for i in 3:
				var y := (i - 1) * r * 0.36
				draw_line(m + Vector2(-r * 0.45, y), m + Vector2(r * 0.45, y), Color.WHITE, 1.8, true)
		else:
			var f := Vector2(r * 0.72, r * 0.56)
			draw_rect(Rect2(m + Vector2(-r * 0.5, -r * 0.45), f), Color.WHITE, false, 1.6, true)
			draw_rect(Rect2(m + Vector2(-r * 0.2, -r * 0.1), f), Color("3a404b"))
			draw_rect(Rect2(m + Vector2(-r * 0.2, -r * 0.1), f), Color.WHITE, false, 1.6, true)
	else:
		var pad: bool = Gamepad.aktiv
		var kasten := StyleBoxFlat.new()
		kasten.bg_color = Color("3a404b") if pad else Color("f2f1ec")
		kasten.border_color = Color(1, 1, 1, 0.75) if pad else Color("8c8a83")
		kasten.set_border_width_all(1)
		kasten.border_width_bottom = 1 if pad else 3
		kasten.set_corner_radius_all(int(groesse * (0.34 if pad else 0.22)))
		kasten.shadow_color = Color(0, 0, 0, 0.5)
		kasten.shadow_size = 2
		draw_style_box(kasten, Rect2(m.x - b * 0.5 + 2, m.y - r, b - 4, r * 2.0))
		_mittig(wort, m, int(groesse * 0.82), Color.WHITE if pad else Color("1b1d22"))


func _mittig(wort: String, m: Vector2, g: int, farbe := Color.WHITE) -> void:
	var schrift := ThemeDB.fallback_font
	draw_string(schrift, m + Vector2(-_textbreite(wort, g) * 0.5, (schrift.get_ascent(g) - schrift.get_descent(g)) * 0.5),
			wort, HORIZONTAL_ALIGNMENT_LEFT, -1, g, farbe)


func _knopfbild(wort: String, m: Vector2, r: float) -> void:
	var f: Color = FARBEN[wort]
	match wort:
		"ps_kreuz":
			draw_line(m + Vector2(-r, -r), m + Vector2(r, r), f, 2.2, true)
			draw_line(m + Vector2(-r, r), m + Vector2(r, -r), f, 2.2, true)
		"ps_kreis":
			draw_arc(m, r * 1.12, 0, TAU, 28, f, 2.2, true)
		"ps_quadrat":
			draw_rect(Rect2(m - Vector2.ONE * r, Vector2.ONE * r * 2.0), f, false, 2.2, true)
		"ps_dreieck":
			var p := PackedVector2Array()
			for i in 4:
				p.append(m + Vector2(0, r * 0.15) + Vector2.UP.rotated(i * TAU / 3.0) * r * 1.25)
			draw_polyline(p, f, 2.2, true)
		_:
			_mittig(wort, m, int(groesse * 0.86), f.lightened(0.2))


## Steuerkreuz; die gemeinte Richtung leuchtet (auch zwei: "hoch_runter").
func _kreuz(richtung: String, m: Vector2, r: float) -> void:
	var b := r * 0.62
	draw_rect(Rect2(m.x - r - 1.5, m.y - b * 0.5 - 1.5, r * 2 + 3, b + 3), Color(0, 0, 0, 0.75))
	draw_rect(Rect2(m.x - b * 0.5 - 1.5, m.y - r - 1.5, b + 3, r * 2 + 3), Color(0, 0, 0, 0.75))
	draw_rect(Rect2(m.x - r, m.y - b * 0.5, r * 2, b), Color("555d6b"))
	draw_rect(Rect2(m.x - b * 0.5, m.y - r, b, r * 2), Color("555d6b"))
	var arme := {"hoch": Vector2.UP, "runter": Vector2.DOWN, "links": Vector2.LEFT, "rechts": Vector2.RIGHT}
	for name: String in arme:
		if name in richtung.split("_"):
			var a: Vector2 = arme[name]
			var q := Vector2(-a.y, a.x)
			draw_colored_polygon(PackedVector2Array([m + a * r, m + a * r * 0.38 + q * b * 0.5,
					m + a * r * 0.38 - q * b * 0.5]), Color.WHITE)
