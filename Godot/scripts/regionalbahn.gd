extends Node3D
## Ein zweiteiliger Regionaltriebwagen pendelt unabhängig vom Laden der Stadtsektoren.
const DATEN := preload("res://strecke/rueckweg.json")
const HALB := 9.55
const BREMSUNG := 0.92
var gleis := Curve3D.new()
var halte := PackedFloat32Array()
var station := 1
var richtung := 1
var strecke := 0.0
var tempo := 8.0
var wartezeit := 0.0
var letztes_ziel := -1
var wagen: Array[AnimatableBody3D]=[]
var _anzeigen: Array[Label3D]=[]
var _stoffe := {}
var _wuerfel := BoxMesh.new()

func _ready() -> void:
	name="Regionalbahn"
	var daten: Dictionary=DATEN.data
	var laenge := 0.0
	var schule := 0.0
	for i in daten.gleis.size():
		var p: Array=daten.gleis[i]
		var ort := Vector3(p[0],p[1],p[2])
		if i>0:
			laenge+=ort.distance_to(gleis.get_point_position(i-1))
		gleis.add_point(ort)
		if i==int(daten.schule):
			schule=laenge
	halte=PackedFloat32Array([HALB*2+1,schule,gleis.get_baked_length()-HALB*2-1])
	strecke=schule-53.0
	for i in 2:
		wagen.append(_wagen(i))
	_setze_wagen()

func _physics_process(delta: float) -> void:
	_fahrt(delta)
	_setze_wagen()

func _fahrt(delta: float) -> void:
	if wartezeit>0:
		wartezeit=maxf(0.0,wartezeit-delta)
		return
	var entfernt := absf(halte[station]-strecke)
	var soll := minf(15.0,sqrt(2.0*BREMSUNG*entfernt))
	tempo=move_toward(tempo,soll,delta*(BREMSUNG if soll<tempo else 0.72))
	var schritt := minf(entfernt,tempo*delta)
	strecke+=richtung*schritt
	if entfernt-schritt<=0.015:
		strecke=halte[station]
		tempo=0.0
		letztes_ziel=station
		wartezeit=8.0 if station==1 else 12.0
		if station==halte.size()-1 or station==0:
			richtung=-richtung
		station+=richtung
		_beschriften()

func _setze_wagen() -> void:
	for i in wagen.size():
		var s := strecke+(HALB if i==0 else -HALB)
		var vorne := gleis.sample_baked(s+6.9)
		var hinten := gleis.sample_baked(s-6.9)
		var basis := Basis.looking_at(hinten.direction_to(vorne),Vector3.UP)
		if i==1:
			basis=basis.rotated(basis.y,PI)
		wagen[i].transform=Transform3D(basis,(vorne+hinten)*0.5+Vector3.UP*0.09)

func _material(ton: String) -> StandardMaterial3D:
	if not _stoffe.has(ton):
		var m := StandardMaterial3D.new()
		m.albedo_color=Color(ton)
		m.roughness=0.30 if ton=="#334850" else 0.58
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		_stoffe[ton]=m
	return _stoffe[ton]

func _teil(eltern: Node3D,p: Vector3,groesse: Vector3,ton: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh=_wuerfel
	m.material_override=_material(ton)
	m.position=p
	m.scale=groesse
	m.visibility_range_end=410
	eltern.add_child(m)
	return m

func _anzeige(eltern: Node3D,p: Vector3,winkel: float,schrift: String,hoehe: float,farbe: Color) -> Label3D:
	var a := Label3D.new()
	a.text=schrift
	a.modulate=farbe
	a.font_size=48
	a.pixel_size=hoehe/48.0
	a.outline_size=0
	a.position=p
	a.rotation.y=winkel
	a.visibility_range_end=100
	eltern.add_child(a)
	return a

func _verkleidung(eltern: Node3D,punkte: PackedVector3Array,farbe: String) -> void:
	var flaeche := SurfaceTool.new()
	flaeche.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,punkte.size()-1):
		for p: Vector3 in [punkte[0],punkte[i],punkte[i+1]]:
			flaeche.add_vertex(p)
	flaeche.generate_normals()
	var teil := MeshInstance3D.new()
	teil.mesh=flaeche.commit()
	teil.material_override=_material(farbe)
	teil.visibility_range_end=410
	eltern.add_child(teil)

