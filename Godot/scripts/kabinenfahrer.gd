extends RefCounted
## Ein gemeinsames Netz pro Sitzposition und Kleidung, ohne laufendes Skelett.
static var _cache := {}
var _bau := SurfaceTool.new()
var _punkte := 0
var _formen: Array[Transform3D] = []
const DUNKEL := Color("20222a")
const Flotte := preload("res://scripts/lieferaufbau.gd")

static func netz(typ: String, variante: int, gast := false) -> ArrayMesh:
	var key := typ+str(variante)+("gast" if gast else "")
	if not _cache.has(key):
		_cache[key] = new()._figur(typ,variante,gast)
	return _cache[key]

# Gleiche Sitzachse wie die Vordersitze in Wagenmesh._innenraum. Der Kopf
# bleibt auch beim niedrigen Sportwagen unter dem ausgekleideten Dach.
static func kopfpunkt(typ: String, gast := false) -> Vector3:
	var seite := 1.0 if gast else -1.0
	if Flotte.TYPEN.has(typ):
		var d: Array = Flotte.TYPEN[typ]
		var sitz: float = {"city":0.323,"transporter":0.455,"lkw":0.515,"stadtbus":0.57}[typ]
		return Vector3(d[7]-1.108,d[6]+sitz,(d[1]+0.013)*0.405*seite)
	var p := Wagenmesh._profil(typ)
	var n: int = p.dach.size()-1
	var achse := clampi(roundi((p.windschutz[1]+p.heckscheibe[0])*0.5*n),0,n)
	var x: float = (0.5-p.windschutz[0])*p.laenge-_sitztiefe(typ)
	var k := clampi(roundi((0.5-x/p.laenge)*n),1,n-1)
	var dach := minf(p.dach[k-1],minf(p.dach[k],p.dach[k+1]))
	var y := minf(dach-0.23,p.gurt+(0.43 if typ=="bus" else 0.29))
	return Vector3(x,y,p.halbe_breite[achse]*0.405*seite)

static func _sitztiefe(typ: String) -> float:
	# In Limousine und Kombi sitzt der Fahrer aufrechter vor der B-Säule.
	if typ in ["limousine","kombi"]: return 0.975
	return 1.06 if typ=="sport" else 1.11

# In lokalen Sitzkoordinaten liegt der Drehpunkt an der Hüfte. Die gleichen
# Ellipsoide wie im Netz prüfen den Strahl, ohne zusätzliche Physikkörper.
static func schnitt(person: MeshInstance3D, von: Vector3, bis: Vector3) -> float:
	var lokal := person.global_transform.affine_inverse()
	var a := lokal*von
	var b := lokal*bis
	if person.mesh.get_aabb().intersects_segment(a,b)==null: return INF
	var naechster := INF
	for form: Transform3D in person.mesh.get_meta("koerper"):
		var start := form*a
		var delta := form.basis*(b-a)
		var laenge := delta.length_squared()
		if laenge<0.000001: continue
		var projektion := start.dot(delta)
		var wurzel := projektion*projektion-laenge*(start.length_squared()-1.0)
		if wurzel<0: continue
		var t := (-projektion-sqrt(wurzel))/laenge
		if t>=0 and t<=1: naechster=minf(naechster,t)
	return naechster

func _oval(ort: Vector3, r: Vector3, farbe: Color, basis := Basis.IDENTITY, n := 10) -> void:
	_formen.append(Transform3D(basis*Basis.from_scale(r),ort).affine_inverse())
	_bau.set_color(farbe.srgb_to_linear())
	for j in 7:
		var v := PI*(j/6.0-0.5)
		for i in n:
			var w := TAU*i/n
			var p := Vector3(cos(w)*cos(v),sin(v),sin(w)*cos(v))
			_bau.set_normal(basis*(p/r).normalized())
			_bau.add_vertex(ort+basis*(r*p))
	var offset := _punkte
	for j in 6:
		for i in n:
			var a := offset+j*n+i
			var b := offset+j*n+(i+1)%n
			for index in [a,b,a+n,b,b+n,a+n]: _bau.add_index(index)
	_punkte += n*7

