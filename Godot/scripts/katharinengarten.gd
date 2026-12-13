extends RefCounted
## Schmale Vorgärten und Hausbäume. Beete in Fassadenkoordinaten, Höhe aus
## der tatsächlich geladenen Bodenform. Bepflanzung bleibt neben den Zugängen.
var _pflanzen := {}
var _beete: Array = []
var _blueten := SurfaceTool.new()
var _anzahl := 0

func _init() -> void:
	_blueten.begin(Mesh.PRIMITIVE_TRIANGLES)


func beet(haus: Node3D, links: float, rechts: float, tiefe: float, h: float, blume: String) -> void:
	_beete.append([haus,links,rechts,tiefe,h,blume])


func baum(haus: Node3D, x: float, z: float, h: float, art: String) -> void:
	_beete.append([haus,x,x,z,h,art])


func leer() -> bool:
	return _beete.is_empty()


func stelle(sektor: Node3D) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var garten := self # Bis zur Registrierung der Bodenformen behalten.
	var baumwelt := sektor.get_tree()
	await baumwelt.physics_frame
	await baumwelt.physics_frame
	if not is_instance_valid(sektor) or not sektor.is_inside_tree() or sektor.is_queued_for_deletion():
		return
	var raum := sektor.get_world_3d().direct_space_state
	var zufall := RandomNumberGenerator.new()
	zufall.seed = 13713
	for eintrag: Array in garten._beete:
		var haus: Node3D = eintrag[0]
		var links: float = eintrag[1]
		var rechts: float = eintrag[2]
		var tiefe: float = eintrag[3]
		var hoehe: float = eintrag[4]
		var sorte: String = eintrag[5]
		var ist_baum := links == rechts
		var anzahl := 1 if ist_baum else ceili((rechts-links)/0.49)
		for i in anzahl:
			var x := lerpf(links,rechts,(i+0.5)/anzahl)
			var z := tiefe if ist_baum else tiefe+zufall.randf_range(-0.065,0.065)
			var ort := haus.to_global(Vector3(x,0,z))
			var strahl := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*1.6,ort-Vector3.UP*1.65,1)
			var hit := raum.intersect_ray(strahl)
			if hit.is_empty() or hit.normal.y < 0.82 or Gras.auf_fahrbahn(sektor,hit.position):
				continue
			var p := sektor.to_local(hit.position)-Vector3.UP*0.055
			if ist_baum:
				var wuchs := sin(ort.x*3.91+ort.z*0.93)
				var breite := 0.76 if sorte=="Baum_Linde" else 0.79
				if sorte=="Baum_Birke":
					breite = 0.43
				elif sorte=="Baum_Fichte":
					breite = 0.51
				var d := hoehe*breite
				_modell(p,sorte,Vector3(d*(1.0+0.17*wuchs),hoehe,d*(0.91-0.11*wuchs)),x+2.31*wuchs)
				if hoehe>4.0:
					_grasrand(p,hit.normal,d)
				continue
			var h := hoehe*(0.94+0.17*sin(x*2.2))*zufall.randf_range(0.82,1.13)
			var b := clampf(h*1.22,0.69,1.0)
			_modell(p,"Strauch",Vector3(b,h,b*0.87),zufall.randf()*TAU)
			if not sorte.is_empty():
				for j in 11:
					var winkel := j*2.4
					var fuss := p+Vector3(cos(winkel)*b*0.34,h*0.66,sin(winkel)*b*0.34)
					var kopf := fuss+Vector3.UP*h*zufall.randf_range(0.23,0.45)
					_blume(fuss,kopf,Color(sorte).lightened(zufall.randf()*0.18))
	var gruppe := Node3D.new()
	gruppe.name = "Vorgärten Katharinenvorstadt"
	sektor.add_child(gruppe,true)
	for art: String in _pflanzen:
		const Staffel := preload("res://scripts/baumstaffel.gd")
		Staffel.stelle(gruppe,art,_gartenmodell(art),_pflanzen[art],175.0)
	if _anzahl > 0:
		_blueten.generate_normals()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var netz := Brueckenmodell.new()._modell(gruppe,_blueten.commit(),mat)
		netz.name = "Blüten im Vorgarten"
		netz.visibility_range_end = 48.0
		netz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# Nur bei den Gartenbäumen die Rinde ändern. Das gemeinsame GLB und
