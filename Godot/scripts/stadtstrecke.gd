extends RefCounted
## Straßenfronten vom REWE bis zum Bayertor. Achsen aus Tools/rewe_bergstrasse.py.

## Stoffart in shader/hausteil.gdshader: 0 Lack, 1 Lasur, 2 Stein, 3 Blech, 5 Messing.
const STOFFE := {"#705240":1,"#887052":1,"#574a3e":1,
	"#576e65":0,"#7b4b43":0,"#506270":0,"#6c674a":0,"#63576a":0,
	"#d8cfb9":2,"#a9aaa0":2,"#676c69":3,"#767f79":3,"#707772":3,"#b6aa87":5,"#8a7960":5}

var _sektoren := {}
var _beete := {}
var _hauswege := {}
var _modell := Brueckenmodell.new()
var _teile := {}
var _t := Transform3D.IDENTITY
var _holz := ""
var _lack := ""


func _init() -> void:
	var daten: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://strecke/stadtstrecke.json"))
	_beete = daten.get("gaerten",{})
	_hauswege = daten.get("hauswege",{})
	for front: Array in daten.fronten:
		var k := Vector2i(floori(front[0]/500.0),floori(front[2]/500.0))
		if not _sektoren.has(k):
			_sektoren[k]=[]
		_sektoren[k].append(front)


func baue(wurzel: Node3D,k: Vector2i) -> void:
	if not _sektoren.has(k):
		return
	var gruppe := Node3D.new()
	gruppe.name = "Strassenfronten"
	wurzel.add_child(gruppe)
	var garten := preload("res://scripts/wohngarten.gd").new()
	for front: Array in _sektoren[k]:
		if int(front[7]) == 104344561: # Katharinenstraße neben Nr. 25 hat eine eigene Front.
			continue
		var n := Vector3(front[3],0,front[4]).normalized()
		_t = Transform3D(Basis(Vector3.UP.cross(n),Vector3.UP,n),Vector3(front[0],front[1],front[2]))
		var id := int(front[7])
		var beete: Array = _beete.get(str(id),[])
		for beet: Array in beete:
			garten.pflanze(_t,beet,id)
		garten.hausweg(_t,_hauswege.get(str(id),[]),id)
		_holz = ["#705240","#887052","#574a3e"][id%3]
		_lack = ["#576e65","#7b4b43","#506270","#6c674a","#63576a"][id%5]
		var breite := minf(float(front[5])-0.55,5.7)
		match front[6]:
			"windfang","haustuer","portal":
				_eingang(front[6],id)
			"cafe":
				var haus := _t
				_t=haus.translated_local(Vector3(-breite*0.32,0,0))
				_eingang("portal",id)
				_t=haus.translated_local(Vector3(breite*0.14,0,0))
				_auslage(breite*0.61,id,true)
				_konditorei(gruppe,breite*0.61)
				_t=haus
				_markise(breite,1.00)
				_schrift(gruppe,"Café Zirnheld",Vector3(0,3.25,0.28),breite*0.83)
			"vitrine","schaukasten","markise":
				# Die Altstadthaeuser haben eigene Ladenfronten (LoD2_Laden), der Kasten stand davor.
				if Vector2(front[0],front[2]).distance_to(Vector2(110,-40)) < 330.0:
					continue
				_auslage(minf(breite,3.65),id,false)
				if front[6]=="markise":
					_markise(breite,0.70+0.11*(id%3))
			"ausleger":
				_eingang("portal",id)
				_ausleger(clampf(breite*0.32,0.94,1.65),id)
	for farbe: String in _teile:
		var mat: Material
		if farbe=="Fenster":
			var glas := ShaderMaterial.new()
			glas.shader = preload("res://shader/wohnfenster.gdshader")
			glas.set_shader_parameter("strukturglas",true)
			mat = glas
		elif farbe=="Vitrinenglas":
			var glas := StandardMaterial3D.new()
			glas.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glas.albedo_color = Color(0.66,0.79,0.80,0.14)
			glas.roughness = 0.16
			mat = glas
		elif STOFFE.has(farbe):
			var teil := ShaderMaterial.new()
			teil.shader = preload("res://shader/hausteil.gdshader")
			teil.set_shader_parameter("einheit",true)
			teil.set_shader_parameter("farbe",Color(farbe))
			teil.set_shader_parameter("stoffart",STOFFE[farbe])
			mat = teil
		else:
			mat = Brueckenmodell._material(farbe)
		_modell._sammelnetz(gruppe,_teile[farbe],mat)
		var element := gruppe.get_child(-1) as MultiMeshInstance3D
		element.visibility_range_end = 135.0
	_teile.clear()
	garten.stelle(gruppe)


