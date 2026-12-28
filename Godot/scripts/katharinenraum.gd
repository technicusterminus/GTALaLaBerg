extends Node3D
## Frei entworfener Lernraum im Altbau der Katharinenschule. Die Gruppen
## schauen zur Kreidetafel in Richtung −Z. Das Portal liefert die Raumhülle.
const TRAEGER_Z := [-5.711,-8.247,-10.783]
const TRAEGER_UNTEN := 3.2425
const AHORN := Color("deb584")
const EICHE := Color("a26b43")
const NUSS := Color("634435")
const EMAILLE := Color("35575a")
const SCHIEFER := Color("224842")
const SALBEI := Color("91aaa0")
const KREIDE := Color("fff7de")
const MESSING := Color("bc8a45")
const MORGEN := Color("f6c264")
const FLUSS := Color("8bdddf")
const FARBEN := [Color("c25e42"),Color("31617b"),Color("568677"),Color("d89b37"),
		Color("864866"),Color("96a448"),Color("3796a2")]
var _fest: StaticBody3D
var _formen: Array[Mesh] = []
var _teile := [[],[],[],[]]
var _toene := [[],[],[],[]]

enum Form { KANTIG, RUND, KUGEL, LAMPE }


func baue() -> void:
	if _fest != null:
		return
	name = "Lernraum"
	_fest = StaticBody3D.new()
	_fest.name = "Kollision"
	add_child(_fest)
	var ball := SphereMesh.new()
	ball.radial_segments = 20
	ball.rings = 10
	_formen = [BoxMesh.new(),_holzplatte(),ball,ball]
	_arbeitsplaetze()
	_buendeln("Arbeitsplaetze",Form.KANTIG)
	_tafel()
	_lehrerpult()
	_wandschmuck()
	_sammlung()
	_buendeln("Raumausstattung",Form.KANTIG)
	_buendeln("Tischlerarbeiten",Form.RUND)
	_buendeln("Lehrmittel",Form.KUGEL)
	_buendeln("Wandleuchten",Form.LAMPE)