# die Blattmaterialien bleiben für alle anderen Stadtteile unverändert.
static var _baeume := {}


static func _gartenmodell(art: String) -> Mesh:
	if art=="Strauch":
		return Moebel.modell(art)
	if not _baeume.has(art):
		var netz := Moebel.modell(art).duplicate() as Mesh
		var rinde := ShaderMaterial.new()
		rinde.shader = preload("res://shader/gartenrinde.gdshader")
		rinde.set_shader_parameter("birke",art=="Baum_Birke")
		for i in netz.get_surface_count():
			if netz.surface_get_material(i) is BaseMaterial3D:
				netz.surface_set_material(i,rinde)
		_baeume[art] = netz
	return _baeume[art]


func _modell(p: Vector3, art: String, masse: Vector3, drehung: float) -> void:
	var netz := Moebel.modell(art)
	if not netz:
		return
	var box := netz.get_aabb()
	var basis := Basis(Vector3.UP,drehung).scaled_local(masse/box.size)
	var fuss := box.get_center()-Vector3.UP*box.size.y*0.5
	if not _pflanzen.has(art):
		_pflanzen[art] = []
	_pflanzen[art].append(Transform3D(basis,p-basis*fuss))


# Ungemähte Halme um den Stamm, gemeinsam mit den Blüten gebündelt.
func _grasrand(p: Vector3, normal: Vector3, breite: float) -> void:
	var radius := clampf(breite*0.053,0.17,0.38)
	for i in 96:
		var a := i*2.39996
		var r := Vector3(cos(a),0,sin(a))
		var fuss := r*radius*(0.69+0.81*float(i)/96.0)
		fuss.y = -fuss.dot(normal)/normal.y
		fuss += p+Vector3.UP*0.039
		for j in 4:
			var richtung := r.rotated(Vector3.UP,j*1.61)
			var halb := richtung.cross(Vector3.UP)*0.009
			var hoch := 0.104+0.047*sin(a+3.31*j)
			_blueten.set_color(Color(0.032,0.046,0.009))
			_blueten.add_vertex(fuss-halb)
			_blueten.add_vertex(fuss+halb)
			_blueten.set_color(Color(0.155,0.244,0.048).lerp(Color(0.38,0.33,0.089),0.5+0.5*cos(a)))
			_blueten.add_vertex(fuss+richtung*0.056+Vector3.UP*hoch)
			_anzahl += 1


func _blume(fuss: Vector3, kopf: Vector3, ton: Color) -> void:
	_anzahl += 1
	_blueten.set_color(Color("#638145"))
	_blueten.add_vertex(fuss-Vector3.RIGHT*0.007)
	_blueten.add_vertex(fuss+Vector3.RIGHT*0.007)
	_blueten.add_vertex(kopf)
	for i in 6:
		var richtung := Vector3(cos(i*TAU/6.0),0.48,sin(i*TAU/6.0))
		var a := kopf+richtung*0.044
		var b := richtung.cross(Vector3.UP)*0.020
		_blueten.set_color(ton.darkened(0.17))
		_blueten.add_vertex(kopf)
		_blueten.set_color(ton)
		_blueten.add_vertex(a-b)
		_blueten.add_vertex(a+b)


static func kalk(haus: Node3D, farbe: String, traufe: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shader/vorstadtputz.gdshader")
	mat.set_shader_parameter("struktur",preload("res://texturen/putz.jpg"))
	mat.set_shader_parameter("haus",haus.global_transform.affine_inverse())
	mat.set_shader_parameter("farbe",Color(farbe))
	mat.set_shader_parameter("traufe",traufe)
	return mat
