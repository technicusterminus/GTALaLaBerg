extends Brueckenmodell
## Platzfronten nach den Gebäudekanten der exportierten LoD2-Sektoren.
## Blick vom Gehweg: x nach rechts ab linker Hausecke, z zur Straße, y ab Gelände.
## Vorbild der Erker: https://tonitebest.de/G_BueroPrax_DanzigerPl_7.htm
const KALK := "#eee5d2"
const HOLZ := "#654335"
const SCHATTEN := "#483e39"
const ZINK := "#685d53"
const PETROL := "#34858a"
const OPAL := "#c4d9d5"
const WEISS := "#e8e7df"
const BLECH := "#414a4e"

const BLICKE := {
	"giebel":[preload("res://texturen/danziger_giebel.jpg"),Vector3(-994.95,28.6,785.7),21.0],
	"west":[preload("res://texturen/danziger_west.jpg"),Vector3(-1002.1,29,778),25.0],
	"platz":[preload("res://texturen/danziger_platz.jpg"),Vector3(-1027.5,30,886),20.0],
	"sued":[preload("res://texturen/danziger_sued.jpg"),Vector3(-1030.69,30,901),23.0],
}

var _haus: Node3D
var _wand: Node3D
var _breite: float
var _profile: Array[Transform3D] = []
var _farben: Array[Color] = []
var _glas := {}
var _putz := {}
var _garten := preload("res://scripts/katharinengarten.gd").new()
var _blueten := preload("res://scripts/hofstauden.gd").new()


func stelle(sektor: Node3D, k: Vector2i) -> void:
	if k == Vector2i(-2,1):
		_beginn(sektor,"Giebelhaus Danziger Platz")
		_giebelhaus()
		_bauen()
	elif k == Vector2i(-3,1):
		_beginn(sektor,"Gewerbehof Danziger Platz")
		_halle()
		_bauen()
		_beginn(sektor,"Wintergärten Danziger Platz")
		_wohnblock()
		_bauen()
	if not _garten.leer():
		_garten.stelle(sektor)


func _beginn(sektor: Node3D, titel: String) -> void:
	_haus = Node3D.new()
	_haus.name = titel
	sektor.add_child(_haus)


# Ein farbiges Instanznetz pro Haus, unabhängig von der Zahl der Sprossen.
func _bauen() -> void:
	var material := _material("#ffffff",0.73)
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_BACK
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _schiene
	mm.instance_count = _profile.size()
	for i in _profile.size():
		mm.set_instance_transform(i,_profile[i])
		mm.set_instance_color(i,_farben[i])
	var teile := MultiMeshInstance3D.new()
	teile.name = "Profile"
	teile.multimesh = mm
	teile.material_override = material
	_haus.add_child(teile)
	for farbe: String in _putz:
		var mineral := ShaderMaterial.new()
		mineral.shader = preload("res://shader/reihenhausputz.gdshader")
		mineral.set_shader_parameter("anstrich",Color(farbe))
		mineral.set_shader_parameter("putz",preload("res://texturen/putz.jpg"))
		mineral.set_shader_parameter("koernigkeit",1.7)
		_sammelnetz(_haus,_putz[farbe],mineral)
	for seite: String in _glas:
		var fenster := ShaderMaterial.new()
		fenster.shader = preload("res://shader/wohnfenster.gdshader")
		if seite != "":
			var blick: Array = BLICKE[seite]
			fenster.set_shader_parameter("vorstadtglas",true)
			fenster.set_shader_parameter("panorama",blick[0])
			fenster.set_shader_parameter("aufnahme",blick[1])
			fenster.set_shader_parameter("spiegelstaerke",0.34 if seite in ["sued","platz"] else 0.63)
			fenster.set_shader_parameter("spiegelebene",blick[2])
		_sammelnetz(_haus,_glas[seite],fenster)
	for teil in _haus.get_children():
		if teil is MultiMeshInstance3D:
			teil.visibility_range_end = 195.0
			teil.visibility_range_end_margin = 12.0
	_blueten.stelle(_haus)
	_blueten = preload("res://scripts/hofstauden.gd").new()
	_profile.clear()
	_farben.clear()
	_glas.clear()
	_putz.clear()


