extends Node3D
## Öffentliche Straßen in Moosrain, Westwerk und Torberg. X nimmt Richtung
## Altstadt ab. Die Küchenhaltestelle und die Schichtlinie teilen diesen Boden.

const QUER := [-2010.0,-1900.0,-1650.0,-1380.0,-1200.0,-900.0,-600.0,-350.0,-100.0,160.0,220.0]
const ACHSEN := [-346.14,-206.14,-6.14,193.86,333.86]
const LINKS := -1541.0
const RECHTS := -1459.0
const Y := Vector3.UP
const Z := Vector3.BACK
const X := Vector3.RIGHT
const PUTZ := [Color("dcac78"),Color("eacb9b"),Color("d9d3be"),Color("a4afa0"),Color("dfaf9b"),Color("c89b73")]
const LACK := [Color("447267"),Color("46636f"),Color("8f4735"),Color("325453"),Color("825540")]
const WERK := [Color("945242"),Color("6b7779"),Color("b2694f"),Color("a69476"),Color("b1a28e")]
const KALK := Color("f5e4bd")
const OEL := Color("283e46")
const EIN := Color("ffd288")
const MESSING := Color("d9a64a")
const GLAS := Color("587887")
const BLECH := Color("647780")
const STRASSE := Color("55575b")
const WEISS := Color("ecdcb4")
const GRAS := Color("849050")
const WEG := Color("c4b8a1")
const GELB := Color("e6ad3d")
const ALLEEN := [Color("638244"),Color("496e40"),Color("859344"),Color("9b853f"),Color("b47534")]
const LAEDEN := ["KOST & LOGIS","FUNDAMT","RADLSTUBE","MOSERHOF","HOFKINO","ZUR LAA","PAPIER & TINTE","FRÜHBROT"]
var anzahl_haeuser := 0
var anzahl_baeume := 0
var _netz := SurfaceTool.new()
var _stoff := ShaderMaterial.new()
var _bau := Transform3D.IDENTITY
var _zufall := RandomNumberGenerator.new()
var _formen := {}
var _gruppen := {}
var _koerper := StaticBody3D.new()
var _teile := 0

func baue() -> void:
	_zufall.seed=618102
	_stoff.shader=preload("res://linie/stadt.gdshader")
	add_child(_koerper)
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	_vorlagen()
	_boden()
	_strassen()
	_bloecke()
	_laa()
	_gleis()
	_bahnhof()
	_gaertnerei()
	_markt()
	_wasserturm()
	_buendel("Zeichen")
	_aufstellen()

func _wand(a: Vector3,b: Vector3,c: Vector3,d: Vector3,farbe: Color,art:=0) -> void:
	_netz.set_color(farbe)
	_netz.set_uv(Vector2(art,0))
	_netz.set_normal(_bau.basis*(b-a).cross(c-a).normalized())
	_netz.add_vertex(_bau*a)
	_netz.add_vertex(_bau*c)
	_netz.add_vertex(_bau*b)
	if c!=d:
		_netz.add_vertex(_bau*a)
		_netz.add_vertex(_bau*d)
		_netz.add_vertex(_bau*c)
	_teile+=1

func _box(p: Vector3,s: Vector3,f: Color,art:=0) -> void:
	var x:=X*s.x*0.5
	var y:=Y*s.y*0.5
	var z:=Z*s.z*0.5
	for i:float in [-1,1]:
		var a:=p+z*i
		_wand(a-x*i-y,a+x*i-y,a+x*i+y,a-x*i+y,f,art)
		a=p+x*i
		_wand(a+z*i-y,a-z*i-y,a-z*i+y,a+z*i+y,f,art)
		a=p+y*i
		_wand(a-x+z*i,a+x+z*i,a+x-z*i,a-x-z*i,f,art)

func _flaeche(p: Vector3,b: float,t: float,f: Color,art:=0) -> void:
	var x:=X*b*0.5
	var z:=Z*t*0.5
	_wand(p-x+z,p+x+z,p+x-z,p-x-z,f,art)

func _front(p: Vector3,b: float,h: float,f: Color,art:=0) -> void:
	var x:=X*b*0.5
	var y:=Y*h*0.5
	_wand(p-x-y,p+x-y,p+x+y,p-x+y,f,art)

func _rund(p: Vector3,r: float,s: float,h: float,f: Color,n:=10,art:=0) -> void:
	var a:=X
	for i in n:
		var b:=X.rotated(Y,TAU*(i+1)/n)
		_wand(p+a*r,p+b*r,p+Y*h+b*s,p+Y*h+a*s,f,art)
		_wand(p+Y*h,p+Y*h+a*s,p+Y*h+b*s,p+Y*h+b*s,f,art)
		a=b

func _schild(p: Vector3,b: float,h: float,t: String,grund:=OEL) -> void:
	_box(p,Vector3(b,h,0.12),grund)
	var l:=Label3D.new()
	l.text=t
	l.font_size=72
	l.pixel_size=minf(h/101.0,b/(t.length()*54.0))
	l.modulate=KALK
	l.outline_size=0
	l.double_sided=false
	l.transform=_bau.translated_local(p+Z*0.082)
	l.visibility_range_end=132
	add_child(l)

func _fest(p: Vector3,s: Vector3) -> void:
	var box:=BoxShape3D.new()
	box.size=s
	var id:=_koerper.create_shape_owner(self)
	_koerper.shape_owner_add_shape(id,box)
	_koerper.shape_owner_set_transform(id,_bau.translated_local(p))

func _abschliessen() -> ArrayMesh:
	# Die wiederverwendeten Haus-, Baum- und Lampennetze entstehen zuerst.
	# Identische Eckpunkte samt Farbe, UV und Normale nur einmal verarbeiten.
	if _vorlagenbau: _netz.index()
	var m:=_netz.commit()
	m.surface_set_material(0,_stoff)
	_netz=SurfaceTool.new()
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	_teile=0
	return m

