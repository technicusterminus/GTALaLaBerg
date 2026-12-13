extends HauptplatzFronten
## Katharinenstraße 21–27: Fassaden nach den dokumentierten Ortsaufnahmen.
## Die ursprüngliche Beschriftung von Nr. 25 zeigt den fotografierten Zustand.
const HAEUSER := [
	[Vector2(-404.96,399.45), Vector2(-407.37,404.22), "#dce7da", 21],
	[Vector2(-407.37,404.22), Vector2(-409.19,407.81), "#f2e1b6", 23],
	[Vector2(-409.19,407.81), Vector2(-412.28,414.55), "#d77c50", 25],
	[Vector2(-412.28,414.55), Vector2(-416.05,422.90), "#e5cb92", 27],
]

var _traufhoehe := 4.54

func _putz(farbe: String) -> ShaderMaterial:
	return preload("res://scripts/katharinengarten.gd").kalk(_haus,farbe,_traufhoehe)


func stelle(eltern: Node3D) -> void:
	var gruppe := Node3D.new()
	_laub.begin(Mesh.PRIMITIVE_TRIANGLES)
	gruppe.name = "Katharinenstraße 21 bis 27"
	eltern.add_child(gruppe)
	_wohnglas.shader = preload("res://shader/fassadenglas.gdshader")
	_wohnglas.set_shader_parameter("gegenblick",preload("res://texturen/gegenblick_katharinenstrasse.jpg"))
	_wohnglas.set_shader_parameter("aufnahme",Vector3(-412.64,11.20,410.05))
	_wohnglas.set_shader_parameter("spiegelung",0.188)
	var garten := preload("res://scripts/katharinengarten.gd").new()
	for daten: Array in HAEUSER:
		var a: Vector2 = daten[0]
		var b: Vector2 = daten[1]
		_front(gruppe, "Katharinenstraße %d" % daten[3], a, b, func(_p): return 9.75)
		var breite := a.distance_to(b)
		var nummer: int = daten[3]
		_traufhoehe = 3.82 if nummer == 27 else 4.54
		if nummer == 27:
			garten.beet(_haus,-4.05,-0.63,0.95,0.56,"#f3deda")
			garten.beet(_haus,1.67,3.99,0.96,0.43,"")
			_nachbar_rechts(breite,daten[2])
			_abschliessen()
			continue
		_wand(breite, 4.55 if nummer == 25 else 2.38, daten[2])
		_leiste(0.0, 0.17, breite, 0.38, 0.42, "#5f6057")
		if nummer == 25:
			eltern.set_meta(&"ladenfront_25", _haus.global_transform.affine_inverse())
			garten.beet(_haus,-3.64,-3.06,1.025,2.26,"")
			garten.beet(_haus,2.82,3.75,1.11,1.11,"#ffe144")
			_laden(breite)
			_zwerchgiebel()
		else:
			_oberputz(breite,nummer,daten[2])
			_wohnhaus(breite, nummer)
			_fries(breite)
		_dach(breite)
		_leiste(0.0, 4.49, breite, 0.16, 0.43, "#e7dfcd")
		if nummer == 25:
			_rohr(breite*0.47,4.5)
		_abschliessen()
	garten.stelle(eltern)
	_laub.generate_normals()
	var blattmaterial := StandardMaterial3D.new()
	blattmaterial.vertex_color_use_as_albedo = true
	blattmaterial.cull_mode = BaseMaterial3D.CULL_DISABLED
	_modell._modell(gruppe,_laub.commit(),blattmaterial)
	for farbe: String in _gesamt:
		_modell._sammelnetz(gruppe, _gesamt[farbe], _material_front(farbe))
	_gesamt.clear()

# Fensteröffnungen zwischen den Putzfeldern, mit Platz für die nach innen
# gedrehten Flügel. Ansicht: Commons, Katharinenstr. 21-23 Landsberg-1.jpg.
const KALK := "#f3efe4"
const LACK := "#faf8ef"
var _laub := SurfaceTool.new()
var _wohnglas := ShaderMaterial.new()


func _oberputz(b: float, nr: int, farbe: String) -> void:
	var links := -b * (0.20 if nr == 21 else 0.28)
	var rechts := b * (0.245 if nr == 21 else 0.18)
	var material := _putz(farbe)
	for abschnitt: Vector2 in [Vector2(-b*0.5,links-0.52),Vector2(links+0.52,rechts-0.52),Vector2(rechts+0.52,b*0.5)]:
		_modell._quader(_haus,Vector3((abschnitt.x+abschnitt.y)*0.5,3.47,0.28),
				Vector3(abschnitt.y-abschnitt.x,1.32,0.39),material)
	for rand: Vector2 in [Vector2(2.38,2.81),Vector2(4.13,4.47)]:
		_modell._quader(_haus,Vector3(0,(rand.x+rand.y)*0.5,0.28),Vector3(b,rand.y-rand.x,0.39),material)
	# Gesims mit oberem Wulst und schmalem Schattenfalz.
	_leiste(0,2.395,b,0.105,0.406,farbe)
	_leiste(0,2.451,b,0.022,0.449,KALK)
	_leiste(0,2.343,b,0.018,0.429,KALK)
	var pfeiler := [b*0.5-0.116] if nr == 21 else [-0.23,b*0.5-0.105]
	for x: float in pfeiler:
		_modell._quader(_haus,Vector3(x,2.39,0.427),Vector3(0.21,4.10,0.18),material)
	_wohnfenster(links,0 if nr == 21 else 2)
	_wohnfenster(rechts,1 if nr == 21 else 3)