func _seite(a: Vector2,b: Vector2,boden: float) -> void:
	var x := Vector3(b.x-a.x,0,b.y-a.y)
	_breite = x.length()
	x = x.normalized()
	_wand = Node3D.new()
	_wand.transform = Transform3D(Basis(x,Vector3.UP,x.cross(Vector3.UP)),Vector3(a.x,boden,a.y))
	_haus.add_child(_wand)


func _teil(t: Transform3D,farbe: String) -> void:
	_profile.append(_wand.transform*t)
	_farben.append(Color(farbe).srgb_to_linear())


func _brett(x: float,y: float,z: float,b: float,h: float,t: float,farbe: String) -> void:
	_teil(Transform3D(Basis.from_scale(Vector3(b,h,t)),Vector3(x,y,z)),farbe)


func _stabprofil(a: Vector3,b: Vector3,d: float,farbe: String) -> void:
	_teil(_stab(a,b,d,d),farbe)


func _flaeche(gruppe: Dictionary,key: String,x: float,y: float,z: float,b: float,h: float,t: float,winkel := 0.0) -> void:
	if not gruppe.has(key):
		var liste: Array[Transform3D] = []
		gruppe[key] = liste
	var basis := Basis(Vector3.UP,winkel).scaled_local(Vector3(b,h,t))
	gruppe[key].append(_wand.transform*Transform3D(basis,Vector3(x,y,z)))


func _verputzen(farbe: String,h: float,first := 0.0,spitze := 0.0,rechts := 0.0) -> void:
	var b := _breite
	_flaeche(_putz,farbe,b/2,(h-0.36)/2,0.02,b+0.016,h+0.36,0.09)
	_brett(b/2,0.12,0.065,b,0.68,0.084,"#91897c")
	_brett(b/2,0.49,0.083,b,0.068,0.102,"#b2a898")
	if first <= 0:
		_brett(b/2,h-0.08,0.103,b+0.04,0.15,0.21,ZINK)
		return
	var a := Vector3(0,h,0.066)
	var m := Vector3(spitze,first,0.066)
	var c := Vector3(b,rechts,0.066)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in [a,m,c,a,c,Vector3(b,h,0.066)]:
		st.set_normal(Vector3.BACK)
		st.add_vertex(p)
	var dreieck := _modell(_wand,st.commit(),_material(farbe))
	dreieck.visibility_range_end = 195
	_brett(b/2,h-0.12,0.096,b,0.14,0.16,KALK)
	for punkt: Vector3 in [a,c]:
		var ende := punkt + (punkt-m).normalized()*0.3
		_stabprofil(ende,m,0.22,HOLZ)
		_stabprofil(ende+Vector3(0,0.095,0.09),m+Vector3(0,0.095,0.09),0.092,"#9d4e36")


func _rohr(x: float,h: float) -> void:
	_brett(x,h/2,0.186,0.105,h,0.106,ZINK)
	for i in ceili(h/2.3):
		_brett(x,i*2.3+0.25,0.165,0.146,0.055,0.21,BLECH)


func _fenster(x: float,y: float,b: float,h: float,blick: String,rollo := 0.0,alt := false) -> void:
	_brett(x,y,0.086,b+0.27,h+0.29,0.06,KALK if alt else "#c7c5bc")
	_brett(x,y,0.123,b+0.079,h+0.09,0.04,SCHATTEN)
	_flaeche(_glas,blick,x,y,0.15,b,h,0.023)
	for s: float in [-1,1]:
		_brett(x+s*(b-0.069)*0.5,y,0.168,0.077,h,0.084,WEISS)
		_brett(x,y+s*(h-0.07)*0.5,0.166,b,0.07,0.081,WEISS)
	_brett(x,y,0.164,0.059,h,0.052,WEISS)
	if alt:
		_brett(x,y+h*0.2,0.169,b,0.075,0.07,KALK)
		_brett(x,y+h*0.5+0.15,0.129,b+0.38,0.085,0.172,KALK)
	elif rollo>0:
		var unten := y+h*0.5-rollo
		_brett(x,unten+rollo/2,0.215,b,rollo,0.046,"#d8d6c9")
		for j in int(rollo/0.085):
			_brett(x,unten+0.025+j*0.085,0.242,b,0.014,0.014,"#978f84")
	_brett(x,y-h*0.5-0.063,0.193,b+0.33,0.085,0.31,KALK)


