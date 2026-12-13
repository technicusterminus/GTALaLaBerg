extends HauptplatzFronten
## Ergänzungen auf den LoD2-Kanten im Sektor westlich der Karolinenbrücke.
## Lokales +Z weist zum Garten. Gruppen getrennt halten für die Sichtprüfung.
const Stauden := preload("res://scripts/hofstauden.gd")
const Liguster := preload("res://scripts/liguster.gd")
const Garten := preload("res://scripts/katharinengarten.gd")
const KALK := "#f6eedc"
const EISEN := "#3f4642"
const HOLZ := "#86634b"
var _garten := Garten.new()
enum Blick { VILLA, HOF, WOHN, STRASSE }
var _blick: Blick
var _gruppe: Node3D
var _sektor: Node3D
var _h := 0.0
var _b := 0.0


func stelle(sektor: Node3D) -> void:
	_sektor = sektor
	_abschnitt("Museumstraße",Blick.VILLA)
	_villa()
	_abschnitt("Hof an der Johann-Mutter-Straße",Blick.HOF)
	_hof()
	_abschnitt("Wohnhöfe am Englischen Garten",Blick.WOHN)
	_wohnhoefe()
	_abschnitt("Einmündungen der Katharinenstraße",Blick.STRASSE)
	_ecken()
	_buendeln()
	_garten.stelle(sektor)


func _abschnitt(titel: String, blick: Blick) -> void:
	if _gruppe:
		_buendeln()
	_blick = blick
	_gruppe = Node3D.new()
	_gruppe.name = titel
	_sektor.add_child(_gruppe)


func _fenstermaterial() -> ShaderMaterial:
	var mat := super._fenstermaterial()
	match _blick:
		Blick.VILLA:
			mat.set_shader_parameter("panorama",preload("res://texturen/gegenblick_villa.jpg"))
			mat.set_shader_parameter("aufnahme",Vector3(-368.12,14.42,471.11))
			mat.set_shader_parameter("spiegelebene",12.0)
		Blick.HOF:
			mat.set_shader_parameter("panorama",preload("res://texturen/gegenblick_hof.jpg"))
			mat.set_shader_parameter("aufnahme",Vector3(-300.56,11.64,331.74))
		Blick.WOHN:
			mat.set_shader_parameter("wohnhof",true)
			mat.set_shader_parameter("panorama",preload("res://texturen/gegenblick_wohn.jpg"))
			mat.set_shader_parameter("gegenueber",preload("res://texturen/gegenblick_nord.jpg"))
			mat.set_shader_parameter("aufnahme",Vector3(-253.99,9.5,433.91))
			mat.set_shader_parameter("spiegelebene",11.0)
		_:
			return mat
	mat.set_shader_parameter("vorstadtglas",true)
	return mat


func _buendeln() -> void:
	_abschliessen()
	for farbe: String in _gesamt:
		_modell._sammelnetz(_gruppe,_gesamt[farbe],_fenstermaterial() if farbe == "Wohnfenster" else _ton(farbe))
	_gesamt.clear()


func _achse(a: Vector2, b: Vector2, y: float, traufe: float) -> void:
	_abschliessen()
	_haus = Node3D.new()
	_haus.position = Vector3((a.x+b.x)*0.5,y,(a.y+b.y)*0.5)
	_haus.rotation.y = -a.direction_to(b).angle()
	_gruppe.add_child(_haus)
	_b = a.distance_to(b)
	_h = traufe-y


func _putz(farbe: String) -> ShaderMaterial:
	return Garten.kalk(_haus,farbe,_h)


func _freihalten(x: float, tiefe: float) -> void:
	var wege: Array = _sektor.get_meta("vorstadtwege",[])
	var p := _haus.to_global(Vector3(x,0,0))
	var q := _haus.to_global(Vector3(x,0,tiefe))
	wege.append(PackedVector2Array([Vector2(p.x,p.z),Vector2(q.x,q.z)]))
	_sektor.set_meta("vorstadtwege",wege)


func _fest(p: Vector3, masse: Vector3) -> void:
	var koerper := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = masse
	form.shape = box
	koerper.position = p
	koerper.add_child(form)
	_haus.add_child(koerper)