func _buendel(titel: String,weite:=460.0) -> void:
	if _teile==0: return
	var teil:=MeshInstance3D.new()
	teil.name=titel
	teil.mesh=_abschliessen()
	teil.visibility_range_end=weite
	add_child(teil)

func _stelle(typ: String,ort: Transform3D) -> void:
	var p:=ort.origin
	var k:=Vector2i(floori(p.x/360),floori(p.z/310))
	if not _gruppen.has(k): _gruppen[k]={}
	var feld: Dictionary=_gruppen[k]
	if not feld.has(typ): feld[typ]=[]
	feld[typ].append(ort)

func _aufstellen() -> void:
	for feld: Dictionary in _gruppen.values():
		for typ: String in feld:
			var liste: Array=feld[typ]
			var m:=MultiMesh.new()
			m.transform_format=MultiMesh.TRANSFORM_3D
			m.mesh=_formen[typ]
			m.instance_count=liste.size()
			for i in liste.size(): m.set_instance_transform(i,liste[i])
			var teil:=MultiMeshInstance3D.new()
			teil.multimesh=m
			teil.visibility_range_end=415.0 if typ.begins_with("Baum") else 495.0
			add_child(teil)

var _vorlagenbau:=false

func _vorlagen() -> void:
	_vorlagenbau=true
	for art in 3:
		for i in 6:
			if art==1: _fabrik(i)
			else: _wohnhaus(i,art==2)
			_formen["Haus%d_%d"%[art,i]]=_abschliessen()
	for i in ALLEEN.size():
		_baumkrone(i)
		_formen["Baum%d"%i]=_abschliessen()
	_rund(Vector3.ZERO,0.095,0.067,5.4,OEL,7)
	_rund(Vector3.ZERO,0.16,0.104,0.73,OEL,7)
	_box(Vector3(0,5.33,0.72),Vector3(0.11,0.105,1.56),OEL)
	_box(Vector3(0,5.27,1.43),Vector3(0.34,0.14,0.78),OEL)
	_box(Vector3(0,5.17,1.43),Vector3(0.28,0.077,0.63),EIN,5)
	_formen["Leuchte"]=_abschliessen()
	_vorlagenbau=false

func _baumkrone(i: int) -> void:
	var holz:=Color("564334")
	_rund(Vector3.ZERO,0.20,0.08,4.91,holz,7)
	var basis: Color=ALLEEN[i]
	for j in 9:
		var a:=j*2.39996
		var radius:=_zufall.randf_range(1.34,2.13)*(1.0-0.058*j)
		var p:=X.rotated(Y,a)*radius+Y*(3.52+0.32*j+i%2*0.31)
		var ast:=Y*(p.y-1.6)
		var richtung:=(p-ast).normalized()
		var seit:=richtung.cross(Y).normalized()
		_bau=Transform3D(Basis(seit,richtung,seit.cross(richtung)),ast)
		_rund(Vector3.ZERO,0.088,0.036,p.distance_to(ast),holz,5)
		_bau=Transform3D.IDENTITY
		for k in 4:
			var q:=p+X.rotated(Y,a+k*PI*0.5)*_zufall.randf_range(0.51,0.89)
			q.y+=_zufall.randf_range(-0.49,0.68)
			var f:=basis.darkened(_zufall.randf_range(0,0.22)).lightened(maxf(0.0,q.y-3.85)*0.041)
			var r:=_zufall.randf_range(0.57,1.22)
			var oben:=q+Y*r
			var unten:=q-Y*r*0.86
			for e in 5:
				var v:=X.rotated(Y,a+TAU*e/5)*r
				var u:=X.rotated(Y,a+TAU*(e+1)/5)*r
				_wand(q+v,q+u,q+u*0.69+Y*r*0.61,q+v*0.69+Y*r*0.61,f,8)
				_wand(q+v*0.69+Y*r*0.61,q+u*0.69+Y*r*0.61,oben,oben,f,8)
				_wand(q+u,q+v,unten,unten,f.darkened(0.21),8)
	# Schmale Blattgruppen brechen die Silhouette an den Astspitzen.
	for j in 167:
		var a:=j*2.39996
		var k:=_zufall.randf_range(-1,1)
		var d:=X.rotated(Y,a)
		var p:=Y*(4.84+2.10*k)+d*(sqrt(1.0-k*k)*_zufall.randf_range(1.47,2.38))
		var u:=d.cross(Y)*_zufall.randf_range(0.10,0.28)
		var v:=Y*0.28+d*0.16
		_wand(p-u,p+d*0.29-Y*0.07,p+u,p+v,basis.darkened(_zufall.randf_range(-0.06,0.25)),8)

func _fenster(x: float,y: float,b: float,h: float,farbe: Color,laden: bool) -> void:
	var p:=Vector3(x,y,0.053)
	var licht:=_zufall.randf()<0.12
	_front(p,b+0.19,h+0.16,farbe)
	_front(p+Z*0.02,b,h,EIN if licht else GLAS,5 if licht else 4)
	_front(p+Z*0.035,0.056,h,farbe)
	_front(p+Vector3(0,h*0.21,0.043),b,0.067,farbe)
	_box(p+Vector3(0,-h/2-0.09,0.03),Vector3(b+0.32,0.12,0.24),KALK)
	if b<1.96:
		var schatten:=_zufall.randf_range(0.13,0.47)*h
		_front(p+Vector3(0,(h-schatten)/2,0.027),b,schatten,Color("435464"),3)
		if _zufall.randf()<0.40:
			for s: float in [-1,1]:
				_front(p+Vector3(s*b*0.39,-schatten*0.5,0.031),b*0.19,h-schatten,KALK.darkened(0.24))
		if y>3.1 and _zufall.randf()<0.29:
			var kasten:=p+Vector3(0,-h*.5,0.22)
			_box(kasten,Vector3(b*0.86,0.174,0.206),Color("964e3e"))
			for i in 5:
				var q:=kasten+X*b*(i-2)*0.169
				_front(q+Y*0.16,0.23,0.19,Color("466835"),8)
				_front(q+Y*(0.21+0.05*cos(i))+Z*0.036,0.129,0.103,Color("dc4b37") if i%2==0 else KALK)
	if laden:
		for s: float in [-1,1]:
			_front(p+X*s*(b*0.72+0.15),b*0.45,h+0.10,farbe,3)