func _laden(x: float,y: float,b: float,h: float,farbe: String) -> void:
	for s: float in [-1,1]:
		var mitte := x+s*(b*0.71+0.17)
		_brett(mitte,y,0.137,b*0.43,h+0.09,0.088,farbe)
		for i in 13:
			_brett(mitte,y+(i-6)*h/14,0.193,b*0.33,0.055,0.044,Color(farbe).lightened(0.10).to_html(false))
		for d: float in [-1,1]:
			_brett(mitte-s*b*0.13,y+d*h*0.34,0.216,0.23,0.044,0.029,BLECH)


func _kasten(x: float,y: float,z: float,b: float,farbe: String) -> void:
	_brett(x,y,z,b,0.21,0.29,"#955337")
	_brett(x,y+0.095,z,b+0.06,0.046,0.33,"#ad6745")
	_brett(x,y+0.118,z,b-0.05,0.018,0.25,SCHATTEN)
	for s: float in [-1,1]:
		_brett(x+s*b*0.35,y-0.05,z,0.044,0.057,0.37,BLECH)
	_blueten.stauden(_wand.transform*Vector3(x,y+0.11,z),b-0.14,0.21,0.31,farbe)


func _giebelhaus() -> void:
	const SALBEI := "#456353"
	const OCKER := "#d5b780"
	_seite(Vector2(-1000.43,785.52),Vector2(-989.80,783.86),24.93)
	_verputzen(OCKER,7.86,16.8,5.57,8.47)
	for x: float in [0.24,10.51]:
		_brett(x,4.15,0.083,0.46,7.52,0.09,KALK)
	for y: float in [2.26,5.86,9.74]:
		for x: float in [2.01,5.53,8.78]:
			if y>9 and x!=5.53:
				continue
			_fenster(x,y,1.37,1.98,"giebel",0,true)
			if y<9 and (x!=5.53 or y<3):
				_laden(x,y,1.37,1.98,SALBEI)
	_brett(5.38,4.01,0.089,10.78,0.145,0.16,KALK)
	_brett(5.38,4.13,0.12,10.78,0.052,0.21,"#b29a76")
	for x: float in [3.28,7.76]:
		_fenster(x,9.46,0.86,1.51,"giebel",0,true)
	_fenster(5.56,12.87,0.94,1.47,"giebel",0,true)
	for x: float in [5.28,5.56,5.84]:
		_brett(x,14.91,0.096,0.135,0.46,0.064,SCHATTEN)
	_kasten(2.01,1.31,0.39,1.43,"#c5263f")
	_kasten(5.53,1.31,0.39,1.43,"#e67587")
	_kasten(8.78,4.92,0.39,1.42,"#ae2749")
	_rohr(0.11,7.79)
	_garten.beet(_wand,0.26,4.28,0.85,0.93,"#d2b4e2")
	_garten.beet(_wand,4.36,10.72,0.72,0.65,"#fcdeb3")
	_garten.beet(_wand,0.2,3.81,3.62,0.72,"")
	_garten.baum(_wand,3.59,3.2,4.35,"Baum_Ahorn")
	_seite(Vector2(-1002.89,769.65),Vector2(-1000.43,785.52),24.99)
	_verputzen(OCKER,7.79)
	for i in 5:
		var x := 1.75+3.15*i
		_fenster(x,5.81,1.31,1.92,"west",0,true)
		_fenster(x,2.22,1.31,1.92,"west",0,true)
		_laden(x,5.81,1.31,1.92,SALBEI)
		if i%2==0:
			_kasten(x,1.26,0.394,1.44,"#d53356")
	_brett(8.03,3.96,0.09,16.06,0.15,0.16,KALK)
	_rohr(0.19,7.69)
	_garten.beet(_wand,0.45,15.6,0.79,0.81,"#e6c689")
	_seite(Vector2(-990.10,781.95),Vector2(-979.35,780.2),24.85)
	_verputzen(OCKER,8.12)
	for x: float in [2.1,5.92,9.03]:
		_fenster(x,6.42 if x<4 else 5.86,1.29,1.78,"giebel",0,true)
		if x>4:
			_fenster(x,2.25,1.29,1.82,"giebel",0,true)
			_laden(x,5.86,1.29,1.78,SALBEI)
	_rohr(10.59,8.06)
	_garten.beet(_wand,4.39,10.58,0.94,0.8,"#f3ece2")
	_seite(Vector2(-985.87,783.24),Vector2(-986.19,781.33),24.88)
	_verputzen("#c1aa88",5.31)
	_fenster(0.98,3.77,0.81,1.34,"",0,true)
	_seite(Vector2(-989.80,783.86),Vector2(-985.87,783.24),24.88)
	_verputzen("#c1aa88",5.31)
	_brett(1.98,5.32,0.13,4.19,0.14,0.41,BLECH)
	_brett(1.92,1.51,0.126,2.18,3.05,0.15,KALK)
	_brett(1.92,1.47,0.197,1.88,2.76,0.11,SCHATTEN)
	for x: float in [1.51,2.33]:
		_brett(x,1.19,0.264,0.8,2.18,0.074,HOLZ)
		_brett(x,0.57,0.318,0.63,0.69,0.063,"#8a5437")
		_flaeche(_glas,"giebel",x,1.63,0.32,0.58,1.07,0.018)
		_brett(x,1.63,0.35,0.052,1.09,0.061,HOLZ)
		_brett(x,1.7,0.35,0.6,0.044,0.06,HOLZ)
	_flaeche(_glas,"giebel",1.92,2.55,0.265,1.66,0.35,0.033)
	_brett(2.013,1.14,0.357,0.047,0.33,0.09,"#bf9451")
	_brett(1.92,0.062,0.47,2.29,0.158,0.94,"#998d80")
	_brett(1.92,3.02,0.48,2.57,0.129,1.01,ZINK)
	for x: float in [0.82,3.02]:
		_stabprofil(Vector3(x,2.48,0.14),Vector3(x,3.0,0.87),0.066,BLECH)
	for i in 3:
		_brett(3.43,1.02+i*0.24,0.19,0.49,0.225,0.2,SALBEI)
		_brett(3.43,1.06+i*0.24,0.296,0.36,0.035,0.03,ZINK)
	_fenster(1.92,4.12,1.46,1.22,"giebel",0,true)
	_kasten(1.92,3.48,0.38,1.61,"#bd2842")
	_garten.beet(_wand,3.29,4.69,0.86,0.77,"#ebbbd3")
	# Gehweg läuft schräg vor dem Haus. Jede Plattenreihe endet eine
	# Steinlänge später und taucht unter der höheren Gehwegdecke ab.
	for j in 3:
		for i in 26+j:
			_brett(1.92+(j-1)*0.57,0.002,1.24+i*0.6,0.56,0.116,0.59,
					["#9a8e7f","#b2a596","#a79789"][(i*2+j*j)%3])
	_garten.beet(_wand,2.99,3.93,4.3,0.61,"#e4bc9b")
	_garten.beet(_wand,0.12,0.92,6.32,0.78,"#ecbfce")
	_garten.beet(_wand,-3.9,0.53,12.1,0.74,"#d5afdf")