func _wohnfenster(x: float, art: int) -> void:
	_kasten(Vector3(x,3.47,0.045),Vector3(1.045,1.32,0.024),"#242423")
	for s: float in [-1.0,1.0]:
		_kasten(Vector3(x+s*0.497,3.47,0.35),Vector3(0.05,1.32,0.095),KALK)
		_kasten(Vector3(x,3.47+s*0.628,0.35),Vector3(1.03,0.066,0.095),KALK)
	_leiste(x,2.808,1.09,0.046,0.465,"#ada79a")
	_kasten(Vector3(x,2.794,0.536),Vector3(1.09,0.021,0.016),ALU)
	_kasten(Vector3(x,3.47,0.37),Vector3(0.038,1.20,0.07),KALK)
	if art == 2:
		for s: float in [-1.0,1.0]:
			_topfpflanze(Vector3(x+s*0.24,2.87,0.21),0.8+s*0.14)
	if art == 3:
		_kasten(Vector3(x-0.24,3.39,0.108),Vector3(0.455,1.04,0.022),"#ddd5bf")
	for s: float in [-1.0,1.0]:
		var basis := Basis.IDENTITY
		var mitte := Vector3(x+s*0.246,3.47,0.372)
		if s < 0 and art == 1:
			basis = Basis(Vector3.UP,0.82)
			mitte += (basis.x-Vector3.RIGHT)*0.227
		elif s < 0 and art == 3:
			basis = Basis(Vector3.RIGHT,-0.145)
			mitte += (basis.y-Vector3.UP)*0.596
		var fluegel := Transform3D(basis,mitte)
		for seite: float in [-1.0,1.0]:
			_rahmenholz(fluegel,Vector3(seite*0.206,0,0),Vector3(0.042,1.195,0.049))
			_rahmenholz(fluegel,Vector3(0,seite*0.575,0),Vector3(0.38,0.045,0.049))
			_rahmenholz(fluegel,Vector3(0,seite*0.185,0),Vector3(0.38,0.025,0.039))
		_wohnscheibe(fluegel,Vector2(0.38,1.13))


func _rahmenholz(t: Transform3D, punkt: Vector3, masse: Vector3) -> void:
	_sammle(Transform3D(t.basis.scaled_local(masse),t*punkt),LACK)


func _wohnscheibe(t: Transform3D, masse: Vector2) -> void:
	var quad := QuadMesh.new()
	quad.size = masse
	var glas := _modell._modell(_haus,quad,_wohnglas)
	glas.transform = t
	glas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _topfpflanze(p: Vector3, faktor: float) -> void:
	_kasten(p+Vector3.UP*0.07*faktor,Vector3(0.15,0.14,0.15)*faktor,"#b48160")
	_kasten(p+Vector3.UP*0.135*faktor,Vector3(0.17,0.032,0.17)*faktor,"#d7b395")
	# Gefaltete, zugespitzte Blätter in einem Netz für alle Fenster.
	var ansatz := _haus.transform * (p+Vector3.UP*0.133*faktor)
	for i in 22:
		var winkel := i*2.4 + p.x
		var radial := _haus.basis * Vector3(cos(winkel),0,sin(winkel))
		var quer := radial.cross(Vector3.UP)*0.038*faktor
		var hoch := (0.12 + 0.10*cos(i*1.85))*faktor
		var spitze := ansatz+radial*(0.18*faktor-0.32*hoch)+Vector3.UP*hoch
		var ruecken := ansatz.lerp(spitze,0.57)+Vector3.UP*0.049*faktor
		var gruen := Color("#6c983e").lerp(Color("#244927"),0.45+0.45*sin(i*2.8))
		for s: float in [-1.0,1.0]:
			_laub.set_color(gruen.lightened(0.025) if s>0 else gruen)
			var rand := ruecken+quer*s-Vector3.UP*0.017
			for ecke: Vector3 in [ansatz,rand,ruecken,ruecken,rand,spitze]:
				_laub.add_vertex(ecke)
	if faktor < 1.0:
		return
	for i in 3:
		var kopf := ansatz+Vector3(0.077*cos(i*2.1),0.256+0.038*sin(i+p.x),0.055*sin(i*2.1))*faktor
		_stab(_haus.transform.affine_inverse()*ansatz,_haus.transform.affine_inverse()*kopf,0.008,"#568049")
		for j in 16:
			var achse := Basis(Vector3.UP,j*2.4)*Basis(Vector3.RIGHT,sin(j*0.75))
			var ort := kopf+achse.z*0.031
			_laub.set_color(Color("#da4157") if j%3 else Color("#fe8280"))
			_modell._viereck(_laub,ort-achse.x*0.022,ort+achse.y*0.024,ort+achse.x*0.022,ort-achse.y*0.024)


