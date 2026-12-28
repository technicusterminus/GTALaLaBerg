extends Brueckenmodell
## Oberbau, Dämme und Bahnsteige der Fuchstalbahn. Die Achse kommt aus
## Tools/baue_fuchstalbahn.py; gebaut wird abschnittsweise in Kameranähe.
const DATEN := preload("res://strecke/fuchstalbahn.json")
const ABSCHNITT := 24            ## Achspunkte je Abschnitt, alle 4 m einer
const SCHOTTER := Color("#6a645b")
const BOESCHUNG := Color("#817951")
const ASPHALT := Color("#5d5d5a")
static var _achse := PackedVector3Array()


static func achse() -> PackedVector3Array:
	if _achse.is_empty():
		for p: Array in DATEN.data.gleis:
			_achse.append(Vector3(p[0],p[1],p[2]))
	return _achse


## Quer nach Osten. Die Achse läuft von Landsberg nach Süden.
static func osten(i: int) -> Vector3:
	var a := achse()
	var d := a[maxi(0,i-1)].direction_to(a[mini(a.size()-1,i+1)])
	return -Vector3(d.x,0,d.z).normalized().cross(Vector3.UP)


## Liegt ein Möbel oder Strauch im Weg des Zuges? Nur für die Stadtstrecke nötig.
static func im_lichtraum(ort: Vector3,radius: float) -> bool:
	var a := achse()
	if ort.z < a[0].z or ort.z > 2200:
		return false
	var links := 0
	var rechts := a.size()-1
	while rechts-links>1:
		var mitte := (links+rechts)>>1
		if a[mitte].z<ort.z:links=mitte
		else:rechts=mitte
	for i in range(maxi(0,links-3),mini(a.size()-1,links+4)):
		var q := Geometry3D.get_closest_point_to_segment(Vector3(ort.x,a[i].y,ort.z),a[i],a[i+1])
		if Vector2(q.x-ort.x,q.z-ort.z).length()<1.75+radius and ort.y<q.y+3.85 and ort.y+6.0>q.y:
			return true
	return false


