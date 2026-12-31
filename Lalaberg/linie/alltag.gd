extends Node3D
## Kleine Wege im Viertel und durchgehende Radrouten. Nur die nächsten
## Personen bekommen Modelle. Fernere Wege folgen weiter derselben Uhr.
const Stadt:=preload("res://linie/stadt.gd")
const Kurs:=preload("res://linie/kurs.gd")
const Flaneur:=preload("res://linie/flaneur.gd")
const Radler:=preload("res://linie/radler.gd")
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const Y:=Vector3.UP
const MITTE:=-6.14
const BLOCK:=100.0
const LEUTE:=44
const RAEDER:=16

class Weg:
	var start:Vector3
	var ende:Vector3
	var dauer:float
	var pause:float
	var phase:float
	var geste:int
	var abstand:float
	var modell:Flaneur
	var paar:=false

class Runde:
	var kurve:Curve3D
	var laenge:float
	var tempo:float
	var abstand:float
	var plaetze:Array=[]

class Tour:
	var runde:Runde
	var index:int
	var phase:float
	var verzug:=0.0
	var tempo:float
	var abstand:float
	var modell:Radler

var zeit:=0.0
var gehende:=0
var fahrende:=0
var gespraeche:=0
var wege:Array[Weg]=[]
var touren:Array[Tour]=[]
var _viertel:Dictionary={}
var _runden:Array[Runde]=[]
var _frei:Array[Flaneur]=[]
var _raeder:Array[Radler]=[]
var _zufall:=RandomNumberGenerator.new()
var _sicht:=Vector3.INF
var _neu:=0.0
var _wagen:Vector3
var _spieler:Vector3

func aufbauen() -> void:
	_zufall.seed=26102
	_gehwege()
	_radwege()
	for i in LEUTE+RAEDER:
		var rad:=i>=LEUTE
		var m:Node3D=Radler.new() if rad else Flaneur.new()
		add_child(m)
		m.call("baue",i)
		m.visible=false
		if rad: _raeder.append(m as Radler)
		else: _frei.append(m as Flaneur)

func _exit_tree() -> void:
	# Die Radtouren und der Fahrplan verweisen wechselseitig aufeinander.
	for r in _runden: r.plaetze.clear()

func _zelle(ort:Vector3) -> Vector2i:
	return Vector2i(floori(ort.x/BLOCK),floori(ort.z/BLOCK))

func _weg(a:Vector3,b:Vector3,paar:=false) -> Weg:
	var g:=Weg.new()
	g.start=a
	g.ende=b
	g.paar=paar
	g.dauer=a.distance_to(b)/_zufall.randf_range(1.09,1.78)
	g.pause=_zufall.randf_range(2.4,6.1)
	g.phase=_zufall.randf_range(0,2*(g.dauer+g.pause))
	g.geste=_zufall.randi_range(1,2)
	var z:=_zelle(a.lerp(b,0.5))
	if not _viertel.has(z): _viertel[z]=[]
	_viertel[z].append(g)
	return g

func _treff(p:Vector3,achse:Vector3) -> void:
	var a:=p-achse*0.68
	var b:=p+achse*0.68
	_weg(a,b,true)
	_weg(b,a,true)

func _reihe(a:Vector3,b:Vector3,dichte:float) -> void:
	var n:=maxi(1,roundi(a.distance_to(b)/dichte))
	for i in n:
		var von:=a.lerp(b,(i+0.07)/n)
		var bis:=a.lerp(b,(i+0.93)/n)
		if _zufall.randi()%5==0 and von.distance_to(bis)>17:
			# Ein gemeinsamer Gang. Die zweite Person geht auf der Ladenseite.
			var versatz:=(bis-von).normalized().cross(Y)*0.46
			if absf(von.z-MITTE)>20 and absf(von.z)<350:
				var g:=_weg(von-versatz,bis-versatz)
				var h:=_weg(von+versatz,bis+versatz)
				h.phase=g.phase
				h.dauer=g.dauer
				h.pause=g.pause
				g.geste=3
				h.geste=3
				continue
		_weg(von,bis)