# Das Foto der Nr. 25 zeigt nur den Anschluss rechts. Putz, Faschen und
# Schneefang folgen dem Bild, die Fensterachsen der vorhandenen Traufwand.
func _nachbar_rechts(b: float, putz: String) -> void:
	_wand(b,3.82,putz)
	_leiste(0,0.39,b,0.48,0.40,"#968c7a")
	_leiste(0,0.635,b,0.047,0.44,"#cbbda1")
	_leiste(0,3.73,b,0.19,0.40,KALK)
	_leiste(0,3.835,b,0.068,0.48,"#655649")
	_rohr(-b*0.5+0.13,3.91)
	for i in 4:
		_leiste(0,4.12+i*0.048,b,0.022,0.065,"#a64831")
	for i in 13:
		var x := (i-6)*0.735
		_stab(Vector3(x,4.05,0.06),Vector3(x,4.29,0.06),0.03,"#944235")
	# Oberlichter, geraffte Gardinen und unterschiedlich bepflanzte Fensterbänke.
	for x: float in [-3.28,-1.29,2.07,3.37]:
		var breit := 1.25 if x < 0 else 1.04
		_kasten(Vector3(x,1.99,0.38),Vector3(breit+0.21,2.07,0.108),KALK)
		_kasten(Vector3(x,1.99,0.44),Vector3(breit-0.028,1.84,0.03),"#333737")
		for s: float in [-1.0,1.0]:
			for i in (6 if x < -2 else 3):
				var ort := Vector3(x+s*(breit*0.5-0.068-0.053*i),1.798,0.47+0.006*(i%2))
				_kasten(ort,Vector3(0.055,1.34,0.009),"#cfc8b3" if i%2 else "#e4ddcd")
			_kasten(Vector3(x+s*(breit*0.5-0.019),1.99,0.523),Vector3(0.068,1.86,0.131),LACK)
			_kasten(Vector3(x,1.99+s*0.912,0.523),Vector3(breit,0.048,0.13),LACK)
		_wohnscheibe(Transform3D(Basis.IDENTITY,Vector3(x,1.99,0.50)),Vector2(breit-0.05,1.8))
		_kasten(Vector3(x,1.79,0.525),Vector3(0.053,1.41,0.079),LACK)
		_kasten(Vector3(x,2.49,0.528),Vector3(breit,0.069,0.08),LACK)
		_leiste(x,1.01,breit+0.23,0.072,0.562,"#b4a897")
		if x > 0:
			for i in 3:
				_topfpflanze(Vector3(x+(i-1)*0.284,1.046,0.643),1.15+0.14*sin(6*x+i))
			_kasten(Vector3(x,1.112,0.651),Vector3(0.95,0.148,0.23),"#90563f")
			_kasten(Vector3(x,1.175,0.651),Vector3(0.99,0.045,0.25),"#bb7553")
	var tuer := 0.46
	_kasten(Vector3(tuer,1.715,0.38),Vector3(1.49,2.64,0.20),KALK)
	_kasten(Vector3(tuer,1.68,0.49),Vector3(1.24,2.48,0.065),"#35483f")
	_kasten(Vector3(tuer,1.475,0.53),Vector3(1.051,2.08,0.038),"#607565")
	for s: float in [-1.0,1.0]:
		_kasten(Vector3(tuer+s*0.227,0.88,0.559),Vector3(0.393,0.63,0.04),"#475e53")
		_kasten(Vector3(tuer+s*0.227,1.86,0.559),Vector3(0.393,1.08,0.04),"#303833")
		_wohnscheibe(Transform3D(Basis.IDENTITY,Vector3(tuer+s*0.227,1.86,0.582)),Vector2(0.391,1.078))
	_wohnscheibe(Transform3D(Basis.IDENTITY,Vector3(tuer,2.721,0.524)),Vector2(1.06,0.262))
	_leiste(tuer-0.392,1.436,0.174,0.032,0.59,"#be9a63")
	_kasten(Vector3(tuer+0.885,2.33,0.42),Vector3(0.186,0.155,0.045),"#25324a")
	_schrift("27",Vector3(tuer+0.885,2.33,0.447),0.0025,LACK)
	for i in 4:
		_kasten(Vector3(tuer,0.40-i*0.027,0.58+0.334*i),Vector3(1.51,0.115,0.332),"#ada79a")
	_leiste(tuer,3.064,1.61,0.075,0.485,KALK)


