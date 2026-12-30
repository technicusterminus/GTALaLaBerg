extends Node3D
## Sichtbare Schadensstufen für Verkehr und Spielerwagen.
static func aktualisiere(wagen: Node3D, karosse: MeshInstance3D, vorne: Vector3, leben: float) -> void:
	if karosse==null or leben>55: return
	if not wagen.has_node("Qualm"): Einschuss.rauch(wagen,vorne)
	if leben>0 or wagen.has_meta("wrack"): return
	wagen.set_meta("wrack",true)
	wagen.get_tree().call_group("welt","alarm",true,wagen.global_position)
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
		rest.tween_interval(48.0)
		rest.tween_property(qualm,"emitting",false,0.0)
		rest.tween_interval(4.0)
		rest.tween_callback(qualm.queue_free)

static func _explosion(wagen:Node3D,karosse:MeshInstance3D,quad:QuadMesh) -> void:
	if not is_instance_valid(karosse): return
	wagen.set_meta("explodiert",true)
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
	var blitz:=OmniLight3D.new()
	wagen.add_child(blitz)
	blitz.position=Vector3.UP*1.6
	blitz.light_color=Color("ffb151")
	blitz.omni_range=19
	blitz.light_energy=38
	var t:=blitz.create_tween()
	t.tween_property(blitz,"light_energy",0,0.61)
	t.tween_callback(blitz.queue_free)
	explosion.finished.connect(explosion.queue_free)
	Ton.einmal(wagen.get_tree(),"SFX_Panzer_Schuss",wagen.global_position,2,0.67)
	Kamera.erschuettere(wagen.global_position,1.0,wagen.get_viewport().get_camera_3d())
	_truemmer(wagen,karosse)
	_brandfleck(wagen)
	_nachbrand(wagen,quad)
	if wagen is Auto: wagen.apply_central_impulse(Vector3.UP*wagen.mass*2.7)
	for n:Node3D in wagen.get_tree().get_nodes_in_group("verletzbar"):
		if n==wagen:continue
		var d:=n.global_position-wagen.global_position
		if d.length()<6.8 and n.has_method("verletze"):
			n.verletze(85.0*(1.0-d.length()/6.8),d.normalized(),Schaden.Art.SPRENGUNG)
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


## Blechteile, Glas und Kleinkram fliegen davon (Motorhaube, Tueren, Raeder sind zu viel fuer
## jeden Wagen; ein Dutzend Brocken reicht fuer den Eindruck). Nach 30 s raeumt die Stadt auf.
static func _truemmer(wagen:Node3D,karosse:MeshInstance3D) -> void:
	var welt := wagen.get_tree().current_scene
	if welt == null: return
	var lack := StandardMaterial3D.new()
	lack.albedo_color=Color("#2c2925")
	lack.metallic=0.6
	lack.roughness=0.7
	var box := karosse.mesh.get_aabb() if karosse.mesh else AABB(Vector3(-2,0,-1),Vector3(4,1.4,2))
	for i in 12:
		var k := RigidBody3D.new()
		k.collision_layer=0
		k.collision_mask=1
		k.mass=4.0+i
		var m := MeshInstance3D.new()
		var form := BoxMesh.new()
		var gross := 0.18+0.5*fmod(i*0.618,1.0)
		form.size=Vector3(gross,0.04+0.05*(i%3),gross*0.7)
		form.material=lack
		m.mesh=form
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		k.add_child(m)
		var c := CollisionShape3D.new()
		var cs := BoxShape3D.new()
		cs.size=form.size
		c.shape=cs
		k.add_child(c)
		welt.add_child(k)
		var lage := box.position+box.size*Vector3(fmod(i*0.37,1.0),0.7,fmod(i*0.71,1.0))
		k.global_position=karosse.global_transform*lage
		var weg := Vector3(cos(i*2.4),0,sin(i*2.4))
		k.apply_central_impulse((weg*randf_range(3.0,8.0)+Vector3.UP*randf_range(6.0,12.0))*k.mass)
		k.apply_torque_impulse(Vector3(randf()-0.5,randf()-0.5,randf()-0.5)*k.mass*4.0)
		var ende := k.create_tween()
		ende.tween_interval(30.0)
		ende.tween_callback(k.queue_free)


## Russiger Brandfleck auf dem Asphalt unter dem Wrack (bleibt zwei Minuten).
static func _brandfleck(wagen:Node3D) -> void:
	var welt := wagen.get_tree().current_scene
	if welt == null: return
	var bild := Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var r := Vector2(x-31.5,y-31.5).length()/31.5
			var zacken := 0.12*sin(atan2(y-31.5,x-31.5)*7.0)+0.06*sin(x*1.7+y*0.9)
			var a := clampf(1.0-smoothstep(0.35+zacken,1.0,r),0.0,1.0)*0.85
			bild.set_pixel(x,y,Color(0.035,0.03,0.028,a))
	var fleck := Decal.new()
	fleck.texture_albedo=ImageTexture.create_from_image(bild)
	fleck.size=Vector3(6.5,3.0,6.5)
	fleck.cull_mask=1
	welt.add_child(fleck)
	fleck.global_position=wagen.global_position
	fleck.rotation.y=randf()*TAU
	var t := fleck.create_tween()
	t.tween_interval(110.0)
	t.tween_property(fleck,"modulate",Color(1,1,1,0),10.0)
	t.tween_callback(fleck.queue_free)


## Das ausgebrannte Wrack brennt noch eine Weile klein weiter und qualmt schwarz.
static func _nachbrand(wagen:Node3D,quad:QuadMesh) -> void:
	var glut := CPUParticles3D.new()
	glut.amount=26
	glut.lifetime=0.9
	glut.direction=Vector3.UP
	glut.spread=25
	glut.initial_velocity_min=0.4
	glut.initial_velocity_max=1.4
	glut.gravity=Vector3(0.3,1.6,0)
	glut.scale_amount_min=0.3
	glut.scale_amount_max=0.75
	glut.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	glut.emission_box_extents=Vector3(1.1,0.1,0.6)
	var farben := Gradient.new()
	farben.offsets=PackedFloat32Array([0.0,0.4,1.0])
	farben.colors=PackedColorArray([Color(1,0.62,0.16,0.85),Color(0.9,0.22,0.03,0.6),Color(0.1,0.03,0,0)])
	glut.color_ramp=farben
	glut.mesh=quad
	wagen.add_child(glut)
	glut.position=Vector3.UP*0.9
	glut.emitting=true
	var schein := OmniLight3D.new()
	schein.light_color=Color("#ff7a26")
	schein.omni_range=9.0
	schein.light_energy=3.0
	schein.position=Vector3.UP*1.4
	wagen.add_child(schein)
	var ende := glut.create_tween()
	ende.tween_interval(40.0)
	ende.tween_property(glut,"emitting",false,0.0)
	ende.parallel().tween_property(schein,"light_energy",0.0,4.0)
	ende.tween_interval(1.2)
	ende.tween_callback(glut.queue_free)
	ende.tween_callback(schein.queue_free)
	# Der Qualm aus dem Motorraum zieht jetzt schwarz und laenger.
	var qualm := wagen.get_node_or_null("Qualm") as CPUParticles3D
	if qualm != null:
		qualm.color=Color(0.12,0.11,0.1,0.8)
		qualm.amount=maxi(qualm.amount,40)