func _wohnhaus(i: int,alt: bool) -> void:
	var f:Color=PUTZ[(i+int(alt)*2)%PUTZ.size()]
	var lack:Color=LACK[(i+2)%LACK.size()]
	var ziegel:=Color("924c36").lerp(Color("644745"),0.1*i)
	var stock:=2+i%3+int(alt)
	var h:=stock*2.85+0.52
	var giebel:=alt or i%2==1
	_box(Vector3(0,h/2-0.10,-5.5),Vector3(13,h+0.20,11),f,1)
	_box(Vector3(0,0.21,-5.5),Vector3(13.13,0.7,11.13),Color("8d8376"))
	_box(Vector3(0,h-0.15,-5.5),Vector3(13.25,0.27,11.26),KALK)
	if giebel:
		var spitze:=h+4.0+1.6*int(alt)
		for s: float in [-1,1]:
			var p:=Vector3(0,h,-5.5+5.51*s)
			_wand(p-X*6.5*s,p+X*6.5*s,p+Y*(spitze-h),p+Y*(spitze-h),f,1)
			var a:=Vector3(6.83*s,h-0.04,-5.5)
			var b:=Vector3(0,spitze,-5.5)
			_wand(a+Z*5.96*s,a-Z*5.96*s,b-Z*5.96*s,b+Z*5.96*s,ziegel,2)
			_fenster(1.41*s,h+1.26,1.03,1.28,lack,false)
	else:
		for s: float in [-1,1]:
			var a:=Vector3(0,h,-5.5+5.92*s)
			var b:=Vector3(0,h+3.45,-5.5)
			_wand(a-X*6.91*s,a+X*6.91*s,b+X*6.91*s,b-X*6.91*s,ziegel,2)
			var p:=Vector3(6.5*s,h,-5.5)
			_wand(p+Z*5.5*s,p-Z*5.5*s,p+Y*3.45,p+Y*3.45,f)
	_box(Vector3(3.43,h+2.01,-5.31),Vector3(0.71,4.03,0.74),Color("b97c57"),6)
	_box(Vector3(3.43,h+4.05,-5.31),Vector3(0.86,0.20,0.87),BLECH)
	var laden:=alt or i in [1,3,4]
	for j in stock:
		var y:=1.78+j*2.85
		for k in 5:
			var x:=(k-2)*2.51
			if j==0 and k==2:
				_box(Vector3(0,1.17,0.12),Vector3(1.97,2.52,0.29),KALK)
				_front(Vector3(0,1.13,0.279),1.57,2.37,lack)
				_front(Vector3(0,1.59,0.294),1.21,0.94,GLAS,4)
				_box(Vector3(0.58,1.06,0.33),Vector3(0.081,0.38,0.08),MESSING)
			elif j==0 and laden:
				_fenster(x,1.35,2.09,1.83,lack,false)
				_box(Vector3(x,0.64,0.24),Vector3(2.07,0.11,0.42),lack)
				for a in 6:
					var hoehe:=_zufall.randf_range(0.19,0.51)
					var farbe:Color=PUTZ[(i+a)%6]
					_box(Vector3(x+(a-2.5)*0.305,0.69+hoehe/2,0.226),Vector3(0.25,hoehe,0.247),farbe)
					_front(Vector3(x+(a-2.5)*0.305,0.69+hoehe*.5,0.355),0.131,0.071,OEL)
			else:
				_fenster(x,y,1.12,1.49,lack,i%3==0)
		if j==0 and laden:
			_box(Vector3(0,2.75,0.33),Vector3(12.81,0.41,0.66),lack)
			for k in 28:
				var p:=Vector3((k-13.5)*0.45,2.79,0.33)
				var end:=p+Vector3(0,-0.41,1.11)
				var f2:=KALK if k%2==0 and i%2==1 else lack
				_wand(end-X*0.225,end+X*0.225,p+X*0.225,p-X*0.225,f2)
				_front(end-Y*0.086,0.45,0.18,f2)
		if j>0 and i in [2,5]:
			_box(Vector3(0,y-1.10,0.63),Vector3(6.54,0.18,1.28),KALK)
			_box(Vector3(0,y-0.21,1.23),Vector3(6.53,0.079,0.11),lack)
			for k in 18:
				_front(Vector3((k-8.5)*0.38,y-0.64,1.24),0.051,0.89,lack)
		for s: float in [-1,1]:
			_bau=Transform3D(Basis(Y,PI/2*s),Vector3(6.52*s,0,-5.5))
			for k in 3: _fenster((k-1)*3.3,y,1.12,1.41,lack,false)
		_bau=Transform3D(Basis(Y,PI),Vector3(0,0,-11))
		for k in 4: _fenster((k-1.5)*2.87,y,1.18,1.44,lack,false)
		_bau=Transform3D.IDENTITY
	for s:float in [-1,1]:
		_box(Vector3(s*6.28,h/2,0.115),Vector3(0.111,h,0.126),BLECH)
		_box(Vector3(s*6.28,0.52,0.115),Vector3(0.155,1.04,0.161),OEL)
	if not laden:
		_box(Vector3(0,2.59,0.59),Vector3(2.74,0.21,1.41),lack)
		_box(Vector3(1.21,1.16,0.221),Vector3(0.51,0.52,0.36),lack)
		_front(Vector3(1.21,1.23,0.407),0.34,0.051,KALK)
		_box(Vector3(-1.25,2.26,0.29),Vector3(0.18,0.34,0.18),EIN,5)

