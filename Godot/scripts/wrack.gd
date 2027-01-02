extends Node3D
## Sichtbare Schadensstufen für Verkehr und Spielerwagen.
const Effekte := preload("res://scripts/effekte.gd")
const Druckwelle := preload("res://scripts/druckwelle.gd")
const Klaenge := preload("res://scripts/klaenge.gd")
static func aktualisiere(wagen: Node3D, karosse: MeshInstance3D, vorne: Vector3, leben: float) -> void:
	if karosse==null or leben>55: return
	if not wagen.has_node("Qualm"): Einschuss.rauch(wagen,vorne)
	if leben>0 or wagen.has_meta("wrack"): return
	wagen.set_meta("wrack",true)
	wagen.get_tree().call_group("welt","alarm",true,wagen.global_position)
	var brandherd := Effekte.haenge(wagen,"Flammen","motorbrand",vorne*1.45+Vector3.UP*0.62)
	if brandherd != null:
		_brenne(wagen,karosse,brandherd)
		return
	var licht := OmniLight3D.new()
	wagen.add_child(licht)
	licht.position=vorne+Vector3.UP*0.72
	licht.light_color=Color("#ff922c")
	licht.omni_range=8.0
	licht.light_energy=8.0
	var glimmen := licht.create_tween()
	glimmen.tween_property(licht,"light_energy",1.65,0.28)
	glimmen.tween_property(licht,"light_energy",0.0,3.8)
	glimmen.tween_callback(licht.queue_free)

	var flamme := CPUParticles3D.new()
	flamme.amount=42
	flamme.lifetime=0.7
	flamme.direction=Vector3.UP
	flamme.spread=35
	flamme.initial_velocity_min=0.5
	flamme.initial_velocity_max=1.8
	flamme.gravity=Vector3(0.4,1.8,0)
	flamme.scale_amount_min=0.26
	flamme.scale_amount_max=0.82
	var farben := Gradient.new()
	farben.offsets=PackedFloat32Array([0.0,0.35,0.75,1.0])
	farben.colors=PackedColorArray([Color(1,0.74,0.2,0.9),Color(1,0.29,0.025,0.85),Color(0.38,0.045,0.012,0.36),Color(0.1,0.04,0,0)])
	flamme.color_ramp=farben
	var bild := Image.create(32,32,false,Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			bild.set_pixel(x,y,Color(1,1,1,1.0-smoothstep(0.0,15.8,Vector2(x-15.5,y-15.5).length())))
	var m := StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo=true
	m.albedo_texture=ImageTexture.create_from_image(bild)
	m.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	var quad := QuadMesh.new()
	quad.size=Vector2(1.0,1.45)
	quad.material=m
	flamme.mesh=quad
	wagen.add_child(flamme)
	flamme.position=vorne+Vector3.UP*0.61
	flamme.emitting=true
	_knistern(wagen,5.2)
	var brand := flamme.create_tween()
	brand.tween_interval(4.0)
	brand.tween_callback(_explosion.bind(wagen,karosse,quad))
	brand.tween_interval(1.2)
	brand.tween_property(flamme,"emitting",false,0.0)
	brand.tween_interval(1.0)
	brand.tween_callback(flamme.queue_free)
	var qualm := wagen.get_node_or_null("Qualm")
	if qualm:
		var rest := qualm.create_tween()
		rest.tween_interval(15.0)
		rest.tween_property(qualm,"emitting",false,0.0)
		rest.tween_interval(4.0)
		rest.tween_callback(qualm.queue_free)

## Prasseln und Brausen, solange die Flammen stehen. Es schwillt an und klingt mit ihnen ab.
static func _knistern(wagen: Node3D, dauer: float) -> void:
	var p := Klaenge.schleife(wagen,"Feuer",-22.0,5.0,80.0)
	if p == null: return
	p.name = "Knistern"
	var t := p.create_tween()
	t.tween_property(p,"volume_db",0.0,1.6)
	t.tween_interval(dauer-1.6)
	t.tween_property(p,"volume_db",-45.0,2.5)
	t.tween_callback(p.queue_free)


## Ersatz ohne Effekseer.
static func _feuerball(wagen: Node3D, quad: QuadMesh) -> void:
	var explosion:=CPUParticles3D.new()
	explosion.one_shot=true
	explosion.amount=105
	explosion.explosiveness=0.94
	explosion.lifetime=1.35
	explosion.mesh=quad
	explosion.direction=Vector3.UP
	explosion.spread=89
	explosion.initial_velocity_min=2.8
	explosion.initial_velocity_max=7.8
	explosion.gravity=Vector3(0,-4,0)
	explosion.scale_amount_min=0.45
	explosion.scale_amount_max=1.75
	var g:=Gradient.new()
	g.offsets=PackedFloat32Array([0.0,0.23,0.56,1.0])
	g.colors=PackedColorArray([Color(1,1,0.78),Color(1,0.51,0.08),Color(1,0.15,0.02,0.7),Color(0,0,0,0)])
	explosion.color_ramp=g
	wagen.add_child(explosion)
	explosion.position=Vector3.UP*0.85
	explosion.restart()
	explosion.finished.connect(explosion.queue_free)


## Feuer im Motorraum, nach vier Sekunden geht der Tank hoch. Das Wrack brennt aus und qualmt noch eine Weile.
static func _brenne(wagen: Node3D, karosse: MeshInstance3D, brandherd: Node3D) -> void:
	brandherd.leuchte(Color("#ff922c"),9.0,2.6,0.72)
	_knistern(wagen,17.0)
	var rauch := Effekte.haenge(wagen,"Brandrauch","brandrauch",brandherd.position,true)
	var qualm := wagen.get_node_or_null("Qualm")
	var t := brandherd.create_tween()
	t.tween_interval(4.0)
	t.tween_callback(_explosion.bind(wagen,karosse,null))
	t.tween_interval(13.0)
	t.tween_callback(brandherd.aus)
	if rauch != null: t.parallel().tween_callback(rauch.aus)
	if qualm != null and qualm.has_method("aus"):
		var rest := qualm.create_tween()
		rest.tween_interval(34.0)
		rest.tween_callback(qualm.aus)


static func _explosion(wagen:Node3D,karosse:MeshInstance3D,quad:QuadMesh) -> void:
	if not is_instance_valid(karosse): return
	wagen.set_meta("explodiert",true)
	if not Effekte.explosion(wagen.get_tree(),wagen.global_position+Vector3.UP*0.3): _feuerball(wagen,quad)
	var blitz:=OmniLight3D.new()
	wagen.add_child(blitz)
	blitz.position=Vector3.UP*1.6
	blitz.light_color=Color("ffb151")
	blitz.omni_range=19
	blitz.light_energy=38
	var t:=blitz.create_tween()
	t.tween_property(blitz,"light_energy",0,0.61)
	t.tween_callback(blitz.queue_free)
	if wagen is Auto: wagen.apply_central_impulse(Vector3.UP*wagen.mass*2.7)
	# Die ausgeblendete Figur steht noch am Einsteigeort. Nur wer beim
	# Explodieren tatsächlich im Wrack sitzt, kommt ins Klinikum.
	var insasse := (wagen as Auto).fahrer as Spieler if wagen is Auto else null
	if insasse != null:
		insasse.verletze(150.0, Vector3.UP, Schaden.Art.SPRENGUNG)
	Druckwelle.zuende(wagen.get_tree(),wagen.global_position+Vector3.UP*0.6,115.0,7.0,[wagen])
	var metall := StandardMaterial3D.new()
	metall.albedo_color=Color("#413d37")
	metall.metallic=0.46
	metall.roughness=0.78
	metall.cull_mode=BaseMaterial3D.CULL_DISABLED
	karosse.material_override=metall
	var form := ArrayMesh.new()
	var box := karosse.mesh.get_aabb()
	for i in karosse.mesh.get_surface_count():
		var a := karosse.mesh.surface_get_arrays(i)
		var v: PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		for j in v.size():
			var p := v[j]
			var u := (p.x-box.position.x)/maxf(0.1,box.size.x)
			var knautsch := smoothstep(0.63,1.0,u)
			p.y = p.y*0.82+knautsch*(0.14+0.07*sin(8.0*p.z+19.0*p.x))
			p.x -= knautsch*box.size.x*0.085
			v[j]=p
		a[Mesh.ARRAY_VERTEX]=v
		form.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	if form.get_surface_count()>0: karosse.mesh=form