func abschnitt(eltern: Node3D,nummer: int) -> Node3D:
	var a := achse()
	var knoten := Node3D.new()
	knoten.name = "Gleis%d"%nummer
	eltern.add_child(knoten)
	var von := nummer*ABSCHNITT
	var bis := mini(a.size()-1,von+ABSCHNITT)
	var schienen: Array[Transform3D] = []
	var stege: Array[Transform3D] = []
	var schwellen: Array[Transform3D] = []
	var uebergang := {}
	for u: Array in DATEN.data.uebergaenge:
		for k in range(-1,1):uebergang[int(u[0])+k]=true
	var bett := SurfaceTool.new()
	bett.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flaechen := 0
	var damm: Array = DATEN.data.damm
	var stadtende := int(DATEN.data.stadtende)
	for i in range(von,bis):
		var p := a[i]
		var q := a[i+1]
		var n := osten(i)
		var m := osten(i+1)
		for seite: float in [-0.7175,0.7175]:
			schienen.append(_stab(p+n*seite+Vector3.UP*0.12,q+m*seite+Vector3.UP*0.12,0.069,0.041))
			stege.append(_stab(p+n*seite+Vector3.UP*0.064,q+m*seite+Vector3.UP*0.064,0.041,0.085))
		if uebergang.has(i):
			# Strail-Platten: zwischen und neben den Schienen bündig befahrbar.
			var hoch := Vector3.UP*0.115
			bett.set_color(ASPHALT.srgb_to_linear())
			for rand: Vector2 in [Vector2(-3.4,-0.79),Vector2(-0.63,0.63),Vector2(0.79,3.4)]:
				var innen := hoch
				var links := hoch if absf(rand.x)<3 else -Vector3.UP*0.03
				var rechts := hoch if absf(rand.y)<3 else -Vector3.UP*0.03
				_viereck(bett,p+n*rand.x+links,q+m*rand.x+links,q+m*rand.y+rechts,p+n*rand.y+rechts)
			flaechen+=1
			continue
		var laenge := p.distance_to(q)
		for k in 6:
			var mitte := p.lerp(q,(k+0.5)/6.0)
			schwellen.append(_stab(mitte-n*1.27,mitte+n*1.27,0.24,0.115))
		var hoehe := [float(damm[i]),float(damm[i+1])]
		# In der Stadt liegt darunter schon Gleisboden: nur flach aufschottern. Schotterkrone, Flanke und gegebenenfalls Erddamm in einem Profil.
		var reihen := []
		for e in 2:
			var ort := p if e==0 else q
			var quer := n if e==0 else m
			var h: float = hoehe[e]
			var profil := PackedVector2Array([Vector2(1.62,-0.02),Vector2(2.45,-0.50)])
			if h>0.35:profil.append_array([Vector2(3.0,-0.50),Vector2(3.0+1.5*h,-0.55-h)])
			elif i<stadtende:profil=PackedVector2Array([Vector2(1.55,-0.02),Vector2(1.95,-0.26),Vector2(1.96,-0.40),Vector2(1.97,-0.45)])
			else:profil.append_array([Vector2(2.75,-0.55),Vector2(2.95,-0.75)])
			var reihe := PackedVector3Array()
			for x in range(3,-1,-1):reihe.append(ort-quer*profil[x].x+Vector3.UP*profil[x].y)
			for x in 4:reihe.append(ort+quer*profil[x].x+Vector3.UP*profil[x].y)
			reihen.append(reihe)
		for x in 7:
			bett.set_color((SCHOTTER if x in [2,3,4] else BOESCHUNG).srgb_to_linear())
			_viereck(bett,reihen[0][x],reihen[1][x],reihen[1][x+1],reihen[0][x+1])
		flaechen+=1
	_sammelnetz(knoten,schienen,_material("#777c78",0.35,0.6))
	_sammelnetz(knoten,stege,_material("#76533e"))
	_sammelnetz(knoten,schwellen,_material("#9a907d"))
	var weite := [900.0,260.0,420.0]
	for k in 3:
		var netz := knoten.get_child(k) as MultiMeshInstance3D
		netz.visibility_range_end=weite[k]
		netz.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if flaechen>0:
		bett.generate_normals()
		var mat := ShaderMaterial.new()
		mat.shader=preload("res://shader/stegbelag.gdshader")
		mat.set_shader_parameter("gleisbett",true)
		var koerper := _modell(knoten,bett.commit(),mat)
		koerper.visibility_range_end=1500
		koerper.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fest(koerper,koerper.mesh)
	return knoten


func _fest(knoten: Node3D,mesh: Mesh) -> void:
	var form := CollisionShape3D.new()
	var grund := mesh.create_trimesh_shape()
	grund.backface_collision=true
	form.shape=grund
	var body := StaticBody3D.new()
	body.add_child(form)
	knoten.add_child(body)


func _block(eltern: Node3D,lage: Transform3D,masse: Vector3) -> void:
	var body := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var kasten := BoxShape3D.new()
	kasten.size=masse
	form.shape=kasten
	body.add_child(form)
	eltern.add_child(body)
	body.transform=lage


func _text(eltern: Node3D,ort: Vector3,wort: String,hoehe: float,farbe: Color,gier := 0.0) -> Label3D:
	var t := Label3D.new()
	t.text=wort
	t.font_size=64
	t.pixel_size=hoehe/64.0
	t.outline_size=0
	t.modulate=farbe
	t.position=ort
	t.rotation.y=gier
	t.visibility_range_end=110
	eltern.add_child(t)
	return t