# Süddeutscher Villengiebel, nach den zwei Fotos von Ricardalovesmonuments
# https://commons.wikimedia.org/wiki/File:Museumstr_6_Landsberg_a_L_2.jpg
func _villa() -> void:
	const GELB := "#f1d39d"
	_achse(Vector2(-365.51,474.01),Vector2(-372.01,470.93),10.41,15.94)
	_haus.name = "Museumstraße 6"
	_wand(_b,_h,GELB)
	_polygon(PackedVector2Array([Vector2(-3.60,5.50),Vector2(3.60,5.50),
			Vector2(3.60,6.62),Vector2(0.72,9.55),Vector2(-0.72,9.55),Vector2(-3.60,6.62)]),0.353,_putz(GELB))
	_kasten(Vector3(0,0.23,0.367),Vector3(_b,0.76,0.07),"#b8afa1")
	for s: float in [-1.0,1.0]:
		for j in 15:
			var w := 0.56 if j%2 == 0 else 0.78
			_kasten(Vector3(s*(3.61-w*0.5),0.77+0.386*j,0.412),Vector3(w,0.371,0.126),KALK)
		var rand := Vector3(s*3.59,6.56,0.42)
		_stab(rand,Vector3(s*0.59,9.68,0.42),0.17,KALK)
		_stab(rand+Vector3.UP*0.12,Vector3(s*0.606,9.78,0.42),0.063,EISEN)
		for j in 4:
			_kasten(Vector3(s*3.49,6.68+j*0.18,0.396),Vector3(0.4-j*0.079,0.19,0.37),KALK)
		_fenster(s*0.46,7.11,0.61,1.21,KALK,1,KALK)
		_leiste(s*0.46,7.43,0.6,0.05,0.5,KALK)
	for y: float in [3.34,5.5,6.35]:
		_leiste(0,y,7.33,0.109,0.45,KALK)
		_leiste(0,y+0.079,7.35,0.042,0.52,KALK)
	for x: float in [-1.94,-0.16,1.78]:
		for y: float in [2.09,4.42]:
			if x>0 and y<3.0:
				continue
			_fenster(x,y,1.31,1.34,KALK,1,KALK)
			_leiste(x,y+0.31,1.33,0.062,0.518,KALK)
			_leiste(x,y+0.78,1.61,0.061,0.512,KALK)
			_leiste(x,y-0.73,1.65,0.036,0.55,"#998979")
			if y>3.0:
				_rollo(x,y,1.31,1.34,0.23 if x<0 else 0.12)
			for s: float in [-1.0,1.0]:
				_kasten(Vector3(x+0.611*s,y-0.86,0.44),Vector3(0.12,0.21,0.16),KALK)
	_leiste(0,7.88,1.93,0.12,0.46,KALK)
	_leiste(0,6.53,7.55,0.14,0.559,KALK)
	_leiste(0,6.65,7.57,0.053,0.58,"#907e71")
	_leiste(0,3.21,7.31,0.049,0.52,"#cbbca4")
	_leiste(1.78,3.0,2.22,0.135,0.53,KALK)
	_rohr(-3.71,6.63)
	_kasten(Vector3(0,10.22,0.04),Vector3(1.31,1.35,0.74),GELB)
	_polygon(_bogenform(0,0.72,10.56,0.37,9.68),0.444,_ton("#aa8359"))
	for s: float in [-1.0,1.0]:
		_stab(Vector3(s*0.79,10.83,0.46),Vector3(0,11.57,0.46),0.11,KALK)
		_kasten(Vector3(s*0.55,10.22,0.443),Vector3(0.16,1.28,0.11),KALK)
	_polygon(PackedVector2Array([Vector2(-0.76,10.82),Vector2(0.76,10.82),Vector2(0,11.57)]),0.42,_ton(GELB))
	_leiste(0,10.84,1.52,0.1,0.45,KALK)
	_stab(Vector3(0,11.55,0.46),Vector3(0,12.01,0.46),0.037,EISEN)
	_leiste(0,11.84,0.24,0.034,0.46,EISEN)
	_rund(Vector3(0,10.21,0.52),Vector3(0.15,0.19,0.14),KALK)
	_rund(Vector3(0,9.91,0.51),Vector3(0.29,0.47,0.18),KALK)
	# Portal mit vier Stufen, schmalem Handlauf und Glasvordach.
	_kasten(Vector3(1.78,1.77,0.433),Vector3(1.42,2.41,0.143),KALK)
	_kasten(Vector3(1.78,1.77,0.531),Vector3(1.18,2.26,0.083),"#402f26")
	for i in 7:
		_kasten(Vector3(1.78+(i-3)*0.075,2.00,0.58),Vector3(0.047,1.41,0.03),"#68777a")
	_schrift("6",Vector3(2.74,2.22,0.51),0.005,EISEN)
	_laterne(Vector3(0.84,2.54,0.58),false)
	for j in 4:
		var masse := Vector3(1.94,0.78-0.157*j,0.437)
		var p := Vector3(1.78,masse.y*0.5-0.157,0.71+j*0.434)
		_kasten(p,masse,"#a29c90")
		_fest(p,masse)
	for s: float in [-1.0,1.0]:
		var x := 1.78+s*0.89
		_stab(Vector3(x,0.64,0.74),Vector3(x,1.54,0.74),0.035,EISEN)
		_stab(Vector3(x,1.54,0.74),Vector3(x,1.02,2.20),0.04,EISEN)
		_stab(Vector3(x,0.13,2.07),Vector3(x,1.07,2.07),0.035,EISEN)
		_stab(Vector3(x,3.3,0.43),Vector3(x,3.11,1.97),0.044,EISEN)
		_stab(Vector3(x,3.08,1.97),Vector3(x,3.74,0.48),0.021,EISEN)
	_modell._quader(_haus,Vector3(1.78,3.24,1.19),Vector3(2.14,0.04,1.59),_glas()).rotation.x=0.12
	_freihalten(1.78,5)
	_garten.beet(_haus,-3.21,0.32,1.04,0.59,"#f4eecc")
	_garten.beet(_haus,-3.5,-0.1,3.57,0.84,"")
	_garten.beet(_haus,2.96,4.02,2.64,1.14,"#e8b550")
	_garten.baum(_haus,-6.33,2.92,9.73,"Baum_Birke")
	_garten.beet(_haus,-10.37,-5.41,3.32,1.24,"")
	_garten.baum(_haus,-8.38,1.75,8.92,"Baum_Linde")
	_garten.baum(_haus,-7.42,-4.55,8.85,"Baum_Ahorn")
	_garten.beet(_haus,-10.39,-4.07,-2.39,1.41,"")
	_garten.beet(_haus,6.81,11.38,0.94,1.26,"#f5d26e")
	_garten.baum(_haus,5.28,6.02,11.65,"Baum_Ahorn")
	_garten.beet(_haus,2.09,6.53,7.32,0.86,"#f7d3d3")
	_villengarten()
	_anbau(GELB)
	_achse(Vector2(-369.86,483.22),Vector2(-365.51,474.01),10.51,15.9)
	_wand(_b,_h,GELB)
	for i in 4:
		var x := (i-1.5)*2.49
		for y: float in [1.94,4.28]:
			_fenster(x,y,0.89,1.44,KALK,1,KALK)
	_leiste(0,3.16,_b,0.13,0.42,KALK)
	_balkon(-1.25,3.29,2.95,1.06,KALK)
	_garten.beet(_haus,-4,3.54,1.22,0.87,"#f6ca8c")