func _gehwege() -> void:
	# Gehstreifen zwischen der Lampenreihe und den Hecken. Die einzelnen
	# Wege enden vor den Querungen, den Haltestellen und den Hofzufahrten.
	for z:float in Stadt.ACHSEN:
		for i in range(1,Stadt.QUER.size()):
			var links:float=Stadt.QUER[i-1]+10
			var rechts:float=Stadt.QUER[i]-10
			for seite:float in [-1,1]:
				var y:=z+7.13*seite
				var a:=links
				var dichte:=21.0 if z==MITTE else 37.0
				if z==MITTE:
					for x:float in [-1135,-555,0]:
						if x<=a or x>=rechts: continue
						var rand:=47.0 if x==0 else 8.0
						_reihe(Vector3(a,0,y),Vector3(x-rand,0,y),dichte)
						a=x+rand
				_reihe(Vector3(a,0,y),Vector3(rechts,0,y),dichte)
	# Die Hausnummer 102 hat breite Platten und eigene Straßenmöbel.
	_reihe(Vector3(-46,0,1.85),Vector3(-10,0,1.85),18)
	_reihe(Vector3(9,0,1.06),Vector3(46,0,1.06),17)
	_reihe(Vector3(-45,0,-12.07),Vector3(-15,0,-12.07),17)
	_reihe(Vector3(10,0,-12.07),Vector3(45,0,-12.07),17)
	_treff(Vector3(-4.3,0,1.91),X)
	_treff(Vector3(-2,0,-12.21),X)
	for x:float in Stadt.QUER:
		for i in range(1,Stadt.ACHSEN.size()):
			var oben:float=Stadt.ACHSEN[i-1]+12
			var unten:float=Stadt.ACHSEN[i]-12
			for seite:float in [-1,1]:
				var p:float=x+7.11*seite
				if x==-1200 and i==1:
					_reihe(Vector3(p,0,-309),Vector3(p,0,unten),21)
				else:
					_reihe(Vector3(p,0,oben),Vector3(p,0,unten),32)
	# Bahnhofsplatz, Gärtnerei, Markt und Promenade.
	for x:float in [-1158,-1148,-1120,-1105]:
		_treff(Vector3(x,-0.05,4.2),X)
	_treff(Vector3(-551,-0.05,-17.2),X)
	_reihe(Vector3(-1833,-0.05,10),Vector3(-1736,-0.05,10),14)
	for x:float in [-1822,-1786,-1768]:
		_treff(Vector3(x,-0.05,13.7),X)
	for x:float in [-1543,-1457]:
		for i in range(1,Stadt.ACHSEN.size()):
			_reihe(Vector3(x,-0.05,Stadt.ACHSEN[i-1]+12),Vector3(x,-0.05,Stadt.ACHSEN[i]-12),27)
	# Am Fluss und zwischen den Höfen führt ein schmaler Kiesweg zur Schicht.
	for s in range(420,4370,50):
		if absf(s-2130)<65: continue
		_weg(_feld(s),_feld(s+44))
	_treff(Vector3(Kurs.achse(2121)-9.52,0,-2127.14),Z)
	_treff(Vector3(Kurs.achse(2139)+9.52,0,-2145.14),Z)
	for seite:float in [-1,1]:
		var x:=-1200+seite*6.49
		for grenzen:Vector2 in [Vector2(4410,4518),Vector2(4541,4770),Vector2(4790,4980),Vector2(5023,5060)]:
			_reihe(Vector3(x,0,-6.14-grenzen.x),Vector3(x,0,-6.14-grenzen.y),17)
		_treff(Vector3(x+seite*2.7,0,-4995),Z)
		_treff(Vector3(x+seite*2.7,0,-5019),Z)
	for s:float in [4530,4780,5070]:
		_reihe(Vector3(-1184,0,-s-12.14),Vector3(-1144,0,-s-12.14),19)

func _feld(s:float) -> Vector3:
	return Vector3(Kurs.achse(s)-7.54,-0.172,MITTE-s)

func _schleife(k:Curve3D,tempo:float,abstand:float) -> void:
	k.bake_interval=1.25
	var r:=Runde.new()
	r.kurve=k
	r.laenge=k.get_baked_length()
	r.tempo=tempo
	var n:=maxi(1,roundi(r.laenge/abstand))
	r.abstand=r.laenge/n
	for i in n:
		var rad:=Tour.new()
		rad.index=i
		rad.phase=r.abstand*(i+0.51+_zufall.randf_range(-0.26,0.26))
		rad.runde=r
		rad.tempo=tempo
		r.plaetze.append(rad)
	_runden.append(r)

func _punkt(k:Curve3D,x:float,z:float,h:=-0.14) -> void:
	k.add_point(Vector3(x,h,z))

