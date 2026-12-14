extends RefCounted
## Kleine Gruppen zwischen Gehwegen, Grundstücken und Straßenbäumen.
## Der Standort wird aus dem Grünraster und dem Belag der fertigen Stadt gelesen.
static var breslauer: Image
var rasen: Gras
var wiese: Dictionary
var hart: Dictionary
var lagen: Array[Transform3D] = []
var busch: Mesh
var box: AABB
var belegt := {}
var stauden := {}
var rng := RandomNumberGenerator.new()


func _init(gras: Gras, sektor: Node3D) -> void:
	rasen = gras
	if breslauer==null:
		breslauer = preload("res://daten/texturen/breslauer_freiflaechen.tga").get_image()
		if breslauer.is_compressed():
			breslauer.decompress()
	wiese = sektor.get_meta(&"wiesenraster",{})
	hart = sektor.get_meta(&"harte_bodenflaechen",{})
	busch = Moebel.modell("Strauch")
	if busch:
		box = busch.get_aabb()


func _boden(p: Vector2, referenz: float) -> float:
	var zelle := Vector2i(floori(p.x/Gras.ZELLE),floori(p.y/Gras.ZELLE))
	if not wiese.has(zelle) or Gras._hauszugang(p) or rasen._gemalt_hart(p):
		return NAN
	# In der Breslauer sind die Radwege und Parkbuchten auf das Gelände gemalt.
	var d := p-Vector2(-1456.30,0.80)
	var uv := Vector2(d.dot(Vector2(0.868745,-0.495259))+47,d.dot(Vector2(0.495259,0.868745))+7)/Vector2(103,926)
	if uv.x>=0 and uv.y>=0 and uv.x<1 and uv.y<1:
		var farbe := breslauer.get_pixelv(Vector2i(uv*Vector2(breslauer.get_size())))
		if farbe.a>0.35 and (farbe.g<farbe.r+0.045 or farbe.g<farbe.b):
			return NAN
	var gruen = Gras._hoehe(wiese[zelle],p)
	if gruen==null or absf(gruen[0]-referenz)>0.68:
		return NAN
	var decke = Gras._hoehe(hart.get(zelle,[]),p)
	if decke!=null and decke[0]>=gruen[0]-0.25:
		return NAN
	return gruen[0]


func pflanze(achse: Vector2, quer: Vector2, y: float, klasse: int) -> void:
	if not busch or wiese.is_empty() or not rasen:
		return
	rng.seed = hash(achse)
	if rng.randf()<0.24:
		return
	var entlang := Vector2(quer.y,-quer.x)
	var seite := 1.0 if rng.randf()<0.5 else -1.0
	var weit := 7.6 if klasse<=1 else 5.9
	var ort := Vector2.ZERO
	var boden := NAN
	for abstand: float in [weit,weit+2.0,-weit,-weit-2.4,weit+4.2]:
		ort = achse + quer*seite*abstand
		boden = _boden(ort,y)
		if is_finite(boden):
			break
	if not is_finite(boden):
		return
	var frei := Vector2i(floori(ort.x/4),floori(ort.y/4))
	if belegt.has(frei):
		return
	belegt[frei] = true
	var h := rng.randf_range(0.38,0.89)
	var ton: Color = [Color("#fff4d9"),Color("#edb854"),Color("#ae8acb"),Color("#cc6e80")][rng.randi_range(0,3)]
	var zahl := rng.randi_range(3,6)
	for j in zahl:
		var t := float(j)/(zahl-1)
		var p := ort+entlang*(j-0.5*zahl)*0.81+quer*(0.42*sin(t*4.3))
		var fuss := _boden(p,boden)
		if not is_finite(fuss) or not is_finite(_boden(p+entlang*0.5,fuss)) or not is_finite(_boden(p-entlang*0.5,fuss)) or not is_finite(_boden(p+quer*0.48,fuss)) or not is_finite(_boden(p-quer*0.48,fuss)):
			continue
		var hoch := h*(0.53+0.55*sin(t*PI))*rng.randf_range(0.85,1.19)
		var groesse := Vector3(rng.randf_range(0.86,1.29),hoch,rng.randf_range(0.68,0.99))
		var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(groesse/box.size)
		var mitte := box.get_center()-Vector3.UP*box.size.y*0.5
		var pos := Vector3(p.x,fuss-0.055,p.y)
		if preload("res://scripts/rueckweg.gd").im_lichtraum(pos,0.75):
			continue
		lagen.append(Transform3D(basis,pos-basis*mitte))
		if j%3!=0:
			_blueten(pos,hoch,ton)


func _blueten(pos: Vector3, h: float, farbe: Color) -> void:
	var k := Vector2i(floori(pos.x/70),floori(pos.z/70))
	if not stauden.has(k):
		stauden[k] = []
	var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(1,h,1))
	stauden[k].append([Transform3D(basis,pos),farbe.srgb_to_linear()])


# Ein Blütenmodell für alle Sektoren, Wuchshöhe und Farbe je Instanz.
static var bluetenmesh: Mesh


static func _modell() -> Mesh:
	if bluetenmesh:
		return bluetenmesh
	var zufall := RandomNumberGenerator.new()
	zufall.seed = 893
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in 9:
		var r := sqrt(zufall.randf())
		var a := i*2.4
		var kopf := Vector3(cos(a)*0.39*r,(1.06-0.31*r*r),sin(a)*0.34*r)
		var fuss := kopf-Vector3.UP*0.53
		st.set_color(Color("#476331").srgb_to_linear())
		st.add_vertex(fuss-Vector3.RIGHT*0.012)
		st.add_vertex(fuss+Vector3.RIGHT*0.012)
		st.add_vertex(kopf)
		var ton := Color.WHITE.darkened(zufall.randf()*0.17)
		for j in 5:
			var b := a+j*TAU/5
			var quer := Vector3(cos(b),0,sin(b))*0.045
			var spitze := kopf+quer+Vector3.UP*0.023
			var halb := quer.cross(Vector3.UP)*0.48
			st.set_color(ton.darkened(0.19))
			st.add_vertex(kopf)
			st.set_color(ton)
			st.add_vertex(spitze-halb)
			st.add_vertex(spitze+halb)


	bluetenmesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bluetenmesh.surface_set_material(0,mat)
	return bluetenmesh


func stelle(sektor: Node3D) -> void:
	if lagen.is_empty():
		return
	var gruppe := Node3D.new()
	gruppe.name = "Strassenbeete"
	sektor.add_child(gruppe)
	Moebel.stelle_modelle(gruppe,{"Strauch":lagen},125.0)
	for feld: Array in stauden.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _modell()
		mm.instance_count = feld.size()
		for i in feld.size():
			mm.set_instance_transform(i,feld[i][0])
			mm.set_instance_color(i,feld[i][1])
		var pflanzen := MultiMeshInstance3D.new()
		pflanzen.multimesh = mm
		pflanzen.visibility_range_end = 83
		pflanzen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gruppe.add_child(pflanzen)
	if "--saumprobe" in OS.get_cmdline_user_args():
		print("SAUM ",sektor.name," Gruppen=",belegt.size()," Sträucher=",lagen.size())
