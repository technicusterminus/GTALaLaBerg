extends Control
## Die Matchuhr hält auch Einblendungen während einer Spielpause an.
## Kein eigener Eingabefokus und keine Abhängigkeit von der Stadtanzeige.

const FARBEN := [Color("53efd5"), Color("ffa05d")]
const DUNKEL := Color("0d1925")
const HELL := Color("fff9e9")
const GRAU := Color("a6b8bf")
const GRUEN := Color("9cf263")
const FENSTER := 0.045

var _spiel
var _kamera: Camera3D
var _platz: Node3D
var _namen := ["", ""]
var _nummern := PackedInt32Array()
var _treffer := -1
var _wert := 0
var _seit := 0.0
var _mass := 1.0
var _tafel := StyleBoxFlat.new()
var _leiste := StyleBoxFlat.new()


func richte_ein(spiel, kamera: Camera3D, platz: Node3D, menschen: Array) -> void:
	_spiel = spiel
	_kamera = kamera
	_platz = platz
	_nummern.resize(_spiel.feld.size())
	for i in _nummern.size():
		_nummern[i] = menschen.find(i)+1
	_treffer = -1
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for stil: StyleBoxFlat in [_tafel, _leiste]:
		stil.bg_color = Color("0d1925f2")
		stil.set_corner_radius_all(8)
		stil.set_border_width_all(1)
		stil.border_color = Color("ffffff30")
		stil.shadow_color = Color("07131b60")
		stil.shadow_size = 3
		stil.shadow_offset = Vector2(0, 2)
	for team in 2:
		var plaetze := PackedStringArray()
		for i in _spiel.feld.size():
			if _spiel.feld[i].team != team:
				continue
			var nr := _nummern[i]
			plaetze.append("S%d" % nr if nr else "KI")
		var name_team := " + ".join(plaetze)
		_namen[team] = name_team.replace("S", "SPIELER ") if plaetze.size() == 1 else name_team
	queue_redraw()


func punkt(team: int, wert: int) -> void:
	if _spiel == null:
		return
	_treffer = team
	_seit = _spiel.spielzeit
	_wert = wert
	queue_redraw()


func _process(_delta: float) -> void:
	if _spiel != null and is_visible_in_tree():
		queue_redraw()


func _text(mitte: Vector2, breite: float, zeichen: String, grad: float, farbe: Color) -> void:
	var schrift := ThemeDB.fallback_font
	var groesse := maxi(9, roundi(grad * _mass))
	var y := (schrift.get_ascent(groesse) - schrift.get_descent(groesse)) * 0.5
	var anfang := (mitte + Vector2(-breite*0.5, y)).round()
	draw_string(schrift, anfang, zeichen, HORIZONTAL_ALIGNMENT_CENTER, breite, groesse, farbe)


func _draw() -> void:
	if _spiel == null or not is_instance_valid(_kamera) or not is_instance_valid(_platz):
		return
	if size.x < 1 or size.y < 1 or _nummern.size() != _spiel.feld.size():
		return
	_mass = minf(size.x / 454.0, clampf(size.y / 840.0, 0.72, 1.6))
	var marken: Array[Vector2] = []
	for i in _spiel.feld.size():
		var akteur = _spiel.feld[i]
		var farbe: Color = FARBEN[akteur.team]
		var nr := _nummern[i]
		var ort: Vector3 = akteur.ort
		var stand := _platz.to_global(Vector3(ort.x, 0.02, ort.z))
		if _kamera.is_position_behind(stand):
			continue
		var fuss := _kamera.unproject_position(stand)
		if nr or _spiel.besitz == i:
			_laufmarke(stand, fuss, akteur.blick, farbe, nr > 0)
		if nr == 0:
			continue
		var kopf := _kamera.unproject_position(_platz.to_global(ort + Vector3.UP*2.15))
		kopf.y = maxf(90.0*_mass, kopf.y)
		# Bei engem Verteidigen beide Rückennummern lesbar lassen.
		for andere in marken:
			if kopf.distance_to(andere) < 30.0*_mass:
				kopf.x = andere.x + (31.0 if kopf.x >= andere.x else -31.0)*_mass
		kopf.x = clampf(kopf.x, 16.0*_mass, size.x-16.0*_mass)
		marken.append(kopf)
		_nummer(kopf, nr, farbe, _spiel.besitz == i)
		if _spiel.besitz == i and akteur.aktion == "laden":
			_wurfanzeige(kopf, fuss, akteur.wurfzeit, farbe)
	_spielstand()