func _halle() -> void:
	_seite(Vector2(-1074.43,810.13),Vector2(-1047.49,791.04),24.94)
	_werkstatt(22.42,33.02)
	_garten.beet(_wand,0.35,11.46,0.74,0.95,"#f7dcad")
	_garten.beet(_wand,27.23,32.3,0.79,0.68,"")
	_seite(Vector2(-1047.49,791.04),Vector2(-1045.18,777.38),24.87)
	_werkstatt(8.65,13.81)
	_garten.beet(_wand,0.47,5.52,0.74,0.82,"#e3bece")


func _werkstatt(tor: float,b: float) -> void:
	const LACK := "#46595d"
	const ROT := "#974733"
	_brett(b/2,3.57,0.085,b,0.25,0.24,ROT)
	_brett(b/2,3.75,0.114,b,0.12,0.32,BLECH)
	_brett(b/2,0.14,0.065,b,0.78,0.125,"#817972")
	for i in int(b/2.04):
		var x := 1.37+i*2.04
		if absf(x-tor)<3.33 or x>b-1.06:
			continue
		_brett(x,2.43,0.083,2.05,1.41,0.13,BLECH)
		_flaeche(_glas,"",x,2.43,0.16,1.91,1.25,0.035)
		_brett(x,2.44,0.189,0.065,1.25,0.05,LACK)
		_brett(x,2.67,0.19,2.01,0.066,0.05,LACK)
		_brett(x,1.71,0.16,2.04,0.073,0.24,ZINK)
	_brett(tor,1.84,0.181,4.53,4.01,0.224,BLECH)
	for i in 8:
		var y := 0.16+0.435*i
		_brett(tor,y,0.314,4.12,0.421,0.078,LACK)
		if i in [3,4]:
			for j in 4:
				_flaeche(_glas,"",tor+(j-1.5)*0.99,y,0.369,0.88,0.32,0.018)
	_brett(tor,3.76,0.52,4.91,0.15,1.16,ROT)
	for x: float in [0.17,tor-2.3,tor+2.3,b-0.17]:
		_rohr(x,3.6)


