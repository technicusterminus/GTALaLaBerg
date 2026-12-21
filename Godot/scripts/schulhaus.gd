extends Node3D
## Schulflügel am Sportfeld. Lokale +Z-Achse zum Hof, +X zum Sportfeld.
const LAGE:=preload("res://scripts/schulwand.gd").LAGE
const HOEHE:=3.42
const PUTZ:="eee8d8"
const RAHMEN:="365864"
const EICHE:="bd895c"
const BLAU:="166771"
const SCHILD:=["Unser Lech","Farben mischen","Mathematik","Landsberg"]
var _teile:Array[Transform3D]=[]
var _toene:Array[Color]=[]
var _fest:=StaticBody3D.new()
var _glas:=StandardMaterial3D.new()
var _nah:=Node3D.new()
var _fluegel:Array[Node3D]=[]
var _sperren:Array[CollisionShape3D]=[]
var _licht:Array[OmniLight3D]=[]
var _staerke:Array[float]=[]
var _raeume:Array[Node3D]=[]
var spalt:=0.0

func baue() -> void:
	name="Platanenschule"
	transform=LAGE
	_fest.name="Schulwände"
	add_child(_fest)
	add_child(_nah)
	_glas.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	_glas.albedo_color=Color(0.30,0.54,0.62,0.29)
	_glas.roughness=0.16
	_glas.metallic=0.22
	Wetter.regenschutz(self,Vector3(8,3.54,-13.93),Vector3(15.96,7.17,27.87))
	_fassade()
	preload("res://scripts/schulhof.gd").new().baue(self)
	_buendeln(self,"Schulhof und Fassade")
	_grundriss()
	_treppe()
	_buendeln(self,"Innenwände und Treppe")
	for i in 2:
		_stock(i)
	_buendeln(_nah,"Garderoben und Leseinseln")
	_nah.hide()
	_nah.process_mode=Node.PROCESS_MODE_DISABLED

func innen(p:Vector3) -> bool:
	var a:=to_local(p)
	if a.x<0 or a.x>16 or a.y<= -0.5 or a.y>=6.85 or a.z<= -28:return false
	# Nur vor den beiden Schiebetüren die Kamera früh heranholen.
	return a.z<0 or (a.z<1.3 and absf(a.x-5.10)<1.42 and a.y<2.47)

func aktualisieren(ort:Vector3,blick:Vector3,dt:float) -> void:
	var p:=to_local(ort)
	var b:=to_local(blick)
	# Die Möbel tragen auch die Tischkollisionen. Eine Filmkamera außerhalb
	# des Hofs darf sie einer Figur im Klassenzimmer nicht entziehen.
	const MITTE:=Vector3(8,3,-14)
	var sichtbar:=b.distance_squared_to(MITTE)<90.0*90.0 or p.distance_squared_to(MITTE)<26.0*26.0
	if _nah.visible!=sichtbar:
		_nah.visible=sichtbar
		_nah.process_mode=Node.PROCESS_MODE_INHERIT if sichtbar else Node.PROCESS_MODE_DISABLED
	if sichtbar:
		for raum in _raeume:
			raum.visible=b.distance_squared_to(raum.position)<42.0*42.0 or p.distance_squared_to(raum.position)<12.0*12.0
		# Auf der Treppe überblenden. Bei der Außenansicht gelten beide
		# Fensterreihen als sichtbar, unabhängig von der Höhe der Kamera.
		var aussen:=b.z>0 or b.x>16.0
		for i in _licht.size():
			var lampe:=_licht[i]
			var abstand:=b.distance_to(lampe.position)
			var hoehe:=absf(b.y-lampe.position.y+1.4)
			var faktor:=1.0-smoothstep(23.0,33.0,abstand)
			if not aussen and lampe.position.z> -10.6:
				faktor*=1.0-smoothstep(1.75,3.35,hoehe)
			lampe.visible=faktor>0.005
			if lampe.visible:lampe.light_energy=_staerke[i]*faktor
	var offen:=absf(p.x-5.10)<1.92 and absf(p.y)<1.6 and absf(p.z)<3.05
	var neu:=move_toward(spalt,1.26 if offen else 0.0,3.9*dt)
	if spalt==neu:return
	spalt=neu
	for i in 2:
		_fluegel[i].position.x=5.1+(spalt+0.605)*(2*i-1)
		_sperren[i].set_deferred("disabled",spalt>1.18)