func _fabrik(i: int) -> void:
	var h:=7.2+i%3*2.01
	var f: Color=WERK[i%WERK.size()]
	_box(Vector3(0,h/2-0.11,-10),Vector3(28,h+0.22,20),f,6 if i%2==0 else 3)
	_box(Vector3(0,h,-10),Vector3(28.6,0.40,20.56),OEL)
	for j in 8:
		var x:=(j-3.5)*3.4
		_box(Vector3(x-1.69,h/2,0),Vector3(0.24,h,0.48),f.darkened(0.22))
		if j in [1,2,6]:
			_box(Vector3(x,2.18,0.191),Vector3(3.13,4.51,0.24),OEL,3)
			_front(Vector3(x,2.54,0.328),2.79,0.53,GLAS,4)
			for k in 4: _front(Vector3(x+(k-1.5)*0.69,2.54,0.336),0.075,0.53,OEL)
			_box(Vector3(x,4.59,0.68),Vector3(3.32,0.19,1.53),BLECH)
		else: _fenster(x,2.79,2.57,2.05,OEL,false)
		_fenster(x,h-1.55,2.6,1.49,OEL,false)
		if i%2==0:
			var p:=Vector3(x-1.7,h,-10)
			_wand(p+Z*10,p+X*3.39+Y*2.26+Z*10,p+X*3.39+Y*2.26-Z*10,p-Z*10,BLECH,3)
			_wand(p+Z*10,p+X*3.39+Z*10,p+X*3.39+Y*2.26+Z*10,p+X*3.39+Y*2.26+Z*10,f,6)
			_wand(p+X*3.39-Z*10,p+X*3.39+Y*2.26-Z*10,p+X*3.39+Y*2.26+Z*10,p+X*3.39+Z*10,GLAS,4)
	_bau=Transform3D(Basis(Y,PI),Vector3(0,0,-20))
	for j in 8: _fenster((j-3.5)*3.4,h-1.9,2.41,1.86,OEL,false)
	for s: float in [-1,1]:
		_bau=Transform3D(Basis(Y,PI/2*s),Vector3(14*s,0,-10))
		for j in 5: _fenster((j-2)*3.62,h-2.26,2.85,2.63,OEL,false)
	_bau=Transform3D.IDENTITY

func _boden() -> void:
	# Ein Boden für das Fahrwerk, auch unter Straßenkreuzungen und Brücken.
	_fest(Vector3(-920,-0.64,-6.14),Vector3(2360,1.0,800))
	for p: Vector2 in [Vector2(-2100,LINKS),Vector2(RECHTS,260)]:
		_flaeche(Vector3((p.x+p.y)/2,-0.167,-6.14),p.y-p.x,800,GRAS,9)
	# Die befahrbare Kante vor der Kulisse liegt innerhalb des Hügellands.
	_flaeche(Vector3(-920,-2.61,-6.14),3550,1710,Color("667d50"),9)
	_buendel("Böschungen",1700)
	for s: float in [-1,1]:
		for i in 48:
			var z:=_zufall.randf_range(-500,534)
			var x:=-920+s*_zufall.randf_range(1290,1590)
			var p:=Vector3(x,-53,z)
			_rund(p,99,39,_zufall.randf_range(76,166),Color("536849"),9,9)
		_buendel("Bergsaum",1340)
		for i in 59:
			var x:=_zufall.randf_range(-2130,355)
			if s<0 and absf(x+1200)<368: continue
			_rund(Vector3(x,-42,s*_zufall.randf_range(500,730)),99,39,_zufall.randf_range(69,151),Color("536849"),9,9)
		_buendel("Kuppen",1640)
		for i in 103:
			_baum(-920+s*_zufall.randf_range(1158,1194),_zufall.randf_range(-391,391),_zufall.randf_range(1.47,2.38))
		_bau=Transform3D(Basis(Y,-s*PI/2),Vector3(-920+s*1164,0,-6.14))
		_schild(Y*1.72,10,1.86,"STADTGÄRTEN" if s>0 else "ZUM WEHR")
		for k:float in [-4,4]: _box(Vector3(k,.48,0),Vector3(.11,1.21,.11),OEL)
		_bau=Transform3D.IDENTITY
	# Die Bahntrasse im Norden hat eine einzige Ausfahrt in die offene Flur.
	for seite in [Vector4(-920,393.6,2360,1),Vector4(-2099,0,1,800),Vector4(259,0,1,800),
			Vector4(-1653,-405.74,894,0.8),Vector4(-467,-405.74,1454,0.8)]:
		var p:=Vector3(seite.x,0.43,seite.y)
		_fest(p,Vector3(seite.z,2.4,seite.w))
		_box(p,Vector3(seite.z,1.27,seite.w),Color("667740"),8)
	for i in 200:
		var x:=_zufall.randf_range(-2092,255)
		if absf(x+1500)<46 or absf(x+1200)<15: continue
		_baum(x,_zufall.randf_range(367,390),1.75)
		_baum(x,_zufall.randf_range(-399,-370),1.65)
	_buendel("Stadtrand",650)

func _strassen() -> void:
	for z:float in ACHSEN:
		for i in QUER.size():
			var x: float=QUER[i]
			_flaeche(Vector3(x,-0.14,z),11,11,STRASSE,7)
			if i==0: continue
			var a: float=QUER[i-1]+5.5
			if z==-6.14 and x==160.0:
				_achse(Vector3(a,0,z),-47.0-a,0)
				_achse(Vector3(47,0,z),x-52.5,0)
			else:
				_achse(Vector3(a,0,z),x-5.5-a,0)
			_buendel("Gasse")
	for x:float in QUER:
		for j in ACHSEN.size()-1:
			var z:float=ACHSEN[j]
			_achse(Vector3(x,0,z+5.5),ACHSEN[j+1]-z-11,-PI/2)
			_buendel("Querung")
	_achse(Vector3(-1200,0,-406.14),54.5,-PI/2)
	_buendel("Ausfallstraße")
	_abzweig()
	_buendel("Bahnhofsabzweig")

