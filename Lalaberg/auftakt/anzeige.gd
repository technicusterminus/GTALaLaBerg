extends Control

const TINTE := Color("16282b")
const DUNKEL := Color("102327f2")
const HELL := Color("fff3dc")
const GOLD := Color("ffc06f")
const LINDE := Color("acd9ba")
const ROST := Color("a13d2a")
const FARBEN := [Color("ffbf76"),Color("e79376"),Color("a7d6c6"),Color("dec3eb")]
var normal := SystemFont.new()
var fett := SystemFont.new()
var hand := SystemFont.new()
var welt
var pad := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	for s: SystemFont in [normal,fett]:
		s.font_names=PackedStringArray(["Segoe UI","Noto Sans","Arial"])
	fett.font_weight=700
	hand.font_names=PackedStringArray(["Georgia","Noto Serif","DejaVu Serif"])
	hand.font_italic=true

func _tafel(x: float,y: float,b: float,h: float,c: Color,r: int=13) -> void:
	var box:=StyleBoxFlat.new()
	box.bg_color=c
	box.set_corner_radius_all(r)
	draw_style_box(box,Rect2(x,y,b,h))

func _schrift(x: float,y: float,t: String,g: int,c:=HELL,font: Font=null,mitte:=false) -> void:
	if not font: font=normal
	if mitte: x-=font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,g).x/2
	draw_string(font,Vector2(x,y),t,HORIZONTAL_ALIGNMENT_LEFT,-1,g,c)

func _taste(x: float,y: float,t: String) -> void:
	_tafel(x,y,34,32,GOLD,7)
	_schrift(x+17,y+24,t,20,TINTE,fett,true)