func _spielstand() -> void:
	var m := _mass
	var mitte := Vector2(size.x*0.5, 42*m).round()
	draw_style_box(_tafel, Rect2(mitte-Vector2(216,30)*m, Vector2(432,60)*m))
	var sek := floori(_spiel.spielzeit)
	_text(mitte-Vector2(0,9)*m, 86*m, "%02d:%02d" % [floori(sek/60.0), sek%60], 21, HELL)
	_text(mitte+Vector2(0,13)*m, 86*m, "BIS %d" % _spiel.ZIELPUNKTE, 13, GRAU)
	var besitz := -1
	var ereignis := "BALL"
	if _spiel.besitz >= 0:
		besitz = _spiel.feld[_spiel.besitz].team
	elif _spiel._einwurf >= 0:
		besitz = _spiel.feld[_spiel._einwurf].team
		ereignis = "EINWURF"
	elif _spiel._wurf and _spiel._zuvor >= 0:
		besitz = _spiel.feld[_spiel._zuvor].team
		ereignis = "WURF"
	elif _spiel._passziel >= 0:
		besitz = _spiel.feld[_spiel._passziel].team
		ereignis = "PASS"
	for team in 2:
		var farbe: Color = FARBEN[team]
		var seite := -1.0 if team == 0 else 1.0
		var pos := mitte + Vector2(seite*153,0)*m
		var punkte := mitte + Vector2(seite*78,0)*m
		var trenn := mitte + Vector2(seite*45,0)*m
		var rand := mitte + Vector2(seite*211,0)*m
		draw_line(trenn-Vector2(0,19)*m, trenn+Vector2(0,19)*m, Color("ffffff42"), 1.0)
		draw_line(rand-Vector2(0,21)*m, rand+Vector2(0,21)*m, farbe, 5*m)
		var seit: float = _spiel.spielzeit-_seit
		var jubel := team == _treffer and seit >= 0.0 and seit < 1.05
		var puls := sin(PI*clampf(seit/0.32,0,1)) if jubel else 0.0
		_text(punkte, 62*m, str(_spiel.punkte[team]), 34+5*puls, farbe if jubel else HELL)
		_text(pos-Vector2(0,10)*m, 102*m, _namen[team], 16, farbe)
		var status := "ABWEHR" if besitz != -1 else "BALL FREI"
		if jubel:
			status = "+%d PUNKT" % _wert if _wert == 1 else "+%d PUNKTE" % _wert
		elif besitz == team:
			status = ereignis
			if _spiel.besitz >= 0:
				_ball(pos + Vector2(-23,12)*m)
				pos.x += 8*m
		_text(pos+Vector2(0,12)*m, 98*m, status, 13, HELL if jubel or besitz == team else GRAU)


func _ball(mitte: Vector2) -> void:
	var r := 6.5*_mass
	draw_circle(mitte,r,FARBEN[1],true,-1,true)
	draw_line(mitte-Vector2.RIGHT*r, mitte+Vector2.RIGHT*r, DUNKEL, _mass)
	draw_line(mitte-Vector2.UP*r, mitte+Vector2.UP*r, DUNKEL, _mass)
	for s in [-1,1]:
		var winkel := PI if s == 1 else 0.0
		draw_arc(mitte+Vector2(s*r*1.35,0),r*0.86,winkel-0.8,winkel+0.8,8,DUNKEL,_mass,true)


func _nummer(mitte: Vector2, nr: int, farbe: Color, ball: bool) -> void:
	var m := _mass
	draw_circle(mitte, 14*m, DUNKEL, true, -1, true)
	draw_circle(mitte, 11*m, farbe, true, -1, true)
	_text(mitte, 22*m, str(nr), 16, DUNKEL)
	if ball:
		_ball(mitte+Vector2(14,-7)*m)


func _laufmarke(stand: Vector3, fuss: Vector2, blick: Vector3, farbe: Color, mensch: bool) -> void:
	# Die Ellipse folgt der Perspektive und der leichten Neigung des Platzes.
	var quer := _kamera.unproject_position(stand+_platz.global_basis.x*0.49)-fuss
	var tief := _kamera.unproject_position(stand+_platz.global_basis.z*0.49)-fuss
	var ring := PackedVector2Array()
	for i in 25:
		var winkel := TAU*float(i)/24.0
		ring.append(fuss+quer*cos(winkel)+tief*sin(winkel))
	draw_polyline(ring, Color("0d1925a0"), 5*_mass, true)
	draw_polyline(ring, farbe, (2.6 if mensch else 1.4)*_mass, true)
	if mensch:
		var richtung := (quer*blick.x + tief*blick.z).normalized()
		var seitlich := richtung.orthogonal()*6*_mass
		var spitze := fuss + (quer*blick.x+tief*blick.z)*1.25
		draw_colored_polygon(PackedVector2Array([spitze-seitlich,spitze+richtung*8*_mass,spitze+seitlich]),farbe)


func _wurfanzeige(kopf: Vector2, fuss: Vector2, zeit: float, farbe: Color) -> void:
	var m := _mass
	var mitte := kopf + Vector2.UP*39*m
	if mitte.y < 96*m:
		mitte.y = minf(fuss.y+37*m, size.y-24*m)
	mitte.x = clampf(mitte.x,86*m,size.x-86*m)
	var optimal: float = _spiel.OPTIMUM
	var jetzt := absf(zeit-optimal) <= FENSTER
	var text := "JETZT!" if jetzt else ("ZU SPÄT" if zeit>optimal else "WURF")
	draw_style_box(_leiste, Rect2(mitte-Vector2(79,20)*m,Vector2(158,40)*m))
	_text(mitte-Vector2(0,7)*m,146*m,text,14,GRUEN if jetzt else HELL)
	var start := mitte+Vector2(-69,4)*m
	var breite := 138*m
	var ende := optimal*1.5
	var x := breite*minf(1,zeit/ende)
	draw_rect(Rect2(start,Vector2(breite,9*m)), Color("405267"))
	draw_rect(Rect2(start,Vector2(x,9*m)), farbe)
	draw_rect(Rect2(start+Vector2.RIGHT*breite*(optimal-FENSTER)/ende,Vector2(breite*2*FENSTER/ende,9*m)), GRUEN)
	var zeiger := start+Vector2(x,0)
	draw_line(zeiger-Vector2(0,3)*m,zeiger+Vector2(0,12)*m,DUNKEL,5*m)
	draw_line(zeiger-Vector2(0,3)*m,zeiger+Vector2(0,12)*m,HELL,2.5*m)