func _buendeln(titel: String, art: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _formen[art]
	mm.instance_count = _teile[art].size()
	for i in mm.instance_count:
		mm.set_instance_transform(i,_teile[art][i])
		mm.set_instance_color(i,_toene[art][i])
	_teile[art].clear()
	_toene[art].clear()
	var stoff := StandardMaterial3D.new()
	stoff.vertex_color_use_as_albedo = true
	stoff.roughness = 0.58 if art==Form.RUND else 0.71
	var gruppe := MultiMeshInstance3D.new()
	gruppe.name = titel
	gruppe.multimesh = mm
	gruppe.material_override = stoff
	# Unter dem geschlossenen Dach werfen die Einrichtungsgegenstände
	# keine Schatten ins Freie. Das Holz empfängt weiter die Raumbeleuchtung.
	gruppe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gruppe.visibility_range_end = 42.0
	gruppe.visibility_range_end_margin = 4.0
	if art==Form.LAMPE:
		stoff.emission_enabled = true
		stoff.emission = Color("ffe6bf")
		stoff.emission_energy_multiplier = 1.65
	add_child(gruppe)


## Einmal gefertigtes Profil, dann für alle Schreibtische, Stuhlschalen
## und Schranktüren instanziert. Die obere und untere Kante ist gefast.
func _holzplatte() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var rand := PackedVector3Array()
	for ecke in 4:
		var winkel := ecke*PI*0.5
		var m := Vector3(0.459*signf(cos(winkel+PI/4)),0,0.445*signf(sin(winkel+PI/4)))
		for i in 4:
			var a := winkel+i*PI/6
			rand.append(m+Vector3(cos(a)*0.041,0,sin(a)*0.055))
	var lagen := [Vector2(0.985,-0.5),Vector2(1,-0.34),Vector2(1,0.34),Vector2(0.985,0.5)]
	for i in rand.size():
		var a := rand[i-1]
		var b := rand[i]
		var h := Vector3.UP*0.5
		for e in [h,a*0.985+h,b*0.985+h,-h,b*0.985-h,a*0.985-h]:
			st.add_vertex(e)
		for j in 3:
			var unten: Vector2 = lagen[j]
			var oben: Vector2 = lagen[j+1]
			var u := a*unten.x+Vector3.UP*unten.y
			var v := b*unten.x+Vector3.UP*unten.y
			var w := b*oben.x+Vector3.UP*oben.y
			var t := a*oben.x+Vector3.UP*oben.y
			for e in [u,v,w,u,w,t]:
				st.add_vertex(e)
	st.generate_normals()
	st.index()
	return st.commit()


func _teil(p: Vector3, mass: Vector3, ton: Color, dreh := Basis.IDENTITY, art := Form.KANTIG) -> void:
	_teile[art].append(Transform3D(dreh*Basis.from_scale(mass),p))
	_toene[art].append(ton.srgb_to_linear())


func _stab(a: Vector3, b: Vector3, dicke: float, ton: Color) -> void:
	var v := b-a
	_teil((a+b)*0.5,Vector3(dicke,v.length(),dicke),ton,Basis(Quaternion(Vector3.UP,v.normalized())))


func _festes_teil(titel: String, p: Vector3, mass: Vector3, dreh := Basis.IDENTITY) -> void:
	var form := BoxShape3D.new()
	form.size = mass
	var f := CollisionShape3D.new()
	f.name = titel
	f.shape = form
	f.transform = Transform3D(dreh,p)
	_fest.add_child(f)


func _schrift(titel: String, wort: String, p: Vector3, breite: float, ton: Color) -> void:
	var schild := Label3D.new()
	schild.name = titel
	schild.text = wort
	schild.position = p
	schild.modulate = ton
	schild.font_size = 82
	schild.outline_size = 0
	schild.pixel_size = breite/maxf(1.0,ThemeDB.fallback_font.get_string_size(wort,HORIZONTAL_ALIGNMENT_LEFT,-1,82).x)
	schild.double_sided = false
	schild.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	schild.visibility_range_end = 31.0
	add_child(schild)


func _arbeitsplaetze() -> void:
	# Zwei Gruppen mit je drei Reihen. Abstand der beiden Innenkanten 2,60 m.
	for i in 12:
		var seite := -1.0 if i<6 else 1.0
		var p := Vector3(seite*(1.86+1.16*(i%2)),0,-6.00-1.56*floorf((i%6)/2.0))
		var holz := AHORN.lerp(EICHE,0.07+0.12*(i%3))
		_teil(p+Vector3.UP*0.713,Vector3(1.12,0.044,0.68),holz,Basis.IDENTITY,Form.RUND)
		_teil(p+Vector3(0,0.645,-0.215),Vector3(0.95,0.104,0.043),EICHE)
		_teil(p+Vector3(0,0.562,-0.061),Vector3(0.916,0.024,0.385),EMAILLE)
		_festes_teil("Tisch%02d" % (i+1),p+Vector3.UP*0.3675,Vector3(1.12,0.735,0.68))
		for s: float in [-1.0,1.0]:
			var fuss := p+Vector3(0.458*s,0,0)
			_teil(fuss+Vector3.UP*0.035,Vector3(0.048,0.046,0.594),EMAILLE)
			_teil(fuss+Vector3(0,0.361,-0.041),Vector3(0.054,0.65,0.081),EMAILLE)
			_teil(fuss+Vector3.UP*0.672,Vector3(0.046,0.038,0.541),EMAILLE)
			for d: float in [-1.0,1.0]:
				_teil(fuss+Vector3(0,0.029,0.27*d),Vector3(0.054,0.058,0.069),NUSS)
		_stuhl(p+Vector3(0.068*sin(i*2.7),0,0.542+0.06*cos(i*1.6)),0.139*sin(i*3.59),holz,i)
		_hefte(p+Vector3.UP*0.735,i)


func _stuhl(p: Vector3, winkel: float, holz: Color, i: int) -> void:
	var dreh := Basis(Vector3.UP,winkel)
	_teil(p+Vector3.UP*0.421,Vector3(0.436,0.039,0.429),holz,dreh,Form.RUND)
	_teil(p+dreh*Vector3(0,0.723,0.225),Vector3(0.434,0.029,0.197),holz,
			dreh*Basis(Vector3.RIGHT,1.71),Form.RUND)
	for s: float in [-1.0,1.0]:
		var f := p+dreh.x*(0.174*s)
		for d: float in [-1.0,1.0]:
			_stab(f+dreh.z*(0.194*d)+Vector3.UP*0.015,f+dreh.z*(0.142*d)+Vector3.UP*0.409,0.031,EMAILLE)
		_stab(f+Vector3.UP*0.384+dreh.z*0.13,f+Vector3.UP*0.769+dreh.z*0.248,0.026,EMAILLE)
		_teil(f+Vector3.UP*0.384,Vector3(0.035,0.034,0.34),EMAILLE,dreh)
	var titel := "Stuhl%02d" % (i+1)
	_festes_teil(titel,p+Vector3.UP*0.22,Vector3(0.436,0.44,0.40),dreh)
	_festes_teil(titel+"Lehne",p+dreh.z*0.224+Vector3.UP*0.625,Vector3(0.43,0.386,0.044),dreh)


func _hefte(p: Vector3, i: int) -> void:
	var farbe: Color = FARBEN[(i*3)%FARBEN.size()]
	var dreh := Basis(Vector3.UP,sin(i*1.98)*0.227)
	var ablage := p+Vector3(0.309,0,-0.094)
	for j in 1+i%3:
		var buch := ablage+Vector3.UP*(0.016+j*0.033)
		var umschlag: Color = FARBEN[(i*3+j)%FARBEN.size()]
		_teil(buch,Vector3(0.177,0.03,0.244),umschlag,dreh)
		_teil(buch+dreh.x*0.007,Vector3(0.169,0.022,0.246),KREIDE,dreh)
		_teil(buch+Vector3.UP*0.0155-dreh.z*0.056,Vector3(0.109,0.002,0.034),KREIDE,dreh)
	var heft := p+Vector3(-0.125,0.005,0.08)
	if i%4==0:
		_teil(heft,Vector3(0.219,0.01,0.301),farbe,dreh)
		_teil(heft-dreh.z*0.072+Vector3.UP*0.006,Vector3(0.132,0.002,0.053),KREIDE,dreh)
	else:
		_teil(heft,Vector3(0.442,0.01,0.305),KREIDE,dreh)
		_teil(heft+Vector3.UP*0.006,Vector3(0.006,0.002,0.30),AHORN,dreh)
		for j in 6:
			_teil(heft+dreh*Vector3(-0.102,0.006,-0.091+j*0.024),Vector3(0.158,0.002,0.004),EMAILLE,dreh)
		for j in 6:
			var x := 0.073+0.01*sin(j+i)
			var z := -0.082+j*0.026
			_stab(heft+dreh*Vector3(x,0.006,z),heft+dreh*Vector3(0.073+0.01*sin(j+1+i),0.006,z+0.026),0.006,FLUSS)
	_teil(p+Vector3(-0.234,0.009,-0.201),Vector3(0.164,0.016,0.016),farbe,dreh)
	_teil(p+Vector3(-0.234,0.009,-0.237),Vector3(0.173,0.016,0.016),MESSING,dreh)
	if i%3==0:
		_teil(p+Vector3(0.425,0.098,0.19),Vector3(0.078,0.196,0.078),farbe,Basis.IDENTITY,Form.RUND)
		_teil(p+Vector3(0.425,0.211,0.19),Vector3(0.056,0.032,0.056),EMAILLE)


func _tafel() -> void:
	for i in 3:
		var x := (i-1)*1.78
		var b := 2.21 if i==1 else 1.33
		_teil(Vector3(x,1.67,-11.762),Vector3(b,1.62,0.109),EICHE)
		_teil(Vector3(x,1.67,-11.699),Vector3(b-0.085,1.534,0.03),SCHIEFER)
	_teil(Vector3(0,0.849,-11.682),Vector3(4.95,0.048,0.207),NUSS)
	_festes_teil("Tafelrahmen",Vector3(0,1.65,-11.722),Vector3(4.91,1.66,0.18))
	for i in 5:
		_teil(Vector3(-0.41+i*0.154,0.884,-11.627),Vector3(0.081,0.021,0.019),[KREIDE,MORGEN,FLUSS][i%3])
	_teil(Vector3(0.865,0.912,-11.629),Vector3(0.168,0.078,0.089),SALBEI)
	_schrift("Tafel","Der Lech",Vector3(0,2.105,-11.672),1.209,KREIDE)
	_schrift("Thema","Von den Alpen zur Donau",Vector3(0,1.792,-11.672),1.704,MORGEN)
	_stab(Vector3(-0.703,1.934,-11.669),Vector3(0.704,1.95,-11.669),0.01,KREIDE)
	# Die Punkte auf der rechten Tafel folgen dem Fluss nach Norden.
	var weiter := Vector3(1.397,0.98,-11.665)
	for i in 27:
		var p := Vector3(1.397+0.086*sin(i*0.543),1.027+i*0.049,-11.665)
		_stab(weiter,p,0.023,FLUSS)
		if i in [3,13,22]:
			_teil(p+Vector3.BACK*0.015,Vector3(0.069,0.069,0.02),MORGEN,Basis.IDENTITY,Form.KUGEL)
		weiter = p
	_schrift("Fuss","Füssen",Vector3(1.813,1.175,-11.671),0.43,KREIDE)
	_schrift("Stadt","Landsberg",Vector3(1.944,1.664,-11.671),0.677,KREIDE)
	_schrift("Nord","Augsburg",Vector3(1.887,2.106,-11.671),0.58,KREIDE)
	# Kreideskizze von Alpenkamm und Staustufen.
	weiter = Vector3(-0.945,1.148,-11.669)
	for i in 12:
		var p := Vector3(-0.791+i*0.156,1.225+0.086*sin(i*1.83)+0.213*(1-i%2),-11.669)
		_stab(weiter,p,0.015,KREIDE)
		weiter = p
	_schrift("Wehr","Lechwehr",Vector3(-1.783,2.125,-11.665),0.859,KREIDE)
	for i in 5:
		var p := Vector3(-2.268+i*0.193,1.84-i*0.155,-11.667)
		_stab(p,p+Vector3.RIGHT*0.193,0.024,FLUSS)
		_stab(p+Vector3.RIGHT*0.193,p+Vector3(0.193,-0.155,0),0.021,FLUSS)
	# Schwenkarme, Scharniere und alte Leiste für die Wandkarten.
	for s: float in [-1.0,1.0]:
		for y: float in [1.052,2.238]:
			_teil(Vector3(s*1.11,y,-11.673),Vector3(0.065,0.146,0.057),MESSING)
		_teil(Vector3(s*1.47,2.755,-11.665),Vector3(0.032,0.032,0.329),EMAILLE)
	_teil(Vector3(0,2.746,-11.478),Vector3(3.382,0.079,0.111),EMAILLE)
	_teil(Vector3(0,2.705,-11.476),Vector3(3.291,0.053,0.088),KREIDE,Basis.IDENTITY,Form.LAMPE)


func _lehrerpult() -> void:
	var p := Vector3(-2.641,0,-10.577)
	_teil(p+Vector3.UP*0.805,Vector3(1.887,0.061,0.824),AHORN,Basis.IDENTITY,Form.RUND)
	_teil(p+Vector3(0,0.469,0.332),Vector3(1.754,0.611,0.046),EICHE)
	_teil(p+Vector3(-0.828,0.387,0),Vector3(0.065,0.774,0.711),NUSS)
	_teil(p+Vector3(0.596,0.394,0),Vector3(0.501,0.76,0.733),NUSS)
	for i in 4:
		_teil(p+Vector3(0.596,0.15+0.175*i,-0.372),Vector3(0.473,0.159,0.038),EICHE)
		_teil(p+Vector3(0.596,0.15+0.175*i,-0.406),Vector3(0.098,0.016,0.032),MESSING)
	_festes_teil("Lehrerpult",p+Vector3.UP*0.418,Vector3(1.887,0.836,0.824))
	_stuhl(p+Vector3(-0.19,0,-0.654),PI-0.152,EICHE,12)
	_hefte(p+Vector3.UP*0.8355,7)
	# Gelenklampe mit Haube und Stiftebecher.
	var links := p+Vector3(-0.648,0.839,0.191)
	_teil(links,Vector3(0.249,0.039,0.176),EMAILLE,Basis.IDENTITY,Form.RUND)
	var knick := links+Vector3(-0.083,0.298,0)
	var kopf := links+Vector3(0.207,0.443,0)
	_stab(links,knick,0.025,MESSING)
	_stab(knick,kopf,0.024,MESSING)
	_teil(kopf,Vector3(0.279,0.131,0.23),EMAILLE,Basis.IDENTITY,Form.KUGEL)
	_teil(kopf-Vector3.UP*0.049,Vector3(0.198,0.055,0.158),KREIDE,Basis.IDENTITY,Form.LAMPE)
	var rechts := p+Vector3(0.661,0.896,0.179)
	_teil(rechts,Vector3(0.097,0.127,0.10),SALBEI,Basis.IDENTITY,Form.RUND)
	for i in 6:
		_stab(rechts,rechts+Vector3(0.067*cos(i),0.145+0.032*sin(i*2),0.059*sin(i)),0.012,FARBEN[i])


func _wandschmuck() -> void:
	# Halbhohe Kassettentäfelung, Unterzüge und gekehltes Abschlussgesims.
	for s: float in [-1.0,1.0]:
		_teil(Vector3(5.831*s,0.567,-8.178),Vector3(0.038,1.134,7.284),SALBEI)
		_teil(Vector3(5.796*s,0.082,-8.178),Vector3(0.044,0.164,7.284),NUSS)
		_teil(Vector3(5.787*s,1.139,-8.178),Vector3(0.102,0.065,7.284),EICHE)
		_teil(Vector3(5.797*s,1.058,-8.178),Vector3(0.041,0.099,7.284),EMAILLE)
		for j in 17:
			_teil(Vector3(5.801*s,0.58,-4.59-j*0.447),Vector3(0.023,0.894,0.032),EMAILLE)
		for j in 3:
			_teil(Vector3(5.802*s,3.257+0.052*j,-8.178),Vector3(0.085+0.045*j,0.053,7.284),KREIDE)
		for j in 3:
			var sockel := Vector3(s*5.771,2.38,TRAEGER_Z[j])
			_teil(sockel,Vector3(0.127,0.281,0.141),NUSS,Basis.IDENTITY,Form.RUND)
			_stab(sockel,sockel+Vector3(-s*0.237,0.068,0),0.035,MESSING)
			var birne := sockel+Vector3(-s*0.237,0.188,0)
			_teil(birne,Vector3(0.203,0.258,0.203),KREIDE,Basis.IDENTITY,Form.LAMPE)
			_teil(birne-Vector3.UP*0.112,Vector3(0.13,0.064,0.13),MESSING,Basis.IDENTITY,Form.RUND)
			_teil(Vector3(5.035*s,3.245,sockel.z),Vector3(1.48,0.122,0.139),EICHE)
			_stab(Vector3(5.771*s,2.85,sockel.z),Vector3(5.135*s,3.245,sockel.z),0.085,EICHE)
		_teil(Vector3(3.548*s,0.553,-4.534),Vector3(4.52,1.106,0.061),SALBEI)
		_teil(Vector3(3.548*s,1.119,-4.57),Vector3(4.52,0.065,0.11),EICHE)
		_teil(Vector3(3.548*s,0.082,-4.57),Vector3(4.52,0.164,0.041),NUSS)
	for z: float in TRAEGER_Z:
		_teil(Vector3(0,TRAEGER_UNTEN+0.0545,z),Vector3(11.57,0.109,0.172),AHORN)
	_teil(Vector3(0,0.372,-11.818),Vector3(11.62,0.744,0.054),SALBEI)
	_teil(Vector3(0,0.735,-11.79),Vector3(11.62,0.073,0.104),EICHE)
	_teil(Vector3(0,0.079,-11.777),Vector3(11.62,0.158,0.056),NUSS)
	_teil(Vector3(0,3.299,-11.783),Vector3(11.62,0.135,0.12),KREIDE)


func _sammlung() -> void:
	# Linker Lehrmittelschrank mit Buchreihen und abschließbaren Unterfächern.
	var schrank := Vector3(-4.593,0,-11.482)
	_festes_teil("Buecherschrank",schrank+Vector3.UP*1.142,Vector3(1.778,2.284,0.549))
	_teil(schrank+Vector3(0,1.122,-0.241),Vector3(1.764,2.21,0.057),NUSS)
	_teil(schrank+Vector3.UP*0.388,Vector3(1.745,0.776,0.491),NUSS)
	for j in 3:
		_teil(schrank+Vector3(0.849*(j-1),1.136,0),Vector3(0.067,2.227,0.52),EICHE)
	for j in 4:
		_teil(schrank+Vector3(0,0.798+0.369*j,0),Vector3(1.755,0.049,0.522),EICHE)
		if j==3:
			continue
		for i in 2:
			for k in 9+j:
				var pos := schrank+Vector3(-0.766+0.85*i+0.064*k,0.823+0.369*j,0.073)
				var h := 0.235+0.048*cos((i+j+k)*2.33)
				var stoff: Color = FARBEN[(7*i+11*j+3*k)%FARBEN.size()]
				_teil(pos+Vector3.UP*h*0.5,Vector3(0.057,h,0.253),stoff)
				_teil(pos+Vector3(0,h*0.305,0.128),Vector3(0.04,0.034,0.006),KREIDE)
	for s: float in [-1.0,1.0]:
		_teil(schrank+Vector3(0.426*s,0.405,0.251),Vector3(0.776,0.702,0.045),EICHE)
		_teil(schrank+Vector3(0.426*s,0.405,0.277),Vector3(0.659,0.588,0.013),AHORN)
		_teil(schrank+Vector3(0.13*s,0.602,0.324),Vector3(0.054,0.054,0.085),MESSING,Basis.IDENTITY,Form.KUGEL)
	_teil(schrank+Vector3.UP*2.235,Vector3(1.863,0.107,0.596),NUSS,Basis.IDENTITY,Form.RUND)
	# Die rechte Sammlung zeigt den Weg des Wassers über ein Tischrelief.
	var tisch := Vector3(4.181,0,-11.274)
	_teil(tisch+Vector3.UP*0.44,Vector3(2.128,0.873,0.691),EMAILLE)
	_teil(tisch+Vector3.UP*0.90,Vector3(2.213,0.063,0.747),AHORN,Basis.IDENTITY,Form.RUND)
	_festes_teil("Reliefschrank",tisch+Vector3.UP*0.466,Vector3(2.213,0.932,0.747))
	for j in 4:
		for i in 3:
			var lade := tisch+Vector3((i-1)*0.699,0.178+j*0.194,0.344)
			_teil(lade,Vector3(0.678,0.177,0.055),SALBEI)
			_teil(lade+Vector3.BACK*0.032,Vector3(0.194,0.093,0.027),MESSING)
			_teil(lade+Vector3.BACK*0.048,Vector3(0.153,0.065,0.008),KREIDE)
	_teil(tisch+Vector3(0,0.959,0),Vector3(2.01,0.057,0.617),NUSS,Basis.IDENTITY,Form.RUND)
	_teil(tisch+Vector3(0,0.998,0),Vector3(1.934,0.037,0.569),FLUSS)
	for i in 28:
		var x := i*0.069-0.932
		var bogen := 0.109*sin(x*6.02)
		for s: float in [-1.0,1.0]:
			var tiefe: float = 0.241-s*bogen
			var h := 0.135-0.093*x+0.055*sin(i*1.45)
			var pos := tisch+Vector3(x,1.01+0.5*h,s*(0.283-0.5*tiefe))
			_teil(pos,Vector3(0.069,h,tiefe),SALBEI.lerp(FARBEN[5],0.49*x+0.5))
	_schrift("Relief","Im Flusstal",Vector3(4.18,1.562,-11.792),1.22,EMAILLE)
	# Ein Fries aus selbst entworfenen Pflanzenbildern neben der Sammlung.
	for i in 3:
		var blatt := Vector3(3.417+i*0.76,2.124,-11.776)
		_teil(blatt,Vector3(0.677,0.769,0.084),EICHE)
		_teil(blatt+Vector3.BACK*0.044,Vector3(0.59,0.682,0.012),KREIDE)
		_stab(blatt+Vector3(0,-0.258,0.061),blatt+Vector3(0,0.226,0.061),0.013,EMAILLE)
		for j in 5+i:
			var s := -1.0 if j%2==0 else 1.0
			var laub := blatt+Vector3(0.08*s,-0.146+j*0.064,0.066)
			var gruen := SALBEI.lerp(EMAILLE,0.11*j)
			_teil(laub,Vector3(0.225,0.098-0.019*i,0.017),gruen,Basis(Vector3.BACK,s*0.441),Form.KUGEL)
		_teil(blatt+Vector3(0,0.236,0.063),Vector3(0.106,0.106,0.016),FARBEN[i],Basis.IDENTITY,Form.KUGEL)