# Die Erker beginnen über den Vordächern. Blick durch je eine durchgehende
# Scheibe pro Geschoss, damit Vorhang und Spiegelbild an den Sprossen weiterlaufen.
func _erker(x: float,b: float,blick: String,oben := false) -> void:
	var n := 4 if oben else 3
	var h := 3.12*n
	var fuss := 3.37
	var mitte := fuss+h/2
	_brett(x,mitte,0.68,b-0.05,h,1.25,BLECH)
	for j in n:
		var y := fuss+j*3.12
		_flaeche(_glas,blick,x,y+1.82,1.326,b-0.08,2.53,0.029)
		_brett(x,y+0.34,1.338,b-0.05,0.67,0.053,OPAL)
		for s: float in [-1,1]:
			_flaeche(_glas,"",x+s*b*0.5,y+1.82,0.704,1.18,2.53,0.037,s*PI/2)
			_brett(x+s*b*0.5,y+0.34,0.705,0.042,0.66,1.21,OPAL)
		for dy: float in [0.03,0.67,1.13,3.085]:
			_brett(x,y+dy,1.368,b+0.09,0.071,0.089,PETROL)
			for s: float in [-1,1]:
				_brett(x+s*b/2,y+dy,0.704,0.086,0.071,1.29,PETROL)
		var typ := (2*j+roundi(x*3.0))%7
		if typ in [1,3,5]:
			var unten := 2.22 if typ==1 else (1.74 if typ==3 else 1.23)
			var ton := "#d1c8af" if typ==3 else "#a7b6b5"
			_brett(x+0.125*b,y+(3.06+unten)/2,1.35,b*0.726,3.06-unten,0.018,ton)
			for k in 6:
				_brett(x+0.125*b,y+unten+k*0.11,1.36,b*0.722,0.016,0.009,"#939891")
		elif typ==6:
			_kasten(x,y+0.89,1.542,b*0.64,"#ae4161")
	for j in 5:
		_brett(x+(j-2)*b*0.25,mitte,1.386,0.07,h,0.084,PETROL)
	for s: float in [-1,1]:
		for z: float in [0.13,0.72]:
			_brett(x+s*b/2,mitte,z,0.087,h,0.08,PETROL)
	_brett(x,fuss+h+0.052,0.758,b+0.27,0.114,1.57,"#879694")
	_brett(x,fuss-0.043,0.736,b+0.09,0.081,1.34,WEISS)