# Die Pultdachkante des zurückgesetzten Seitenbaus fällt laut LoD2
# nach rechts ab. Der Bestand bleibt die Kollisions- und Dachgeometrie.
func _anbau(putz: String) -> void:
	_achse(Vector2(-372.26,471.44),Vector2(-374.73,470.34),10.41,15.93)
	_haus.name = "Seitenbau Museumstraße"
	var e := _b*0.5
	_polygon(PackedVector2Array([Vector2(-e,-0.52),Vector2(e,-0.52),
			Vector2(e,2.86),Vector2(-e,5.52)]),0.18,_putz(putz))
	_kasten(Vector3(0,0.061,0.22),Vector3(_b,0.56,0.134),"#b8afa1")
	_stab(Vector3(-e,5.54,0.23),Vector3(e,2.87,0.23),0.158,KALK)
	_stab(Vector3(-e,5.63,0.27),Vector3(e+0.06,2.91,0.27),0.065,"#766a59")
	_kasten(Vector3(e-0.093,1.41,0.194),Vector3(0.21,2.85,0.35),KALK)
	_rohr(e-0.12,2.93)
	_fenster(0.02,1.65,1.21,1.43,KALK,1,KALK)
	_leiste(0.02,1.98,1.24,0.06,0.513,KALK)
	_leiste(0.02,2.46,1.59,0.067,0.508,KALK)
	_garten.beet(_haus,-1.16,1.11,1.33,0.76,"#edb06e")


func _balkon(x: float, y: float, b: float, z: float, ton: String) -> void:
	_kasten(Vector3(x,y,0.31+z*0.5),Vector3(b,0.146,z+0.12),"#cfc8b7")
	_kasten(Vector3(x,y+1.02,z+0.31),Vector3(b,0.062,0.048),ton)
	var anzahl := ceili(b/0.137)
	for i in range(anzahl+1):
		_kasten(Vector3(x+b*(float(i)/anzahl-0.5),y+0.54,z+0.31),Vector3(0.025,0.94,0.029),ton)
	for s: float in [-1.0,1.0]:
		_kasten(Vector3(x+s*b*0.5,y+1.02,0.31+0.5*z),Vector3(0.046,0.048,z),ton)