func _abzweig() -> void:
	# Die Innenkante der Buskurve liegt 2,75 m neben der Spurmitte.
	var m:=Vector3(-1183,0,-23.14)
	var ecke:=Vector3(-1194.5,-0.14,-11.64)
	for i in 18:
		var a:=Z.rotated(Y,-i*PI/36.0)
		var b:=Z.rotated(Y,-(i+1)*PI/36.0)
		var u:=m+a*11.5
		var v:=m+b*11.5
		_wand(ecke,u-Y*0.14,v-Y*0.14,v-Y*0.14,STRASSE,7)
		_wand(u-Y*0.14,u,v,v-Y*0.14,WEG,10)
		_wand(u,u-a*0.22,v-b*0.22,v,Color("d8c6a9"),10)
		_wand(u-a*0.22-Y*0.0135,m+a*8.66-Y*0.0135,m+b*8.66-Y*0.0135,v-b*0.22-Y*0.0135,WEG,10)
		_wand(u+a*0.69-Y*0.127,u+a*0.59-Y*0.127,v+b*0.59-Y*0.127,v+b*0.69-Y*0.127,WEISS)

func _halt(p: Vector3) -> bool:
	return (absf(p.z+6.14)<16 and (absf(p.x+555)<14 or absf(p.x+1135)<14)) or (absf(p.x+1200)<17 and absf(p.z+323)<14)

func _achse(start: Vector3,laenge: float,winkel: float) -> void:
	_bau=Transform3D(Basis(Y,winkel),start)
	var m:=X*laenge/2
	_flaeche(m-Y*0.14,laenge,11,STRASSE,7)
	for s: float in [-1,1]:
		var ab:=s<0 and start.distance_to(Vector3(-1194.5,0,-6.14))<0.01
		var auf:=s<0 and (start+_bau.basis.x*laenge).distance_to(Vector3(-1200,0,-11.64))<0.01
		var l:=11.5 if ab else (0.0 if winkel==0.0 else 2.84)
		var r:=11.5 if auf else (0.0 if winkel==0.0 else 2.84)
		var rand:=m+Z*6.92*s+X*(l-r)*0.5
		var stueck:=laenge-l-r
		_box(rand-Y*0.121,Vector3(stueck,0.215,2.84),WEG,10)
		_box(rand-Z*1.31*s-Y*0.10,Vector3(stueck,0.20,0.22),Color("dcceb0"),10)
		_flaeche(rand-Z*2.06*s-Y*0.127,stueck,0.108,WEISS)
		for j in range(10,int(laenge)-4,36):
			var p:=Vector3(j+3*s,0,6.21*s)
			var glob:=_bau*p
			if _halt(glob) or absf(glob.x+1200)<9 and glob.z< -350 or glob.distance_to(Vector3(-1194.5,0,-11.64))<13: continue
			_stelle("Leuchte",_bau.translated_local(p).rotated_local(Y,PI if s>0 else 0))
			var q:=_bau*Vector3(j+4.0,0,9.3*s)
			if absf(q.x+1500)>54 and absf(q.x+786)>13 and not _halt(q) and absf(q.x+1200)>11: _baum(q.x,q.z,0.91)
	for i in range(4,int(laenge)-4,9):
		_flaeche(Vector3(i,-0.126,0),3.38,0.13,WEISS)
	if laenge>89:
		for p: float in [1.71,laenge-1.71]:
			if (_bau*(X*p)).distance_to(Vector3(-1194.5,0,-11.64))<12: continue
			for i in 10: _flaeche(Vector3(p,-0.124,i-4.5),2.37,0.47,WEISS)
	_bau=Transform3D.IDENTITY

func _baum(x: float,z: float,g: float) -> void:
	var basis:=Basis(Y,_zufall.randf()*TAU).scaled(Vector3(g,g*_zufall.randf_range(0.84,1.42),g))
	_stelle("Baum%d"%(_zufall.randi_range(0,4) if _zufall.randf()<0.35 else _zufall.randi_range(0,2)),Transform3D(basis,Vector3(x,-0.16,z)))
	anzahl_baeume+=1

func _frei(x: float,z: float,rx:float,rz:float) -> bool:
	if absf(x)<rx+47 and z+rz> -38 and z-rz<18: return false
	if absf(x+1500)<rx+50 or absf(x+786)<rx+8: return false
	if absf(x+1135)<rx+55 and z-rz<66 and z+rz>0: return false
	if absf(x+555)<rx+28 and z-rz< -12 and z+rz> -62: return false
	if absf(x+1785)<rx+57 and z-rz<65 and z+rz> -5: return false
	if absf(x+1880)<rx+6 and absf(z+6.14)<rz+16: return false
	if absf(x+1260)<rx+22 and absf(z+100)<rz+22: return false
	if absf(x+1200)<rx+11 and z+rz< -350: return false
	return true

func _bloecke() -> void:
	for i in range(-1,QUER.size()):
		var li: float=-2100 if i<0 else QUER[i]
		var re: float=260 if i+1==QUER.size() else QUER[i+1]
		for j in range(-1,ACHSEN.size()):
			var oben: float=-406.14 if j<0 else ACHSEN[j]
			var unten: float=393.86 if j+1==ACHSEN.size() else ACHSEN[j+1]
			if j>=0: _reihe(Vector3(li+12,0,oben),Vector3(re-12,0,oben),PI)
			if j+1<ACHSEN.size(): _reihe(Vector3(li+12,0,unten),Vector3(re-12,0,unten),0)
			if unten-oben>98 and re-li>78:
				if i>=0: _reihe(Vector3(li,0,oben+41),Vector3(li,0,unten-41),-PI/2)
				if i+1<QUER.size(): _reihe(Vector3(re,0,oben+41),Vector3(re,0,unten-41),PI/2)
			for k in 11:
				var p:=Vector3(lerpf(li,re,_zufall.randf_range(0.30,0.70)),0,lerpf(oben,unten,_zufall.randf_range(0.30,0.70)))
				if re-li>115 and unten-oben>120 and _frei(p.x,p.z,2,2):
					_baum(p.x,p.z,_zufall.randf_range(1.05,1.63))
			_buendel("Höfe")