func _treppe(x: float,b: float,blick: String,h := 13.0) -> void:
	var stufe := (h-3.28)/6
	_brett(x,(h+2.68)/2,0.135,b,h-3.12,0.15,BLECH)
	for j in 6:
		for s: float in [-1,1]:
			_flaeche(_glas,blick,x+s*b*0.31,3.04+stufe*(j+0.5),0.236,b*0.334,stufe-0.08,0.032)
			_brett(x+s*b*0.31,3.04+stufe*j,0.24,b*0.36,0.067,0.094,PETROL)
	_brett(x,(h+2.7)/2,0.31,b*0.30,h-3.34,0.33,"#cac6bb")
	_brett(x,h-0.32,0.33,b+0.19,0.23,0.68,BLECH)


func _praxis(x: float,b: float,blick: String,tuer := false) -> void:
	_brett(x,1.52,0.128,b+0.25,2.97,0.12,"#9a9286")
	_flaeche(_glas,blick,x,1.52,0.207,b,2.76,0.032)
	if tuer:
		_brett(x,2.36,0.268,b,0.103,0.134,WEISS)
		_brett(x,0.17,0.266,b,0.14,0.134,BLECH)
		_brett(x-0.41,1.15,0.358,0.046,0.46,0.143,BLECH)
	else:
		for i in 10:
			var ton := "#668ea7" if i%3>0 else "#d2c9af"
			if x>12.0 or blick=="sued":
				ton = "#b9b6a3" if i%4>0 else "#cfc5b4"
			_brett(x-b/2+(i+0.5)*b/10,1.98,0.238,b*0.061,1.74,0.022,ton)
		_brett(x,0.49,0.246,b,0.62,0.038,OPAL)
		_brett(x,0.81,0.259,b,0.098,0.08,BLECH)
	for i in 4:
		var dx: float = [-0.5,-0.248,0.248,0.5][i]
		_brett(x+dx*b,1.53,0.277,0.083,2.83,0.128,WEISS)
	_brett(x,2.92,0.29,b+0.1,0.098,0.13,WEISS)
	if not tuer:
		var dach := Basis(Vector3.RIGHT,0.265).scaled_local(Vector3(b+0.22,0.036,0.94))
		_teil(Transform3D(dach,Vector3(x,3.012,0.572)),"#94aaa8")
		_brett(x,2.89,1.04,b+0.27,0.063,0.073,BLECH)
		for i in 4:
			var sx := x+(i-1.5)*(b+0.17)/3
			_stabprofil(Vector3(sx,3.16,0.11),Vector3(sx,2.9,1.05),0.052,BLECH)
			if i==0 or i==3:
				_stabprofil(Vector3(sx,3.51,0.08),Vector3(sx,2.9,1.05),0.032,BLECH)