# L-förmige Rückseite der Zeile. Die Hofflügel folgen dem Gelände getrennt.
func _hof() -> void:
	_achse(Vector2(-313.34,333.84),Vector2(-290.88,323.13),6.62,14.91)
	_haus.name = "Hofzeile"
	_wand(_b,_h,"#e9ccac",-0.89)
	for i in 9:
		var x := (i-4)*2.69
		for j in 3:
			var y := 1.35+2.62*j
			if j==0 and i in [2,6]:
				_portal(x,2.32,1.46,0.16,"#6f4837" if i==2 else "#53655b",KALK,true)
				_freihalten(x,4)
				_laterne(Vector3(x-1,2.11,0.53),false)
			else:
				_fenster(x,y,1.24,1.48,KALK,2)
				if i in [0,3,5,8] and (i+j)%3!=1:
					_rollo(x,y,1.24,1.48,0.19+0.096*((i+j*2)%4))
				if j==0:
					_leiste(x,y+0.94,1.61,0.086,0.51,KALK)
				if j==1 and i in [1,2,6,7]:
					_blumenkasten(Vector3(x,y-0.87,0.61),1.37,HOLZ,15+i)
		if i in [0,4,8]:
			_rohr(x-0.93,_h)
	for j in 2:
		_balkon(0,2.79+j*2.6,3.82,1.29,"#46534a")
	_leiste(0,8.17,_b,0.17,0.44,KALK)
	_leiste(0,8.32,_b,0.108,0.58,"#6e665d")
	_leiste(0,2.62,_b,0.082,0.47,KALK)
	for s: float in [-1.0,1.0]:
		var x := s*5.38
		_kasten(Vector3(x,2.52,0.823),Vector3(2.16,0.105,1.01),"#596565")
		for dx: float in [-0.79,0.79]:
			_stab(Vector3(x+dx,2.89,0.41),Vector3(x+dx,2.56,1.25),0.028,EISEN)
		_kasten(Vector3(x+1.09,1.32,0.46),Vector3(0.39,0.47,0.18),EISEN)
		for j in 3:
			_leiste(x+1.09,1.18+j*0.134,0.29,0.039,0.56,KALK)
	_balkonmarkise(0,7.96,3.68,1.79)
	_blumenkasten(Vector3(-0.82,3.73,1.71),1.37,HOLZ,15)
	_blumenkasten(Vector3(0.84,3.73,1.71),1.37,HOLZ,16)
	_garten.beet(_haus,-11.8,-6.69,1.13,1.09,"")
	_garten.beet(_haus,-4.18,4.10,1.16,0.67,"#e29197")
	_garten.beet(_haus,-14.86,-12.2,1.07,0.95,"#f1d891")
	_garten.baum(_haus,-12.43,4.92,7.7,"Baum_Birke")
	_garten.beet(_haus,-3.3,-1.93,4.25,0.55,"#eacc7f")
	_bank(-0.52,-0.26,4.55)
	_sitzplatz()
	_garten.beet(_haus,0.87,2.16,8.45,0.97,"")
	_garten.beet(_haus,-10.09,-7.52,4.14,0.55,"#f1d2ee")
	_garten.baum(_haus,0.62,10.41,7.84,"Baum_Ahorn")
	_garten.baum(_haus,-12.67,12.61,10.23,"Baum_Linde")
	_achse(Vector2(-312.65,358.96),Vector2(-322.45,338.28),7.46,14.91)
	_wand(_b,_h,"#cbac91")
	for i in 7:
		var x := (i-3)*3.17
		if i in [2,4]:
			for j in 2:
				var y := 1.62+3.41*j
				_fenster(x,y,1.67,2.02,KALK,3)
				_balkon(x,y-1.16,2.64,1.12,"#526559")
		else:
			for y: float in [1.63,5.04]:
				_fenster(x,y,1.13,1.76,KALK,2)
				for s: float in [-1.0,1.0]:
					_kasten(Vector3(x+0.93*s,y,0.434),Vector3(0.52,1.86,0.09),"#5a6d5b")
	_rohr(9.99,_h)
	_garten.beet(_haus,-10.7,10.21,2.1,0.94,"")
	_garten.baum(_haus,8.04,4.5,8.4,"Baum_Ahorn")
	_garten.beet(_haus,-8.2,-3.3,5.1,0.69,"#ddd8f4")
	# Torseite an der Straße, der erste Giebel vor der Hofeinfahrt.
	_achse(Vector2(-289.71,322.89),Vector2(-294.67,312.64),6.46,14.89)
	# Der linke Erker springt vor die gedachte Verbindung der Traufpunkte.
	_haus.position += _haus.basis.z*0.28
	_wand(_b,_h,"#d6bbab")
	_kasten(Vector3(_b*0.5-0.09,_h*0.5,-0.02),Vector3(0.18,_h,0.72),"#d6bbab")
	_kasten(Vector3(-_b*0.5+0.09,_h*0.5,-0.37),Vector3(0.18,_h,1.42),"#d6bbab")
	_polygon(PackedVector2Array([Vector2(-_b*0.5,_h),Vector2(_b*0.5,_h),Vector2(0,11.52)]),0.353,_putz("#d6bbab"))
	for x: float in [-3.54,-1.23,1.23,3.54]:
		for y: float in [1.53,4.31,7.12]:
			_fenster(x,y,1.06,1.45,KALK,2)
	for s: float in [-1.0,1.0]:
		_fenster(s*0.94,9.41,0.78,1.09,KALK,1)
		_stab(Vector3(0,11.52,0.39),Vector3(_b*s*0.5,_h,0.39),0.12,HOLZ)
	_leiste(0,_h,_b,0.17,0.43,KALK)
	_garten.beet(_haus,-4.96,4.96,0.97,0.81,"#e8b5b0")


func _bank(x: float, y: float, z: float) -> void:
	for i in 4:
		_kasten(Vector3(x,y+0.45,z+i*0.128),Vector3(1.94,0.051,0.112),HOLZ)
	for i in 3:
		_kasten(Vector3(x,y+0.68+i*0.143,z-0.047),Vector3(1.94,0.112,0.05),HOLZ)
	for s: float in [-1.0,1.0]:
		_kasten(Vector3(x+0.71*s,y+0.42,z-0.09),Vector3(0.055,1.22,0.054),EISEN)
		_kasten(Vector3(x+0.71*s,y+0.18,z+0.36),Vector3(0.061,0.55,0.061),EISEN)
		_kasten(Vector3(x+0.71*s,y+0.395,z+0.17),Vector3(0.061,0.065,0.59),EISEN)
	_fest(Vector3(x,y+0.36,z+0.17),Vector3(1.94,0.83,0.57))


# Fotos S. 14/15, SeniorenWohnen der Stadt Landsberg. Glasbänder, Schiebeläden,
# offene Loggien und waagerechte Holzlamellen der Abstellräume im Hof.
const RIEGEL := [
	[Vector2(-292.63,413.22),Vector2(-264.10,405.18),Vector2(-267.76,394.90),Vector2(-295.60,402.60),6.38,13.64],
	[Vector2(-287.70,435.35),Vector2(-247.26,428.93),Vector2(-250.59,418.43),Vector2(-289.92,424.54),6.03,13.88],
	[Vector2(-284.30,457.71),Vector2(-241.05,453.97),Vector2(-243.22,443.22),Vector2(-285.75,446.77),5.97,13.90],
	[Vector2(-282.48,480.34),Vector2(-239.46,480.25),Vector2(-240.53,469.28),Vector2(-283.18,469.34),6.06,14.01],
]
const SCHIEBER := ["#b56949","#a55238","#c78861","#934936"]
const ALU := "#bac2ba"
const WEISS := "#eeeae1"


