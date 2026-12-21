extends Node3D
## Bgm.-Dr.-Hartmann-Straße 102, OSM way 107666962.
## Lokales +Z zeigt von der Terrassentür auf den gepflasterten Gartenweg.
const HOF := preload("res://scripts/frieda_weber.gd")
const FELL := Color("#c18352")
const MILCH := Color("#fff1d7")
const ZIMT := Color("#804122")
const ROSA := Color("#d48179")
const DUNKEL := Color("#27191c")
var pfad := PackedVector3Array()
var katze := Node3D.new()
var rumpf := Node3D.new()
var kopf := Node3D.new()
var augen := Node3D.new()
var beine: Array[Node3D] = []
var schweif: Array[Node3D] = []
var zeit := 0.0
var weg := 0.0
var _takt := 0.0
var _dreiecke := SurfaceTool.new()
var _index := 0
var _stoff := StandardMaterial3D.new()


func _ready() -> void:
	name = "Hauskatze102"
	add_child(katze)
	katze.add_child(rumpf)
	rumpf.add_child(kopf)
	kopf.add_child(augen)
	set_process(false)


func _physics_process(_delta: float) -> void:
	var hof := get_parent() as HOF
	if hof._frames<3:
		return
	var front: Vector4 = HOF.FRONTEN[0]
	var a := Vector2(front.x,front.y)
	var b := Vector2(front.z,front.w)
	var m := (a+b)*0.5
	var basis := Basis(Vector3.UP,-a.direction_to(b).angle())
	var tuer := a.distance_to(b)*0.21
	var achse := Transform3D(basis,Vector3(m.x,0,m.y))
	for i in range(1,8):
		var p := hof._gartenpunkt(achse,tuer-0.36,0.63+i*0.41)
		if not p.is_finite():
			pfad.clear()
			return
		pfad.append(p+Vector3.UP*0.034)
	transform = Transform3D(basis,pfad[0])
	for i in pfad.size():
		pfad[i] = transform.affine_inverse()*pfad[i]
	set_physics_process(false)
	set_process(true)


# Ellipsoide mit durchgehenden Normalen. Pro beweglichem Teil nur ein Netz.
func _form(p: Vector3, r: Vector3, ton: Color, dreh := Basis.IDENTITY, ohr := false) -> void:
	var ringe := 16 if r.length()>0.045 else 9
	var n := ringe*2
	var start := _index
	_index += (ringe+1)*n
	for j in ringe+1:
		var b := PI*(float(j)/ringe-0.5)
		for i in n:
			var a := i*TAU/n
			var u := Vector3(cos(a)*cos(b),sin(b),sin(a)*cos(b))
			var v := u
			if ohr:
				v.x *= 0.56-0.52*u.y
				v.z *= 0.74-0.38*u.y
			_dreiecke.set_normal(dreh*(u/r).normalized())
			var fell:=ton
			if ton==FELL:
				var ort:=p+dreh*(v*r)
				var streifen:=smoothstep(0.72,0.94,sin(ort.z*119+sin(ort.x*47)+u.y*2.7))
				fell=ton.lerp(ZIMT,streifen*0.52*smoothstep(-0.2,0.5,u.y))
				fell=fell.lerp(MILCH,smoothstep(0.61,1.0,-u.y)*0.45)
			_dreiecke.set_color(fell.darkened(0.08*(1.0-u.y)).srgb_to_linear())
			_dreiecke.add_vertex(p+dreh*(v*r))
	for j in ringe:
		for i in n:
			var a := start+j*n+i
			var b := start+j*n+(i+1)%n
			for k in [a,b,a+n,b,b+n,a+n]:
				_dreiecke.add_index(k)


func _netz(eltern: Node3D) -> void:
	var teil := MeshInstance3D.new()
	teil.mesh = _dreiecke.commit()
	teil.material_override = _stoff
	eltern.add_child(teil)
	_index = 0
	_dreiecke = SurfaceTool.new()
	_dreiecke.begin(Mesh.PRIMITIVE_TRIANGLES)