func _wagen(index: int) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.name="Triebkopf%d"%index
	body.sync_to_physics=false
	add_child(body)
	var netz := SurfaceTool.new()
	netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ringe: Array=[]
	# Kopfmaske mit eingezogener Schürze und nach hinten geneigter Frontscheibe.
	for profil: Vector3 in [Vector3(-9.48,1.04,2.78),Vector3(-8.68,1.29,3.32),Vector3(-7.80,1.37,3.40),Vector3(8.93,1.37,3.40)]:
		var z := profil.x
		var b := profil.y
		var h := profil.z
		ringe.append([Vector3(-b*0.87,0.65,z),Vector3(b*0.87,0.65,z),Vector3(b,1.05,z),Vector3(b,h-0.24,z),Vector3(b*0.84,h,z),Vector3(-b*0.84,h,z),Vector3(-b,h-0.24,z),Vector3(-b,1.05,z)])
	for i in range(1,ringe.size()):
		for j in 8:
			var k := (j+1)%8
			for p: Vector3 in [ringe[i-1][j],ringe[i-1][k],ringe[i][k],ringe[i-1][j],ringe[i][k],ringe[i][j]]:
				netz.add_vertex(p)
	for ende: int in [0,3]:
		for i in range(1,7):
			for p: Vector3 in [ringe[ende][0],ringe[ende][i],ringe[ende][i+1]]:
				netz.add_vertex(p)
	netz.generate_normals()
	var haut := MeshInstance3D.new()
	haut.mesh=netz.commit()
	haut.material_override=_material("#e5e4d9")
	haut.visibility_range_end=410
	body.add_child(haut)
	_teil(body,Vector3(0,0.88,-9.49),Vector3(1.92,0.38,0.12),"#285488")
	_teil(body,Vector3(0,1.09,-9.58),Vector3(0.63,0.48,0.20),"#343a3c")
	_teil(body,Vector3(0,1.10,-9.73),Vector3(0.26,0.18,0.23),"#585c5b")
	var scheibe := _teil(body,Vector3(0,2.28,-9.53),Vector3(1.83,0.88,0.07),"#334850")
	scheibe.rotation.x=-0.08
	_teil(body,Vector3(0,1.77,-9.56),Vector3(1.64,0.24,0.05),"#293637")
	_anzeigen.append(_anzeige(body,Vector3(0,1.77,-9.595),PI,"",0.118,Color("#ffbf59")))
	_teil(body,Vector3(0,2.55,-9.51),Vector3(1.69,0.075,0.03),"#71919f")
	var wischer := _teil(body,Vector3(0.17,2.29,-9.595),Vector3(0.035,0.57,0.018),"#293637")
	wischer.rotation.z=0.57
	_teil(body,Vector3(0,2.88,-9.22),Vector3(0.19,0.14,0.055),"#f3e8c3")
	for seite: int in [-1,1]:
		# Abgerundeter Übergang der blauen Dachkante bis über die Scheinwerfer.
		for k in 3:
			var z: Array[float]=[-9.55,-9.35,-8.68,-7.8]
			var x: Array[float]=[0.96,1.13,1.31,1.38]
			var hoch: Array[float]=[2.69,2.86,3.13,3.18]
			var tief: Array[float]=[1.62,1.58,1.51,2.80]
			_verkleidung(body,PackedVector3Array([Vector3(seite*x[k],tief[k],z[k]),Vector3(seite*x[k+1],tief[k+1],z[k+1]),Vector3(seite*x[k+1],hoch[k+1],z[k+1]),Vector3(seite*x[k],hoch[k],z[k])]),"#2e5793")
		var leuchte := MeshInstance3D.new()
		var glas := SphereMesh.new()
		glas.radial_segments=12
		glas.rings=4
		leuchte.mesh=glas
		leuchte.scale=Vector3(0.145,0.145,0.043)
		leuchte.position=Vector3(seite*0.77,1.49,-9.55)
		leuchte.material_override=_material("#ffe7aa")
		body.add_child(leuchte)
		_teil(body,Vector3(seite*1.367,0.91,0.58),Vector3(0.022,0.20,16.60),"#285491")
		_teil(body,Vector3(seite*1.369,2.98,0.58),Vector3(0.026,0.39,16.60),"#30558d")
		var strebe := _teil(body,Vector3(seite*0.98,2.10,-9.51),Vector3(0.16,1.41,0.087),"#345888")
		strebe.rotation.z=-seite*0.06
		for j in 8:
			var z := -6.97+2.05*j
			var tuer := j==2 or j==6
			var x := seite*1.381
			if tuer:
				_teil(body,Vector3(x,1.78,z),Vector3(0.041,1.94,1.46),"#b9c7c9")
				_teil(body,Vector3(x*1.024,1.77,z),Vector3(0.026,1.75,0.032),"#334850")
			for halb: int in [-1,1]:
				var fenster_z := z+halb*(0.33 if tuer else 0.42)
				_teil(body,Vector3(x*1.016,2.25,fenster_z),Vector3(0.024,0.93,0.57 if tuer else 0.80),"#334850")
				_teil(body,Vector3(x*1.028,2.57,fenster_z),Vector3(0.012,0.13,0.54 if tuer else 0.77),"#617b85")
		_anzeige(body,Vector3(seite*1.42,2.97,-5.93),seite*PI/2,"Regionalbahn",0.18,Color.WHITE)
	for z: float in [-6.64,6.70]:
		_teil(body,Vector3(0,0.55,z),Vector3(2.41,0.56,2.35),"#3a3e40")
		for seite: int in [-1,1]:
			for versatz: float in [-0.78,0.78]:
				var rad := CylinderMesh.new()
				rad.top_radius=0.39
				rad.bottom_radius=0.39
				rad.height=0.13
				rad.radial_segments=12
				var m := MeshInstance3D.new()
				m.mesh=rad
				m.material_override=_material("#46494a")
				m.rotation.z=PI/2
				m.position=Vector3(seite*0.75,0.39,z+versatz)
				m.visibility_range_end=95
				body.add_child(m)
	_teil(body,Vector3(0,3.47,2.75),Vector3(1.67,0.17,3.24),"#929999")
	for z: float in [-5.7,-2.3,5.4]:
		_teil(body,Vector3(0,3.47,z),Vector3(1.44,0.14,1.30),"#9ca3a3")
		for j in 5:
			_teil(body,Vector3(0,3.55,z-0.46+j*0.23),Vector3(1.15,0.025,0.047),"#606c70")
	_teil(body,Vector3(0,1.96,9.24),Vector3(2.19,2.23,0.73),"#485053")
	for k in 4:
		_teil(body,Vector3(0,1.96,9.00+k*0.15),Vector3(2.27,2.28,0.042),"#353c3d")
	var form := CollisionShape3D.new()
	var kasten := BoxShape3D.new()
	kasten.size=Vector3(2.70,2.84,18.61)
	form.shape=kasten
	form.position=Vector3(0,1.95,-0.17)
	body.add_child(form)
	_beschriften()
	return body

func _beschriften() -> void:
	for anzeige in _anzeigen:
		anzeige.text="RB 69  Kaufering" if richtung>0 else "RB 69  Landsberg"