func _wohnhaus(b: float, nummer: int) -> void:
	# Ortsaufnahme Katharinenstr. 21–23 Landsberg: beide Türen links.
	var tuer := -b * 0.20 if nummer == 21 else -b * 0.28
	var fenster_x := b * 0.265 if nummer == 21 else b * 0.17
	if nummer == 21:
		_kasten(Vector3(-b*0.418,2.24,0.409),Vector3(0.083,0.11,0.12),KALK)
		var rohr := -b * 0.485
		_stab(Vector3(rohr,0.44,0.43),Vector3(rohr,2.17,0.43),0.078,"#766a59")
		_stab(Vector3(rohr,2.17,0.43),Vector3(rohr,2.34,0.54),0.078,"#766a59")
		_stab(Vector3(rohr,2.34,0.54),Vector3(rohr,4.54,0.54),0.078,"#766a59")
		for h: float in [0.9,1.92,3.81]:
			_kasten(Vector3(rohr,h,0.54 if h>2 else 0.43),Vector3(0.118,0.045,0.116),"#8e7d67")
		_stab(Vector3(rohr,0.44,0.43),Vector3(rohr+0.14,0.29,0.55),0.078,"#766a59")
		_stab(Vector3(rohr+0.14,0.30,0.55),Vector3(rohr+0.14,-0.08,0.55),0.09,"#766a59")
	_haustuer(tuer, nummer)
	_vorgarten(b, tuer, nummer)
	if nummer == 21:
		_kasten(Vector3(fenster_x, 1.31, 0.40), Vector3(1.54, 1.34, 0.11), "#403631")
		for i in 3:
			var x := fenster_x + (i - 1) * 0.49
			for j in 11:
				var ton := HOLZ if (j + i * 3) % 4 != 0 else "#674635"
				_kasten(Vector3(x, 0.73 + j * 0.117, 0.49), Vector3(0.478, 0.110, 0.068), ton)
			for y: float in [0.87,1.76]:
				_kasten(Vector3(x, y, 0.53), Vector3(0.38, 0.035, 0.018), "#544d40")
				_kasten(Vector3(x-0.19, y, 0.546), Vector3(0.04, 0.07, 0.025), ALU)
		_leiste(fenster_x,0.63,1.60,0.055,0.50,ALU)
	else:
		_fenster(fenster_x, 1.27, 1.02, 1.18, "#eae7d9", 2)
		for s: float in [-1.0, 1.0]:
			for i in 10:
				_kasten(Vector3(fenster_x+s*0.75, 0.73+i*0.12, 0.54), Vector3(0.46,0.113,0.058), "#768964")
			for y: float in [0.85,1.66]:
				_kasten(Vector3(fenster_x+s*0.57,y,0.581), Vector3(0.16,0.03,0.018), "#485e49")
	# Schneefang vor der untersten Ziegelreihe und Konsolen an der Traufe.
	_stab(Vector3(-b*0.5,4.87,-0.03),Vector3(b*0.5,4.87,-0.03),0.077,"#61554c")
	for i in 4:
		var x := b * (i - 1.5) * 0.24
		_stab(Vector3(x,4.87,-0.03),Vector3(x,4.68,0.18),0.044,ALU)


func _haustuer(x: float, nr: int) -> void:
	var bogen := 0.14 if nr == 21 else 0.0
	var holz := "#a76134" if nr == 21 else "#644937"
	_polygon(_bogenform(x,1.04,2.21,bogen,0.04),0.501,_ton("#594335"))
	_polygon(_bogenform(x,0.90,2.14,bogen,0.07),0.515,_ton(holz))
	var breite := 0.22 if nr == 21 else 0.57
	var h := 0.58 if nr == 21 else 0.92
	_kasten(Vector3(x,1.55,0.533),Vector3(breite+0.066,h+0.065,0.037),HOLZ)
	_kasten(Vector3(x,1.55,0.562),Vector3(breite,h,0.021),"#415355")
	_glastafel(Vector3(x,1.55,0.576),Vector2(breite,h))
	_kasten(Vector3(x-0.36,1.04,0.535),Vector3(0.058,0.21,0.03),ALU)
	_kasten(Vector3(x-0.305,1.09,0.592),Vector3(0.168,0.035,0.069),ALU)
	for y: float in [0.23,0.89]:
		_leiste(x,y,0.69,0.028,0.477,HOLZ)
	for s: float in [-1.0, 1.0]:
		_kasten(Vector3(x+s*0.34,0.56,0.53),Vector3(0.027,0.67,0.022),HOLZ)
		_kasten(Vector3(x+s*(breite*0.5+0.034),1.55,0.555),Vector3(0.034,h+0.093,0.03),HOLZ)
	var schild := Vector3(x + (-0.80 if nr==21 else 0.68),2.065,0.47)
	_kasten(schild,Vector3(0.178,0.142,0.027),"#e3dfd7")
	_kasten(schild+Vector3.BACK*0.018,Vector3(0.163,0.129,0.014),"#25324a")
	_schrift(str(nr),schild+Vector3.BACK*0.029,0.00225,"#fff8e9")
	if nr == 21:
		_kasten(Vector3(x-0.75,1.14,0.50),Vector3(0.29,0.39,0.10),"#d7d8d2")
		_kasten(Vector3(x-0.75,1.27,0.56),Vector3(0.21,0.027,0.02),"#4b4d4a")
		_kasten(Vector3(x-0.75,0.95,0.57),Vector3(0.38,0.097,0.12),ALU)