func _wohnhoefe() -> void:
	for i in RIEGEL.size():
		var r: Array = RIEGEL[i]
		var knick: Vector2 = [r[1],Vector2(-262.89,430.25),Vector2(-259.21,454.38),Vector2(-257.23,478.77)][i]
		_achse(r[0],knick,r[4]+0.14,r[5])
		_haus.name = "Gartenfront "+str(i+1)
		_wohnseite(i,true)
		if i==0:
			_terrassen(i)
		if knick != r[1]:
			var sued: Vector2 = [r[1],Vector2(-262.49,432.14),Vector2(-258.99,456.15),Vector2(-256.98,481.96)][i]
			_achse(sued,r[1],r[4]-0.22,r[5])
			_wohnseite(i,true)
			_terrassen(i)
		_achse(r[1],r[2],r[4]-0.28,r[5])
		_wand(_b,_h,WEISS)
		for j in 3:
			var y := (j+0.5)*_h/3.0
			_kasten(Vector3(-_b*0.5+1.14,y,0.38),Vector3(2.29,_h/3.0,0.055),"#4c5b5f")
			_leiste(-_b*0.5+1.15,y+_h/6.0,2.31,0.063,0.54,EISEN)
			for x: float in [0.17,2.83]:
				_fenster(x,y,1.22,1.88,WEISS,1,ALU)
		for j in 3:
			_kasten(Vector3(-_b*0.5+j*1.14,_h*0.5,0.53),Vector3(0.074,_h,0.083),EISEN)
		_portal(-_b*0.5+1.12,2.31,1.92,0.135,"#ae643d",EISEN,true)
		_freihalten(-_b*0.5+1.12,5)
		_garten.beet(_haus,-1.36,4.2,1.44,1.06,"")
		_garten.baum(_haus,2.91,2.03,7.3+i*0.79,"Baum_Linde" if i%2==1 else "Baum_Ahorn")
		# Verkleideter Rücksprung an der Ecke, vor dem alten Fensterband.
		if i>0:
			_kasten(Vector3(-_b*0.5+0.027,_h*0.5,-0.33),Vector3(0.2,_h,1.49),WEISS)
		var nord: Vector2 = [r[2],Vector2(-265.11,419.43),Vector2(-260.68,443.44),Vector2(-257.92,467.74)][i]
		if nord != r[2]:
			var ende: Vector2 = [r[2],Vector2(-260.67,421.62),Vector2(-260.68,443.44),Vector2(-258.32,470.94)][i]
			_achse(r[2],ende,r[4]-0.24,r[5])
			_wohnseite(i,false)
		_achse(nord,r[3],r[4]+0.22,r[5])
		_wohnseite(i,false)
	# Verkleidung der tatsächlich im Stadtmodell vorhandenen niedrigen Schuppen.
	for f: Array in [[Vector2(-290.9,419.52),Vector2(-266.215,414.46),7.45],
			[Vector2(-286.42,441.655),Vector2(-261.42,438.38),7.65],
			[Vector2(-283.41,464.23),Vector2(-258.35,462.655),7.65],
			[Vector2(-282.105,486.88),Vector2(-256.94,487.025),7.85]]:
		_achse(f[0],f[1],f[2]-1.69,f[2])
		_lamellen()
		_garten.beet(_haus,9.31,12.11,-2.09,0.98,"")
		# Die geschnittene Hecke steht vor dem Kopf des Schuppens,
		# quer zur Wiese. Der Plattenweg auf der Rückseite bleibt offen.
		Liguster.pflanze(_haus,Vector3(13.03,-0.17,-1.42),Vector3(13.03,-0.16,-4.18),
				1.21,0.64,Color("#749539"))


func _wohnseite(nr: int, sonnig: bool) -> void:
	var anzahl := maxi(1,roundi(_b/6.6))
	var feld := _b/anzahl
	var geschoss := _h/3.0
	_wand(_b,_h,WEISS,-0.84)
	_leiste(0,_h,_b,0.11,0.43,ALU)
	for i in anzahl:
		var x := feld*(i+0.5)-_b*0.5
		if sonnig and i>0:
			# Zwischen den tiefen Loggien springen die weiß verputzten
			# Pfeiler bis zur Brüstung vor. Sie decken die alte Rasterwand.
			var mitte := x-feld*0.5
			var breite := feld-4.43
			_kasten(Vector3(mitte,_h*0.5-0.32,0.856),Vector3(breite,_h+0.68,1.07),WEISS)
			_kasten(Vector3(mitte,_h,0.93),Vector3(breite+0.071,0.094,1.16),ALU)
			for j in 3:
				var y := (j+0.52)*geschoss
				_kasten(Vector3(mitte,y,1.405),Vector3(0.87,geschoss-0.48,0.066),ALU)
				_scheibe(Vector3(mitte,y,1.45),Vector3(0.73,geschoss-0.62,0.039))
				_leiste(mitte,y+0.39,0.78,0.047,1.475,ALU)
				_leiste(mitte,y-geschoss*0.5+0.21,0.98,0.063,1.47,ALU)
		for j in 3:
			var y := (j+0.51)*geschoss
			var schieber: String = SCHIEBER[(nr+i*2+j)%4]
			var rechts := 1.0 if (nr+i+j)%3 != 0 else -1.0
			if sonnig:
				_kasten(Vector3(x,y,0.39),Vector3(4.24,geschoss-0.22,0.11),"#635e57")
				_scheibe(Vector3(x,y,0.47),Vector3(3.81,geschoss-0.37,0.05))
				for s: float in [-1.0,1.0]:
					_kasten(Vector3(x+0.82*s,y,0.53),Vector3(0.058,geschoss-0.31,0.065),ALU)
					_kasten(Vector3(x+s*2.18,y,0.85),Vector3(0.21,geschoss,1.19),WEISS)
				if j>0:
					_balkon(x,j*geschoss,4.32,1.07,ALU)
				var lade := x+rechts*(1.52-0.17*((i+j+nr*2)%4))
				_kasten(Vector3(lade,y,1.49),Vector3(1.17,geschoss-0.11,0.086),schieber)
				_leiste(x,j*geschoss+0.064,4.38,0.066,1.56,ALU)
				for s: float in [-1.0,1.0]:
					_kasten(Vector3(lade+s*0.569,y,1.542),Vector3(0.032,geschoss-0.11,0.029),EISEN)
				_kasten(Vector3(lade-rechts*0.45,y-0.24,1.576),Vector3(0.047,0.23,0.07),ALU)
				if (i+j+nr)%3==0:
					_blumenkasten(Vector3(x-rechts*1.14,j*geschoss+0.93,1.53),1.29,HOLZ,i+nr+j)
			else:
				_fenster(x-1.36,y,1.45,geschoss-0.40,WEISS,1,ALU)
				_fenster(x+1.46,y,0.81,geschoss-0.45,WEISS,1,ALU)
				var offen := (j+2*i+nr)%4
				var lade := x-0.059-0.398*offen
				_leiste(x-0.85,y+geschoss*0.5-0.10,2.82,0.044,0.53,ALU)
				_kasten(Vector3(lade,y,0.594),Vector3(1.05,geschoss-0.34,0.086),schieber)
				_kasten(Vector3(lade-0.45,y-0.21,0.655),Vector3(0.03,0.23,0.044),ALU)
		if sonnig:
			if i==anzahl-1:
				_garten.beet(_haus,x-3.0,x-2.21,2.13,0.65,"")
			else:
				_garten.beet(_haus,x-2.75,x-1.05,2.13,0.69+0.16*(i%3),"#f1ebcc" if i%2 else "")
			if i in [1,3] and i<anzahl-1:
				_garten.baum(_haus,x+1.93,3.3,5.1+0.46*i,"Baum_Birke")
		else:
			_garten.beet(_haus,x-1.77,x+0.75,1.08,0.58,"#f3c5c1" if i%3==0 else "")


