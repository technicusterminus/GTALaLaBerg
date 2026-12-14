extends Brueckenmodell
## Seitliche Beete auf eingemessenen Flächen. Die Mitte bleibt als Hauszugang frei.

var _profile := {}
var _modelle := {}
var _stauden: Array[Transform3D] = []
var _rosen: Array[Transform3D] = []
var _freiflaechen: Array[PackedVector3Array] = []
var _zugaenge: Array[PackedVector2Array] = []
static var _blueten: ArrayMesh
static var _rosenbluete: ArrayMesh


func pflanze(front: Transform3D, beet: Array, haus: int) -> void:
	var seite := int(signf(beet[0]))
	var stil := posmod(hash(Vector2i(haus,seite)),5)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(haus,stil+seite))
	var breite := float(beet[3])
	var tiefe := float(beet[4])
	var boden := front*Transform3D(Basis(Vector3(1,beet[5],0),Vector3.UP,Vector3(0,beet[6],1)),Vector3(beet[0],beet[1],beet[2]))
	var halb := breite*0.5
	var rand := tiefe*0.5
	if stil in [1,2,3]:
		var erde := "Mutterboden" if stil!=2 else "Kies"
		_teil(boden,Vector3(0,0.025,0),Vector3(breite,0.065,tiefe),erde)
		_freihalten(boden,breite,tiefe)
		if stil==1:
			for z: float in [-rand,rand]:
				_teil(boden,Vector3(0,0.10,z),Vector3(breite+0.06,0.18,0.065),"#876e54")
			for x: float in [-halb,halb]:
				_teil(boden,Vector3(x,0.10,0),Vector3(0.065,0.18,tiefe),"#876e54")
			_spalier(boden,halb,rand,rng)
		if stil==3:
			var latten := maxi(3,roundi(breite/0.19))
			for i in latten:
				var x := -halb+(i+0.5)*breite/latten
				_teil(boden,Vector3(x,0.40,rand),Vector3(0.085,0.73,0.045),"#91816c")
			for h: float in [0.22,0.60]:
				_teil(boden,Vector3(0,h,rand-0.04),Vector3(breite,0.055,0.046),"#72634e")
	if stil==3 and breite>1.1:
		var x := (halb-0.25)*seite
		var farbe := "#365548" if haus%2 else "#873f32"
		_teil(boden,Vector3(x,0.51,rand-0.13),Vector3(0.065,1.02,0.065),"#455a4a")
		_teil(boden,Vector3(x,1.03,rand-0.13),Vector3(0.36,0.32,0.15),farbe)
		_teil(boden,Vector3(x,1.115,rand-0.05),Vector3(0.27,0.028,0.025),"#252d32")
		_teil(boden,Vector3(x,0.98,rand-0.05),Vector3(0.12,0.046,0.015),"#e0d9c8")
	if stil==0:
		# Hinter dem niedrigen Drahtzaun wachsen die Sträucher ineinander.
		var felder := maxi(1,roundi(breite/1.65))
		for i in felder+1:
			var x := lerpf(-halb,halb,float(i)/felder)
			_teil(boden,Vector3(x,0.47,rand),Vector3(0.034,0.92,0.034),"#455a4a")
		for h: float in [0.15,0.40,0.65,0.88]:
			_teil(boden,Vector3(0,h,rand),Vector3(breite,0.015,0.013),"#596b57")
		var anzahl := maxi(2,ceili(breite/0.72))
		for j in anzahl:
			var x := -halb+(j+0.5)*breite/anzahl
			_modell_am_boden("Strauch",boden*Vector3(x,0.025,0),Vector3(minf(1.14,breite/anzahl*1.45),rng.randf_range(0.82,1.30),minf(tiefe,1.13)),rng.randf()*TAU)
	elif stil==2:
		if breite>2.45 and tiefe>1.05:
			var bank := boden.translated_local(Vector3(-halb*0.33,0.06,0))
			for x: float in [-0.52,0.52]:
				for z: float in [-0.17,0.17]:
					_teil(bank,Vector3(x,0.20,z),Vector3(0.055,0.40,0.055),"#455a4a")
				_teil(bank,Vector3(x,0.59,-0.19),Vector3(0.05,0.53,0.05),"#455a4a")
			for j in 4:
				_teil(bank,Vector3(0,0.42,-0.165+j*0.11),Vector3(1.33,0.05,0.097),"#876e54")
			for j in 2:
				_teil(bank,Vector3(0,0.63+0.14*j,-0.15),Vector3(1.33,0.115,0.04),"#876e54")
		else:
			_modell_am_boden("Platz_Blumenkuebel",boden*Vector3(-halb*0.30,0.06,0),Vector3(0.58,0.64,0.58),rng.randf()*TAU)
		_modell_am_boden("Strauch",boden*Vector3(halb*0.60,0.04,-rand*0.2),Vector3(0.69,0.84,0.63),rng.randf()*TAU)
	else:
		var gruppen := maxi(3,roundi(breite*2.2))
		for i in gruppen:
			var x := -halb+(i+0.5)*breite/gruppen
			var z := clampf((0.46 if i%2 else -0.43)+rng.randf_range(-0.19,0.19),-0.72,0.72)*rand
			var h := rng.randf_range(0.58,0.99) if stil!=4 else rng.randf_range(0.30,0.57)
			_modell_am_boden("Strauch",boden*Vector3(x,0.03,z),Vector3(minf(0.84,breite/gruppen*1.2),h*0.47,minf(tiefe,0.67)),rng.randf()*TAU)
			for j in rng.randi_range(4,8):
				var p := boden*Vector3(x+rng.randf_range(-0.13,0.13),0.04,z+rng.randf_range(-0.16,0.16))
				var b := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3.ONE*h*rng.randf_range(0.77,1.14))
				_stauden.append(Transform3D(b,p))