func _reihe(von: Vector3,bis:Vector3,winkel:float) -> void:
	var mitte:=von.lerp(bis,0.5)
	var art:=2 if mitte.x< -1500 else (1 if mitte.x< -700 else 0)
	var halle:=art==1
	var l:=von.distance_to(bis)
	var anzahl:=maxi(1,floori(l/(38.0 if halle else (14.2 if art==2 else 17.5))))
	var fach:=l/anzahl
	var schritt:=Basis(Y,winkel)
	var zuletzt:=-1
	for i in anzahl:
		var breite:=minf(fach-1.0,fach*_zufall.randf_range(0.72,0.94))
		var tiefe:=20.0 if halle else 11.0
		var ursprung:=von.lerp(bis,(i+0.5)/anzahl)
		var abstand:=_zufall.randf_range(12.8,16.3) if halle else _zufall.randf_range(10.9,13.7)
		var ecke:=ursprung-schritt.z*abstand
		var p:=ecke-schritt.z*tiefe*0.5
		if not _frei(p.x,p.z,breite/2 if winkel==0 or winkel==PI else tiefe/2,tiefe/2 if winkel==0 or winkel==PI else breite/2): continue
		var muster:=_zufall.randi_range(0,5)
		if muster==zuletzt: muster=(muster+_zufall.randi_range(1,5))%6
		zuletzt=muster
		var form:="Haus%d_%d"%[art,muster]
		var streckung:=Vector3(breite/(28.0 if halle else 13.0),_zufall.randf_range(0.94,1.12),1)
		_stelle(form,Transform3D(schritt*Basis.from_scale(streckung),ecke))
		anzahl_haeuser+=1
		_bau=Transform3D(schritt,ecke)
		var h:float=7.2+muster%3*2.01 if halle else (2+muster%3+int(art==2))*2.85
		_fest(Vector3(0,h*0.5,-tiefe/2),Vector3(breite,h+0.23,tiefe))
		var vor:=abstand-8.28
		var geschaeft:=art==2 or (art==0 and muster in [1,3,4])
		_flaeche(Vector3(0,-0.061,vor/2),breite if halle or geschaeft else 1.94,vor+0.08,WEG,10)
		if art==0 and not geschaeft and not _halt(ursprung):
			for s: float in [-1,1]:
				var rand:=breite*0.5-1.42
				var ort:=Vector3(s*(1.34+rand/2),0.21,vor-0.42)
				if muster==2:
					for j in 3:
						_box(ort+X*rand*(j-1)*.49,Vector3(.12,1.14,.12),Color("67442e"))
					for j in 2: _box(ort+Y*(j*.38),Vector3(rand,.13,.091),Color("996846"))
				else:
					_box(ort,Vector3(rand,.70,.60),Color("455f32"),8)
					for j in 7:
						_rund(ort+X*rand*((j-3)*.131)+Y*.20,.44,.28,_zufall.randf_range(.27,.53),ALLEEN[(j+1)%3],5,8)
		elif geschaeft:
			if absf(ursprung.z+6.14)<15 or art==2 and i%2==1:
				_schild(Vector3(0,3.21*streckung.y,0.44),7.27,0.73,LAEDEN[(i+muster)%8],LACK[muster%5])
				for s:float in [-1,1]:
					var topf:=Vector3(s*2.35,0,1.97)
					_rund(topf-Y*.063,.27,.39,.61,Color("97542e"),8)
					_rund(topf+Y*.50,.42,.18,.83,Color("457043"),7,8)
				_box(Vector3(-1.39,.51,1.98),Vector3(.75,1.07,.23),Color("935e3b"))
				_front(Vector3(-1.39,.51,2.11),.61,.91,OEL)
				for k in 5: _front(Vector3(-1.39,.31+k*.11,2.12),.34+.064*sin(k),.035,KALK)
		elif halle and i%3==1:
			_schild(Vector3(0,h*streckung.y-0.59,0.47),11,0.91,["GÜTERHOF","KRAFTWERK","WERKSTATT","MONTAGE","GIESSEREI","LAGER 03"][muster])
		_bau=Transform3D.IDENTITY

func _laa() -> void:
	# Laa, Ufer und Geländer sind getrennt. Nur die fünf Brücken öffnen die
	# Kollisionskante am Wasser, der Straßenbelag bleibt durchgehend eben.
	_flaeche(Vector3(-1500,-1.62,-6.14),82,800,Color("3c7976"),11)
	for s: float in [-1,1]:
		var x:=-1500+41*s
		_box(Vector3(x,-1.27,-6.14),Vector3(1.33,2.52,800),Color("867964"),6)
		_flaeche(Vector3(x+3.03*s,-0.05,-6.14),5.18,800,WEG,10)
		for j in range(-1,ACHSEN.size()):
			var von:float=-406.14 if j<0 else ACHSEN[j]+8.34
			var bis:float=393.86 if j+1==ACHSEN.size() else ACHSEN[j+1]-8.34
			var p:=Vector3(x,0.29,(von+bis)/2)
			_box(p,Vector3(0.69,0.68,bis-von),Color("807666"),6)
			_box(p+Y*0.39,Vector3(0.78,0.18,bis-von),KALK)
			_fest(p,Vector3(0.74,2.08,bis-von))
			for k in range(5,int(bis-von)-4,18):
				_baum(x+s*4.18,von+k,1.18)
	for z:float in ACHSEN:
		_box(Vector3(-1500,-0.54,z),Vector3(82,0.64,16.58),Color("a0917c"),6)
		for s:float in [-1,1]:
			var p:=Vector3(-1500,0,z+s*8.15)
			_fest(p+Y*0.43,Vector3(82,1.95,0.33))
			for j in 35: _box(p+Vector3((j-17)*2.4,0.53,0),Vector3(0.117,1.13,0.17),OEL)
			for y:float in [0.19,0.68,1.08]:
				_box(p+Y*y,Vector3(82,0.089,0.133),OEL)
	for j in range(-395,395,14):
		var x:=_zufall.randf_range(-1530,-1470)
		_flaeche(Vector3(x,-1.607,j),0.23,_zufall.randf_range(3,10),Color("77ad9e"))
	_buendel("KalteLaa",630)