func _vorgarten(b: float, tuer: float, nr: int) -> void:
	var boden := -0.035 if nr == 21 else 0.036
	for i in 4:
		for j in 3:
			var p := Vector3(tuer+(j-1)*0.46,boden+0.012*i,0.65+i*0.355)
			_kasten(p,Vector3(0.455,0.115,0.35),"#ada79a" if (i+j)%3 else "#b6b0a6")
	_kasten(Vector3(tuer,0.058,0.54),Vector3(1.10,0.14,0.29),"#87857b")
	var l := -0.06 if nr == 21 else -0.36
	var r := b*0.5 - 0.015
	var pos := Vector3((l+r)*0.5,boden,1.56)
	# Kies unter den Läden, mit einer schmalen Einfassung an der Hauswand.
	_kasten(Vector3(pos.x,boden+0.01,1.01),Vector3(r-l,0.105,1.09),"#89806b")
	_kasten(Vector3(pos.x,boden+0.07,0.56),Vector3(r-l,0.048,0.19),"#716c60")
	_kasten(pos+Vector3.UP*0.085,Vector3(r-l,0.31,0.20),"#716c60")
	for y: float in [0.38,0.84]:
		_kasten(pos+Vector3.UP*y,Vector3(r-l,0.07,0.065),"#544432")
	var zahl := roundi((r-l)/0.145)
	for i in zahl:
		var x := l + (i+0.5)*(r-l)/zahl
		var h := 0.75+0.012*sin(i*4.7)
		_kasten(Vector3(x,boden+0.24+h*0.5,1.627),Vector3((r-l)/zahl-0.016,h,0.047),
				"#674635" if i%4==0 else "#64513e")
		_kasten(Vector3(x,boden+0.84,1.654),Vector3(0.014,0.014,0.009),ALU)
	var zaun := StaticBody3D.new()
	zaun.name = "Gartenzaun"
	var kollision := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = Vector3(r-l,1.0,0.20)
	kollision.shape = form
	zaun.add_child(kollision)
	zaun.position = pos + Vector3.UP*0.5
	_haus.add_child(zaun)
	if nr == 23:
		preload("res://scripts/liguster.gd").pflanze(_haus,Vector3(1.22,0.06,1.10),
				Vector3(1.94,0.08,1.10),1.87,0.74,Color("#406739"))


func _fries(b: float) -> void:
	# Flache Dreiecksornamente unmittelbar unter der Traufe.
	var anzahl := floori((b - 0.2) / 0.36)
	for i in anzahl:
		var x := -b * 0.5 + 0.20 + i * 0.36
		_stab(Vector3(x, 4.403, 0.484), Vector3(x + 0.18, 4.226, 0.484), 0.016, KALK)
		_stab(Vector3(x + 0.18, 4.226, 0.484), Vector3(x + 0.36, 4.403, 0.484), 0.016, KALK)

func _dach(b: float) -> void:
	# Durchlaufende Dachfläche; die Dachziegel erzeugt der vorhandene Stadtshader.
	var netz := SurfaceTool.new()
	netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	_modell._viereck(netz, Vector3(-b * 0.5, 4.53, 0.38), Vector3(b * 0.5, 4.53, 0.38), Vector3(b * 0.5, 6.95, -3.55), Vector3(-b * 0.5, 6.95, -3.55))
	netz.generate_normals()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shader/stadt.gdshader")
	material.set_shader_parameter("stil", 4)
	material.set_shader_parameter("farbe", Vector3(0.54, 0.27, 0.18))
	_modell._modell(_haus, netz.commit(), material)
	_kasten(Vector3(0, 4.56, 0.43), Vector3(b, 0.10, 0.13), "#4c4741")