func _arm(a: Vector3, b: Vector3, dicke: float, farbe: Color) -> void:
	var achse := Basis.looking_at(a.direction_to(b),Vector3.UP)
	_oval((a+b)*0.5,Vector3(dicke,dicke,a.distance_to(b)*0.61),farbe,achse,8)

const KOPF := Vector3(0,0.54,0)

func _figur(typ: String, nr: int, gast: bool) -> ArrayMesh:
	_bau.begin(Mesh.PRIMITIVE_TRIANGLES)
	var kopf := KOPF
	var haut := Color(["d19269","ab6946","e3ac86","ca8860"][nr])
	var stoff := Color(["336391","974538","377069","b98239"][nr])
	var haar := Color(["422b23","241d21","784628","484345"][nr])
	_oval(kopf-Vector3.UP*0.413,Vector3(0.135,0.304,0.221),stoff)
	_oval(kopf-Vector3.UP*0.139,Vector3(0.071,0.116,0.068),haut)
	_oval(kopf,Vector3(0.108,0.143,0.095),haut,Basis.IDENTITY,16)
	_oval(kopf+Vector3(-0.019,0.073,0),Vector3(0.119,0.096,0.106),haar)
	_oval(kopf+Vector3(-0.074,0.018,0),Vector3(0.054,0.108,0.093),haar)
	_oval(kopf+Vector3(0.103,-0.015,0),Vector3(0.024,0.031,0.019),haut)
	_oval(kopf+Vector3(0.097,-0.058,0),Vector3(0.005,0.006,0.032),Color("7a4036"))
	var rad := kopf+Vector3(0.409,-0.345,0)
	if not Flotte.TYPEN.has(typ):
		rad = kopf+Vector3(_sitztiefe(typ)-0.688,Wagenmesh._profil(typ).gurt-0.164-kopfpunkt(typ).y,0)
	for s in [-1,1]:
		_oval(kopf+Vector3(0.101,0.009,0.041*s),Vector3(0.009,0.008,0.014),DUNKEL)
		_oval(kopf+Vector3(0.099,0.032,0.04*s),Vector3(0.008,0.006,0.026),haar)
		_oval(kopf+Vector3(-0.014,0,0.094*s),Vector3(0.019,0.032,0.014),haut)
		var ellenbogen := kopf+Vector3(0.162,-0.44,0.232*s)
		var hand := rad+Vector3(0,0.064,0.152*s)
		if gast:
			ellenbogen = kopf+Vector3(0.044,-0.483,0.202*s)
			hand = kopf+Vector3(0.246,-0.568,0.063*s)
		_arm(kopf+Vector3(0,-0.249,0.156*s),ellenbogen,0.078,stoff)
		_arm(ellenbogen,hand,0.054,stoff)
		_oval(hand,Vector3(0.051,0.043,0.044),haut)
	var figur := _abschliessen()
	figur.set_meta("koerper",_formen)
	return figur


## Das Lenkrad bleibt stehen, wenn der Fahrer nach vorne kippt.
static func lenkrad() -> ArrayMesh:
	if not _cache.has("rad"):
		_cache["rad"] = new()._rad()
	return _cache["rad"]

func _rad() -> ArrayMesh:
	_bau.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rad := Vector3.ZERO
	for s in [-1,1]:
		_arm(rad,Vector3(0,0.064,0.152*s),0.019,DUNKEL)
	for i in 16:
		var w := TAU*i/16
		var v := w+TAU/16
		_arm(rad+Vector3(0,cos(w),sin(w))*0.17,rad+Vector3(0,cos(v),sin(v))*0.17,0.019,DUNKEL)
	_oval(rad,Vector3(0.04,0.07,0.079),DUNKEL)
	return _abschliessen()

func _abschliessen() -> ArrayMesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness=0.87
	mat.emission_enabled=true
	mat.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission=Color("8e8e8e")
	_bau.set_material(mat)
	return _bau.commit()