func _form(p:Vector3,d:Vector3,basis:=Basis.IDENTITY,eltern:StaticBody3D=null) -> CollisionShape3D:
	var form:=CollisionShape3D.new()
	var k:=BoxShape3D.new()
	k.size=d
	form.shape=k
	form.transform=Transform3D(basis,p)
	(eltern if eltern!=null else _fest).add_child(form)
	return form

func teil(p:Vector3,d:Vector3,ton:String,fest:=false,basis:=Basis.IDENTITY) -> void:
	_teile.append(Transform3D(basis*Basis.from_scale(d),p))
	_toene.append(Color(ton).srgb_to_linear())
	if fest:_form(p,d,basis)

func _q(x:float,y:float,z:float,b:float,h:float,t:float,ton:String,fest:=false) -> void:
	teil(Vector3(x,y,z),Vector3(b,h,t),ton,fest)

func _buendeln(ort:Node3D,titel:String) -> void:
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=BoxMesh.new()
	mm.instance_count=_teile.size()
	for i in _teile.size():
		mm.set_instance_transform(i,_teile[i])
		mm.set_instance_color(i,_toene[i])
	var stoff:=ShaderMaterial.new()
	stoff.shader=preload("res://shader/schulmaterial.gdshader")
	stoff.set_shader_parameter("koernung",preload("res://texturen/putz.jpg"))
	var gruppe:=MultiMeshInstance3D.new()
	gruppe.name=titel
	gruppe.multimesh=mm
	gruppe.material_override=stoff
	ort.add_child(gruppe)
	_teile.clear()
	_toene.clear()

func _scheibe(ort:Node3D,p:Vector3,d:Vector3,ton:="") -> void:
	var glas:=MeshInstance3D.new()
	var netz:=BoxMesh.new()
	netz.size=d
	glas.mesh=netz
	if ton.is_empty():glas.material_override=_glas
	else:
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color(ton)
		glas.material_override=mat
	glas.position=p
	ort.add_child(glas)

func _text(wort:String,p:Vector3,px:float,dreh:=0.0,ton:="fff9eb",weit:=false) -> void:
	var schild:=Label3D.new()
	schild.text=wort
	schild.position=p
	schild.pixel_size=px
	schild.font_size=56
	schild.outline_size=0
	schild.modulate=Color(ton)
	schild.rotation.y=dreh
	schild.visibility_range_end=110 if weit else 28
	(self if weit else _nah).add_child(schild)

func _fassade() -> void:
	# Bestandsdach mit einem Gefälle von 46,8 cm über der Hofseite.
	teil(Vector3(8,7.04,-0.16),Vector3(16,0.66,0.36),"d7d2c2",false,Basis(Vector3.BACK,-0.02925))
	_q(15.80,6.92,-13.98,0.39,0.54,27.96,"d7d2c2")
	_q(7.99,-0.60,-0.16,15.98,1.20,0.38,"92887a")
	_q(15.79,-0.60,-13.98,0.415,1.2,27.96,"92887a")
	for i in 2:
		var y:=i*HOEHE
		# Seitliche Bandfenster mit tiefen Laibungen und Oberlichtern.
		_q(15.79,y+0.43,-13.98,0.40,0.86,27.96,PUTZ)
		_q(15.79,y+3.06,-13.98,0.40,0.72,27.96,PUTZ)
		_q(15.79,y+0.871,-13.98,0.57,0.06,27.96,"adb7b3")
		_q(15.87,y+2.25,-13.98,0.14,0.063,27.96,RAHMEN)
		_scheibe(self,Vector3(15.85,y+1.78,-13.98),Vector3(0.026,1.84,27.94))
		for j in 21:
			var z:float=-0.08-j*1.39
			_q(15.88,y+1.78,z,0.18,1.86,0.087,RAHMEN)
			if j%4==0:_q(16.03,y+1.63,z,0.14,3.57,0.19,"64818b")
		for feld in [[0.0,2.52],[7.68,15.97]]:
			_front(feld[0],feld[1],y)
		if i==1:_front(2.52,7.68,y)
	_form(Vector3(15.83,3.4,-13.98),Vector3(0.17,6.8,27.96))
	_form(Vector3(1.95,1.68,-0.10),Vector3(3.9,3.36,0.21))
	_form(Vector3(11.15,1.68,-0.10),Vector3(9.70,3.36,0.21))
	_form(Vector3(7.99,4.99,-0.10),Vector3(15.98,4.99,0.21))
	for x in [0.08,2.52,7.68,11.83,15.89]:
		_q(x,3.35,0.06,0.16,7.28,0.20,"60808a")
	_portal()

