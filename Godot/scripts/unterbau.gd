extends Node
## Gemauerter Unterbau unter Häusern, die am Hang sonst in der Luft hingen. Der Plan stammt aus
## Tools/baue_unterbau.py. Je Sektor ein Netz und ein Körper, beide hängen am Sektor.

const WERTE := 8   ## x1, z1, x2, z2, Oberkante, Unterkante 1, Unterkante 2, Art (1 Sturz, 2 ohne Pfeiler)
var stadt: Stadt
var auftraege_aktiv := 0
var stuecke := {}   ## Sektor -> Zahl der gestellten Stücke
var _plan := {}
static var _stoff: ShaderMaterial


func _ready() -> void:
	if stadt == null:
		return
	var plan = JSON.parse_string(FileAccess.get_file_as_string("res://strecke/unterbau.json"))
	if plan == null:
		push_warning("strecke/unterbau.json fehlt: Tools/baue_unterbau.py ausführen")
		return
	_plan = plan
	stadt.sektor_bereit.connect(_sektor_bereit)


func _sektor_bereit(id: String) -> void:
	var wurzel := stadt.wurzel_von(id)
	if wurzel != null and _plan.has(id):
		# Weit gefasst: Ein schwebendes Haus fällt am Hang auch aus der Ferne auf.
		stadt.vormerken(wurzel,1200.0,_stelle.bind(wurzel,id))


func _stelle(wurzel: Node3D, id: String) -> void:
	auftraege_aktiv += 1
	await get_tree().physics_frame
	if is_instance_valid(wurzel) and wurzel.is_inside_tree() and not wurzel.is_queued_for_deletion():
		_baue(wurzel,id)
	auftraege_aktiv -= 1


## Prüft Stichproben: Unter der Oberkante muss die Mauer im Weg stehen, unter einem Sturz bleibt frei.
func pruefe(id: String) -> Dictionary:
	var w: Array = _plan.get(id,[])
	var raum := stadt.get_world_3d().direct_space_state
	var aus := {"mauer":0,"loch":0,"durchfahrt":0,"versperrt":0}
	for i in range(0,w.size(),WERTE*5):
		var a := Vector3(w[i],w[i+4],w[i+1])
		var b := Vector3(w[i+2],w[i+4],w[i+3])
		var m := (a+b)*0.5
		var n := (b-a).normalized().cross(Vector3.UP)*0.2
		var sturz: bool = w[i+7] == 1
		m.y = w[i+5]-1.5 if sturz else a.y-0.15
		var frage := PhysicsRayQueryParameters3D.create(m+n,m-n,1)
		frage.hit_back_faces = true
		var treffer := raum.intersect_ray(frage)
		var im_weg: bool = not treffer.is_empty() and treffer.collider.name == "Unterbaukoerper"
		aus["durchfahrt" if sturz else "mauer"] += 1
		if sturz and im_weg:
			aus.versperrt += 1
		elif not sturz and treffer.is_empty():
			aus.loch += 1
	return aus


## Strebepfeiler alle 7 m an hohen Mauern, unten breiter als oben. Welche Seite außen liegt, ist
## nicht bekannt, deshalb steht er auf beiden. Innen sieht ihn niemand.
func _pfeiler(w: Array, i: int, a: Vector3, b: Vector3, t: Vector3, n: Vector3, u: float,
		pos: PackedVector3Array, normalen: PackedVector3Array, uv: PackedVector2Array) -> void:
	var tief: float = minf(w[i+5],w[i+6])
	var stelle := ceilf(u/7.0)*7.0-u
	if w[i+7] > 0 or a.y-tief < 7.6 or stelle >= a.distance_to(b):
		return
	var kopf := a+t*stelle+Vector3.DOWN*1.1
	var fuss := Vector3(kopf.x,tief,kopf.z)
	for s: float in [-1.0,1.0]:
		var o := n*s*0.30
		var g := n*s*(0.55+0.05*(kopf.y-tief))
		var x := t*0.45
		for flaeche: Array in [[kopf-x+o,kopf+x+o,fuss+x+g,fuss-x+g,n*s],[kopf+x,kopf+x+o,fuss+x+g,fuss+x,t],
				[kopf-x,kopf-x+o,fuss-x+g,fuss-x,-t],[kopf-x+Vector3.UP*0.3,kopf+x+Vector3.UP*0.3,kopf+x+o,kopf-x+o,(n*s+Vector3.UP).normalized()]]:
			for e: int in [0,1,2,0,2,3]:
				var p: Vector3 = flaeche[e]
				pos.append(p)
				normalen.append(flaeche[4])
				var entlang := t if absf(flaeche[4].dot(t)) < 0.5 else n
				uv.append(Vector2(p.dot(entlang),a.y-p.y))


func _baue(wurzel: Node3D, id: String) -> void:
	var w: Array = _plan[id]
	var pos := PackedVector3Array()
	var normalen := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in range(0,w.size(),WERTE):
		var a := Vector3(w[i],w[i+4],w[i+1])
		var b := Vector3(w[i+2],w[i+4],w[i+3])
		var c := Vector3(b.x,w[i+6],b.z)
		var d := Vector3(a.x,w[i+5],a.z)
		var t := (b-a).normalized()
		var n := t.cross(Vector3.UP)
		var u := Vector2(a.x,a.z).dot(Vector2(t.x,t.z))
		var u1 := u+a.distance_to(b)
		pos.append_array([a,b,c,a,c,d])
		uv.append_array([Vector2(u,0),Vector2(u1,0),Vector2(u1,a.y-c.y),Vector2(u,0),Vector2(u1,a.y-c.y),Vector2(u,a.y-d.y)])
		for j in 6:
			normalen.append(n)
		if w[i+7] == 1:
			# Untersicht des Sturzes, damit die Mauer von unten nicht hauchdünn aussieht.
			var s := n*0.30
			pos.append_array([d-s,c-s,c+s,d-s,c+s,d+s])
			for p: Vector3 in [d-s,c-s,c+s,d-s,c+s,d+s]:
				normalen.append(Vector3.DOWN)
				uv.append(Vector2(u,0.0))
		_pfeiler(w,i,a,b,t,n,u,pos,normalen,uv)
	var form := ConcavePolygonShape3D.new()
	form.backface_collision = true
	form.set_faces(pos)
	var koll := CollisionShape3D.new()
	koll.shape = form
	var koerper := StaticBody3D.new()
	koerper.name = "Unterbaukoerper"
	koerper.add_child(koll)
	wurzel.add_child(koerper)
	var felder := []
	felder.resize(Mesh.ARRAY_MAX)
	felder[Mesh.ARRAY_VERTEX] = pos
	felder[Mesh.ARRAY_NORMAL] = normalen
	felder[Mesh.ARRAY_TEX_UV] = uv
	var netz := ArrayMesh.new()
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,felder)
	if _stoff == null:
		_stoff = ShaderMaterial.new()
		_stoff.shader = preload("res://shader/unterbau.gdshader")
	netz.surface_set_material(0,_stoff)
	var inst := MeshInstance3D.new()
	inst.name = "Unterbau"
	inst.mesh = netz
	wurzel.add_child(inst)
	stuecke[id] = w.size()/WERTE