func _gleis() -> void:
	# Ein aufgeständerter Bahnanschluss überquert alle Ost-West-Straßen.
	const BAHN := -786.0
	for j in 5:
		var z:float=ACHSEN[j]
		var oben:float=-406.14 if j==0 else (ACHSEN[j-1]+z)*0.5
		var unten:float=393.86 if j==4 else (ACHSEN[j+1]+z)*0.5
		var mitte:=Vector3(BAHN,6.53,(oben+unten)/2)
		_box(mitte,Vector3(8,0.74,unten-oben),Color("84786e"))
		_fest(mitte,Vector3(8,0.74,unten-oben))
		for s: float in [-1,1]:
			_box(mitte+X*3.76*s+Y*0.23,Vector3(0.51,1.54,unten-oben),OEL)
			_box(mitte+X*3.76*s+Y*1.63,Vector3(0.08,0.098,unten-oben),BLECH)
			for a:float in [-1,1]:
				_box(mitte+Vector3(1.77*s+a*0.74,0.48,0),Vector3(0.11,0.22,unten-oben),BLECH)
			for k in range(2,int(unten-oben),4):
				_box(Vector3(BAHN+s*3.75,7.77,oben+k),Vector3(0.106,0.92,0.11),BLECH)
			for k in range(12,int(unten-oben),23):
				if absf(oben+k-z)<19: continue
				var p:=Vector3(BAHN+s*2.7,3,oben+k)
				_box(p,Vector3(1.18,6.4,1.47),Color("8b7161"),6)
				_fest(p,Vector3(1.18,6.4,1.47))
			var sockel:=Vector3(BAHN,2.92,z+11.64*s)
			_box(sockel,Vector3(7.86,6.48,2.75),Color("a3553d"),6)
			_fest(sockel,Vector3(7.86,6.48,2.75))
			_box(sockel+Y*2.76,Vector3(8.7,0.64,3.54),Color("dac397"))
			for k in 6:
				_box(sockel+X*3.99+Y*(-2.44+k*0.56),Vector3(0.15,0.28,2.69),GELB if k%2==0 else OEL)
		_bau=Transform3D(Basis(Y,PI/2),Vector3(BAHN+4.1,0,z))
		_schild(Vector3(0,6.82,0.10),13.1,1.27,"WESTWERK   •   1912")
		_bau=Transform3D.IDENTITY
		_buendel("Bahnbrücke")
	for i in 6:
		var p:=Vector3(BAHN+1.79,7.69,10.92*i-26)
		_box(p,Vector3(2.98,0.47,10.49),OEL)
		_box(p+Y*1.29,Vector3(2.87,2.39,10.13),WERK[i%5],3)
		for s:float in [-1,1]:
			for k:float in [-1,1]:
				_box(p+Vector3(s*0.81,-0.36,k*3.26),Vector3(0.30,0.86,1.85),OEL)
	_buendel("Güterzug")

func _bahnhof() -> void:
	_bau=Transform3D(Basis(Y,PI),Vector3(-1135,0,16.0))
	_flaeche(Vector3(0,-0.047,-14),104,55,WEG,10)
	for s:float in [-1,1]:
		var p:=Vector3(s*25,4.36,-7.41)
		_box(p,Vector3(38,9,14),WERK[0],6)
		_fest(p,Vector3(38,9,14))
		_box(p+Y*4.56,Vector3(39.1,0.53,15.7),OEL)
		for j in 9:
			var x:=s*(8+j*4.21)
			if j%2==0: _box(Vector3(x,2.23,4.83),Vector3(0.19,4.65,0.19),OEL)
			_bau.origin.z=16.48
			_fenster(x,2.04,2.7,3.08,OEL,false)
			_fenster(x,6.72,1.93,2.31,KALK,false)
			_bau.origin.z=16.0
		_box(Vector3(s*25,4.52,2.49),Vector3(38.2,0.35,6.42),OEL)
	_box(Vector3(0,7.4,-7.72),Vector3(13.45,15.1,15.44),WERK[2],6)
	_fest(Vector3(0,7.4,-7.72),Vector3(13.45,15.1,15.44))
	_box(Vector3(0,15,-7.72),Vector3(14.85,0.71,16.69),OEL)
	_schild(Vector3(0,6.32,0.30),14.18,1.62,"WESTWERK    •    BAHNHOF")
	_box(Vector3(0,4.92,2.5),Vector3(14.83,0.55,6.5),BLECH)
	for i in 5:
		_fenster((i-2)*2.5,2.15,2.21,4.18,OEL,false)
		_box(Vector3((i-2)*2.5,2.15,0.17),Vector3(0.055,4.16,0.11),KALK)
	var uhr:=_bau
	_bau=uhr.translated_local(Vector3(0,10.76,0.23)).rotated_local(X,PI/2)
	_rund(Vector3.ZERO,2.54,2.51,0.09,OEL,36)
	_rund(Vector3.ZERO,2.26,2.26,0.16,KALK,36)
	for i in 12:
		var winkel:=TAU*i/12
		_box(Vector3(1.86*cos(winkel),0.17,1.86*sin(winkel)),Vector3(0.13,0.04,0.13),OEL)
	_box(Vector3(-0.1,0.19,0.66),Vector3(0.18,0.051,1.46),OEL)
	_box(Vector3(0.79,0.19,0),Vector3(1.68,0.05,0.14),OEL)
	_bau=uhr
	for i in 3:
		_box(Vector3(0,0.04,-24.83-5.3*i),Vector3(89.4,0.32,3.54),BLECH)
		for s:float in [-0.73,0.73]:
			_box(Vector3(0,0.28,-24.83-5.3*i+s),Vector3(89.4,0.18,0.11),OEL)
	_bau=Transform3D.IDENTITY
	_buendel("Empfangsgebäude")

