extends Node
## Freileitungen auf Holzmasten entlang ländlicher Straßen. Die Trassen stammen aus
## Tools/baue_freileitungen.py. Die Mastspitze richtet sich nach der Straßenhöhe, damit Leitungen
## auch über Sektorgrenzen zusammenpassen. Ein Feld hängt nur, wenn seine beiden Masten stehen.

const HOCH := 7.4                 ## Mastspitze über der Straße
const SICHT := 330.0
const HALTER := [Vector2(-0.19,-0.16),Vector2(0.19,-0.30),Vector2(-0.19,-0.52),Vector2(0.19,-0.66)]
const DURCHHANG := 0.85           ## bei 42 m Spannweite

var stadt: Stadt
var auftraege_aktiv := 0
var masten := {}                  ## Vector2i(Trasse, Nummer) -> {"spitze", "quer", "knoten"}
var felder := {}                  ## Vector2i(Trasse, Nummer) -> MeshInstance3D der Leitung danach
var _trassen: Array = []
var _orte := {}
var _spannung := {}               ## Mast -> Zeit des letzten Stoßes
static var _netze := {}
static var _seil: ShaderMaterial


func _ready() -> void:
	if stadt == null:
		return
	var plan = JSON.parse_string(FileAccess.get_file_as_string("res://strecke/freileitungen.json"))
	if plan == null:
		push_warning("strecke/freileitungen.json fehlt: Tools/baue_freileitungen.py ausführen")
		return
	_trassen = plan.trassen
	for t in _trassen.size():
		for i in _trassen[t].size():
			var k := stadt.sektor_an(_ort(t,i))
			if not _orte.has(k):
				_orte[k] = []
			_orte[k].append(Vector2i(t,i))
	stadt.sektor_bereit.connect(_sektor_bereit)


## Ort neben der Straße, y ist die Höhe der Fahrbahn.
func _ort(t: int, i: int) -> Vector3:
	var m: Array = _trassen[t][i]
	return Vector3(m[0],m[2],m[1])


func _sektor_bereit(id: String) -> void:
	var wurzel := stadt.wurzel_von(id)
	if wurzel != null and _orte.has(wurzel.get_meta(&"index")):
		stadt.vormerken(wurzel,SICHT,_stelle.bind(wurzel))


func _lebt(wurzel) -> bool:
	return is_instance_valid(wurzel) and wurzel.is_inside_tree() and not wurzel.is_queued_for_deletion()


func _stelle(wurzel: Node3D) -> void:
	auftraege_aktiv += 1
	for i in 3:
		await get_tree().physics_frame
	if _lebt(wurzel):
		var halt := StaticBody3D.new()
		halt.name = "Leitungsmasten"
		wurzel.add_child(halt)
		var liste: Array = _orte[wurzel.get_meta(&"index")]
		for m: Vector2i in liste:
			_mast(wurzel,halt,m)
		for m: Vector2i in liste:
			_spanne(m)
			_spanne(m-Vector2i(0,1))
	auftraege_aktiv -= 1


func _richtung(m: Vector2i) -> Vector3:
	var a := _ort(m.x,maxi(m.y-1,0))
	var b := _ort(m.x,mini(m.y+1,_trassen[m.x].size()-1))
	return (b-a).slide(Vector3.UP).normalized()


