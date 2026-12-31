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
var nachbarn:=false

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

func _gespraech(r) -> void:
	if r.seit<0.42 or r.seit>r.DAUER-0.48: return
	var wer=r.sprecher()
	var kamera:=get_viewport().get_camera_3d()
	var kopf:Vector3=wer.modell.global_position+Vector3.UP*1.72
	if not kamera or not kamera.is_position_in_frustum(kopf): return
	var punkt:=kamera.unproject_position(kopf)
	var zeile:String=r.text[r.teil()]
	var farbe:=LINDE if r.teil()==1 else GOLD
	var ort:float=size.y-225
	var breite:=maxf(385,normal.get_string_size(zeile,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x+52)
	var x:=(size.x-breite)*0.5
	_tafel(x,ort,breite,83,DUNKEL,14)
	_schrift(x+22,ort+29,wer.person.name+"  ·  "+wer.person.beruf,19,farbe,fett)
	_schrift(x+22,ort+63,zeile,24,HELL)
	for i in 3:
		draw_circle(Vector2(x+breite-57+14*i,ort+22),4,farbe if i==r.teil() else Color("506568"))
	# Die Markierung verbindet die Stimme mit der Figur, ohne Gesichter
	# zu verdecken oder über die Karte und das Ziel zu zeichnen.
	if punkt.y<142 or punkt.y>ort-10 or (welt.frei.aktiv and punkt.x<325 and punkt.y<418): return
	_tafel(punkt.x-20,punkt.y-28,40,23,DUNKEL,10)
	for i in 3:
		var halb:=3.6+2.6*sin(r.seit*11.0+2.25*i)
		var pos:=punkt+Vector2((i-1)*8,-16)
		draw_line(pos-Vector2.UP*halb,pos+Vector2.UP*halb,farbe,3,true)

func _umsehen() -> void:
	var kamera:=get_viewport().get_camera_3d()
	var belegt:Array[Rect2]=[]
	var hier:Vector3=welt.frei.wagen.global_position if welt.frei.aktiv else welt.figuren[welt.aktiv].global_position
	for g in welt.alltag.wege:
		if g.modell.global_position.distance_squared_to(hier)>14*14: continue
		var kopf:Vector3=g.modell.global_position+Vector3.UP*1.83
		if not kamera.is_position_in_frustum(kopf): continue
		var p:=kamera.unproject_position(kopf)
		if p.x<150 or p.x>size.x-150 or p.y<238 or p.y>size.y-245: continue
		if welt.frei.aktiv and p.x<454 and p.y<490: continue
		var feld:=Rect2(p.x-139,p.y-68,278,62)
		var verdeckt:=false
		for alt in belegt:
			if feld.intersects(alt): verdeckt=true
		if verdeckt: continue
		belegt.append(feld.grow(10))
		_tafel(feld.position.x,feld.position.y,278,62,DUNKEL,12)
		_schrift(p.x,p.y-43,g.person.name+" · "+g.person.beruf,17,GOLD,fett,true)
		_schrift(p.x,p.y-19,"Im Gespräch" if g.partner!=null else g.person.taetigkeit(),18,HELL,normal,true)
		if belegt.size()>=3: break

func _draw() -> void:
	if not welt or not welt.bereit: return
	var b:=size.x
	var h:=size.y
	var w=welt
	var frei:bool=w.freie_stadt()
	var u:=int(w.alltag.minute*60) if frei else int(w.uhr)
	var jetzt:="%02d:%02d" % [((0 if frei else 6)+u/3600)%24,(u/60)%60]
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
	_schrift(b-182,67,jetzt+(":%02d" % (u%60) if w.phase==w.S.FAHRT else (" Stadtzeit" if frei else " Uhr")),20 if frei else 24,HELL,fett)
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
	if w.phase==w.S.FAHRT:
		var k=w.linie
		var rueck: bool=k.teil>5 or (k.teil==5 and k.modus in [k.EINSTIEG,k.BEREIT,k.ZU] and w.uhr>=1080)
		var ab:=5 if rueck else 0
		var zielname:="Moosrain" if rueck else "Eisenried"
		var rest: float=k.marken[ab+5]-k.meter
		_tafel(b/2-243,25,486,88,DUNKEL)
		_schrift(b/2-216,58,"26   "+zielname,22,GOLD,fett)
		_schrift(b/2+74,58,"%.2f km" % (rest/1000),22,HELL,fett)
		var x1:=b/2-213
		var anteil: float=(k.meter-k.marken[ab])/(k.marken[ab+5]-k.marken[ab])
		draw_line(Vector2(x1,87),Vector2(x1+426,87),Color("64726c"),5,true)
		draw_line(Vector2(x1,87),Vector2(x1+426*anteil,87),GOLD,5,true)
		for i in range(ab,ab+6):
			var q: float=(k.marken[i]-k.marken[ab])/(k.marken[ab+5]-k.marken[ab])
			draw_circle(Vector2(x1+426*q,87),5.5,HELL if q<=anteil else LINDE)
		draw_circle(Vector2(x1+426*anteil,87),9,GOLD)
	elif w._raum()==w.BUS and w.tritt<=0 and w.phase!=w.S.WAHL:
		var p: Vector3=w.frei.wagen.position if w.frei.aktiv else w.figuren[w.aktiv].position
		var zielort: Vector3=w._tipport()
		var delta: Vector3=zielort-p
		var vor: Vector3=-w.kamera.global_basis.z
		var a:=atan2(delta.dot(w.kamera.global_basis.x),delta.dot(vor))
		var richtung:=Vector2(sin(a),-cos(a))
		var m:=Vector2(b/2-102,62)
		_tafel(b/2-136,31,272,61,DUNKEL)
		draw_colored_polygon(PackedVector2Array([m+richtung*19,m-richtung*13+richtung.orthogonal()*11,m-richtung*6,m-richtung*13-richtung.orthogonal()*11]),GOLD)
		var ort: String="Zeituhr" if w.phase==w.S.TOR else ("Bus" if w.phase==w.S.RUECKWEG else "Haus 102")
		_schrift(b/2-72,70,ort+"   %d m" % roundi(delta.length()),20,HELL,fett)
		if w.frei.aktiv: _karte(p,w.frei.wagen.global_rotation.y)
	var z: Vector3=w.ziel()
	if z.is_finite() and w.kamera.is_position_in_frustum(z):
		var p: Vector2=w.kamera.unproject_position(z)
		p.y+=sin(Time.get_ticks_msec()*0.004)*3
		var col:=GOLD if w.aktiv_passt() else HELL
		var punkte:=PackedVector2Array([p+Vector2(-13,-9),p+Vector2(0,0),p+Vector2(13,-9)])
		draw_polyline(punkte,DUNKEL,9,true)
		draw_polyline(punkte,col,5,true)
	if frei and nachbarn and w.redezeit<=0: _umsehen()
	if w.redezeit>0 and w.satz!="":
		var breite:=minf(b-120,normal.get_string_size(w.satz,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+160)
		var xx:=(b-breite)/2
		_tafel(xx,h-201,breite,51,DUNKEL,9)
		_schrift(xx+18,h-168,w.stimme,21,GOLD,fett)
		_schrift(xx+123,h-168,w.satz,22,HELL,normal)
	elif frei and w.alltag.unterhaltung:
		_gespraech(w.alltag.unterhaltung)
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
	if frei:
		_tafel(b-242,174,212,37,DUNKEL,10)
		var taste:="←" if pad else "H"
		_schrift(b-136,199,taste+("   Namen ausblenden" if nachbarn else "   Wer ist hier?"),17,GOLD if nachbarn else LINDE,fett,true)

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

func _karte(p: Vector3,drehung: float) -> void:
	# Der Ausschnitt folgt dem Wagen. Alle Linien stammen aus dem Straßennetz.
	var ursprung:=Vector2(47,159)
	var mitte:=ursprung+Vector2(132,106)
	_tafel(ursprung.x-9,ursprung.y-9,282,260,DUNKEL)
	var ort:=Vector2(p.x,p.z)
	var halbe:=Vector2(132,106)
	draw_set_transform(mitte)
	var k:=0.29
	var laa:=(-1500-p.x)*k
	if absf(laa)<121:
		draw_line(Vector2(laa,-106),Vector2(laa,106),Color("457584"),22.5)
	for z: float in welt.STADT.ACHSEN:
		var y: float=(z-p.z)*k
		if absf(y)>halbe.y: continue
		draw_line(Vector2(maxf(-132,(-2010-p.x)*k),y),Vector2(minf(132,(220-p.x)*k),y),Color("c4b998"),4)
	for x: float in welt.STADT.QUER:
		var q: float=(x-p.x)*k
		if absf(q)>halbe.x or p.z< -714: continue
		draw_line(Vector2(q,maxf(-106,(-346.14-p.z)*k)),Vector2(q,minf(106,(333.86-p.z)*k)),Color("c4b998"),4)
	var linie:=PackedVector2Array()
	for i in range(-102,105,4):
		var s: float=-p.z-6.14-i/k
		if s<340 or s>5150: continue
		var x: float=(welt.Kurs.achse(s)-p.x)*k
		if absf(x)<=132: linie.append(Vector2(x,i))
	if linie.size()>=2: draw_polyline(linie,GOLD,4,true)
	for s: float in [4530,4780,5070]:
		var y:=(-s-6.14-p.z)*k
		if absf(y)<106 and absf(p.x+1200)<244:
			var q:=(-1200-p.x)*k
			draw_line(Vector2(q-37,y),Vector2(q+37,y),Color("c4b998"),4)
	var haus: Vector2=(Vector2(3.45,4.75)-ort)*k
	if absf(haus.x)<120 and absf(haus.y)<100: draw_circle(haus,7,GOLD)
	var v:=Vector2(-sin(drehung),-cos(drehung))
	draw_colored_polygon(PackedVector2Array([v*14,-v*9+v.orthogonal()*9,-v*4,-v*9-v.orthogonal()*9]),Color("50e5cb"))
	_schrift(112,-84,"N",16,HELL,fett)
	_schrift(-122,133,"Eisenried  ↑    ·    Torberg  ←",17,HELL,fett)
	draw_set_transform(Vector2.ZERO)