func _zwerchgiebel() -> void:
	var putz := _putz("#d77c50")
	_stab(Vector3(0,7.35,0.43),Vector3(0,7.89,0.43),0.035,"#554c43")
	var kugel := SphereMesh.new()
	kugel.radius = 0.093
	kugel.height = 0.186
	_modell._modell(_haus,kugel,_ton("#564d43")).position = Vector3(0,7.60,0.43)
	for s: float in [-1.0,1.0]:
		_stab(Vector3(s*1.60,4.91,-0.04),Vector3(s*3.48,4.91,-0.04),0.115,"#745740")
		for x: float in [2.02,3.03]:
			_stab(Vector3(s*x,4.94,-0.04),Vector3(s*x,4.68,0.18),0.057,"#a45133")
	_polygon(PackedVector2Array([Vector2(-1.45, 4.48), Vector2(1.45, 4.48), Vector2(1.45, 6.25), Vector2(0, 7.40), Vector2(-1.45, 6.25)]), 0.40, putz)
	for x: float in [-0.68, 0.68]:
		for i in 20:
			_kasten(Vector3(x,4.737+i*0.052,0.555),Vector3(0.79,0.049,0.032),"#d8d6cd")
		_fenster(x, 5.30, 0.88, 1.25, "#eee6d9", 3, "#ddd9d0")
		_kasten(Vector3(x, 5.85, 0.57), Vector3(0.89, 0.18, 0.06), "#46413c")
	for s: float in [-1.0, 1.0]:
		_stab(Vector3(s * 1.45, 6.25, 0.44), Vector3(0, 7.40, 0.44), 0.09, "#49443e")
		_kasten(Vector3(s * 1.45, 5.36, 0.43), Vector3(0.12, 1.80, 0.10), "#eee5d6")
	# Rundes Dachfenster: dezente polygonale Einfassung und dunkle Scheibe.
	var ring := PackedVector2Array()
	var glas := PackedVector2Array()
	for i in 20:
		var winkel := TAU * i / 20.0
		ring.append(Vector2(cos(winkel) * 0.30, 6.44 + sin(winkel) * 0.30))
		glas.append(Vector2(cos(winkel) * 0.20, 6.44 + sin(winkel) * 0.20))
	_polygon(ring, 0.46, _ton("#eee5d6"))
	_polygon(glas, 0.48, _ton("#4b5956"))


# Druckmotive nach der Ortsaufnahme Katharinenstr._25_Landsberg-1.jpg.
# Die kleinen Illustrationen sind eigene Entwürfe. Alle Drucke teilen ein Netz.
const AUFSTELLER := Rect2(2, 2, 320, 770)
const DOPPELPLAKAT := Rect2(335, 3, 686, 528)
const BERGPLAKAT := Rect2(334, 542, 326, 476)
const HOLZ := "#714530"
const BLAU := "#204593"
const ALU := "#a5a59c"
# Lokale Gehweghöhe am Aufsteller, gemessen gegen die Bodenform der Straße.
const GEHWEG := 0.217


var _vitrinenglas := ShaderMaterial.new()


func _material_front(farbe: String) -> Material:
	if farbe == "Wohnfenster":
		return _fenstermaterial()
	if farbe in [HOLZ, "#96643d", "#674635", "#64513e", "#768964"]:
		var holz := ShaderMaterial.new()
		holz.shader = preload("res://shader/ladenholz.gdshader")
		holz.set_shader_parameter("lasur", Color(farbe))
		return holz
	if farbe == ALU:
		return Brueckenmodell._material(ALU, 0.37, 0.54)
	return _ton(farbe)


func _laden(b: float) -> void:
	_vitrinenglas.shader = preload("res://shader/fassadenglas.gdshader")
	_vitrinenglas.set_shader_parameter("gegenblick", preload("res://texturen/gegenblick_katharinenstrasse.jpg"))
	_vitrinenglas.set_shader_parameter("spiegelung", 0.115)
	_vitrinenglas.set_shader_parameter("aufnahme", _haus.to_global(Vector3(-0.23, 1.45, 2.2)))
	for x: float in [-b * 0.29, 0.0, b * 0.29]:
		_fenster(x, 3.62, 0.84, 1.12, "#f3e5d5", 3, HOLZ)
		for s: float in [-1.0, 1.0]:
			var mitte := x + s * 0.63
			_kasten(Vector3(mitte, 3.62, 0.49), Vector3(0.36, 1.14, 0.07), "#96643d")
			for y: float in [3.17, 4.07]:
				_kasten(Vector3(mitte, y, 0.54), Vector3(0.34, 0.053, 0.034), HOLZ)

	var druck := SurfaceTool.new()
	druck.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Breite Putzfläche mit Hausnummer rechts, links nur ein schmaler Rand.
	const MITTE := -0.23
	const BREITE := 5.38
	const TUER := 1.35
	var feld := (BREITE - TUER) * 0.5
	_kasten(Vector3(MITTE, 1.28, 0.38), Vector3(BREITE, 2.08, 0.05), "#312c27")
	for s: float in [-1.0, 1.0]:
		_ladenfenster(druck, MITTE + s * (TUER + feld) * 0.5, feld, s > 0)
	_eingang(MITTE, TUER)
	_vorplatz(MITTE, BREITE)
	_markisendach(MITTE, BREITE)
	_werbetafel(druck)
	var licht := OmniLight3D.new()
	licht.position = Vector3(MITTE, 2.04, 1.23)
	licht.light_color = Color("#ffdfa9")
	licht.light_energy = 0.42
	licht.omni_range = 2.78
	licht.distance_fade_enabled = true
	licht.distance_fade_begin = 25.0
	licht.distance_fade_length = 12.0
	_haus.add_child(licht)

	var papier := StandardMaterial3D.new()
	papier.albedo_texture = preload("res://texturen/lechfinanz.png")
	papier.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	papier.roughness = 0.65
	druck.generate_normals()
	var motive := _modell._modell(_haus, druck.commit(), papier)
	motive.name = "Werbetafel, Plakate und Prospekte"
	motive.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var schrift := _schrift("Lech-Finanz", Vector3(0, 2.70, 0.384), 0.0072, "#fffaf1")
	var schriftart := SystemFont.new()
	schriftart.font_names = PackedStringArray(["Georgia", "Liberation Serif", "serif"])
	schriftart.font_weight = 700
	schriftart.font_italic = true
	schrift.font = schriftart
	_kasten(Vector3(2.97, 1.94, 0.40), Vector3(0.20, 0.15, 0.03), "#23344c")
	_schrift("25", Vector3(2.97, 1.94, 0.422), 0.0024, "#f9ede0")
	_kasten(Vector3(2.67, 1.04, 0.44), Vector3(0.24, 0.33, 0.12), ALU)
	_kasten(Vector3(2.67, 1.13, 0.51), Vector3(0.19, 0.025, 0.015), "#414847")
	_kasten(Vector3(3.06, 1.26, 0.38), Vector3(0.41, 0.29, 0.035), "#e4e2d8")
	_schrift("Lech-Finanz", Vector3(3.06, 1.30, 0.402), 0.00112, "#43342c")
	_kasten(Vector3(3.06, 1.22, 0.403), Vector3(0.26, 0.01, 0.005), ALU)