func _mast(wurzel: Node3D, halt: StaticBody3D, m: Vector2i) -> void:
	masten.erase(m)
	var p := _ort(m.x,m.y)
	var raum := wurzel.get_world_3d().direct_space_state
	var t := raum.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*30.0,p-Vector3.UP*8.0,1))
	if t.is_empty() or t.normal.y < 0.85 or absf(t.position.y-p.y) > 2.2:
		return _entfaellt(m,p,"Boden %.1f" % (99.0 if t.is_empty() else t.position.y-p.y))
	var fuss: Vector3 = t.position
	for w in 8:
		if Gras.auf_fahrbahn(wurzel,fuss+Vector3(cos(w*PI*0.25),0,sin(w*PI*0.25))*0.8):
			return _entfaellt(m,p,"Fahrbahn")
	var form := CylinderShape3D.new()
	form.radius = 0.55
	form.height = 6.4
	var frage := PhysicsShapeQueryParameters3D.new()
	frage.shape = form
	frage.transform.origin = fuss+Vector3.UP*4.0
	var im_weg := raum.intersect_shape(frage,1)
	if not im_weg.is_empty():
		return _entfaellt(m,p,str(im_weg[0].collider.name))
	var laengs := _richtung(m)
	var quer := laengs.cross(Vector3.UP)
	var hoch := p.y+HOCH-fuss.y
	var inst := MeshInstance3D.new()
	inst.name = "Holzmast_%d_%d" % [m.x,m.y]
	inst.mesh = netz("Mast")
	# Nur der Schaft wird länger, die Halter hängen in fester Größe an der Spitze.
	inst.transform = Transform3D(Basis(quer,Vector3.UP,-laengs),Vector3(fuss.x,p.y+HOCH,fuss.z))
	inst.visibility_range_end = SICHT
	wurzel.add_child(inst)
	var ende: float = 1.0 if m.y == 0 else (-1.0 if m.y == _trassen[m.x].size()-1 else 0.0)
	if ende != 0.0:
		# Endmasten stützt eine Strebe gegen den Zug der Leitung.
		var strebe := MeshInstance3D.new()
		strebe.mesh = netz("Strebe")
		strebe.basis = Basis(Vector3.UP,0.0 if ende > 0.0 else PI)
		strebe.visibility_range_end = SICHT
		inst.add_child(strebe)
	var koerper := CollisionShape3D.new()
	var rohr := CylinderShape3D.new()
	rohr.radius = 0.13
	rohr.height = hoch
	koerper.shape = rohr
	koerper.position = fuss+Vector3.UP*hoch*0.5
	halt.add_child(koerper)
	# Ein Mast ohne Leitung bleibt weg, bis der Nachbar steht.
	inst.visible = false
	koerper.disabled = true
	masten[m] = {"spitze":inst.position,"quer":quer,"knoten":inst,"fuss":fuss,"koerper":koerper}


func _entfaellt(m: Vector2i, p: Vector3, grund: String) -> void:
	if "--detailorte" in OS.get_cmdline_user_args():
		print("MAST %d_%d fehlt bei %.1f,%.1f: %s" % [m.x,m.y,p.x,p.z,grund])


func _steht(m: Vector2i) -> bool:
	return masten.has(m) and is_instance_valid(masten[m].knoten) and not masten[m].knoten.is_queued_for_deletion()