func _wohnblock() -> void:
	const PUTZ := "#dedbd2"
	# Stirnseite mit hochgezogenem mittlerem Wintergarten.
	_seite(Vector2(-1027.46,877.84),Vector2(-1029.31,865.97),25.04)
	_verputzen(PUTZ,12.74,16.94,5.77,13.05)
	for x: float in [1.92,5.87,9.97]:
		_erker(x,3.03,"platz",x==5.87)
		_praxis(x,2.68,"platz",x==5.87)
	_fenster(3.52,14.05,0.75,0.94,"platz")
	_rohr(11.77,12.81)
	_garten.beet(_wand,0.29,4.23,0.56,0.77,"#cec5e5")
	_garten.beet(_wand,7.69,11.6,0.57,0.64,"#fcf5d2")
	# Schmale Rücksprünge zwischen den Baukörpern.
	_seite(Vector2(-1030.43,878.32),Vector2(-1027.46,877.84),25.0)
	_verputzen("#c7c5bb",13.03)
	_rohr(2.81,12.94)
	_seite(Vector2(-1029.31,865.97),Vector2(-1032.25,866.43),24.96)
	_verputzen("#c7c5bb",12.79)
	_seite(Vector2(-1027.8,894.83),Vector2(-1030.43,878.32),25.0)
	_verputzen(PUTZ,13.0)
	_erker(2.58,3.26,"platz")
	_erker(8.11,3.22,"platz")
	_treppe(11.93,3.11,"platz")
	for j in 3:
		var y := 4.94+3.12*j
		_fenster(5.39,y,1.12,1.65,"platz",[0.35,0.0,1.17][j])
		_fenster(14.99,y,1.51,1.78,"platz",[0.0,0.76,0.35][j])
	_praxis(2.51,3.12,"platz")
	_praxis(5.47,2.14,"platz",true)
	_praxis(8.26,2.65,"platz")
	_praxis(11.93,2.62,"platz",true)
	_praxis(14.99,2.36,"platz")
	_rohr(0.33,12.91)
	_rohr(16.49,12.91)
	_zugang(5.47,3.96)
	_zugang(11.93,4.06)
	_garten.beet(_wand,0.43,3.91,0.65,0.63,"#d8d69c")
	_garten.beet(_wand,13.51,15.91,1.27,0.85,"#bf93c6")
	_beeteinfassung()
	_gaube(5.25,"platz")
	_gaube(12.17,"platz")
	_rad(2.47,1.78,0.08,"#a74832")
	_rad(14.64,2.56,-0.09,"#456886")
	_schild(3.92,1.63,0.374,"Praxis")
	# Schräger Flügel. Die beiden Treppenhäuser stehen bereits im Stadtmodell.
	_seite(Vector2(-1044.31,917.42),Vector2(-1027.8,894.83),25.15)
	_verputzen(PUTZ,12.91)
	for x: float in [2.21,11.38,18.77,24.41]:
		_erker(x,2.94,"sued")
		_praxis(x,2.42,"sued")
	for j in 3:
		for x: float in [4.91,21.58,26.88]:
			_fenster(x,4.83+3.12*j,1.04,1.59,"sued",0.48+0.48*sin(x+j))
	_praxis(21.58,2.09,"sued",true)
	_rohr(0.17,12.78)
	_rohr(27.67,12.78)
	_gaube(4.57,"sued")
	_gaube(11.25,"sued")
	_gaube(21.67,"sued")
	_garten.beet(_wand,24.1,27.62,0.76,0.83,"#e0b4c0")
	_seite(Vector2(-1039.54,912.97),Vector2(-1037.96,910.82),25.41)
	_treppenhaus(11.78)
	_seite(Vector2(-1035.4,907.33),Vector2(-1033.82,905.19),25.26)
	_treppenhaus(11.92)


func _treppenhaus(h: float) -> void:
	_verputzen("#c4beb4",h)
	_treppe(1.33,2.49,"sued",h)
	_praxis(1.33,2.16,"sued",true)


func _zugang(x: float,t: float) -> void:
	_brett(x,-0.006,t/2,2.58,0.136,t,"#978e7d")
	for i in 12:
		for j in 7:
			_brett(x+(j-3)*0.34,0.057,t*(i+0.5)/12,0.331,0.032,t/12-0.008,
					["#aa6854","#a65e4c","#ba7864"][(i*j+i)%3])


func _beeteinfassung() -> void:
	for i in 3:
		var x := 7.63+1.04*i
		_brett(x,0.44,2.63,1.01,0.66,0.06,OPAL)
		for y: float in [0.105,0.784,0.92]:
			_brett(x,y,2.637,1.068,0.042,0.082,PETROL)
		for s: float in [-1,1]:
			_stabprofil(Vector3(x-0.48,0.44+s*0.298,2.68),Vector3(x+0.48,0.44-s*0.298,2.68),0.028,PETROL)
			_brett(x+0.52*s,0.428,2.64,0.05,1.03,0.061,PETROL)
	for x: float in [7.11,10.23]:
		_brett(x,0.91,1.92,0.063,0.054,1.47,PETROL)
		_brett(x,0.43,1.21,0.063,1.0,0.063,PETROL)
	_garten.beet(_wand,7.32,10.03,2.08,0.91,"#ad486a")
	_garten.baum(_wand,9,1.77,3.12,"Baum_Ahorn")
	# Die Einfassung steht im Vorgarten, vor dem öffentlichen Gehweg.
	var sperre := StaticBody3D.new()
	var rand := CollisionShape3D.new()
	var kasten := BoxShape3D.new()
	kasten.size = Vector3(3.12,0.95,0.082)
	rand.shape = kasten
	sperre.position = Vector3(8.67,0.42,2.64)
	sperre.add_child(rand)
	for seite: float in [-1,1]:
		var ende := CollisionShape3D.new()
		var buegel := BoxShape3D.new()
		buegel.size = Vector3(0.072,0.95,1.46)
		ende.shape = buegel
		ende.position = Vector3(seite*1.56,0,-0.73)
		sperre.add_child(ende)
	_wand.add_child(sperre)