func _front(l:float,r:float,y:float) -> void:
	var m:=(l+r)*0.5
	var b:=r-l
	_q(m,y+0.43,-0.16,b,0.86,0.38,PUTZ)
	_q(m,y+3.06,-0.16,b,0.72,0.38,PUTZ)
	_q(m,y+0.87,-0.15,b,0.055,0.57,"a3afac")
	_q(m,y+2.27,-0.08,b,0.06,0.16,RAHMEN)
	_scheibe(self,Vector3(m,y+1.78,-0.10),Vector3(b,1.84,0.026))
	var n:=roundi(b/1.35)
	for j in n:
		_q(l+float(j)*b/n,y+1.78,-0.09,0.076,1.86,0.17,RAHMEN)

func _portal() -> void:
	_q(5.1,2.95,-0.12,5.16,0.94,0.38,BLAU)
	# Die seitlichen Festfelder sitzen auf einem massiven Sockel.
	for x in [3.19,7.01]:
		_q(x,-0.15,0.025,1.42,0.38,0.29,"7d776d")
	_q(5.1,-0.04,0.012,2.42,0.072,0.095,"838988")
	# Schalung an der Stirnseite zwischen den Fenstern.
	for j in 17:
		_q(7.93+0.477*j,3.44,0.056,0.459,1.28,0.06,"b88b64" if j%3 else "a9815e")
	_q(11.77,3.43,0.097,8.15,0.022,0.018,"84644c")
	for j in 17:
		_q(7.93+0.477*j,3.44,0.094,0.026,1.28,0.022,"885d42")
	_q(11.77,2.80,0.091,8.16,0.068,0.074,RAHMEN)
	_q(5.1,2.69,1.07,5.62,0.18,2.55,RAHMEN)
	_q(5.1,2.69,2.36,5.68,0.30,0.08,BLAU)
	_text("PLATANENSCHULE",Vector3(5.1,2.70,2.414),0.0040,0,"fffef5",true)
	for i in 30:_q(2.46+0.18*i,2.575,1.12,0.144,0.05,2.29,EICHE)
	for i in 2:
		var s:=2*i-1
		var mitte:=5.1+1.9*s
		_scheibe(self,Vector3(mitte,1.24,-0.18),Vector3(1.39,2.48,0.026))
		_q(mitte,1.03,-0.16,1.28,0.088,0.044,BLAU)
		for a in [1.24,2.52]:_q(5.1+s*a,1.24,-0.15,0.094,2.5,0.21,RAHMEN)
		var blatt:=Node3D.new()
		add_child(blatt)
		blatt.position=Vector3(5.1+s*0.605,0.0,-0.017)
		_fluegel.append(blatt)
		_scheibe(blatt,Vector3(0,1.235,0),Vector3(1.20,2.47,0.025))
		_scheibe(blatt,Vector3(0,1.03,0),Vector3(1.21,0.09,0.041),BLAU)
		for j in [-1,1]:
			_scheibe(blatt,Vector3(0.581*j,1.24,0),Vector3(0.05,2.48,0.079),RAHMEN)
			_scheibe(blatt,Vector3(0,1.24+j*1.196,0),Vector3(1.21,0.09,0.083),RAHMEN)
		var koerper:=StaticBody3D.new()
		blatt.add_child(koerper)
		_sperren.append(_form(Vector3(0,1.235,0),Vector3(1.2,2.47,0.05),Basis.IDENTITY,koerper))
	_q(5.10,0.008,-0.93,2.63,0.016,1.76,"454549")
	_q(5.1,2.47,0.0,5.06,0.11,0.21,"283a41")