func _draw() -> void:
	if not welt or not welt.bereit: return
	var b:=size.x
	var h:=size.y
	var w=welt
	var u:=int(w.uhr)
	var jetzt:="%02d:%02d" % [6+u/3600,(u/60)%60]
	var offen: bool=w.phase==w.S.WAHL
	_tafel(30,26,407,88,DUNKEL)
	_tafel(42,38,64,64,ROST,10)
	_schrift(74,79,"102",28,HELL,fett,true)
	_schrift(124,59,"B E S E N R E I N    /    01",16,GOLD,fett)
	_schrift(124,92,w.raumname(),25,HELL,fett)
	_tafel(b-262,26,232,88,DUNKEL)
	var farbe:=GOLD if offen else LINDE
	draw_arc(Vector2(b-222,70),24,-PI/2,1.5*PI,60,Color("586a66"),4,true)
	draw_arc(Vector2(b-222,70),24,-PI/2,-PI/2+TAU*(clampf((1080.0-u)/120.0,0.0,1.0) if offen else 1.0),60,farbe,4,true)
	draw_line(Vector2(b-222,70),Vector2(b-222,55),farbe,3,true)
	draw_line(Vector2(b-222,70),Vector2(b-210,77),farbe,3,true)
	_schrift(b-182,67,jetzt+" Uhr",24,HELL,fett)
	_schrift(b-182,94,"Hauskasse  %d €" % w.geld,18,farbe,fett)
	if offen:
		var rest:=maxi(0,1080-u)
		_tafel(b/2-164,31,328,47,DUNKEL,23)
		_schrift(b/2,62,"Werkbus fährt in %d:%02d" % [rest/60,rest%60],22,GOLD if rest>15 else Color("ff886b"),fett,true)
	if w.buch:
		_buch(b/2,h/2)
		return
	if w.neustart:
		_tafel(b/2-340,h/2-94,680,188,DUNKEL,18)
		_schrift(b/2,h/2-29,"Diesen Morgen neu beginnen?",32,HELL,fett,true)
		_schrift(b/2,h/2+11,"Der bisherige Spielstand der 102 wird ersetzt.",22,HELL,normal,true)
		_schrift(b/2,h/2+60,("A  Neu beginnen     ·     B  Zurück" if pad else "Enter  Neu beginnen     ·     Esc  Zurück"),21,GOLD,fett,true)
		return
	var z: Vector3=w.ziel()
	if z.is_finite() and w.kamera.is_position_in_frustum(z):
		var p: Vector2=w.kamera.unproject_position(z)
		p.y+=sin(Time.get_ticks_msec()*0.004)*3
		var col:=GOLD if w.aktiv_passt() else HELL
		var punkte:=PackedVector2Array([p+Vector2(-13,-9),p+Vector2(0,0),p+Vector2(13,-9)])
		draw_polyline(punkte,DUNKEL,9,true)
		draw_polyline(punkte,col,5,true)
	if w.redezeit>0 and w.satz!="":
		var breite:=minf(b-120,normal.get_string_size(w.satz,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+160)
		var xx:=(b-breite)/2
		_tafel(xx,h-201,breite,51,DUNKEL,9)
		_schrift(xx+18,h-168,w.stimme,21,GOLD,fett)
		_schrift(xx+123,h-168,w.satz,22,HELL,normal)
	_tafel(30,h-125,b-60,99,DUNKEL)
	var x:=49.0
	for i in 4:
		var ist: bool=w.aktiv==i
		_tafel(x,h-106,124,60,FARBEN[i] if ist else Color("294045"),9)
		_schrift(x+62,h-69,(str(i+1)+"  " if not pad else "")+w.NAMEN[i],21,TINTE if ist else HELL,fett,true)
		x+=132
	draw_line(Vector2(x+8,h-104),Vector2(x+8,h-48),Color("596b6a"),1.2)
	x+=32
	var tun: String=w.aktion()
	var hilfe: String=w.hilfe(pad)
	var platz:=b-x-72
	var groesse:=mini(26,int(26.0*platz/maxf(1.0,fett.get_string_size(tun,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x)))
	_schrift(x,h-83,tun,groesse,HELL,fett)
	_schrift(x,h-50,hilfe,19,LINDE if w.aktiv_passt() else GOLD,normal)
	var t: String="LB/RB  Wechsel      Y  Buch      Menü  Neustart" if pad else "Tab  Wechsel      B  Küchenbuch      N  Neustart"
	_tafel(b-466,126,436,39,Color("102327dd"),9)
	_schrift(b-248,152,t,17,HELL,fett,true)

func _buch(x: float,y: float) -> void:
	var w=welt
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.03,0.09,0.09,0.48))
	_tafel(x-494,y-281,988,562,Color("6d3e2d"),22)
	_tafel(x-477,y-267,954,531,HELL)
	draw_line(Vector2(x,y-265),Vector2(x,y+263),Color("d4bd9f"),4)
	_schrift(x-438,y-205,"Bürgermeister-Dr.-Hartmann-Str. 102",20,ROST,fett)
	_schrift(x-438,y-149,"Das erste Frühstück",34,TINTE,fett)
	for i in 4:
		draw_line(Vector2(x-432,y-72+i*54),Vector2(x-46,y-72+i*54),Color("d5bd9d"),1)
		_schrift(x-410+(i%2)*18,y-86+i*54,["Zenta","3. links","Weich","Salz extra"][i],32,[ROST,TINTE,Color("30604d"),Color("5a4352")][i],[hand,fett,hand,normal][i])
	_schrift(x-431,y+175,"Hauskasse     %d €" % w.geld,28,TINTE,fett)
	_schrift(x-431,y+219,"Frühfahrt  +12 €     ·     Reparaturziel  60 €",18,ROST,fett)
	_schrift(x+40,y-201,"Rückseite",34,TINTE,hand)
	var zeilen: Array=w.rueckseite()
	for i in zeilen.size():
		_schrift(x+39,y-128+i*43,zeilen[i],24,TINTE,hand)
	_schrift(x+39,y+168,"Gespeichert" if w.gespeichert else "Spielstand nicht gespeichert",19,ROST,fett)
	_schrift(x+39,y+215,"Y  Schließen" if pad else "B  Schließen     ·     N  Neu beginnen",20,TINTE,fett)