func _bogen(k:Curve3D,x:float,z:float,r:float,von:float,bis:float) -> void:
	for i in 17:
		var a:=lerpf(von,bis,i/16.0)
		_punkt(k,x+cos(a)*r,z+sin(a)*r)

func _bucht(k:Curve3D,x:float,richtung:float) -> void:
	# Auf Höhe des haltenden Busses führt die Spur zwischen Hochbord
	# und Wartehäuschen. Die Fußwege enden vor dieser Engstelle.
	for j in range(-19,20):
		var faktor:=1-smoothstep(8,19,absf(j))
		var seite:=lerpf(4.49,6.45,faktor)
		_punkt(k,x+j*richtung,MITTE+richtung*seite,lerpf(-0.14,0.0,smoothstep(5.1,5.55,seite)))

func _nordweg(k:Curve3D,richtung:float) -> void:
	for i in range(-314,5144):
		var s:=i if richtung>0 else 4829-i
		var d:=minf(absf(s-323),minf(absf(s-2130),absf(s-5000)))
		if d>22 and i%5!=0 and i not in [-314,5143]: continue
		var seite:=lerpf(6.45,4.52,smoothstep(8,19,d))
		_punkt(k,Kurs.achse(s)+richtung*seite,MITTE-s,lerpf(-0.14,0.0,smoothstep(5.1,5.55,seite)))

func _ring(li:float,re:float,oben:float,unten:float,abstand:float) -> void:
	var k:=Curve3D.new()
	var r:=8.0
	li-=4.49
	re+=4.49
	oben-=4.49
	unten+=4.49
	_bogen(k,li+r,unten-r,r,PI,PI/2)
	if is_equal_approx(unten,MITTE+4.49) and re>40:
		_bucht(k,-1135,1.0)
		_bucht(k,-555,1.0)
		# Am Kosthaus führt der Radstreifen auf der Hausseite hinter dem Parker vorbei.
		for x:float in [-37,-30,-24,-17,-10,0,10,20,27,34,41]:
			var f:=smoothstep(-37,-17,x)*(1-smoothstep(20,41,x))
			_punkt(k,x,lerpf(unten,2.95,f),lerpf(-0.14,0.01,smoothstep(0.10,0.32,f)))
	_bogen(k,re-r,unten-r,r,PI/2,0)
	_bogen(k,re-r,oben+r,r,0,-PI/2)
	if is_equal_approx(oben,MITTE-4.49):
		_bucht(k,-555,-1.0)
		_bucht(k,-1135,-1.0)
	_bogen(k,li+r,oben+r,r,-PI/2,-PI)
	_schleife(k,_zufall.randf_range(4.1,5.6),abstand)

func _radwege() -> void:
	_ring(-2010,160,-206.14,MITTE,51)
	_ring(-1900,-100,MITTE,193.86,56)
	_ring(-1650,220,-346.14,333.86,78)
	_ring(-1380,-900,-206.14,193.86,81)
	_ring(-600,-350,-346.14,333.86,82)
	var k:=Curve3D.new()
	_nordweg(k,1.0)
	_bogen(k,-1200,MITTE-5143,4.52,0,-PI)
	_nordweg(k,-1.0)
	_bogen(k,-1200,MITTE+314,4.52,PI,0)
	_schleife(k,5.8,94)

func _meter(rad:Tour) -> float:
	var r:=rad.runde
	return fposmod(rad.phase+zeit*r.tempo-rad.verzug,r.laenge)

func _naehe() -> void:
	var auswahl:Array[Weg]=[]
	var mitte:=_zelle(_spieler)
	for x in range(mitte.x-2,mitte.x+3):
		for z in range(mitte.y-2,mitte.y+3):
			var fach:=Vector2i(x,z)
			if not _viertel.has(fach): continue
			for g:Weg in _viertel[fach]:
				g.abstand=g.start.lerp(g.ende,0.5).distance_squared_to(_spieler)
				if g.abstand<141*141: auswahl.append(g)
	if auswahl.size()>LEUTE:
		auswahl.sort_custom(func(a:Weg,b:Weg): return a.abstand<b.abstand)
		auswahl.resize(LEUTE)
	for g in wege:
		if g not in auswahl:
			g.modell.hide()
			_frei.append(g.modell)
			g.modell=null
	for g in auswahl:
		if g.modell==null:
			g.modell=_frei.pop_back()
			g.modell.show()
	wege=auswahl
	var nah:Array[Tour]=[]
	for r in _runden:
		for rad:Tour in r.plaetze:
			var p:=r.kurve.sample_baked(_meter(rad))
			rad.abstand=p.distance_squared_to(_spieler)
			if rad.abstand<184*184: nah.append(rad)
	if nah.size()>RAEDER:
		nah.sort_custom(func(a:Tour,b:Tour): return a.abstand<b.abstand)
		nah.resize(RAEDER)
	for rad in touren:
		if rad not in nah:
			rad.modell.hide()
			_raeder.append(rad.modell)
			rad.modell=null
	for rad in nah:
		if rad.modell==null:
			rad.modell=_raeder.pop_back()
			rad.modell.show()
			rad.tempo=rad.runde.tempo
	touren=nah