func _lamellen() -> void:
	for s: float in [-1.0,1.0]:
		for j in 22:
			_kasten(Vector3(0,-0.43+j*0.099,1.79*s),Vector3(_b,0.074,0.105),"#96816a" if j%3 else "#aa9174")
			_kasten(Vector3(_b*0.5*s,-0.43+j*0.099,0),Vector3(0.11,0.074,3.64),HOLZ)

func _ecken() -> void:
	# Kleines Walmdachhaus auf zwei Seiten an der Spöttinger Straße.
	_achse(Vector2(-397.37,332.74),Vector2(-390.38,341.20),8.36,12.90)
	_wand(_b,_h,"#dbb294")
	for x: float in [-4.02,-1.87,2.44,4.12]:
		_fenster(x,1.68,0.99,1.66,KALK,3)
		_blumenkasten(Vector3(x,0.76,0.62),1.12,HOLZ,int(x*17))
	_portal(0.32,2.87,1.46,0.54,"#4f6758",KALK,true)
	_laterne(Vector3(-0.81,2.41,0.52),false)
	_freihalten(0.32,5.5)
	_leiste(0,3.87,_b,0.15,0.47,KALK)
	_garten.beet(_haus,-5.1,-0.83,1.04,0.79,"#f4e4c0")
	_garten.beet(_haus,1.58,4.93,1.09,0.89,"")
	_garten.baum(_haus,-5.76,1.98,7.44,"Baum_Linde")
	_achse(Vector2(-390.38,341.2),Vector2(-380.03,332.78),8.46,12.9)
	_wand(_b,_h,"#dbb294")
	for i in 5:
		var x := (i-2)*2.54
		_fenster(x,1.62,1.12,1.72,KALK,3)
		for s: float in [-1.0,1.0]:
			_kasten(Vector3(x+0.92*s,1.62,0.459),Vector3(0.51,1.78,0.11),"#617261")
	_leiste(0,3.79,_b,0.15,0.47,KALK)
	_rohr(6.39,4.45)
	_garten.beet(_haus,-5.93,5.82,0.99,0.63,"#e28977")
	# Schild und Pfosten bleiben hinter dem Bord, der Straßenname ist
	# auch aus dem gegenüberliegenden Fahrstreifen zu lesen.
	_schild(Vector2(-392.63,342.65),8.56,Vector2(-0.73,0.68),"Spöttinger Straße")
	_schild(Vector2(-296.35,311.10),6.08,Vector2(0.29,0.96),"Johann-Mutter-Straße")
	_schild(Vector2(-328.60,311.09),7.1,Vector2(-0.58,-0.81),"Bahnhofsplatz")
	_schild(Vector2(-398.42,389.24),9.42,Vector2(0.79,0.61),"Museumstraße")


func _schild(ort: Vector2, boden: float, d: Vector2, titel: String) -> void:
	_achse(ort-d,ort+d,boden,boden+3)
	_kasten(Vector3(0,1.22,0),Vector3(0.061,3.28,0.061),"#737c78")
	for s: float in [-1.0,1.0]:
		_kasten(Vector3(0,2.69,s*0.039),Vector3(1.61,0.285,0.026),KALK)
		_kasten(Vector3(0,2.69,s*0.059),Vector3(1.58,0.256,0.023),"#204578")
		var schild := _schrift(titel,Vector3(0,2.69,s*0.08),0.0027,"#ffffff")
		if s<0:
			schild.rotation.y = PI