func _gaertnerei() -> void:
	# Gewächshäuser hinter dem Morgenverkauf, am Halt Gärtnerei.
	_bau=Transform3D(Basis.IDENTITY,Vector3(-555,0,-22.4))
	_flaeche(Vector3(0,-0.052,2.4),47,13.8,WEG,10)
	for i in 4:
		var x:=(i-1.5)*10.98
		var p:=X*x
		_box(p+Vector3(0,1.97,-13),Vector3(10.47,4.27,26),Color("78a49b"),4)
		_box(p+Vector3(0,0.44,-13),Vector3(10.64,1.21,26.24),WERK[2],6)
		_fest(p+Vector3(0,2.09,-13),Vector3(10.53,4.71,26))
		var grat:=p+Y*6.79
		_wand(p-X*5.37+Y*4.07,p+X*5.37+Y*4.07,grat,grat,GLAS,4)
		_wand(p+X*5.37+Y*4.07-Z*26,p-X*5.37+Y*4.07-Z*26,grat-Z*26,grat-Z*26,GLAS,4)
		for s: float in [-1,1]:
			var ecke:=p+X*5.45*s+Y*4.09
			_wand(ecke+Z*0.27*s,ecke-Z*26.32*s,grat-Z*26.32*s,grat+Z*0.27*s,Color("8cb6ac"),4)
			_box(p+Vector3(s*5.16,2.06,0.04),Vector3(0.19,4.18,0.18),KALK)
		for j in 9:
			_box(p+Vector3((j-4)*1.06,2.53,0.04),Vector3(0.089,3.04,0.18),KALK)
		for j in 3:
			_box(p+Vector3(0,1.99+1.037*j,0.064),Vector3(10.55,0.093,0.19),KALK)
		_box(p+Vector3(0,0.25,2.17),Vector3(8.83,0.63,1.95),Color("946044"),3)
		for j in 21:
			var pflanze:=p+Vector3((j-10)*0.406,0.54,2.17+sin(j)*0.42)
			_rund(pflanze,0.17,0.23,0.38,ALLEEN[(j+i)%4],6,8)
			_rund(pflanze+Y*0.34,0.13,0.08,0.17,[Color("db603c"),GELB,KALK,Color("b55365")][i],7)
	_schild(Vector3(0,4.77,0.71),16.7,1.84,"GÄRTNEREI   MOOSRAIN",LACK[0])
	_bau=Transform3D.IDENTITY
	_buendel("Morgenverkauf")

func _markt() -> void:
	_flaeche(Vector3(-1785,-0.054,31.6),108,58,WEG,10)
	for i in 7:
		var p:=Vector3(-1826+13.8*i,0,27.5+cos(i)*8)
		var rot: Color=LACK[i%LACK.size()]
		_box(p+Y*0.59,Vector3(5,1.15,2.61),Color("975833"),3)
		_fest(p+Y*0.62,Vector3(5.1,1.31,2.66))
		for s:float in [-1,1]:
			for e:float in [-1,1]:
				_box(p+Vector3(s*2.28,1.56,e*1.09),Vector3(0.108,2.43,0.108),OEL)
		for k in 12:
			_box(p+Vector3((k-5.5)*0.49,2.84,0),Vector3(0.49,0.31,3.92),KALK if k%2==0 else rot)
			_rund(p+Vector3((k-5.5)*0.38,1.19,-0.68),0.184,0.162,0.23,GELB if k%2==0 else Color("be4939"),6)
	for s: float in [-1,1]:
		var p:=Vector3(-1880,0,-6.14+s*11.83)
		_box(p+Y*9,Vector3(8.01,18.42,6.02),PUTZ[0],1)
		_fest(p+Y*9,Vector3(8.01,18.42,6.02))
		_rund(p+Y*18,6.17,0.15,9.81,Color("8b3c2b"),8,2)
		for k in 5:
			_box(p+Y*(1.75+3.31*k)+X*4.06,Vector3(0.17,1.73,1.18),OEL)
	_box(Vector3(-1880,9.67,-6.14),Vector3(6.6,6.35,18.1),PUTZ[2])
	_fest(Vector3(-1880,9.67,-6.14),Vector3(6.6,6.35,18.1))
	_box(Vector3(-1880,13,-6.14),Vector3(7,0.82,18.1),Color("9e4c34"))
	_bau=Transform3D(Basis(Y,PI/2),Vector3(-1876.42,0,-6.14))
	_schild(Y*9.67,10,1.33,"HOHES   TOR",Color("923829"))
	_bau=Transform3D.IDENTITY
	_buendel("Torberg")

func _wasserturm() -> void:
	var p:=Vector3(-1260,0,-100)
	_rund(p,5.05,3.67,19.5,Color("874e3d"),16,6)
	_fest(p+Y*10,Vector3(8.3,20,8.3))
	_rund(p+Y*19,3.75,7.3,3.05,OEL,16)
	_rund(p+Y*22,7.3,7.3,8.72,Color("b26745"),16,6)
	_rund(p+Y*30.6,7.84,0.18,4.16,BLECH,16)
	for i in 16:
		var a:=TAU*i/16
		_bau=Transform3D(Basis(Y,a),p)
		_front(Vector3(0,26,7.21),1.69,4.7,GLAS,4)
		_box(Vector3(0,23,7.31),Vector3(2.09,0.34,0.31),KALK)
	_bau=Transform3D.IDENTITY
	_buendel("Wasserturm",780)