func _gaube(x: float,blick: String) -> void:
	# Rückseite schneidet die geneigte Dachfläche unterhalb der Abdeckung.
	_brett(x,14.02,-2.07,2.14,1.84,2.78,"#9a9184")
	_brett(x,14.99,-2.18,2.42,0.131,3.44,BLECH)
	_brett(x,14.19,-0.64,2.15,1.47,0.16,WEISS)
	_flaeche(_glas,blick,x,14.21,-0.54,1.91,1.18,0.032)
	for s: float in [-1,1]:
		_brett(x+s*0.323,14.2,-0.5,0.069,1.24,0.084,WEISS)
	_brett(x,13.56,-0.56,2.24,0.093,0.32,"#756f69")


func _rad(x: float,z: float,winkel: float,lack: String) -> void:
	# Speichenräder des Verkehrsmodells, offener Rohrrahmen für die Nahansicht.
	var basis := Basis(Vector3.UP,winkel)*Basis(Vector3.RIGHT,0.09)
	var lage := Transform3D(basis,Vector3(x,0.01,z))
	var achsen := Wagenmesh.radlagen("fahrrad")
	for i in 2:
		var a: Vector4 = achsen[i]
		var rad := MeshInstance3D.new()
		rad.mesh = Wagenmesh.rad_netz("fahrrad",i)
		rad.transform = lage.translated_local(Vector3(a.x,a.y,0))
		rad.visibility_range_end = 54
		_wand.add_child(rad)
	var vorn := Vector3(achsen[0].x,achsen[0].y,0)
	var hinten := Vector3(achsen[1].x,achsen[1].y,0)
	var tretlager := Vector3(-0.11,0.31,0)
	var sitz := Vector3(-0.23,0.81,0)
	var kopf := Vector3(vorn.x-0.125,0.83,0)
	_stabprofil(lage*hinten,lage*tretlager,0.026,lack)
	_stabprofil(lage*hinten,lage*sitz,0.024,lack)
	_stabprofil(lage*sitz,lage*kopf,0.036,lack)
	_stabprofil(lage*tretlager,lage*kopf,0.044,lack)
	_stabprofil(lage*tretlager,lage*Vector3(-0.256,0.94,0),0.033,lack)
	_stabprofil(lage*vorn,lage*kopf,0.029,lack)
	var lenker := kopf+Vector3(-0.04,0.215,0)
	_stabprofil(lage*kopf,lage*lenker,0.033,BLECH)
	_stabprofil(lage*(lenker-Vector3.BACK*0.247),lage*(lenker+Vector3.BACK*0.247),0.029,BLECH)
	_teil(lage*Transform3D(Basis.from_scale(Vector3(0.245,0.058,0.15)),Vector3(-0.26,0.96,0)),SCHATTEN)
	var bx := x-0.12
	for dx: float in [-0.43,0.43]:
		_brett(bx+dx,0.35,z+0.12,0.04,0.83,0.04,BLECH)
	_brett(bx,0.76,z+0.12,0.90,0.043,0.04,BLECH)


func _schild(x: float,y: float,z: float,aufschrift: String) -> void:
	_brett(x,y,z,0.66,0.37,0.055,PETROL)
	_brett(x,y-0.139,z+0.04,0.65,0.071,0.033,OPAL)
	var text := Label3D.new()
	text.text = aufschrift
	text.font_size = 56
	text.pixel_size = 0.00243
	text.modulate = Color(WEISS)
	text.outline_size = 0
	text.position = Vector3(x,y+0.038,z+0.038)
	text.double_sided = false
	text.visibility_range_end = 32
	_wand.add_child(text)