func _kasten(p: Vector3,masse: Vector3,farbe: String,drehung := 0.0) -> void:
	if not _teile.has(farbe):
		var lagen: Array[Transform3D] = []
		_teile[farbe]=lagen
	_teile[farbe].append(_t*Transform3D(Basis(Vector3.RIGHT,drehung).scaled_local(masse),p))


func _eingang(art: String,id: int) -> void:
	var rand := "#d8cfb9" if art=="portal" else "#a9aaa0"
	var w := 1.09+0.08*(id%3)
	_kasten(Vector3(0,1.18,0.12),Vector3(w+0.22,2.38,0.23),rand)
	_kasten(Vector3(0,1.10,0.246),Vector3(w,2.19,0.07),"#403e39")
	_kasten(Vector3(0,1.11,0.296),Vector3(w-0.10,2.10,0.055),_holz)
	_kasten(Vector3(0,1.62,0.334),Vector3(w-0.24,0.65,0.03),"Fenster")
	# Rahmenhoelzer um Scheibe und Fuellungen, Trittblech unten.
	for s: float in [-1.0,1.0]:
		_kasten(Vector3(s*(w*0.5-0.105),1.11,0.342),Vector3(0.09,2.06,0.046),_holz)
	for h: float in [0.205,1.20,2.04]:
		_kasten(Vector3(0,h,0.341),Vector3(w-0.30,0.13,0.042),_holz)
	_kasten(Vector3(0,0.19,0.366),Vector3(w-0.16,0.14,0.008),"#676c69")
	for j in (3 if art=="portal" else 2):
		var x := (j-1)*0.28 if art=="portal" else (j-0.5)*0.40
		_kasten(Vector3(x,0.69,0.335),Vector3(0.22 if art=="portal" else 0.33,0.78,0.04),_holz)
	_kasten(Vector3(w*0.5-0.13,1.07,0.40),Vector3(0.13,0.031,0.09),"#b6aa87")
	if art=="portal":
		_kasten(Vector3(0,2.37,0.21),Vector3(w+0.37,0.13,0.36),rand)
		_kasten(Vector3(-w*0.68,1.10,0.17),Vector3(0.10,0.18,0.09),"#8a7960")
		return
	var tief := 0.79 if art=="windfang" else 0.49
	_kasten(Vector3(0,2.36,tief*0.55),Vector3(w+0.57,0.085,tief),"#676c69",0.095)
	if art=="windfang":
		var x := (-1.0 if id%2 else 1.0)*(w*0.5+0.13)
		_kasten(Vector3(x,1.25,tief*0.52),Vector3(0.045,2.18,tief*0.78),"Fenster")
		for h: float in [0.19,1.13,2.27]:
			_kasten(Vector3(x,h,tief*0.52),Vector3(0.064,0.043,tief*0.85),"#767f79")
		_kasten(Vector3(x,1.18,tief*0.94),Vector3(0.06,2.33,0.06),"#707772")
	var seite := 1.0 if id%2 else -1.0
	for j in (2 if art=="windfang" else 1):
		_kasten(Vector3(seite*(w/2+0.36),1.18-j*0.20,0.16),Vector3(0.30,0.18,0.18),_lack)
		_kasten(Vector3(seite*(w/2+0.36),1.21-j*0.20,0.259),Vector3(0.22,0.021,0.012),"#373c39")


func _auslage(w: float,id: int,cafe: bool) -> void:
	var h := 1.58
	var y := 1.43
	_kasten(Vector3(0,y,0.16),Vector3(w,h,0.24),_lack)
	_kasten(Vector3(0,y,0.295),Vector3(w-0.18,h-0.14,0.04),"#554c40")
	for x: float in [-w/2,w/2]:
		_kasten(Vector3(x,y,0.38),Vector3(0.076,h+0.08,0.38),_lack)
	for ho: float in [y-h/2,y+h/2]:
		_kasten(Vector3(0,ho,0.38),Vector3(w+0.10,0.08,0.41),_lack)
	for reihe in 2:
		var regal := 0.81+reihe*0.59
		_kasten(Vector3(0,regal,0.389),Vector3(w-0.12,0.055,0.21),_holz)
		if cafe:
			continue
		var anzahl := maxi(3,int(w/0.38))
		for j in anzahl:
			var x := w*((j+0.6)/(anzahl+0.2)-0.5)
			var farbe: String = ["#ae8169","#638391","#c4b58d","#87917c","#b3a38e"][(j+reihe+id)%5]
			var hoch := 0.20+0.045*((j+id+reihe)%4)
			_kasten(Vector3(x,regal+hoch/2,0.412),Vector3(0.19,hoch,0.057),farbe,-0.11)
			_kasten(Vector3(x,regal+hoch*0.62,0.450),Vector3(0.144,hoch*0.50,0.01),"#e0d8bd",-0.11)
	_kasten(Vector3(0,y,0.558),Vector3(w-0.04,h-0.04,0.012),"Vitrinenglas")
	if w>2.8:
		_kasten(Vector3(w*0.12,y,0.577),Vector3(0.035,h,0.035),_lack)