func _grundriss() -> void:
	_q(8,-0.11,-13.95,15.92,0.22,27.90,"bcb6a6",true)
	_q(0.13,3.37,-13.90,0.26,6.78,27.8,PUTZ,true)
	_q(7.92,3.37,-27.69,15.7,6.78,0.27,PUTZ,true)
	_q(7.92,6.68,-13.90,15.61,0.24,27.8,"eeeae3",true)
	# Die Öffnung in der Zwischendecke lässt beide Läufe und das Podest frei.
	_q(9.68,3.28,-13.95,12.38,0.28,27.9,"bbb5a5",true)
	_q(1.81,3.28,-3.6,3.36,0.28,7.2,"bbb5a5",true)
	_q(1.81,3.28,-19.95,3.36,0.28,15.90,"bbb5a5",true)
	for i in 2:
		var y:=HOEHE*i
		_q(1.85,y+1.57,-12.1,3.38,3.14,0.20,PUTZ,true)
		# Wand zwischen Treppenauge und Hauptflur, dahinter Garderobennischen.
		_q(3.47,y+1.57,-17.35,0.16,3.14,20.36,PUTZ,true)
		_q(1.81,y+1.57,-20.4,3.2,3.14,0.15,PUTZ,true)
		_q(6.70,y+1.57,-24.08,0.20,3.14,6.94,PUTZ,true)
		_q(6.70,y+1.57,-17.97,0.20,3.14,0.78,PUTZ,true)
		for j in 2:
			var z:float=-4.55-j*8.62
			var tz:=z+2.85
			_q(11.22,y+1.58,z-4.31,9.20,3.16,0.22,PUTZ,true)
			_q(6.7,y+1.57,tz+1.08,0.2,3.14,0.74,PUTZ,true)
			_q(6.7,y+1.57,tz-3.98,0.2,3.14,6.54,PUTZ,true)
			_q(6.7,y+2.76,tz,0.2,0.76,1.42,PUTZ,true)
			for s in [-1,1]:
				_q(6.69,y+1.19,tz+s*0.73,0.31,2.38,0.09,EICHE)
			_q(6.69,y+2.37,tz,0.30,0.10,1.54,EICHE)
			# Geöffneter Türflügel liegt innen an der Wand.
			_q(7.48,y+1.15,tz+0.78,1.36,2.30,0.05,"d1a878",true)
			_q(7.98,y+1.02,tz+0.72,0.19,0.04,0.09,RAHMEN)
			_q(11.20,y+0.048,z-4.183,8.8,0.096,0.034,"816348")
			_q(11.20,y+0.005,z,8.79,0.01,8.39,["c7b08e","d6c6ab"][i])
		# Bereiche hinter der Treppenwand sind kein zugänglicher Raum.
		_q(5.07,y+0.005,-13.96,2.93,0.01,27.13,"bebcae")
		_q(6.53,y+0.058,-5.98,0.16,0.116,7.0,"78664d")
		_q(6.53,y+0.058,-14.35,0.16,0.116,6.45,"78664d")
		_q(3.57,y+0.055,-17.35,0.06,0.11,20.34,"79684c")
		if i==0:
			_q(1.02,1.26,-7.24,1.53,2.52,0.10,"b88960",true)
			for n in 14:_q(0.34+0.109*n,1.26,-7.17,0.066,2.50,0.055,"d8ad77")
		else:
			_q(2.65,y+0.54,-7.20,1.67,1.08,0.094,BLAU,true)
			_q(2.65,y+1.09,-7.20,1.71,0.07,0.14,EICHE)