## Vier Drähte vom Mast m zum nächsten.
func _spanne(m: Vector2i) -> void:
	var n := m+Vector2i(0,1)
	if not _steht(m) or not _steht(n):
		return
	if felder.has(m) and is_instance_valid(felder[m]):
		if felder[m].get_meta(&"nach") == masten[n].knoten:
			return
		felder[m].queue_free()
	var a: Dictionary = masten[m]
	var b: Dictionary = masten[n]
	var ursprung: Vector3 = a.spitze
	var punkte := PackedVector3Array()
	var tangenten := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var weite: float = a.spitze.distance_to(b.spitze)
	var hang := DURCHHANG*(weite/42.0)*(weite/42.0)
	for h: Vector2 in HALTER:
		var von: Vector3 = a.spitze+a.quer*h.x+Vector3.UP*h.y-ursprung
		var bis: Vector3 = b.spitze+b.quer*h.x+Vector3.UP*h.y-ursprung
		for i in 13:
			var s := i/12.0
			var bauch := 4.0*s*(1.0-s)
			var p := von.lerp(bis,s)-Vector3.UP*hang*bauch
			var d := (bis-von-Vector3.UP*hang*4.0*(1.0-2.0*s)).normalized()
			for seite: float in [-1.0,1.0]:
				punkte.append(p)
				tangenten.append(d)
				uv.append(Vector2(seite,bauch))
			if i < 12:
				var e := punkte.size()-2
				idx.append_array([e,e+1,e+3,e,e+3,e+2])
	var feld := []
	feld.resize(Mesh.ARRAY_MAX)
	feld[Mesh.ARRAY_VERTEX] = punkte
	feld[Mesh.ARRAY_NORMAL] = tangenten
	feld[Mesh.ARRAY_TEX_UV] = uv
	feld[Mesh.ARRAY_INDEX] = idx
	var netz_neu := ArrayMesh.new()
	netz_neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,feld)
	if _seil == null:
		_seil = ShaderMaterial.new()
		_seil.shader = preload("res://shader/leitung.gdshader")
	netz_neu.surface_set_material(0,_seil)
	var inst := MeshInstance3D.new()
	inst.name = "Leitung_%d_%d" % [m.x,m.y]
	inst.mesh = netz_neu
	inst.position = ursprung
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.visibility_range_end = SICHT
	inst.set_meta(&"nach",b.knoten)
	a.knoten.get_parent().add_child(inst)
	felder[m] = inst
	for e: Dictionary in [a,b]:
		e.knoten.visible = true
		e.koerper.disabled = false


# --- Netze -------------------------------------------------------------------------------

## Ursprung an der Mastspitze. Der Schaft reicht tief genug, um auch am Hang im Boden zu enden.
static func netz(art: String) -> Mesh:
	if _netze.has(art):
		return _netze[art]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var holz := Color("#5d4b3a")
	if art == "Mast":
		_schaft(st,Vector3(0,0,0),Vector3(0,-HOCH-2.6,0),0.085,0.135,holz)
		_schaft(st,Vector3(0,0.05,0),Vector3(0,0,0),0.02,0.10,Color("#6f7375"))
		for h: Vector2 in HALTER:
			var s := signf(h.x)
			_schaft(st,Vector3(s*0.07,h.y-0.09,0),Vector3(h.x,h.y-0.09,0),0.011,0.011,Color("#3c3d3e"))
			_schaft(st,Vector3(h.x,h.y-0.02,0),Vector3(h.x,h.y-0.10,0),0.011,0.011,Color("#3c3d3e"))
			_schaft(st,Vector3(h.x,h.y+0.035,0),Vector3(h.x,h.y-0.05,0),0.026,0.040,Color("#d9d6cb"))
	else:
		_schaft(st,Vector3(0,-1.1,-0.09),Vector3(0,-HOCH-1.6,-2.9),0.075,0.105,holz)
	var stoff := ShaderMaterial.new()
	stoff.shader = preload("res://shader/holzmast.gdshader")
	st.set_material(stoff)
	st.index()
	_netze[art] = st.commit()
	return _netze[art]


static func _schaft(st: SurfaceTool, oben: Vector3, unten: Vector3, r_oben: float, r_unten: float, farbe: Color) -> void:
	var achse := (oben-unten).normalized()
	var x := achse.cross(Vector3.FORWARD if absf(achse.z) < 0.9 else Vector3.RIGHT).normalized()
	var y := achse.cross(x)
	st.set_color(farbe)
	for i in 8:
		var a := x*cos(i*TAU/8.0)+y*sin(i*TAU/8.0)
		var b := x*cos((i+1)*TAU/8.0)+y*sin((i+1)*TAU/8.0)
		var ecken := [[oben,a,r_oben],[oben,b,r_oben],[unten,b,r_unten],[oben,a,r_oben],[unten,b,r_unten],[unten,a,r_unten]]
		for e: Array in ecken:
			st.set_normal(e[1])
			st.add_vertex(e[0]+e[1]*e[2])
		for e: Vector3 in [Vector3.ZERO,b*r_oben,a*r_oben]:
			st.set_normal(achse)
			st.add_vertex(oben+e)