func _vorplatz(x: float, b: float) -> void:
	# Die schmale Pflasterergänzung schließt die Lücke bis zum Gehweg.
	_kasten(Vector3(x, GEHWEG - 0.052, 1.03), Vector3(b, 0.10, 1.12), "#635c54")
	for reihe in 3:
		for i in 14:
			var p := Vector3(x + (i - 6.5) * b / 14, GEHWEG, 0.66 + reihe * 0.37)
			_kasten(p, Vector3(b / 14 - 0.008, 0.023, 0.363), "#b9b1a1" if (i + reihe * 3) % 5 else "#afa798")


func _eingang(x: float, b: float) -> void:
	_kasten(Vector3(x, 1.14, 0.45), Vector3(b, 2.26, 0.08), HOLZ)
	for s: float in [-1.0, 1.0]:
		_kasten(Vector3(x + s * 0.30, 1.15, 0.5), Vector3(0.52, 1.98, 0.035), "#445251")
		_glastafel(Vector3(x + s * 0.30, 1.18, 0.52), Vector2(0.52, 1.91))
	_leiste(x, 1.76, b - 0.1, 0.08, 0.53, HOLZ)
	_kasten(Vector3(x - 0.11, 1.04, 0.58), Vector3(0.03, 0.22, 0.04), "#b69b71")
	_kasten(Vector3(x, GEHWEG + 0.016, 0.64), Vector3(b, 0.045, 0.44), ALU)
	_kasten(Vector3(x + 0.28, 1.48, 0.53), Vector3(0.24, 0.33, 0.018), ECRU)
	_schrift("Bürozeiten", Vector3(x + 0.28, 1.56, 0.544), 0.00078, HOLZ)
	for i in 4:
		_kasten(Vector3(x + 0.28, 1.49 - i * 0.032, 0.544), Vector3(0.146, 0.007, 0.004), ALU)


func _ladenfenster(druck: SurfaceTool, x: float, b: float, rechts: bool) -> void:
	var rand := b * 0.5
	for s: float in [-1.0, 1.0]:
		_kasten(Vector3(x + s * rand, 1.32, 0.61), Vector3(0.085, 1.88, 0.43), HOLZ)
	_kasten(Vector3(x, 0.23, 0.58), Vector3(b, 0.46, 0.40), "#777971")
	for y: float in [0.46, 2.23]:
		_kasten(Vector3(x, y, 0.61), Vector3(b + 0.08, 0.085, 0.46), HOLZ)
	var mitte := Vector3(x + (-0.08 if rechts else 0.21), 1.54, 0.45)
	var format := Vector2(1.47, 1.13) if rechts else Vector2(0.82, 1.16)
	_kasten(mitte, Vector3(format.x + 0.04, format.y + 0.04, 0.045), ALU)
	_druck(druck, DOPPELPLAKAT if rechts else BERGPLAKAT, format, mitte + Vector3.BACK * 0.026)
	if rechts:
		_prospekte(druck, Vector3(x - 0.15, 0.51, 0.72), [4, 0, 2], 0.29)
	else:
		_kasten(Vector3(x, 0.65, 0.54), Vector3(1.76, 0.30, 0.17), HOLZ)
		_prospekte(druck, Vector3(x - 0.03, 0.80, 0.55), [1, 2, 4, 3, 0, 5], 0.265)
		_prospekte(druck, Vector3(x + 0.08, 0.51, 0.735), [3, 0, 5, 1, 2], 0.28)
	_glastafel(Vector3(x, 1.345, 0.802), Vector2(b - 0.082, 1.69))
	# Gummidichtungen und schmale Metallprofile unter den Holzrahmen.
	for s: float in [-1.0, 1.0]:
		_kasten(Vector3(x + s * (rand - 0.05), 1.345, 0.808), Vector3(0.018, 1.69, 0.018), "#292822")
	_kasten(Vector3(x, 0.48, 0.855), Vector3(b, 0.022, 0.055), ALU)
	_schaufensterlicht(x, b)


