extends RefCounted
## Raumursprung in der Mitte des Bodens, Blick zur Tafel auf −Z.
## Die Möbel eines Raums teilen sich pro Grundform ein gemeinsames Netz.
const BUCHE := "c38a55"
const EICHE := "eac28b"
const STAHL := "52616a"
const PAPIER := "fff8e4"
const FARBEN := ["ce5043","e68739","efbd3f","6e9a59","297e87","4469a1","885795"]
var _raum: Node3D
var _fest: StaticBody3D
var _teile: Array = [[],[],[]]
var _farben: Array = [[],[],[]]
var _lage := Transform3D.IDENTITY

func baue(raum: Node3D, art: int) -> void:
	_raum = raum
	_fest = StaticBody3D.new()
	_fest.name = "Schulmöbel"
	_raum.add_child(_fest)
	_tafel(art)
	_pult()
	if art % 2 == 0:
		_reihen(art)
	else:
		_gruppen(art)
	_buecherwand(art)
	_fenstergruen()
	var rohr := CylinderMesh.new()
	rohr.radial_segments = 12
	rohr.rings = 0
	rohr.height = 1.0
	rohr.top_radius = 0.5
	rohr.bottom_radius = 0.5
	var kugel := SphereMesh.new()
	kugel.radial_segments = 16
	kugel.rings = 8
	kugel.radius = 0.5
	kugel.height = 1.0
	_buendeln(0,BoxMesh.new(),"Platten",0.70)
	_buendeln(1,rohr,"Gestelle",0.43)
	_buendeln(2,kugel,"Blätter",0.64)