func _treppe() -> void:
	const ANTRITT:=-7.20
	const TIEFE:=0.30
	const STEIGUNG:=HOEHE/20
	_q(1.82,HOEHE/2-0.10,-11.1,3.13,0.20,1.8,"c6b59b",true)
	_q(1.82,0.77,-11.85,3.13,1.55,0.12,PUTZ,true)
	_q(1.82,2.32,-8.70,0.105,4.64,3.0,"ded7c3",true)
	_q(1.82,4.65,-8.70,0.14,0.07,3.04,EICHE)
	for i in 2:
		var x:=2.63 if i==0 else 1.03
		var m:=5 if i==0 else 15
		var s:=1-2*i
		var a:=atan2(STEIGUNG,TIEFE)*s
		var basis:=Basis(Vector3.RIGHT,a)
		var laenge:=Vector2(3.0,HOEHE/2).length()
		teil(Vector3(x,m*STEIGUNG-0.085,-8.7),Vector3(1.53,0.147,laenge),"b8ae98",true,basis)
		for j in 10:
			var z:float=ANTRITT-(j+0.5)*TIEFE
			var h:float=(j+1 if i==0 else 20-j)*STEIGUNG
			_q(x,h-STEIGUNG/2,z,1.52,STEIGUNG,TIEFE,"b5a995")
			_q(x,h-0.018,z,1.54,0.036,0.32,"d9d4c6")
			_q(x,h+0.001,z+s*0.121,1.51,0.004,0.037,RAHMEN)
			if j%3==0:
				for seite in [-1,1]:
					_q(x+seite*0.712,h+0.751,z,0.125,0.04,0.05,RAHMEN)
		for seite in [-1,1]:
			teil(Vector3(x+seite*0.673,m*STEIGUNG+0.875,-8.70),Vector3(0.054,0.065,laenge+0.18),EICHE,false,basis)
	_q(1.82,2.57,-11.89,3.12,0.058,0.08,EICHE)
	_q(1.82,3.50,-11.88,2.55,1.17,0.10,BLAU)
	_text("WIR  •  LERNEN  •  ZUSAMMEN",Vector3(1.82,3.53,-11.812),0.00265)

func _lampe(p:Vector3,reichweite:float,energie:float) -> void:
	var l:=OmniLight3D.new()
	l.light_color=Color("fff1d9")
	l.light_energy=energie
	l.omni_range=reichweite
	l.position=p
	_nah.add_child(l)
	_licht.append(l)
	_staerke.append(energie)
	_q(p.x,p.y+0.39,p.z,1.73,0.075,0.29,"90968e")
	_q(p.x,p.y+0.34,p.z,1.67,0.047,0.25,"fffbeb")