func _glastafel(ort: Vector3, masse: Vector2) -> void:
	var scheibe := QuadMesh.new()
	scheibe.size = masse
	var glas := _modell._modell(_haus, scheibe, _vitrinenglas)
	glas.position = ort
	glas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _schaufensterlicht(x: float, b: float) -> void:
	# Indirektes Licht unter dem Sturz, auf die Drucksachen gerichtet.
	var band := _ton("#fff0cf")
	band.emission_enabled = true
	band.emission = Color("#ffe3a8")
	band.emission_energy_multiplier = 1.45
	_modell._quader(_haus, Vector3(x, 2.165, 0.675), Vector3(b - 0.18, 0.022, 0.065), band)
	var spot := SpotLight3D.new()
	spot.position = Vector3(x, 2.12, 0.925)
	spot.rotation.x = -1.26
	spot.light_color = Color("#ffdea7")
	spot.light_energy = 0.93
	spot.spot_angle = 68.0
	spot.spot_angle_attenuation = 1.25
	spot.spot_range = 2.45
	spot.spot_attenuation = 0.68
	spot.distance_fade_enabled = true
	spot.distance_fade_begin = 25.0
	spot.distance_fade_length = 12.0
	_haus.add_child(spot)


func _prospekte(druck: SurfaceTool, fuss: Vector3, folge: Array, abstand: float) -> void:
	for i in folge.size():
		var nr: int = folge[i]
		var bild := Rect2(675 + 116 * (nr % 3), 549 if nr < 3 else 784, 106, 159)
		var groesse := Vector2(0.215, 0.32) * (0.94 + (nr % 3) * 0.045)
		var neigung := Basis(Vector3.RIGHT, -0.20 - 0.035 * (i % 3))
		var ort := fuss + Vector3.RIGHT * (i - (folge.size() - 1) * 0.5) * abstand
		ort += neigung.y * groesse.y * 0.5
		_sammle(Transform3D(neigung.scaled_local(Vector3(groesse.x, groesse.y, 0.018)), ort), ECRU)
		_druck(druck, bild, groesse, ort + neigung.z * 0.012, neigung)


func _druck(netz: SurfaceTool, motiv: Rect2, masse: Vector2, ort: Vector3, basis := Basis.IDENTITY) -> void:
	for ecke: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
		netz.set_uv((motiv.position + ecke * motiv.size) / 1024.0)
		netz.add_vertex(ort + basis.x * (ecke.x - 0.5) * masse.x + basis.y * (0.5 - ecke.y) * masse.y)


func _werbetafel(druck: SurfaceTool) -> void:
	const MASSE := Vector3(0.56, 1.32, 0.32)
	var mitte := Vector3(-1.075, MASSE.y * 0.5 + GEHWEG + 0.009, 1.64)
	var drehung := Basis(Vector3.UP, 0.24)
	_sammle(Transform3D(drehung.scaled_local(MASSE), mitte), BLAU)
	for seite: float in [-1.0, 1.0]:
		var front := drehung.rotated(Vector3.UP, PI if seite < 0 else 0.0)
		_druck(druck, AUFSTELLER, Vector2(0.55, 1.30), mitte + front.z * 0.163, front)
		var flanke := drehung.rotated(Vector3.UP, seite * PI * 0.5)
		_druck(druck, AUFSTELLER, Vector2(0.31, 1.30), mitte + flanke.z * 0.283, flanke)
		var kante := mitte + Vector3.UP * seite * MASSE.y * 0.5
		_sammle(Transform3D(drehung.scaled_local(Vector3(0.57, 0.018, 0.33)), kante), ALU)
	var koerper := StaticBody3D.new()
	koerper.name = "Werbeaufsteller"
	var form := BoxShape3D.new()
	form.size = MASSE
	var kollision := CollisionShape3D.new()
	kollision.shape = form
	koerper.add_child(kollision)
	koerper.transform = Transform3D(drehung, mitte)
	_haus.add_child(koerper)


func _markisendach(x: float, b: float) -> void:
	var links := Vector3(x - 0.5 * b, 2.44, 0.45)
	var rechts := Vector3(x + 0.5 * b, 2.44, 0.45)
	var auszug := Vector3(0, -0.39, 1.06)
	_viereck(links, rechts, rechts + auszug, links + auszug, "#f2ce78")
	_kasten(Vector3(x, 2.45, 0.44), Vector3(b + 0.18, 0.107, 0.15), "#773d36")
	_kasten(Vector3(x, 2.05, 1.51), Vector3(b, 0.043, 0.055), "#773d36")
	for seite: float in [-1.0, 1.0]:
		var arm := Vector3(x + seite * b * 0.49, 1.87, 0.42)
		_stab(arm, arm + Vector3(0, 0.18, 1.09), 0.035, ALU)