func _buendeln(art: int, netz: Mesh, titel: String, rauheit: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = netz
	mm.instance_count = _teile[art].size()
	for i in mm.instance_count:
		mm.set_instance_transform(i,_teile[art][i])
		mm.set_instance_color(i,_farben[art][i])
	_teile[art].clear()
	_farben[art].clear()
	var belag := StandardMaterial3D.new()
	belag.vertex_color_use_as_albedo = true
	belag.roughness = rauheit
	var gruppe := MultiMeshInstance3D.new()
	gruppe.name = titel
	gruppe.multimesh = mm
	gruppe.material_override = belag
	_raum.add_child(gruppe)

func _teil(p: Vector3, d: Vector3, ton: String, art := 0, winkel := Basis.IDENTITY) -> void:
	_teile[art].append(_lage * Transform3D(winkel * Basis.from_scale(d),p))
	_farben[art].append(Color(ton).srgb_to_linear())

func _box(x: float, y: float, z: float, b: float, h: float, t: float, ton: String) -> void:
	_teil(Vector3(x,y,z),Vector3(b,h,t),ton)

func _festes(p: Vector3, d: Vector3) -> void:
	var form := CollisionShape3D.new()
	var kasten := BoxShape3D.new()
	kasten.size = d
	form.shape = kasten
	form.position = p
	_fest.add_child(form)

func _aufschrift(wort: String, x: float, y: float, ton: String, pixel: float) -> void:
	var label := Label3D.new()
	label.position = Vector3(x,y,-4.04)
	label.text = wort
	label.modulate = Color(ton)
	label.pixel_size = pixel
	label.font_size = 64
	label.outline_size = 0
	_raum.add_child(label)

func _tisch(x: float, z: float, breite: float, tiefe: float, gestell: String) -> void:
	_box(x,0.719,z,breite,0.042,tiefe,BUCHE)
	_box(x,0.736,z,breite+0.002,0.008,tiefe+0.002,EICHE)
	for s in [-1,1]:
		var rand: float = x+s*(breite*0.5-0.09)
		_box(rand,0.661,z,0.053,0.074,tiefe-0.1,gestell)
		for v in [-1,1]:
			var fuss: float = z+v*(tiefe*0.5-0.08)
			_teil(Vector3(rand,0.341,fuss),Vector3(0.048,0.65,0.048),gestell,1)
			_teil(Vector3(rand,0.018,fuss),Vector3(0.054,0.036,0.054),"313840",1)

func _stuhl(x: float, z: float, drehung: float, ton: String) -> void:
	_lage = Transform3D(Basis(Vector3.UP,drehung),Vector3(x,0,z))
	_box(0,0.426,0,0.394,0.028,0.366,ton)
	for s in [-1,1]:
		_teil(Vector3(0.151*s,0.212,-0.133),Vector3(0.024,0.424,0.024),STAHL,1,Basis(Vector3.RIGHT,0.09))
		_teil(Vector3(0.151*s,0.356,0.16),Vector3(0.024,0.712,0.024),STAHL,1,Basis(Vector3.RIGHT,0.116))
		_teil(Vector3(0.151*s,0.401,0),Vector3(0.023,0.33,0.023),STAHL,1,Basis(Vector3.RIGHT,PI/2))
	_teil(Vector3(0,0.69,0.175),Vector3(0.39,0.157,0.022),ton,0,Basis(Vector3.RIGHT,0.116))
	_lage = Transform3D.IDENTITY

func _heft(x: float, z: float, winkel: float, farbe: String) -> void:
	_lage = Transform3D(Basis(Vector3.UP,winkel),Vector3(x,0.74,z))
	_box(0,0.006,0,0.224,0.012,0.292,farbe)
	_box(0.008,0.013,0,0.199,0.004,0.278,PAPIER)
	_box(-0.027,0.016,-0.094,0.111,0.002,0.009,"4c6775")
	for i in 5:
		_box(-0.01,0.016,-0.052+i*0.028,0.145,0.002,0.003,"90a0a9")
	_teil(Vector3(0.123,0.005,0.011),Vector3(0.011,0.17,0.011),farbe,1,Basis(Vector3.UP,0.06)*Basis(Vector3.RIGHT,PI/2))
	_lage = Transform3D.IDENTITY

func _pult() -> void:
	_tisch(-2.87,-2.81,1.66,0.75,STAHL)
	_stuhl(-2.84,-3.39,PI-0.18,"337069")
	_box(-2.87,0.444,-2.49,1.42,0.5,0.04,BUCHE)
	_festes(Vector3(-2.87,0.37,-3.10),Vector3(1.66,0.74,1.32))
	for i in 4:
		_box(-3.40,0.76+0.04*i,-2.80,0.303,0.04,0.246,FARBEN[i+1])
		_box(-3.39,0.76+0.04*i,-2.676,0.266,0.027,0.005,PAPIER)
	_heft(-2.73,-2.81,PI-0.3,"e68d37")
	_stifte(-2.24,-2.62)

func _stifte(x: float, z: float) -> void:
	_teil(Vector3(x,0.8,z),Vector3(0.098,0.12,0.098),"287a81",1)
	for i in 7:
		var winkel := TAU*i/7
		_teil(Vector3(x+cos(winkel)*0.035,0.86,z+sin(winkel)*0.035),Vector3(0.013,0.147+0.01*(i%3),0.013),FARBEN[i],1,Basis(Vector3.UP,-winkel)*Basis(Vector3.BACK,-0.14))

func _reihen(art: int) -> void:
	# Drei Reihen, dazwischen der freie Gang und zwei Zugänge zur Fensterseite.
	var farben := ["35777b","367074","ae6740"] if art == 0 else ["405883","4e7190","c68e37"]
	for s in [-1,1]:
		var mitte: float = 2.12*s
		for i in 3:
			var z := (i-1)*1.21
			_tisch(mitte,z,2.13,0.572,STAHL)
			_festes(Vector3(mitte,0.37,z+0.17),Vector3(2.13,0.74,0.93))
			for j in 3:
				var x := mitte+0.683*(j-1)
				var nr: int = j+i*3+art+s+1
				_stuhl(x+0.025*sin(nr),z+0.51+0.04*cos(nr*2),0.11*cos(nr),farben[(nr+i)%3])
				if nr%3 == 0 and not (s == 1 and j == 1 and i == 1):
					_heft(x,z,0.12*sin(2*nr),FARBEN[nr%7])
				elif j != 1 and nr%2 == 1:
					_box(x,0.755,z,0.206,0.03,0.281,FARBEN[(nr+1)%7])
					_box(x,0.772,z-0.053,0.127,0.004,0.041,PAPIER)
	_stifte(-2.39,-1.37)

func _gruppen(art: int) -> void:
	var farben := ["c96730","e7ac44","648c89"] if art == 1 else ["798244","48735d","8e593e"]
	for s in [-1,1]:
		var x: float = 2.12*s
		_tisch(x,0.0,1.27,3.3,"6d625a")
		_festes(Vector3(x,0.37,0),Vector3(2.12,0.74,3.3))
		for j in 3:
			var z := (j-1)*1.09
			for r in [-1,1]:
				var nr: int = j+s+art+r+1
				_stuhl(x+r*0.882,z+0.036*cos(nr*3),r*PI/2+0.07*cos(nr),farben[nr%3])
				if art == 1:
					var mx: float = x+r*0.346
					_box(mx,0.743,z,0.307,0.006,0.419,PAPIER)
					# Gouache auf Zeichenpapier mit einem Komplementärpaar.
					_scheibe(mx,0.748,z-0.054,0.12,FARBEN[nr%7])
					_teil(Vector3(mx-0.023,0.751,z+0.057),Vector3(0.157,0.004,0.112),FARBEN[(nr+3)%7],0,Basis(Vector3.UP,0.18*nr))
				else:
					_heft(x+r*0.347,z,r*PI/2+0.16*sin(nr),FARBEN[(nr+s+1)%7])
		for z in [-0.56,0.56]:
			_stifte(x,z)
			for i in 4:
				if art == 1:
					_scheibe(x+0.126,0.748,z-0.14+i*0.09,0.066,FARBEN[i+1])
				else:
					_box(x-0.16,0.754+0.028*i,z,0.203,0.026,0.273,FARBEN[i+3])

func _scheibe(x: float, y: float, z: float, durchmesser: float, ton: String) -> void:
	_teil(Vector3(x,y,z),Vector3(durchmesser,0.006,durchmesser),ton,1)

func _tafel(art: int) -> void:
	var weiss := art == 1 or art == 3
	var grund := ["21463f","f7f4e3","294954","f2f0df"]
	var kreide := "234653" if weiss else "f5f2d8"
	_box(0,1.595,-4.15,4.62,1.482,0.092,STAHL)
	for i in [-1,0,1]:
		_box(i*1.72,1.595,-4.092,2.253 if i == 0 else 1.116,1.419,0.026,grund[art])
	_box(0,0.877,-4.019,4.64,0.027,0.167,"a3afad")
	for i in 5:
		_box(-0.88+i*0.165,0.904,-3.997,0.098,0.024,0.023,FARBEN[i+1])
	_box(0.843,0.921,-4.0,0.212,0.061,0.085,"bb9867")
	_aufschrift(["Unser Lech","Farben mischen","Flächen","Landsberg"][art],0,2.042,kreide,0.00381)
	_linie(-0.83,1.892,0.83,1.892,0.012,kreide)
	match art:
		0:
			_aufschrift("Alpen", -1.72,1.96,kreide,0.0028)
			_aufschrift("Donau",1.72,1.96,kreide,0.0028)
			var berge := PackedVector2Array([Vector2(-2.17,1.37),Vector2(-1.91,1.72),Vector2(-1.72,1.53),Vector2(-1.54,1.78),Vector2(-1.06,1.27)])
			for i in berge.size()-1:
				_linie(berge[i].x,berge[i].y,berge[i+1].x,berge[i+1].y,0.019,kreide)
			for i in 32:
				var x := -1.53+i*0.105
				_linie(x,1.39+0.15*sin(6*x),x+0.105,1.39+0.15*sin(6*(x+0.105)),0.052,"76d1dd")
			_linie(1.63,1.14,2.10,1.66,0.079,"76d1dd")
			_aufschrift("Landsberg",-0.36,1.68,"e4ca79",0.00211)
		1:
			for i in 12:
				var winkel := TAU*i/12
				var ton := Color.from_hsv(i/12.0,0.78,0.89).to_html(false)
				_punkt(sin(winkel)*0.382,1.408+cos(winkel)*0.352,0.175,ton)
			for i in 3:
				var y := 1.931-i*0.345
				var muster := [[0,2,1],[2,5,3],[5,0,6]]
				for j in 3:
					_punkt(-2.095+j*0.358,y,0.215,FARBEN[muster[i][j]])
			_aufschrift("warm",1.69,1.77,"b45830",0.003)
			_aufschrift("kalt",1.69,1.34,"385f99",0.003)
		2:
			for i in 11:
				_linie(-0.90+i*0.18,1.08,-0.90+i*0.18,1.8,0.006,"668387")
			for i in 5:
				_linie(-0.90,1.08+i*0.18,0.90,1.08+i*0.18,0.006,"668387")
			_linie(-0.72,1.08,-0.72,1.62,0.022,"f2bc71")
			_linie(-0.72,1.62,0.72,1.62,0.022,"f2bc71")
			_linie(0.72,1.62,0.72,1.08,0.022,"f2bc71")
			_linie(0.72,1.08,-0.72,1.08,0.022,"f2bc71")
			_aufschrift("8 · 3",-1.71,1.74,kreide,0.0043)
			_aufschrift("24 cm²",1.71,1.74,kreide,0.00364)
		3:
			_aufschrift("Bayertor",-1.73,1.85,kreide,0.0029)
			_aufschrift("Lechwehr",1.72,1.32,kreide,0.0027)
			_punkt(0.71,1.64,0.325,"efba48")
			for i in 9:
				var x := -1.03+0.256*i
				var h := 0.596 if i == 3 else 0.212+0.068*(i%3)
				_box(x,1.116+h*0.5,-4.067,0.246,h,0.008,"6e8b88")
				_linie(x-0.125,1.116+h,x,1.242+h,0.05,"aa5640")
				_linie(x,1.242+h,x+0.125,1.116+h,0.05,"aa5640")
			_linie(-1.11,1.071,1.11,1.071,0.071,"358caa")
	_wandkarten(art)

func _linie(x: float, y: float, ziel_x: float, ziel_y: float, d: float, ton: String) -> void:
	var v := Vector2(ziel_x-x,ziel_y-y)
	_teil(Vector3(x+v.x*0.5,y+v.y*0.5,-4.053),Vector3(v.length()+0.004,d,0.006),ton,0,Basis(Vector3.BACK,v.angle()))

func _punkt(x: float, y: float, d: float, ton: String) -> void:
	_teil(Vector3(x,y,-4.068),Vector3(d,0.012,d),ton,1,Basis(Vector3.RIGHT,PI/2))

func _wandkarten(art: int) -> void:
	# Handgezeichnete Blätter an der Korkleiste rechts der Tafel.
	_box(3.355,1.699,-4.149,1.526,1.299,0.071,BUCHE)
	_box(3.355,1.699,-4.103,1.444,1.216,0.026,"b78965")
	for i in 6:
		var x := 2.899+0.45*(i%3)
		var y := 1.429 if i < 3 else 1.974
		var m := (art+i)%7
		_lage = Transform3D(Basis(Vector3.BACK,0.058*cos(i+art)),Vector3(x,y,-4.075))
		_box(0,0,0,0.353,0.469,0.006,PAPIER)
		_box(0,0.203,0.009,0.025,0.025,0.016,FARBEN[(m+1)%7])
		if i%2 == 0:
			_teil(Vector3(0.071,0.101,0.007),Vector3(0.088,0.005,0.088),"efba48",1,Basis(Vector3.RIGHT,PI/2))
			_teil(Vector3(-0.027,0,0.009),Vector3(0.162,0.009,0.185),FARBEN[m],2)
			_box(-0.027,-0.109,0.012,0.019,0.137,0.006,"865539")
			_box(0,-0.161,0.018,0.293,0.034,0.004,"7e9e45")
		else:
			for j in 4:
				_teil(Vector3(0.048*cos(j),-0.133+0.078*j,0.009+0.003*j),Vector3(0.16,0.062,0.003),FARBEN[(m+j)%7],0,Basis(Vector3.BACK,sin(j+i)))
		_lage = Transform3D.IDENTITY
	# Großes Holzdreieck und Maßstab am Haken.
	_linie(-3.92,1.423,-3.92,2.14,0.079,BUCHE)
	_linie(-3.92,1.423,-3.27,1.423,0.079,BUCHE)
	_linie(-3.92,2.14,-3.27,1.423,0.079,BUCHE)
	_linie(-2.836,1.043,-2.974,2.145,0.08,BUCHE)

func _buecherwand(art: int) -> void:
	# Fachwand, Materialkisten und unterschiedliche Buchrücken am hinteren Raumende.
	for s in [-1,1]:
		var mitte: float = s*1.958
		# Die vordere Klassenreihe hat eine zweite Fensterfront zur Hofseite.
		var reihen:=2 if art<2 else 4
		var hoch:=0.106+reihen*0.399
		_box(mitte,hoch*0.5,4.114,3.713,hoch,0.041,"805837")
		_festes(Vector3(mitte,hoch*0.5,3.926),Vector3(3.713,hoch,0.41))
		for k in 6:
			_box(mitte-1.833+k*0.733,hoch*0.5,3.931,0.04,hoch,0.397,BUCHE)
		for j in reihen+1:
			_box(mitte,0.097+0.399*j,3.917,3.727,0.037,0.416,EICHE)
		for fach in reihen*5:
			var x := mitte-1.466+(fach%5)*0.733
			var y := 0.116+floorf(fach/5.0)*0.399
			var nr: int = fach+art+s+1
			if nr%4 == 2:
				continue
			if nr%4 == 0 or fach < 5:
				_box(x,y+0.141,3.928,0.631,0.282,0.339,FARBEN[(nr+1)%7])
				_box(x,y+0.195,3.752,0.131,0.043,0.01,"414046")
			else:
				for i in range(4+nr%6):
					var h := 0.215+0.104*absf(sin(i+nr))
					var b := 0.036+0.016*absf(cos(i*3+nr))
					_box(x-0.29+i*0.056,y+h*0.5,3.895,b,h,0.236,FARBEN[(nr+i*4)%7])
					_box(x-0.29+i*0.056,y+0.052,3.774,b-0.006,0.03,0.007,PAPIER)

func _fenstergruen() -> void:
	# Zwei Pflanzen und ein niedriges Sideboard unter dem Fenster.
	_box(4.086,0.387,-2.439,0.488,0.734,2.511,BUCHE)
	_box(4.086,0.774,-2.439,0.502,0.04,2.547,EICHE)
	_festes(Vector3(4.086,0.397,-2.439),Vector3(0.49,0.794,2.51))
	for i in 4:
		_box(3.825,0.39,-3.373+i*0.621,0.037,0.699,0.598,"dfdbbe")
		_box(3.798,0.619,-3.373+i*0.621,0.034,0.035,0.122,STAHL)
	for i in 2:
		var z := -3.321+i*1.70
		_teil(Vector3(4.083,0.909,z),Vector3(0.231,0.23,0.231),"ac5f44",1)
		_teil(Vector3(4.083,1.015,z),Vector3(0.255,0.038,0.255),"c5764c",1)
		for j in 13:
			var richtung := Basis(Vector3.UP,j*2.39)*Basis(Vector3.RIGHT,0.2+0.087*j)
			var laenge := 0.279+0.101*cos(2*i+3*j)
			var ort := Vector3(4.083,1.025,z)+richtung.y*laenge*0.4
			_teil(ort,Vector3(0.095,laenge,0.047),"649045" if j%2 else "3a7044",2,richtung)