func _baue() -> void:
	_stoff.vertex_color_use_as_albedo = true
	_stoff.roughness = 0.85
	_stoff.cull_mode = BaseMaterial3D.CULL_DISABLED
	_dreiecke.begin(Mesh.PRIMITIVE_TRIANGLES)
	_form(Vector3.ZERO,Vector3(0.065,0.073,0.161),FELL)
	_form(Vector3(0,-0.022,0.092),Vector3(0.055,0.059,0.071),MILCH)
	_form(Vector3(0,0.045,0.111),Vector3(0.055,0.071,0.059),FELL)
	for j in 4:
		_form(Vector3(0,0.024,-0.094+j*0.044),Vector3(0.063,0.049,0.011),ZIMT)
	_netz(rumpf)
	kopf.position = Vector3(0,0.107,0.142)
	_form(Vector3.ZERO,Vector3(0.078,0.070,0.068),FELL)
	_form(Vector3(0,-0.038,0.031),Vector3(0.052,0.032,0.038),MILCH)
	for s: float in [-1,1]:
		var neigung := Basis(Vector3.BACK,-s*0.33)
		_form(Vector3(s*0.052,0.058,-0.009),Vector3(0.041,0.051,0.021),FELL,neigung,true)
		_form(Vector3(s*0.053,0.063,0.002),Vector3(0.028,0.035,0.014),ROSA,neigung,true)
		_form(Vector3(s*0.018,-0.023,0.061),Vector3(0.024,0.017,0.020),MILCH)
		_form(Vector3(s*0.019,0.052,0.040),Vector3(0.005,0.022,0.007),ZIMT,Basis(Vector3.RIGHT,-0.48))
		for j in 3:
			_form(Vector3(s*0.068,-0.020-j*0.007,0.066),Vector3(0.045,0.00075,0.0008),MILCH,Basis(Vector3.BACK,s*(0.09-j*0.085)))
	_form(Vector3(0,-0.013,0.080),Vector3(0.010,0.006,0.005),ROSA)
	_netz(kopf)
	augen.position.y = 0.010
	for s: float in [-1,1]:
		var p := Vector3(s*0.032,0,0.060)
		_form(p,Vector3(0.013,0.012,0.008),DUNKEL)
		_form(p+Vector3(0,0,0.003),Vector3(0.011,0.010,0.007),Color("#9abe78"))
		_form(p+Vector3(0,0,0.010),Vector3(0.003,0.009,0.003),DUNKEL)
		_form(p+Vector3(-0.003,0.005,0.014),Vector3.ONE*0.003,MILCH)
	_netz(augen)
	for i in 4:
		var bein := Node3D.new()
		katze.add_child(bein)
		beine.append(bein)
		_form(Vector3(0,-0.038,0),Vector3(0.024,0.053,0.032) if i<2 else Vector3(0.032,0.055,0.047),FELL)
		_form(Vector3(0,-0.091,0),Vector3(0.016,0.053,0.016),MILCH)
		_form(Vector3(0,-0.136,0.009),Vector3(0.019,0.014,0.026),MILCH)
		_netz(bein)
	var eltern := rumpf
	for i in 9:
		var glied := Node3D.new()
		eltern.add_child(glied)
		glied.position = Vector3(0,0.025,-0.139) if i==0 else Vector3.UP*0.026
		var r := 0.015-i*0.00055
		_form(Vector3.UP*0.013,Vector3(r,0.022,r),MILCH if i==8 else (ZIMT if i%3==1 else FELL))
		_netz(glied)
		schweif.append(glied)
		eltern = glied


func _process(delta: float) -> void:
	_takt -= delta
	if _takt>0.0:
		return
	var kamera := get_viewport().get_camera_3d()
	if kamera==null:
		return
	visible = kamera.global_position.distance_squared_to(global_position)<38.0*38.0
	if not visible:
		_takt = 0.45
		return
	if beine.is_empty():
		_baue()
	var blick := katze.to_local(kamera.global_position)
	var nah := blick.length_squared()<3.3*3.3
	zeit += minf(delta,0.06)
	var phase := fmod(zeit,24.0)
	var hin := smoothstep(4.0,9.5,phase)
	var zurueck := smoothstep(15.0,20.5,phase)
	var s := 0.20+1.96*(hin-zurueck)
	var geht := clampf(absf(s-weg)/maxf(delta,0.001)*4.0,0.0,1.0) if weg>0 else 0.0
	weg = s
	var j := mini(5,floori(s/0.41))
	katze.position = pfad[j].lerp(pfad[j+1],s/0.41-j)
	katze.rotation.y = PI*(smoothstep(13.4,14.9,phase)-smoothstep(21.0,22.7,phase))
	var schritt := (hin+zurueck)*TAU*6.0
	rumpf.position.y = 0.155+0.002*sin(zeit*2.7)+geht*0.004*sin(schritt*2.0)
	for i in 4:
		var t := schritt+([0.0,PI,PI+0.45,0.45][i] as float)
		beine[i].position = Vector3(0.037 if i%2 else -0.037,0.15+geht*0.024*maxf(sin(t),0.0),(0.095 if i<2 else -0.097)-geht*0.065*cos(t))
	var gier := clampf(atan2(blick.x,blick.z),-0.86,0.86) if nah else 0.27*sin(zeit*1.52)
	kopf.rotation.y = lerp_angle(kopf.rotation.y,gier,1.0-exp(-delta*6.0))
	kopf.rotation.x = lerpf(kopf.rotation.x,-0.30 if nah else 0.08+0.13*sin(zeit*1.71),1.0-exp(-delta*5.0))
	augen.scale.y = smoothstep(0.01,0.19,absf(fmod(zeit,4.7)-2.8))*0.95+0.05
	for i in schweif.size():
		schweif[i].rotation.x = (-0.66+0.36*geht) if i==0 else 0.10+0.15*smoothstep(4.0,8.0,float(i))
		schweif[i].rotation.z = 0.063*sin(zeit*2.4-i*0.39)