func _spalier(boden: Transform3D,halb: float,rand: float,rng: RandomNumberGenerator) -> void:
	var mitte := halb*(0.30 if rng.randf()>0.5 else -0.30)
	var b := minf(halb*1.12,1.36)
	var z := -rand*0.71
	for i in 5:
		var x := mitte+b*(i/4.0-0.5)
		_teil(boden,Vector3(x,0.90,z),Vector3(0.037,1.68,0.043),"#907b5f")
	for j in 5:
		_teil(boden,Vector3(mitte,0.31+j*0.31,z+0.027),Vector3(b+0.09,0.036,0.041),"#907b5f")
	# Zwei Triebe ranken sich versetzt über die Querleisten. Unter dem
	# letzten Zuwachs bleibt das Holz sichtbar.
	for seite: float in [-1.0,1.0]:
		var h := rng.randf_range(1.1,1.63)
		for i in range(5):
			var f := i/4.0
			var x := mitte+seite*b*(0.10+0.24*f)+0.065*sin(f*8.0+seite)
			var pos := boden*Vector3(x,0.09+h*f,z+0.075)
			_modell_am_boden("Strauch",pos,Vector3(b*0.45,0.35,0.28),rng.randf()*TAU)
			if i>0:
				for j in 3:
					var bluete := pos+Vector3.UP*rng.randf_range(0.14,0.32)+boden.basis.z*0.13+boden.basis.x*rng.randf_range(-0.12,0.12)
					_rosen.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3.ONE*rng.randf_range(0.8,1.15)),bluete))


func hausweg(front: Transform3D,platten: Array,id: int) -> void:
	if platten.is_empty():
		return
	var ende := front*Vector3(0,0,float(platten[-1][0])+0.9)
	_zugaenge.append(PackedVector2Array([Vector2(front.origin.x,front.origin.z),Vector2(ende.x,ende.z)]))
	var paar := id%3==0
	var breit := 1.15 if paar else (0.83 if id%3==1 else 1.02)
	for j in platten.size():
		var p: Array=platten[j]
		var steigung := 0.0
		if platten.size()>1:
			var k := j+1 if j+1<platten.size() else j-1
			steigung=(platten[k][1]-p[1])/(platten[k][0]-p[0])
		var lage := front*Transform3D(Basis(Vector3.RIGHT,Vector3.UP,Vector3(0,steigung,1)),Vector3(0,p[1],p[0]))
		var laenge := 0.52 if id%3==1 else 0.57
		if paar:
			var links := 0.39 if j%2 else 0.70
			_teil(lage,Vector3((links-breit)*0.5,0.035,0),Vector3(links-0.012,0.074,laenge),"Wegplatte")
			_teil(lage,Vector3(links*0.5,0.035,0),Vector3(breit-links-0.012,0.074,laenge),"Wegplatte")
		else:
			_teil(lage,Vector3(0,0.035,0),Vector3(breit,0.074,laenge),"Wegplatte")
		_freihalten(lage,breit,laenge)


func _freihalten(t: Transform3D,b: float,l: float) -> void:
	var ecken := PackedVector3Array()
	for p: Vector2 in [Vector2(-b,-l),Vector2(b,-l),Vector2(b,l),Vector2(-b,l)]:
		ecken.append(t*Vector3(p.x/2,0.07,p.y/2))
	_freiflaechen.append(ecken)


