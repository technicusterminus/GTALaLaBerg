extends Node3D
## Nördliche Werkbuslinie. s ist die Entfernung ab der Bahnhofsquerung.
## Die Fahrbahn und der Fahrplan verwenden dieselbe Kurve ohne Wegversatz.
const Kurs := preload("res://linie/kurs.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const STRASSE := Color("55575b")
const EISEN := Color("303b43")
const DACH := Color("984832")
const OCKER := Color("eab354")
const PETROL := Color("146361")
const HECKE := Color("53733e")
const KALK := Color("f5e6bf")
const KIES := Color("b0a388")
const ZIEGEL := Color("aa563e")
const FENSTER := Color("487180")
const ALU := Color("96a59f")
const HOLZ := Color("77503a")
const SCHNEE := Color("fff3db")

var _netz := SurfaceTool.new()
var _stoff := ShaderMaterial.new()
var _rumpf := StaticBody3D.new()
var _rng := RandomNumberGenerator.new()


func baue() -> void:
	_rng.seed=618102
	_stoff.shader=preload("res://linie/landstoff.gdshader")
	add_child(_rumpf)
	_schutz(Vector3(-920,-0.64,-2931.14),Vector3(2360,1,5050))
	_schutz(Vector3(-2099,2,-2931.14),Vector3(2,8,5050))
	_schutz(Vector3(259,2,-2931.14),Vector3(2,8,5050))
	_schutz(Vector3(-920,2,-5455.14),Vector3(2360,8,2))
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	_wand(Vector3(-2100,-.224,-406.14),Vector3(260,-.224,-406.14),Vector3(260,-.224,-5456.14),Vector3(-2100,-.224,-5456.14),Color("8a9b50"),3)
	_block(Vector3(-2099,.93,-2931.14),Vector3(2,2.4,5050),HECKE,3)
	_block(Vector3(259,.93,-2931.14),Vector3(2,2.4,5050),HECKE,3)
	_block(Vector3(-920,.93,-5455.14),Vector3(2360,2.4,2),HECKE,3)
	_buendel("Wiesengrund",0)
	for start in range(400,5450,150):
		_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
		_abschnitt(start,mini(start+150,5450))
		_buendel("Land_%04d" % start,560)
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ueberfuehrung(1370)
	_ueberfuehrung(3660)
	_buendel("Anschluss_Auen",0)
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	_werk()
	_buendel("Schichttor",680)


func _buendel(titel: String,weite: float) -> void:
	var teil:=MeshInstance3D.new()
	teil.name=titel
	teil.mesh=_netz.commit()
	teil.material_override=_stoff
	teil.visibility_range_end=weite
	add_child(teil)
	_netz=SurfaceTool.new()


func _schutz(p: Vector3,m: Vector3) -> void:
	var form:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=m
	form.shape=box
	form.position=p
	_rumpf.add_child(form)


func _ort(s: float,x: float,h:=0.0) -> Vector3:
	return Vector3(Kurs.achse(s)+x,h,-6.14-s)


func _wand(a: Vector3,b: Vector3,c: Vector3,d: Vector3,f: Color,art:=0,links:=0.0,rechts:=0.0) -> void:
	_netz.set_normal((b-a).cross(c-a).normalized())
	_netz.set_color(f)
	_netz.set_uv(Vector2(links,art))
	_netz.add_vertex(a)
	_netz.set_uv(Vector2(rechts,art))
	_netz.add_vertex(c)
	_netz.add_vertex(b)
	if c!=d:
		_netz.set_uv(Vector2(links,art))
		_netz.add_vertex(a)
		_netz.add_vertex(d)
		_netz.set_uv(Vector2(rechts,art))
		_netz.add_vertex(c)


func _block(p: Vector3,m: Vector3,f: Color,art:=0) -> void:
	var x:=X*m.x*.5
	var y:=Y*m.y*.5
	var z:=Z*m.z*.5
	for i: float in [-1,1]:
		var a:=p+z*i
		_wand(a-x*i-y,a+x*i-y,a+x*i+y,a-x*i+y,f,art)
		a=p+x*i
		_wand(a-z*i-y,a-z*i+y,a+z*i+y,a+z*i-y,f,art)
		a=p+y*i
		_wand(a-x+z*i,a+x+z*i,a+x-z*i,a-x-z*i,f,art)


func _rund(p: Vector3,r: float,h: float,k: float,f: Color,n:=10,art:=0) -> void:
	var a:=X
	for i in n:
		var b:=X.rotated(Y,TAU*(i+1)/n)
		_wand(p+a*r,p+b*r,p+Y*h+b*k,p+Y*h+a*k,f,art)
		if k>0.0:
			_wand(p+Y*h,p+Y*h+a*k,p+Y*h+b*k,p+Y*h+b*k,f,art)
		a=b


func _schild(p: Vector3,b: float,h: float,wort: String,f: Color,tinte: Color,winkel:=0.0) -> void:
	var seite:=X.rotated(Y,winkel)
	var vorn:=Z.rotated(Y,winkel)
	var oben:=Y*h*.5
	var rand:=seite*b*.5
	_wand(p-rand-oben,p+rand-oben,p+rand+oben,p-rand+oben,f)
	_wand(p+rand-oben,p-rand-oben,p-rand+oben,p+rand+oben,ALU)
	var text:=Label3D.new()
	text.text=wort
	text.font_size=84
	text.pixel_size=minf(h*.008,b/(wort.length()*59.0))
	text.modulate=tinte
	text.outline_size=0
	text.double_sided=false
	text.rotation.y=winkel
	text.position=p+vorn*.022
	text.visibility_range_end=225
	add_child(text)


func _streifen(s: float,t: float,a: float,b: float,y: float,f: Color,art:=0) -> void:
	_wand(_ort(s,a,y),_ort(s,b,y),_ort(t,b,y),_ort(t,a,y),f,art,a,b)


func _abschnitt(von: int,bis: int) -> void:
	# Feldfarben und Fahrgassen wechseln parzellenweise. Keine koplanaren
	# Farbflächen an Straßenquerungen oder zwischen benachbarten Parzellen.
	var sorten: Array[Color]=[Color("8fa454"),Color("c49b4b"),Color("b1ab58"),Color("6b8b45"),Color("a78355"),Color("d4b568")]
	var links:=sorten[_rng.randi_range(0,5)]
	var rechts:=sorten[_rng.randi_range(0,5)]
	for s in range(von,bis,5):
		var t:int=s+5
		if s<5105:
			_streifen(s,t,-5.5,5.5,-.14,STRASSE,1)
			for seite: float in [-1,1]:
				var l:= -6.21 if seite<0 else 5.5
				_streifen(s,t,l,l+.71,-.152,KIES,3)
		if s<4400:
			# Der geschotterte Weg verbindet die Höfe mit der Haltestelle Auen.
			if s<2110 or s>=2150:
				_streifen(s,t,-8.39,-6.69,-.172,KIES,3)
			_streifen(s,t,-270,-51,-.188,links,4)
			_streifen(s,t,-41,-11,-.193,links,4)
			if s>=2600 and s<3150:
				_streifen(s,t,15,66,-.188,Color("4a8686"),9)
				_streifen(s,t,67,280,-.186,rechts,4)
			else:
				_streifen(s,t,13,270,-.186,rechts,4)
		_gleis(s,t)
		if s%50==0 and s<4380 and absf(s-2130)>25:
			for seite: float in [-1,1]:
				var p:=_ort(s,seite*6.37)
				_block(p+Y*.42,Vector3(.13,1.14,.11),SCHNEE)
				_block(p+Y*.73,Vector3(.133,.24,.113),EISEN)
				_block(p+Y*.73+Z*(.062*seite),Vector3(.07,.14,.012),OCKER,7)
		if s<4300 and s%25==0 and absf(s-2130)>28:
			for seite: float in [-1,1]:
				if _rng.randf()<.4: continue
				var p:=_ort(s+_rng.randf_range(-4,4),seite*_rng.randf_range(8.7,11.0))
				_baum(p,_rng.randf_range(5.3,10.8),s>3200 or s<800,true)
		if s>=2600 and s<3150 and s%10==0:
			var fusspunkt:=_ort(s,13)
			_block(fusspunkt+Y*.34,Vector3(.17,1.03,.22),ALU)
			_wand(fusspunkt+Y*.51,fusspunkt+Y*.82,_ort(s+10,13,.82),_ort(s+10,13,.51),ALU)
			_wand(_ort(s+10,13,.51),_ort(s+10,13,.82),fusspunkt+Y*.82,fusspunkt+Y*.51,ALU)
			_schutz(_ort(s+5,13,.31),Vector3(1.7,1,10.1))
			for j in 4:
				var p:=_ort(s+j*2.35,14.76,-.22)
				_rund(p,.34,_rng.randf_range(.59,1.37),.08,HECKE,4)
		if s%50==0:
			for seite: float in [-1,1]:
				var abstand:=_rng.randf_range(220,310)
				var huehe:=_rng.randf_range(18,76)
				_rund(_ort(s,seite*abstand,-8),_rng.randf_range(76,125),huehe,0,Color("708e63").darkened(_rng.randf()*.18),9)
				for j in 7:
					var f:=_ort(s+_rng.randf_range(0,47),seite*_rng.randf_range(79,142))
					_baum(f,_rng.randf_range(8,21),true,false)
		if s%100==0 and s>540 and s<4300:
			if s<1150 or s%400==0:
				_hof(s,1,s<1150)
			elif s%300==0:
				_hof(s,-1,false)
			elif s<2600:
				for j in 4:
					var p:=_ort(s+j*11,_rng.randf_range(18,46),-.17)
					_rund(p,1.01,1.48,1.01,Color("dfbd6b"),10)
					_rund(p+Y*.48,1.02,.049,1.02,HOLZ,10)
		if s>=4400 and s<5135:
			_dorf(s)
		if s==4300:
			for seite: float in [-1,1]:
				_block(_ort(s,seite*7.15,.88),Vector3(.09,2.1,.09),ALU)
				_schild(_ort(s,seite*7.15,1.89),2.58,.85,"Eisenried",OCKER,EISEN)
		if s==1780:
			_schild(_ort(s,9.0,2.66),4.4,1.46,"Auen  ↑    2 km",PETROL,SCHNEE)
			for x: float in [7.6,10.4]: _block(_ort(s,x,.92),Vector3(.1,2.26,.1),ALU)
		if s==5150: _wendeplatz()
		if s==5400:
			for i in 25: _baum(_ort(s+i%3*6,i*5.2-65),_rng.randf_range(7,14),i%4!=0,false)
		if s>=4400 and s%30==0 and s<5130 and absf(s-5000)>32:
			for seite: float in [-1,1]:
				if _quer(s,10): continue
				var p:=_ort(s,seite*7.3)
				_block(p+Y*2.83,Vector3(.11,5.85,.11),EISEN)
				_block(p+Y*5.77,Vector3(.74,.13,.74),PETROL)
				_block(p+Y*5.51,Vector3(.44,.45,.44),Color("ffce79"),7)
				_schutz(p+Y*2.81,Vector3(.17,5.8,.17))
		if s in [2130,5000]:
			# Die Auenhaltestelle liegt in einer Kurve. Der Hochbord folgt
			# deshalb der gemeinsamen Achse mit der gleichen Teilung von 5 m.
			for seite: float in [-1,1]:
				var linksrand:float=-12.5 if seite<0 else 5.5
				for j in 8:
					var a:float=s+j*5-20
					var b:=a+5.0
					_streifen(a,b,linksrand,linksrand+7,0,Color("bfb4a0"))
					_streifen(a,b,linksrand+(.0 if seite>0 else 6.8),linksrand+(.2 if seite>0 else 7.0),.006,KALK)
					_streifen(a,b,linksrand+(.8 if seite>0 else 5.8),linksrand+(1.2 if seite>0 else 6.2),.006,Color("ded4b6"))
					for k:float in [5.5,12.5]:
						var x:=seite*k
						var v:=_ort(a,x,-.225)
						var w:=_ort(b,x,-.225)
						_wand(v,w,w+Y*.23,v+Y*.23,KIES)
						_wand(w,v,v+Y*.23,w+Y*.23,KIES)
				for endpunkt:float in [-20.,20.]:
					var v:=_ort(s+endpunkt,linksrand,-.225)
					_block(v+Vector3(3.5,.112,0),Vector3(7,.222,.053),KIES)


func _gleis(s: float,t: float) -> void:
	_streifen(s,t,-49,-43,-.09,Color("716860"),4)
	for x: float in [-46.72,-45.28]:
		_streifen(s,t,x-.084,x+.084,.144,ALU)
	for i in 5:
		var p:=_ort(s+i+.5,-46)
		_wand(p-X*1.35+Z*.13,p+X*1.35+Z*.13,p+X*1.35-Z*.13,p-X*1.35-Z*.13,HOLZ)
	if int(s)%50==0:
		_block(_ort(s,-48.3,3.8),Vector3(.18,7.99,.22),EISEN)
		_block(_ort(s,-46.8,6.42),Vector3(3.2,.11,.13),EISEN)
		_block(_ort(s,-46.0,6.19),Vector3(.12,.47,.12),ALU)
	_wand(_ort(s,-46,5.9),_ort(t,-46,5.9),_ort(t,-46,5.96),_ort(s,-46,5.96),EISEN)


func _baum(p: Vector3,h: float,fichte: bool,nah: bool) -> void:
	var stamm:=HOLZ.darkened(_rng.randf()*.3)
	var farbe:=Color("2d5a45") if fichte else Color("67853c")
	if not fichte and _rng.randf()<.22: farbe=Color("c17831")
	farbe=farbe.lightened(_rng.randf()*.13)
	_rund(p-Y*.22,h*.028,h*.62,h*.013,stamm,5)
	if fichte:
		for i in (3 if nah else 2):
			_rund(p+Y*h*(.13+i*.187),h*(.203-i*.036),h*(.65-i*.052),0,farbe.lightened(.034*i),7)
	else:
		_rund(p+Y*h*.38,h*.12,h*.21,h*.34,farbe.darkened(.19),8)
		_rund(p+Y*h*.59,h*.34,h*.25,h*.24,farbe,8)
		_rund(p+Y*h*.84,h*.24,h*.18,0,farbe.lightened(.12),8)
		for j in 3:
			var a:=X.rotated(Y,TAU*j/3)
			_rund(p+a*h*.232+Y*h*.49,h*.17,h*.32,h*.074,farbe.lightened(.04*j),6)
	if nah:
		_schutz(p+Y*h*.22,Vector3(.39,h*.56,.39))
		_rund(p-Y*.18,.55,.78,.31,HECKE,6)

func _hof(s: float,seite: float,gewerbe: bool) -> void:
	var p:=_ort(s,seite*23)
	if gewerbe:
		_halle(p,20,45,_rng.randf_range(7,11),seite,ZIEGEL if int(s)%200==0 else PETROL)
		for j in 3:
			var ort:=_ort(s-12+j*12,43)
			_silo(ort,4.52,15+j*2)
		for j in 7:
			var a:=_ort(s+j*6.7-21,10.8)
			_block(a+Y*.68,Vector3(.13,1.71,.13),EISEN)
	else:
		_haus(p,seite,9.3,15.2,2,KALK)
		var stadel:=_ort(s+27,seite*25)
		_haus(stadel,seite,12.4,22,1,HOLZ)
		_silo(_ort(s+16,seite*33),2.6,8.7)
		for j in 11:
			var a:=_ort(s+j*2-10,seite*12.4)
			_block(a+Y*.38,Vector3(.11,1.13,.14),HOLZ)
			for y: float in [.22,.72]:
				_block(a+Y*y-Z,Vector3(.1,.13,2.1),Color("b78957"))
		for j in 4:
			_baum(_ort(s-22+j*1.3,seite*(13.8+5.0*j)),_rng.randf_range(4,8),false,true)


func _haus(p: Vector3,seite: float,b: float,t: float,stock: int,putz: Color) -> void:
	var h:=stock*2.85+.61
	var innen:=-seite
	var farbe:=DACH.darkened(_rng.randf()*.3)
	var rahmen:=PETROL if _rng.randf()>.45 else Color("895040")
	var mauer:=p+Y*(h*.5-.1)
	var mass:=Vector3(b,h+.2,t)
	_block(mauer,mass,putz)
	_schutz(mauer,mass)
	_block(p+Y*.18,Vector3(b+.18,.55,t+.18),ALU.darkened(.24))
	var oben:=p+Y*h
	var krone:=oben+Y*(b*.36)
	for n: float in [-1,1]:
		var rand:=oben+X*n*(b*.5+.6)-Y*.19
		var giebel:=oben+Z*t*.5*n
		var z:=Z*n*(t*.5+.46)
		_wand(giebel-X*b*.5*n,giebel+X*b*.5*n,giebel+Y*b*.36,giebel+Y*b*.36,putz)
		_wand(krone+z,rand+z,rand-z,krone-z,farbe,8)
		_wand(krone-z,rand-z,rand+z,krone+z,HOLZ)
		_block(rand,Vector3(.16,.23,t+.98),HOLZ)
		_block(giebel+Y*.98+Z*n*.09,Vector3(.91,1.2,.23),rahmen)
		_block(giebel+Y*.98+Z*n*.19,Vector3(.69,1.01,.12),FENSTER,6)
		for r in stock:
			for m: float in [-1,0,1]:
				var e:=giebel+X*m*b*.306+Y*(1.54+2.86*r-h)+Z*n*.08
				_block(e,Vector3(1.37,1.53,.14),SCHNEE)
				_block(e+Z*n*.075,Vector3(1.18,1.26,.084),FENSTER,6)
				_block(e+Z*n*.141,Vector3(.07,1.28,.032),SCHNEE)
	var front:=p+X*innen*(b*.5+.03)
	var f:=maxi(3,roundi(t/3.3))
	for i in f:
		var winkel:=front+Z*t*((i+.5)/f-.5)
		for r in stock:
			var e:=winkel+Y*(r*2.85+1.53)
			if i==floori(f/2.0) and r==0:
				_block(winkel+Y*1.16,Vector3(.24,2.38,1.48),rahmen)
				_block(winkel+Y*2.45+X*innen*.62,Vector3(1.52,.23,2.34),farbe)
				_block(winkel+Y*1.73+X*innen*.14,Vector3(.06,.68,.77),FENSTER,6)
			else:
				_block(e,Vector3(.17,1.57,1.39),SCHNEE)
				_block(e+X*innen*.13,Vector3(.11,1.33,1.19),FENSTER.lightened(_rng.randf()*.26),6)
				_block(e+X*innen*.21,Vector3(.09,1.35,.067),KALK)
				for n: float in [-1,1]:
					_block(e+Z*n*.93,Vector3(.19,1.57,.44),rahmen)
				if i%2==1:
					_block(e+X*innen*.24-Y*.66,Vector3(.54,.24,1.53),HOLZ)
					_block(e+X*innen*.25-Y*.49,Vector3(.44,.16,1.46),Color("c54e35"))
	_block(krone+Z*t*.27,Vector3(.66,2.51,.66),putz.darkened(.26))
	_block(krone+Z*t*.27+Y*1.27,Vector3(.82,.16,.82),EISEN)


func _silo(p: Vector3,r: float,h: float) -> void:
	_rund(p-Y*.2,r,h+.2,r,ALU,14)
	_rund(p+Y*h,r+.13,r*.51,.2,EISEN,14)
	for i in 6:
		_rund(p+Y*h*i/6.0,r+.12,.19,r+.12,PETROL,14)
	_schutz(p+Y*h*.5,Vector3(1.63*r,h,1.63*r))


func _halle(p: Vector3,b: float,t: float,h: float,seite: float,f: Color) -> void:
	var ort:=p+Y*(h*.5-.09)
	var mass:=Vector3(b,h+.19,t)
	_block(ort,mass,f,5 if f==ZIEGEL else 8)
	_schutz(ort,mass)
	_block(p+Y*h,Vector3(b+.88,.45,t+.88),EISEN)
	_block(p+Y*(h-.55),Vector3(b+.35,.61,t+.35),KALK)
	var breite:=maxi(2,roundi(t/6.8))
	for j in breite:
		var v:=p-X*seite*b*.5+Z*t*((j+.5)/breite-.5)
		_block(v+Y*2.29,Vector3(.44,4.71,4.94),EISEN)
		_block(v+Y*2.14-X*seite*.24,Vector3(.16,4.27,4.38),PETROL)
		for k in 5: _block(v+Y*(.58+.74*k)-X*seite*.34,Vector3(.047,.081,4.4),ALU)
		_block(v+Y*4.86-X*seite*.6,Vector3(1.8,.14,5.1),OCKER)
		_block(v+Y*(h-1.72),Vector3(.23,1.24,5.01),FENSTER,6)
	for n: float in [-1,1]:
		var front:=p+Z*n*(t*.5+.11)
		var anzahl:=roundi(b/4.)
		for j in anzahl:
			var v:=front+X*b*((j+.5)/anzahl-.5)
			_block(v+Y*h*.56,Vector3(2.85,h*.54,.17),KALK)
			_block(v+Y*h*.56+Z*n*.12,Vector3(2.49,h*.51,.15),FENSTER.lightened(_rng.randf()*.1),6)
			for k in 3:
				_block(v+Y*h*(.41+.14*k)+Z*n*.22,Vector3(2.51,.093,.11),EISEN)
			_block(v+Y*h*.56+Z*n*.22,Vector3(.093,h*.51,.11),EISEN)


func _quer(s: float,r: float) -> bool:
	return absf(s-4530)<r or absf(s-4780)<r or absf(s-5070)<r


func _dorf(s: int) -> void:
	if s<5100:
		for seite: float in [-1,1]:
			if not _quer(s+2.5,6.0) and absf(s+2.5-5000)>21:
				_block(_ort(s+2.5,seite*7.42,-.084),Vector3(3.84,.156,5),Color("cfc0a7"))
				_block(_ort(s+2.5,seite*5.61,-.063),Vector3(.22,.151,4.94),KALK)
	if s in [4530,4780,5070]:
		_block(_ort(s,37.75,-.19),Vector3(64.5,.1,9.4),STRASSE,2)
		_block(_ort(s,-19.75,-.19),Vector3(28.5,.1,9.4),STRASSE,2)
		for n: float in [-1,1]:
			for j in 6:
				_block(_ort(s+(j-2.5)*1.4,n*8.15,-.133),Vector3(3.1,.014,.61),SCHNEE)
			for j in 8:
				_block(_ort(s+6*n,16+j*6,-.057),Vector3(5.96,.14,2.61),KIES)
		_baum(_ort(s,-38),9,false,true)
	if s%25==0 and s<4920 and not _quer(s,20):
		var farben: Array[Color]=[Color("e5c595"),Color("e8c48a"),KALK,Color("d89568"),Color("a3b6a4")]
		for n: float in [-1,1]:
			var x:=_rng.randf_range(17.5,21)
			var p:=_ort(s,x*n)
			var f:=farben[_rng.randi_range(0,4)]
			_haus(p,n,_rng.randf_range(8.7,11.1),_rng.randf_range(13.3,17.1),_rng.randi_range(2,3),f)
			_block(_ort(s,n*11.48,-.063),Vector3(6.7,.15,2.47),KIES)
			_baum(_ort(s+7,10.86*n),_rng.randf_range(4.5,7.1),false,true)
			_block(_ort(s-5,10.01*n,.39),Vector3(.85,1.08,6.36),HECKE)
			if n>0:
				_haus(_ort(s,45),1,10.8,14.7,2,f)
	if s>=4530 and s<5070:
		_block(_ort(s+2.5,70,-.194),Vector3(9.4,.103,5),STRASSE,2)
		if s%60==0 and not _quer(s,23):
			_halle(_ort(s,94),25,34,8.1,1,ZIEGEL if s%120==0 else ALU)


func _wendeplatz() -> void:
	var m:=_ort(5150,0,-.191)
	var a0:=_ort(5105,0,-.14)
	_wand(a0-X*5.5,a0+X*5.5,m+X*30+Y*.051,m-X*30+Y*.051,STRASSE,2)
	for i in 32:
		var a:=X.rotated(Y,PI*i/32.0)
		var b:=X.rotated(Y,PI*(i+1)/32.0)
		var p:=m+Y*.051
		_wand(p,p+a*30,p+b*30,p+b*30,STRASSE,2)
		_wand(p+a*30,p+a*31,p+b*31,p+b*30,KIES,3)
	for j in 25:
		var a:=TAU*(j+1)/27
		var richtung:=Z.rotated(Y,a)
		if richtung.z>.55: continue
		var p:=m+richtung*30.4
		_rund(p,.18,.9,.16,PETROL,7)
		_rund(p+Y*.62,.181,.18,.181,SCHNEE,7)
		_schutz(p+Y*.45,Vector3(.34,.95,.34))
		if j%2==1: _baum(p+richtung*3,_rng.randf_range(6,9),false,true)
	_halle(_ort(5208,3),72,30,12,1,ZIEGEL)
	_schild(_ort(5192.55,3,7.89),28,3.8,"E I S E N R I E D",PETROL,KALK)
	_schild(_ort(5192.55,3,4.98),19,1.73,"GIESSEREI   ·   SEIT 1926",OCKER,EISEN)
	for x: float in [-21,-13,28]:
		var p:=_ort(5220,x)
		_rund(p,2,34,1.46,ZIEGEL,12,5)
		for i in 3: _rund(p+Y*(26+3*i),1.69,1.24,1.69,KALK,12)


func _ueberfuehrung(s: float) -> void:
	var p:=_ort(s,0)
	_block(p+Y*6.67,Vector3(205,1.24,16),Color("a6a391"))
	_block(p+Y*7.35,Vector3(205,.16,15.66),STRASSE)
	for n: float in [-1,1]:
		var rand:=p+Z*7.9*n
		_block(rand+Y*6.56,Vector3(205,.25,.32),PETROL)
		for i in 42:
			_block(rand+X*(i*5-102)+Y*7.75,Vector3(.12,1.43,.13),EISEN)
		for h: float in [7.6,8.15]:
			_block(rand+Y*h,Vector3(205,.094,.1),EISEN)
		for x: float in [12.4,34,54,77]:
			var stand:=p+X*x*n+Y*2.96
			_block(stand,Vector3(1.86,6.29,12.99),Color("aeaaa0"))
			_schutz(stand,Vector3(1.86,6.29,12.99))
		_rund(p+X*n*117-Y*1.74,42,9.4,23,Color("648256"),12)
	_schild(p+Vector3(0,6.89,8.27),8.1,1.52,"Auen  /  Nordring" if s>2000 else "Westwerk  /  Süd",PETROL,SCHNEE)

func _werk() -> void:
	# Südlich des Platzes steht der Schichtwechsel im Mittelpunkt. Die Pforte
	# bleibt auf Höhe des Bürgersteigs frei und der Bahnsteig ist einsehbar.
	var tor:=_ort(5014,15)
	_block(_ort(5014,15.4,-.085),Vector3(5.8,.17,12),Color("c9beac"))
	_block(_ort(5014,30.1,-.167),Vector3(23.6,.035,10),STRASSE,2)
	for seite: float in [-1,1]:
		var pfosten:=tor+Z*5.38*seite+Y*2.88
		_block(pfosten,Vector3(1.48,5.97,1.53),ZIEGEL,5)
		_schutz(pfosten,Vector3(1.48,5.97,1.53))
		_block(pfosten+Y*2.72,Vector3(1.54,.46,1.66),KALK)
		_block(pfosten-X*.84+Y*.64,Vector3(.32,.68,.43),OCKER,7)
		var mauer:=pfosten+Z*seite*12-Y*1.93
		_block(mauer,Vector3(.69,2.4,22.58),ZIEGEL,5)
		_schutz(mauer,Vector3(.69,2.4,22.58))
		_block(mauer+Y*1.17,Vector3(.8,.19,22.64),KALK)
		for j in 17:
			_block(mauer+Y*1.7+Z*(j-8)*1.32,Vector3(.09,1,.09),EISEN)
		_block(mauer+Y*2.2,Vector3(.11,.085,22.66),EISEN)
	_block(tor+Y*6.18,Vector3(1.52,1.71,12.7),PETROL)
	_block(tor+Y*7.11,Vector3(1.84,.22,13.07),OCKER)
	_schild(tor+Y*6.18-X*.82,12.36,1.5,"SCHICHTTOR   /   1",PETROL,SCHNEE,-PI/2)
	_schild(tor+Y*4.74-X*.54,7.53,.81,"LOHNAUSGABE     →",OCKER,EISEN,-PI/2)
	_halle(_ort(4972,34),25,41,11,1,ZIEGEL)
	_halle(_ort(5028,50),23,62,12,1,ALU)
	_haus(_ort(5015,-27),-1,12.52,25,2,KALK)
	_schild(_ort(5015,-20.4,4.36),8.2,1.21,"BAHNHOF",PETROL,SCHNEE,PI/2)
	_block(_ort(5000,-39.55,.14),Vector3(8.35,.67,162),KIES)
	_block(_ort(5000,-43.27,.49),Vector3(.23,.044,161.61),KALK)
	_block(_ort(5000,-39.47,5.37),Vector3(7.21,.56,89.2),PETROL)
	_schutz(_ort(5000,-39.55,.14),Vector3(8.35,.67,162))
	for i in 12:
		var p:=_ort(4958+i*7.64,-39.62,2.81)
		_block(p,Vector3(.29,4.71,.29),EISEN)
		_block(p+Y*2.31,Vector3(6.78,.32,.29),OCKER)
	for n: float in [-1,1]:
		_schild(_ort(5000+n*35,-39.4,3.98),5.24,.84,"Eisenried",PETROL,SCHNEE)
		var u:=_ort(5000+n*37,12.2)
		_rund(u,.32,9.3,.21,ALU)
		_block(u+Y*8.74+X*.96,Vector3(1.85,1.1,.1),PETROL)
	for i in 3:
		_silo(_ort(4943+i*8,60),3.7,21.8)
	for s: float in [4840,4930,5085]:
		_halle(_ort(s,-82),41,60,15,-1,ZIEGEL)
	_wasserturm(_ort(5049,21))
	_schild(_ort(4957,9,2.4),5.18,1.22,"Schichttor    →",PETROL,SCHNEE)
	for x: float in [7.56,10.44]: _block(_ort(4957,x,.87),Vector3(.12,2.17,.12),EISEN)


func _wasserturm(p: Vector3) -> void:
	_rund(p-Y*.22,5.25,2.17,4.83,ALU,18)
	_rund(p+Y*1.95,4.82,21.65,3.42,ZIEGEL,18,5)
	_schutz(p+Y*9,Vector3(8.24,18,8.24))
	for j in 8:
		var richtung:=Z.rotated(Y,TAU*j/8)
		for i in 4:
			var turmfenster:=p+Y*(4.4+i*4.66)+richtung*(4.61-i*.295)
			_rund(turmfenster,.419,1.91,.37,EISEN,8)
	_rund(p+Y*23.6,3.54,2.96,7.27,PETROL,18)
	_rund(p+Y*26.56,7.31,5.86,7.31,KALK,18)
	for y in [26.7,31.9]:
		_rund(p+Y*y,7.51,.44,7.51,OCKER,18)
	_rund(p+Y*32.42,7.95,5.89,.5,PETROL,18)
	_rund(p+Y*38.31,.45,2.4,.08,EISEN)
	_schild(p+Vector3(0,29.3,7.39),9.38,1.85,"EISENRIED",PETROL,SCHNEE)
	_schild(p+Vector3(-7.39,29.3,0),9.38,1.85,"EISENRIED",PETROL,SCHNEE,-PI/2)