func _gehen(g:Weg) -> void:
	var figur:=g.modell
	var t:=fposmod(zeit+g.phase,2*(g.dauer+g.pause))
	var zurueck:=t>=g.dauer+g.pause
	if zurueck: t-=g.dauer+g.pause
	var laeuft:=t<g.dauer and not g.paar
	var f:=minf(1,t/g.dauer)
	var p:=g.start.lerp(g.ende,1-f if zurueck else f)
	var richtung:=(g.ende-g.start).normalized()
	var aktion:=0
	var tempo:=0.0
	if g.paar:
		p=g.start
		aktion=3 if sin(zeit*1.6+g.phase)>-0.18 else 0
		gespraeche+=1
	else:
		if zurueck: richtung=-richtung
		if laeuft:
			tempo=g.start.distance_to(g.ende)/g.dauer
			gehende+=1
			if _spieler.distance_squared_to(p)<24 and richtung.dot(_spieler-p)>0.42:
				aktion=1
		else:
			aktion=g.geste
			richtung=richtung.rotated(Y,PI*smoothstep(g.pause-0.72,g.pause,t-g.dauer))
		if p.z< -413 and p.z> -4385 and absf(p.z+2136)>27:
			p=_feld(MITTE-p.z)
		# Auf dem Gehweg den Weg für die Figur aus der Küche freimachen.
		var d:=_spieler-p
		var quer:=richtung.cross(Y)
		if d.length_squared()<3.24 and absf(d.dot(quer))<0.92:
			p+=quer*(0.66 if d.dot(quer)<0 else -0.66)*(1-smoothstep(0.35,1.8,d.length()))
	figur.position=p
	figur.rotation.y=atan2(-richtung.x,-richtung.z)
	figur.belebe(zeit,tempo,aktion)

func _radeln(rad:Tour,dt:float) -> void:
	var k:=rad.runde.kurve
	var m:=_meter(rad)
	var p:=k.sample_baked(m)
	var vor:=(k.sample_baked(fposmod(m+0.78,rad.runde.laenge))-k.sample_baked(fposmod(m-0.78,rad.runde.laenge))).normalized()
	var frei:=rad.runde.tempo
	for hindernis:Vector3 in [_wagen,_spieler]:
		var d:=hindernis-p
		if d.length_squared()>169: continue
		var wagen:=hindernis==_wagen
		if absf(d.dot(vor.cross(Y)))>(1.73 if wagen else 0.81): continue
		var abstand:=d.dot(vor)
		if abstand>0: frei=minf(frei,maxf(0,abstand-(4.2 if wagen else 1.91)))
	# Ein langsamer Vordermann bremst auch den Rest seiner Gruppe.
	var naechster:Tour=rad.runde.plaetze[(rad.index+1)%rad.runde.plaetze.size()]
	var luecke:=fposmod(_meter(naechster)-m,rad.runde.laenge)
	if luecke<9: frei=minf(frei,maxf(0,luecke-2.52))
	rad.tempo=move_toward(rad.tempo,frei,dt*(5.2 if frei<rad.tempo else 1.68))
	rad.verzug+=(rad.runde.tempo-rad.tempo)*dt
	rad.modell.position=p
	rad.modell.rotation.y=atan2(-vor.x,-vor.z)
	rad.modell.belebe(rad.phase+zeit*rad.runde.tempo-rad.verzug)
	if rad.tempo>0.38: fahrende+=1

func laufen(dt:float,ort:Vector3,wagen:Vector3) -> void:
	zeit+=dt
	_spieler=ort
	_wagen=wagen
	_neu-=dt
	if _neu<=0 or ort.distance_squared_to(_sicht)>100:
		_neu=0.25
		_sicht=ort
		_naehe()
	gehende=0
	fahrende=0
	gespraeche=0
	for g in wege: _gehen(g)
	for rad in touren: _radeln(rad,dt)