func _stock(i:int) -> void:
	var y:=HOEHE*i
	var akzent:String=["27736c","994f36"][i]
	for j in 2:
		var z:float=-4.55-j*8.62
		var tz:=z+2.85
		var raum:=Node3D.new()
		raum.name="Klasse%d%d" % [i,j+1]
		raum.position=Vector3(11.19,y,z)
		_nah.add_child(raum)
		_raeume.append(raum)
		preload("res://scripts/schuleinrichtung.gd").new().baue(raum,i+j*2)
		for x in [9.07,13.43]:
			for dz in [-2.08,2.08]:_lampe(Vector3(x,y+2.68,z+dz),4.24,1.25)
		_q(6.53,y+1.58,tz-1.25,0.084,0.52,0.81,akzent)
		_text("%d%s" % [i+1,["a","b"][j]],Vector3(6.48,y+1.62,tz-1.25),0.005,-PI/2)
		_q(6.15,y+2.51,tz-0.86,0.94,0.29,0.06,akzent)
		_text(SCHILD[i+2*j],Vector3(6.15,y+2.51,tz-0.90),0.00195,PI)
		_text(SCHILD[i+2*j],Vector3(6.15,y+2.51,tz-0.82),0.00195)
		for a in 13:
			_q(11.2,y+0.011,z-3.86+0.64*a,8.76,0.003,0.009,"b09976")
	for z in [-2.06,-6.45,-10.65,-15.0,-19.55,-24.4]:_lampe(Vector3(5.05,y+2.68,z),4.02,1.32)
	_lampe(Vector3(1.75,y+2.68,-4.0),4.25,1.28)
	if i==1:
		_lampe(Vector3(1.70,y+2.5,-10.8),5.25,2.2)
		var treppenlicht:=OmniLight3D.new()
		treppenlicht.position=Vector3(2.62,3.48,-9.54)
		treppenlicht.light_color=Color("fce6c5")
		treppenlicht.omni_range=3.15
		_nah.add_child(treppenlicht)
		_licht.append(treppenlicht)
		_staerke.append(1.3)
	for j in 38:
		_q(5.07,y+0.011,-0.65-0.71*j,2.91,0.002,0.015,"938f84")
	for x in [3.97,6.22]:
		_q(x,y+0.012,-14.10,0.068,0.006,26.06,akzent)
	# Pinnwand mit Wochenplan, farbigen Aushängen und Korkrahmen.
	_q(0.33,y+1.62,-3.53,0.13,1.30,3.57,EICHE,true)
	_q(0.40,y+1.62,-3.53,0.03,1.17,3.45,"ae794d")
	for j in 7:
		var z:float=-2.11-0.47*j
		teil(Vector3(0.429,y+1.65-0.12*cos(j*1.1),z),Vector3(0.012,0.54,0.39),["ffe5bb","f7f6ec","c2dcd7"][j%3],false,Basis(Vector3.RIGHT,0.08*sin(j)))
		_q(0.439,y+1.88-0.12*cos(j*1.1),z,0.016,0.035,0.035,"b84132")
		for n in 4:_q(0.443,y+1.70-0.12*cos(j*1.1)-0.07*n,z,0.014,0.017,0.23,"62666c")
	_q(0.33,y+2.48,-3.53,0.11,0.31,3.57,akzent)
	_text("Unser Schulalltag",Vector3(0.399,y+2.48,-3.53),0.0037,PI/2)
	for x in [0.64,3.04]:_q(x,y+2.98,-6.96,0.023,0.34,0.023,RAHMEN)
	_q(1.83,y+2.63,-6.96,2.94,0.39,0.08,akzent)
	_text("Treppe   ↑   Obergeschoss" if i==0 else "Treppe   ↓   Schulhof",Vector3(1.83,y+2.64,-6.91),0.0033)
	for j in 11:
		var z:float=-12.37-j*0.462
		_q(3.78,y+0.88,z,0.45,1.75,0.451,"535c5e",true)
		_q(4.01,y+0.93,z,0.045,1.62,0.44,[akzent,"dca648","7b9b9e","c8b997"][(j+i)%4])
		_q(4.054,y+0.94,z+0.14,0.047,0.105,0.039,"303d40")
		for a in 3:_q(4.036,y+1.54+a*0.038,z,0.016,0.013,0.23,"384849")
	# Die Bibliothek liegt zurückgesetzt hinter der zweiten Klasse.
	_q(5.04,y+2.54,-18.04,2.36,0.35,0.068,akzent)
	for x in [4.23,5.86]:_q(x,y+2.92,-18.04,0.025,0.43,0.025,RAHMEN)
	_text("Bücherei   →" if i==0 else "Lesewerkstatt   →",Vector3(5.04,y+2.55,-17.996),0.0033)
	_text("←   Treppe" if i==1 else "Schulhof   ↑",Vector3(5.04,y+2.55,-18.085),0.0033,PI)
	_q(5.06,y+1.44,-27.51,2.77,1.52,0.073,EICHE)
	_q(5.06,y+1.44,-27.46,2.64,1.41,0.044,"94bfc0")
	_q(5.06,y+0.98,-27.421,2.64,0.49,0.044,akzent)
	for n in 9:
		var x:float=3.94+n*0.28
		var h:=0.22+absf(cos(11.45*n+y))*0.31
		_q(x,y+1.17+h/2,-27.38,0.25,h,0.034,["fff3cb","e6bc8e","eddae1"][n%3])
		teil(Vector3(x,y+1.17+h,-27.39),Vector3(0.171,0.171,0.018),"a05332",false,Basis(Vector3.BACK,PI/4))
		_q(x,y+1.24,-27.35,0.076,0.163,0.027,RAHMEN)
	_leseecke(y,akzent)
	_ausstellung(y,akzent)
	# Der Windfang ist auch abends von außen erkennbar.
	if i==0:
		_q(5.09,2.26,-0.25,1.14,0.27,0.075,"176e54")
		_text("Ausgang   ↑",Vector3(5.09,2.26,-0.301),0.0028,PI)