# Geschwungener Hausweg, Ziegelbeet und schmale Pflanzstreifen nach den
# Aufnahmen der Museumstraße. Die Sitzgruppe steht seitlich am Giebel.
func _villengarten() -> void:
	var beet := Stauden.new()
	for j in 5:
		for i in 8:
			var farbe: String = ["#965e43","#ae7050","#b07d61","#87563f"][(j+3*i)%4]
			var x := 1.73+i*0.31+0.144*(j%2)
			_kasten(Vector3(x,-0.12+0.113*j,5.89),Vector3(0.301,0.104,0.226),farbe)
		for s: float in [-1.0,1.0]:
			_kasten(Vector3(2.89+s*1.225,-0.12+0.113*j,5.51),Vector3(0.182,0.104,0.687),"#995f45")
	_kasten(Vector3(2.89,0.109,5.47),Vector3(2.33,0.467,0.64),"#594836")
	_fest(Vector3(2.89,0.061,5.52),Vector3(2.61,0.62,0.88))
	beet.stauden(Vector3(2.27,0.33,5.46),1.05,0.44,0.48,"#ffd53a")
	beet.stauden(Vector3(3.45,0.33,5.49),1.07,0.46,0.64,"#a396df")
	beet.stauden(Vector3(-2.11,-0.11,4.16),2.32,0.49,0.47,"#ffe8b1")
	beet.stauden(Vector3(0.29,-0.08,2.35),0.66,0.82,0.69,"#e996a5")
	beet.stauden(Vector3(3.57,-0.1,3.56),1.22,0.61,0.61,"#ffda46")
	beet.stelle(_haus)
	Liguster.pflanze(_haus,Vector3(4.56,-0.04,3.95),Vector3(4.43,-0.19,10.74),1.13,0.69,Color("#506933"))
	_garten.baum(_haus,0.17,2.91,2.21,"Baum_Fichte")
	_garten.baum(_haus,4.17,5.26,1.35,"Baum_Fichte")
	_garten.beet(_haus,-9.55,-6.62,1.38,0.67,"#e79888")
	_tisch(Vector3(-4.94,-0.043,1.13),0.24)


func _tisch(p: Vector3, winkel: float) -> void:
	# Zwei leicht zueinander eingedrehte, klappbare Gartenstühle.
	var richtung := Basis(Vector3.UP,winkel)
	for i in 7:
		_sammle(Transform3D(richtung.scaled_local(Vector3(0.098,0.041,0.81)),
				p+richtung*Vector3((i-3)*0.111,0.759,0)),HOLZ)
	for s: float in [-1.0,1.0]:
		for k: float in [-1.0,1.0]:
			_stab(p+richtung*Vector3(s*0.31,0.73,k*0.32),p+richtung*Vector3(s*0.35,-0.09,k*0.35),0.042,EISEN)
		var stuhl := p+richtung*Vector3(0.89*s,0,0.088)
		var r := Basis(Vector3.UP,winkel-s*0.17)
		for i in 4:
			_sammle(Transform3D(r.scaled_local(Vector3(0.11,0.039,0.49)),
					stuhl+r*Vector3((i-1.5)*0.121,0.45,0)),HOLZ)
		for z: float in [-0.21,0.21]:
			_stab(stuhl+r*Vector3(-s*0.23,-0.087,z),stuhl+r*Vector3(s*0.22,0.44,z),0.032,EISEN)
			_stab(stuhl+r*Vector3(s*0.23,-0.087,z),stuhl+r*Vector3(-s*0.22,0.44,z),0.032,EISEN)
			_stab(stuhl+r*Vector3(s*0.21,0.44,z),stuhl+r*Vector3(s*0.31,0.94,z),0.032,EISEN)
		for j in 3:
			_sammle(Transform3D(r.scaled_local(Vector3(0.045,0.093,0.48)),
					stuhl+r*Vector3(s*(0.25+0.022*j),0.664+0.113*j,0)),HOLZ)
		_kasten(p+Vector3(s*0.2,0.842,0),Vector3(0.087,0.119,0.087),KALK)
	_fest(p+Vector3.UP*0.34,Vector3(2.24,0.86,0.89))


func _sitzplatz() -> void:
	# Kleine Holzterrasse gegen das Gefälle. Tisch und Pflanzkisten
	# bleiben neben dem gepflasterten Durchgang zu den Hauseingängen.
	var p := Vector3(-8.24,0.49,9.31)
	for i in 21:
		_kasten(p+Vector3(0,-0.134,(i-10)*0.142),Vector3(3.54,0.264,0.138),"#9a7c59" if i%3 else HOLZ)
	_fest(p-Vector3.UP*0.128,Vector3(3.54,0.256,2.98))
	_tisch(p,0.04)
	var spitze := p+Vector3(0,2.84,-0.71)
	_stab(spitze,p+Vector3(0,0,-0.71),0.061,HOLZ)
	var segel := SurfaceTool.new()
	segel.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var a := i*TAU/12.0
		var b := (i+1)*TAU/12.0
		var l := spitze+Vector3(1.72*cos(a),-0.49,1.72*sin(a))
		var r := spitze+Vector3(1.72*cos(b),-0.49,1.72*sin(b))
		_stab(spitze-Vector3.UP*0.083,l,0.024,EISEN)
		segel.set_color(Color("#e3bb75" if i%2 else "#f7eacf").srgb_to_linear())
		for punkt in [l,r,spitze,l,l-Vector3.UP*0.145,r-Vector3.UP*0.145,l,r-Vector3.UP*0.145,r]:
			segel.add_vertex(punkt)
	segel.generate_normals()
	var stoff := StandardMaterial3D.new()
	stoff.vertex_color_use_as_albedo = true
	stoff.cull_mode = BaseMaterial3D.CULL_DISABLED
	_modell._modell(_haus,segel.commit(),stoff).name = "Gartenschirm"
	var beet := Stauden.new()
	for j in 2:
		var ort := Vector3(-3.12,0.35-j*0.062,9.6+j*2.62)
		_pflanzkasten(beet,ort,2.42,0.98,"#c085cd" if j==0 else "#ffe08a")
	beet.stauden(Vector3(-6.83,0.26,12.27),2.28,0.93,0.64,"#f4c6c0")
	beet.stauden(Vector3(-1.03,-0.24,6.82),2.09,0.46,0.76,"#b293df")
	beet.stelle(_haus)
	Liguster.pflanze(_haus,Vector3(-12.2,0.45,6.9),Vector3(-12.2,0.50,13.11),1.03,0.75,Color("#556e36"))
	Liguster.pflanze(_haus,Vector3(-9.64,0.4,14.9),Vector3(-2.11,-0.23,14.9),1.33,0.72,Color("#607e35"))