func _teil(boden: Transform3D, p: Vector3, groesse: Vector3, ton: String) -> void:
	if not _profile.has(ton):
		var teile: Array[Transform3D] = []
		_profile[ton]=teile
	_profile[ton].append(boden*Transform3D(Basis.from_scale(groesse),p))


func _modell_am_boden(art: String,p: Vector3,masse: Vector3,winkel: float) -> void:
	var mesh := Moebel.modell(art)
	if mesh==null:
		return
	var box := mesh.get_aabb()
	var basis := Basis(Vector3.UP,winkel).scaled_local(masse/box.size)
	var fuss := Vector3(box.get_center().x,box.position.y,box.get_center().z)
	if not _modelle.has(art):
		_modelle[art]=[]
	_modelle[art].append(Transform3D(basis,p-basis*fuss))


func stelle(eltern: Node3D) -> void:
	if not _freiflaechen.is_empty():
		eltern.set_meta("gartenbelaege",_freiflaechen)
		eltern.set_meta("hauszugaenge",_zugaenge)
	for ton: String in _profile:
		var mat: Material
		if ton in ["Kies","Mutterboden","Wegplatte"]:
			var grund := ShaderMaterial.new()
			grund.shader=preload("res://shader/gartenbelag.gdshader")
			grund.set_shader_parameter("art",["Kies","Mutterboden","Wegplatte"].find(ton))
			mat=grund
		else:
			mat=_material(ton)
		_sammelnetz(eltern,_profile[ton],mat)
		(eltern.get_child(-1) as MultiMeshInstance3D).visibility_range_end=105
	Moebel.stelle_modelle(eltern,_modelle,115.0)
	if not _rosen.is_empty():
		if _rosenbluete==null:
			_rosenbluete=_rose()
		_blumen_stellen(eltern,_rosen,_rosenbluete)
	if not _stauden.is_empty():
		if _blueten==null:
			_blueten=_salbei()
		_blumen_stellen(eltern,_stauden,_blueten)


func _blumen_stellen(eltern: Node3D,lagen: Array[Transform3D],mesh: ArrayMesh) -> void:
	var mm := MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	mm.instance_count=lagen.size()
	for j in lagen.size():
		mm.set_instance_transform(j,lagen[j])
	var triebe := MultiMeshInstance3D.new()
	triebe.multimesh=mm
	triebe.visibility_range_end=65.0
	eltern.add_child(triebe)


func _salbei() -> ArrayMesh:
	var netz := SurfaceTool.new()
	netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spitze := Vector3(0.08,0.84,0.03)
	for i in 3:
		var a := Vector3(cos(i*TAU/3),0,sin(i*TAU/3))
		var b := a.rotated(Vector3.UP,TAU/3)
		_dreieck(netz,a*0.014,b*0.014,spitze,Color("#69834a"))
		var blatt := spitze*0.27
		_dreieck(netz,blatt,blatt+b*0.06+Vector3.UP*0.08,blatt+a*0.22+Vector3.UP*0.12,Color("#81935d"))
	for j in 5:
		var mitte := spitze+Vector3.UP*(j*0.043-0.14)
		var radius := 0.053-0.006*j
		for i in 5:
			var a := Vector3(cos(i*TAU/5),0,sin(i*TAU/5))*radius
			var b := a.rotated(Vector3.UP,TAU/5)
			_dreieck(netz,mitte+a,mitte+b,mitte+Vector3.UP*0.051,Color("#a88fc4") if (i+j)%3 else Color("#826996"))
	return _bluetenmesh(netz)


func _rose() -> ArrayMesh:
	var netz := SurfaceTool.new()
	netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	for reihe in 2:
		var r := 0.047 if reihe==0 else 0.027
		for i in 5:
			var a := Vector3(cos(i*TAU/5+reihe),0,sin(i*TAU/5+reihe))
			var seitlich := a.cross(Vector3.UP)*r*0.58
			var kelch := Vector3.UP*0.015*reihe
			var kopf := kelch+a*r+Vector3.UP*0.027
			var rosa := Color("#c57782") if reihe==0 else Color("#e6a6a8")
			_dreieck(netz,kelch,kopf-seitlich,kopf+a*r*0.25+Vector3.UP*0.009,rosa)
			_dreieck(netz,kelch,kopf+a*r*0.25+Vector3.UP*0.009,kopf+seitlich,rosa)
	return _bluetenmesh(netz)


func _bluetenmesh(netz: SurfaceTool) -> ArrayMesh:
	var mat := StandardMaterial3D.new()
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	netz.set_material(mat)
	netz.generate_normals()
	return netz.commit()


func _dreieck(netz: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,farbe: Color) -> void:
	for p: Vector3 in [a,b,c]:
		netz.set_color(farbe.srgb_to_linear())
		netz.add_vertex(p)