## Bahnsteig von 56 m Länge mit Rampen, Wartehaus, Leuchten und Schildern.
func bahnsteig(eltern: Node3D,ortsname: String,mitte: int,seite: int,ziele: String) -> Node3D:
	var a := achse()
	var knoten := Node3D.new()
	knoten.name="Halt "+ortsname
	eltern.add_child(knoten)
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rand := SurfaceTool.new()
	rand.begin(Mesh.PRIMITIVE_TRIANGLES)
	var streifen: Array[Transform3D] = []
	var kante: Array[Transform3D] = []
	var stahl: Array[Transform3D] = []
	var licht: Array[Transform3D] = []
	var holz: Array[Transform3D] = []
	var tief := -0.42 if a[mitte].z>2180 else -0.12
	var alt := PackedVector3Array()
	for k in range(-8,9):
		var i := mitte+k
		var n := osten(i)*seite
		var h := lerpf(tief,0.58,clampf((8-absi(k))/2.0,0,1))
		var reihe := PackedVector3Array([a[i]+n*1.75+Vector3.UP*h,a[i]+n*4.75+Vector3.UP*h])
		if not alt.is_empty():
			for p: Vector3 in [alt[0],alt[1],reihe[1],alt[0],reihe[1],reihe[0]]:
				deck.set_uv(Vector2(p.x,p.z)/2.4)
				deck.add_vertex(p)
			for j in 2:_viereck(rand,alt[j],reihe[j],reihe[j]+Vector3.DOWN*1.5,alt[j]+Vector3.DOWN*1.5)
			streifen.append(_stab(alt[0]+n*0.62+Vector3.UP*0.008,reihe[0]+n*0.62+Vector3.UP*0.008,0.30,0.02))
			kante.append(_stab(alt[0]+n*0.06+Vector3.UP*0.006,reihe[0]+n*0.06+Vector3.UP*0.006,0.12,0.02))
		alt=reihe
	deck.generate_normals()
	rand.generate_normals()
	var pflaster := _material("#ffffff",0.91)
	pflaster.albedo_texture=preload("res://strecke/rb69_betonpflaster.png")
	pflaster.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var platte := _modell(knoten,deck.commit(),pflaster)
	_fest(platte,platte.mesh)
	var wand := _modell(knoten,rand.commit(),_material("#a7a498",0.93))
	_fest(wand,wand.mesh)
	# Örtliche Achsen je Ausstattung: +X vom Gleis weg, Z am Gleis entlang.
	for k: int in [-5,0,5]:
		var n := osten(mitte+k)*seite
		var fuss := a[mitte+k]+n*4.45+Vector3.UP*0.58
		stahl.append(_stab(fuss,fuss+Vector3.UP*4.2,0.10,0.10))
		stahl.append(_stab(fuss+Vector3.UP*4.15,fuss+Vector3.UP*4.3-n*0.95,0.07,0.07))
		licht.append(_stab(fuss+Vector3.UP*4.24-n*0.45,fuss+Vector3.UP*4.25-n*1.0,0.17,0.05))
		var lampe := SpotLight3D.new()
		lampe.name="Leuchte"
		lampe.light_color=Color("#ffe6bd")
		lampe.light_energy=3.2
		lampe.visible=false
		lampe.spot_range=9
		lampe.spot_angle=62
		lampe.distance_fade_enabled=true
		lampe.distance_fade_begin=90
		lampe.position=fuss+Vector3.UP*4.2-n*0.8
		lampe.rotation.x=-PI/2
		lampe.add_to_group("bahnsteiglicht")
		knoten.add_child(lampe)
	var blau := _material("#1d3f7a",0.55)
	for k: int in [-4,4]:
		var i := mitte+k
		var n := osten(i)*seite
		var schild := Node3D.new()
		knoten.add_child(schild)
		schild.position=a[i]+n*4.3+Vector3.UP*0.58
		schild.basis=Basis.looking_at(n,Vector3.UP)
		for x: float in [-1.2,1.2]:_quader(schild,Vector3(x,1.25,0),Vector3(0.07,2.5,0.07),_material("#626f70"))
		_quader(schild,Vector3(0,2.3,0),Vector3(2.7,0.46,0.05),blau)
		for s: float in [-1,1]:_text(schild,Vector3(0,2.3,s*0.035),ortsname,0.30,Color.WHITE,0.0 if s>0 else PI)
	# Wartehaus aus Holz und Glas, offen zum Gleis.
	var n0 := osten(mitte-2)*seite
	var haus := Node3D.new()
	haus.name="Wartehaus"
	knoten.add_child(haus)
	haus.position=a[mitte-2]+n0*4.0+Vector3.UP*0.58
	haus.basis=Basis.looking_at(n0,Vector3.UP)
	var pfosten := _material("#50585a",0.5,0.4)
	var bretter := _material("#9a7248")
	for x: float in [-1.9,1.9]:
		for z: float in [-0.65,0.55]:_quader(haus,Vector3(x,1.15,z),Vector3(0.08,2.3,0.08),pfosten)
	for j in 11:_quader(haus,Vector3(0,0.20+j*0.19,-0.66),Vector3(3.8,0.17,0.035),bretter)
	var glas := _material("#9fc0c4",0.1,0.1)
	glas.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glas.albedo_color.a=0.24
	for x: float in [-1.9,1.9]:_quader(haus,Vector3(x,1.2,-0.05),Vector3(0.02,1.8,1.1),glas)
	var dach := _quader(haus,Vector3(0,2.40,-0.02),Vector3(4.3,0.10,1.75),_material("#4b4f50"))
	dach.rotation.x=0.05
	_quader(haus,Vector3(-0.4,0.47,-0.40),Vector3(2.7,0.06,0.40),bretter)
	for x: float in [-1.5,0.7]:_quader(haus,Vector3(x,0.23,-0.40),Vector3(0.06,0.46,0.34),pfosten)
	_quader(haus,Vector3(1.38,1.45,-0.62),Vector3(0.78,1.05,0.04),_material("#eeeadb"))
	_text(haus,Vector3(1.38,1.86,-0.595),"Fuchstalbahn",0.085,Color("#1d3f7a"))
	_text(haus,Vector3(1.38,1.42,-0.595),ziele,0.052,Color("#30383a"))
	_block(knoten,haus.transform*Transform3D(Basis.IDENTITY,Vector3(0,1.2,-0.66)),Vector3(3.9,2.4,0.12))
	_block(knoten,haus.transform*Transform3D(Basis.IDENTITY,Vector3(-0.4,0.25,-0.40)),Vector3(2.7,0.5,0.42))
	# Papierkorb und Fahrradbügel.
	var n2 := osten(mitte+2)*seite
	var p2 := a[mitte+2]+n2*4.3+Vector3.UP*0.58
	stahl.append(_stab(p2,p2+Vector3.UP*0.85,0.32,0.32))
	for j in 4:
		var u := a[mitte+3].lerp(a[mitte+4],j*0.25)+n2*3.75+Vector3.UP*0.58
		stahl.append(_stab(u,u+Vector3.UP*0.8,0.045,0.045))
		stahl.append(_stab(u+n2*0.75,u+n2*0.75+Vector3.UP*0.8,0.045,0.045))
		stahl.append(_stab(u+Vector3.UP*0.8,u+n2*0.75+Vector3.UP*0.8,0.045,0.045))
	_sammelnetz(knoten,streifen,_material("#d8d2bf"))
	_sammelnetz(knoten,kante,_material("#f1eee2"))
	_sammelnetz(knoten,stahl,_material("#626f70",0.5,0.4))
	var leuchte := _material("#fff0cf")
	leuchte.emission_enabled=true
	leuchte.emission=Color("#ffe6bd")
	leuchte.emission_energy_multiplier=0.8
	_sammelnetz(knoten,licht,leuchte)
	return knoten