func _ausstellung(y:float,akzent:String) -> void:
	# Ausstellung an der langen Flurwand, jedes Blatt mit eigenem Passepartout.
	for j in 5:
		var z:float=-3.99-j*1.085
		_q(6.56,y+1.49,z,0.084,1.09,0.85,EICHE)
		_q(6.51,y+1.49,z,0.022,1.02,0.79,"fff9eb")
		_q(6.49,y+1.49,z,0.018,0.85,0.64,"abcacb" if j%2==0 else "eddbb6")
		_q(6.474,y+1.26,z,0.019,0.39,0.64,akzent)
		for a in 3:
			var hausfarbe:String=["c67355","eab060","dfd6ad","91a87a","bd7454"][posmod(j*2+a,5)]
			var h:float=0.25+0.12*cos(j*1.7+a*2.7+y)
			var pos:=Vector3(6.45,y+1.26+h/2,z+0.197*(a-1))
			_q(pos.x,pos.y,pos.z,0.02,h,0.175,hausfarbe)
			teil(pos+Vector3(0,h*0.5,0),Vector3(0.018,0.122,0.122),"a65c44",false,Basis(Vector3.RIGHT,PI/4))
			_q(6.429,pos.y,pos.z,0.013,0.055,0.073,"f5ecca")
	# Garderobenbank am Treppenantritt und Kleiderhaken auf der Wand zum Podest.
	if y>0:return
	for x in [0.52,1.61]:_q(x,y+0.221,-6.69,0.067,0.44,0.51,RAHMEN)
	_q(1.09,y+0.44,-6.69,1.55,0.081,0.56,EICHE,true)
	_q(1.04,1.48,-7.10,1.52,0.14,0.08,BLAU)
	for j in 5:
		_q(0.43+j*0.30,1.49,-7.03,0.031,0.13,0.093,"b6bfbe")
		_q(0.43+j*0.30,1.56,-6.99,0.031,0.063,0.03,"62676d")
	for j in 2:
		var x:float=0.54+j*0.92
		_q(x,1.08,-6.99,0.315,0.52,0.179,"b35542" if j==0 else "546292")
		_q(x,1.36,-6.997,0.212,0.11,0.17,"773b39" if j==0 else "404b6c")
		for s in [-1,1]:
			teil(Vector3(x+s*0.166,1.108,-6.91),Vector3(0.115,0.39,0.093),"b35542" if j==0 else "546292",false,Basis(Vector3.BACK,s*0.17))

func _leseecke(y:float,akzent:String) -> void:
	_lampe(Vector3(10.61,y+2.68,-20.63),5.1,1.82)
	_lampe(Vector3(12.58,y+2.68,-25.12),5.1,1.82)
	_q(11.23,y+0.012,-22.66,6.60,0.024,6.25,akzent)
	_q(11.23,y+0.022,-22.66,6.37,0.016,6.02,"96a29b")
	for j in 4:
		var x:float=8.50+1.77*j
		_q(x,y+1.06,-27.26,1.75,2.12,0.39,"996134",true)
		for l in 5:
			var yh:float=y+0.17+l*0.388
			_q(x,yh,-27.02,1.74,0.048,0.37,"e3bd89")
			for b in 18:
				var h:=0.195+0.132*absf(sin(b*4.85+l*3.13+j*3.72+y))
				_q(x-0.764+0.089*b,yh+0.025+h*0.5,-26.994,0.081,h,0.228,["af6351","447975","ecca8d","d7d2c0","637387"][posmod(b*7+j*j+l+b*l,5)])
	_text("Schulbücherei" if y==0 else "Lesewerkstatt",Vector3(11.05,y+2.51,-27.48),0.005,0,RAHMEN)
	for x in [8.62,13.78]:
		_q(x,y+0.24,-22.3,1.02,0.47,3.53,"be8852",true)
		_q(x,y+0.47,-22.3,1.03,0.14,3.52,akzent)
		_q(x+signf(x-11)*0.45,y+0.77,-22.3,0.19,0.69,3.53,akzent)
	_q(11.19,y+0.35,-22.3,1.66,0.64,2.64,"a47347",true)
	_q(11.19,y+0.68,-22.3,1.85,0.10,2.84,"edc692")
	for i in 5:_q(11.41+0.25*sin(i),y+0.76,-23.32+i*0.49,0.22,0.046,0.31,["a9463b","387179","ffd174"][i%3])