func _pflanzkasten(beet: Stauden, ort: Vector3, b: float, t: float, ton: String) -> void:
	_kasten(ort-Vector3.UP*0.285,Vector3(b-0.1,0.53,t-0.1),"#503a29")
	for s: float in [-1.0,1.0]:
		for j in 4:
			_kasten(ort+Vector3(0,-0.064-0.15*j,s*t*0.5),Vector3(b,0.143,0.066),HOLZ)
			_kasten(ort+Vector3(s*b*0.5,-0.064-0.15*j,0),Vector3(0.074,0.143,t+0.078),"#a07952")
		for z: float in [-1.0,1.0]:
			_kasten(ort+Vector3(s*(b*0.5-0.108),-0.254,z*(t*0.5+0.04)),Vector3(0.051,0.603,0.042),EISEN)
	beet.stauden(ort-Vector3.UP*0.019,b-0.18,t-0.15,0.49,ton)
	_fest(ort-Vector3.UP*0.29,Vector3(b,0.61,t))


# Wohnanlage, Foto der Stadt Landsberg (Broschüre SeniorenWohnen, S. 14–15).
func _terrassen(nr: int) -> void:
	var beet := Stauden.new()
	var x := _b*0.5-3.46
	# Am zweiten Riegel steht links der Trittplatten ein kleiner
	# Bestandsstrauch. Der Durchgang versetzt sich dort nach rechts.
	var versatz := 0.42 if nr==1 else 0.0
	_freihalten(x+0.15+versatz,6.54)
	var y := -0.13 if nr==0 else -0.069
	for i in 16:
		_kasten(Vector3(x,y-0.071,1.55+i*0.119),Vector3(3.52,0.141,0.115),"#b1946d" if i%2 else "#9f8661")
	_fest(Vector3(x,y-0.075,2.44),Vector3(3.52,0.15,1.89))
	_pflanzkasten(beet,Vector3(x-1.06,y+0.54,3.19),1.35,0.45,["#f4c485","#eb9998","#bda7dd","#dde9ff"][nr])
	_pflanzkasten(beet,Vector3(x+1.12+versatz*0.67,y+0.54,3.19),1.12-versatz*0.65,0.45,"#fff5bf")
	if nr==1 or nr==3:
		_tisch(Vector3(x,y,2.16),0.01)
	else:
		_bank(x,y,1.92)
	beet.stauden(Vector3(x-3.31,y-0.11,3.96),1.48,0.47,0.52,"#c898d9" if nr%2 else "#e79174")
	beet.stauden(Vector3(x-2.36,y-0.11,3.67),0.46,0.66,0.49,"#fbe3ab")
	beet.stauden(Vector3(x+1.94,y-0.12,2.52),0.42,1.82,0.64,"#f6ae82" if nr==2 else "#bba0dd")
	beet.stelle(_haus)
	Liguster.pflanze(_haus,Vector3(x-5.29,y+0.04,3.43),Vector3(x-2.52,y,3.43),1.01,0.65,Color("#77953b"))


# Aufgesetzte Lamellen vor der Scheibe, das untere Profil ist verstärkt.
func _rollo(x: float, y: float, b: float, h: float, anteil: float) -> void:
	var oben := y+h*0.5
	var n := ceili(h*anteil/0.064)
	_kasten(Vector3(x,oben-0.032*n,0.539),Vector3(b,n*0.064,0.022),"#afa99f")
	for i in n:
		_kasten(Vector3(x,oben-0.064*(i+0.5),0.556),Vector3(b,0.058,0.046),"#d7cfc2")
	_leiste(x,oben-0.064*n,b,0.034,0.585,"#a99d88")


func _balkonmarkise(x: float, y: float, b: float, t: float) -> void:
	var gefaelle := 0.23
	var lage := Basis(Vector3.RIGHT,gefaelle)
	var mitte := Vector3(x,y,0.45)+lage*Vector3(0,0,t*0.5)
	for i in 17:
		var farbe := "#a35c39" if i%2==0 else "#f8e3bd"
		var p := mitte+Vector3((i-8)*b/17.0,0,0)
		_sammle(Transform3D(lage.scaled_local(Vector3(b/17.0,0.036,t)),p),farbe)
		_kasten(p+lage*Vector3(0,0,t*0.5)-Vector3.UP*0.084,Vector3(b/17.0,0.18,0.039),farbe)
	for s: float in [-1.0,1.0]:
		_stab(Vector3(x+s*b*0.47,y-0.63,0.41),mitte+lage*Vector3(s*b*0.47,-0.039,t*0.48),0.043,ALU)