func _markise(b: float,tiefe: float) -> void:
	var anzahl := maxi(7,roundi(b/0.30))
	var w := b/anzahl
	for j in anzahl:
		var x := (j+0.5)*w-b/2
		var stoff := _lack if j%2==0 else "#d7c7a5"
		_kasten(Vector3(x,2.86,0.25+tiefe/2),Vector3(w+0.001,0.045,tiefe),stoff,0.24)
		_kasten(Vector3(x,2.79-0.12*tiefe,0.25+0.985*tiefe),Vector3(w,0.15,0.034),stoff)
	for x: float in [-b*0.41,b*0.41]:
		_kasten(Vector3(x,2.59,0.24+tiefe*0.48),Vector3(0.04,0.04,tiefe*1.03),"#5b6059",-0.25)


func _konditorei(gruppe: Node3D,w: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 3:
		var x := (j-1)*w*0.29
		var teller := Vector3(x,0.842,0.414)
		_rund(st,teller,0.14,0.016,Color("#e0d6bd"))
		_rund(st,teller+Vector3.UP*0.016,0.108,0.080,Color("#b4865b"))
		_rund(st,teller+Vector3.UP*0.096,0.108,0.022,Color("#e8d5b0"))
		for k in 5:
			var f := k*TAU/5
			_rund(st,teller+Vector3(cos(f)*0.065,0.118,sin(f)*0.065),0.019,0.017,Color("#924a47"))
		var tasse := Vector3(x-0.055,1.434,0.413)
		_rund(st,tasse,0.10,0.011,Color("#e9dcc4"))
		_rund(st,tasse+Vector3.UP*0.012,0.063,0.100,Color("#e5d9c0"))
		_rund(st,tasse+Vector3.UP*0.113,0.053,0.002,Color("#644635"))
		_kasten(tasse+Vector3(0.074,0.065,0),Vector3(0.033,0.047,0.02),"#e5d9c0")
		var schild := Vector3(x+0.22,1.47,0.46)
		_kasten(schild,Vector3(0.105,0.067,0.012),"#ede4c9",-0.15)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	var modell := MeshInstance3D.new()
	modell.mesh=st.commit()
	modell.transform=_t
	modell.visibility_range_end=48
	gruppe.add_child(modell)


func _rund(st: SurfaceTool,p: Vector3,r: float,h: float,farbe: Color) -> void:
	for i in 12:
		var a := Vector3(cos(i*TAU/12),0,sin(i*TAU/12))
		var b := Vector3(cos((i+1)*TAU/12),0,sin((i+1)*TAU/12))
		var deckel := p+Vector3.UP*h
		for e: Vector3 in [deckel,deckel+a*r,deckel+b*r]:
			st.set_normal(Vector3.UP)
			st.set_color(farbe.srgb_to_linear())
			st.add_vertex(e)
		for e: Vector3 in [p+a*r,deckel+a*r,deckel+b*r,p+a*r,deckel+b*r,p+b*r]:
			st.set_normal((a+b).normalized())
			st.set_color(farbe.srgb_to_linear())
			st.add_vertex(e)


func _ausleger(x: float,id: int) -> void:
	_kasten(Vector3(x,2.82,0.16),Vector3(0.15,0.52,0.12),"#535449")
	_kasten(Vector3(x,3.00,0.58),Vector3(0.053,0.06,1.00),"#474a40")
	_kasten(Vector3(x,2.85,0.48),Vector3(0.032,0.04,0.78),"#55584a",-0.40)
	for z: float in [0.49,0.90]:
		_kasten(Vector3(x,2.84,z),Vector3(0.024,0.30,0.024),"#977f52")
	_kasten(Vector3(x,2.51,0.69),Vector3(0.064,0.40,0.67),"#b29b69")
	_kasten(Vector3(x,2.51,0.69),Vector3(0.076,0.32,0.58),_lack)
	for seite: float in [-1.0,1.0]:
		for j in (2+id%3):
			_kasten(Vector3(x+seite*0.041,2.43+0.055*j,0.69),Vector3(0.014,0.021,0.22+0.065*j),"#e0c898")


func _schrift(parent: Node3D,titel: String,p: Vector3,breite: float) -> void:
	_kasten(p,Vector3(breite,0.41,0.11),"#485a50")
	var schild := Label3D.new()
	schild.text = titel
	schild.pixel_size = 0.007
	schild.font_size = 38
	schild.outline_size = 0
	schild.modulate = Color("#efe1c1")
	schild.transform = _t*Transform3D(Basis.IDENTITY,p+Vector3.BACK*0.065)
	schild.visibility_range_end = 75
	parent.add_child(schild)
