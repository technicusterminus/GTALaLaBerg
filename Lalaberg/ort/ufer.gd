extends Node3D
const Ring := preload("res://ort/ring.gd")
var zufall := RandomNumberGenerator.new()
var gruppe := {}
var vorlagen := {}
var schluesse := {}


func _ready() -> void:
	zufall.seed = 14056
	var licht := DirectionalLight3D.new()
	licht.rotation_degrees = Vector3(-34,-124,0)
	licht.light_energy = 0.73
	licht.light_color = Color("ffe0b0")
	licht.shadow_enabled = true
	licht.directional_shadow_max_distance = 145
	licht.shadow_bias = 0.045
	add_child(licht)
	var umwelt := WorldEnvironment.new()
	var himmel := Sky.new()
	var luft := ShaderMaterial.new()
	luft.shader = preload("res://ort/wolken.gdshader")
	himmel.sky_material = luft
	himmel.radiance_size = Sky.RADIANCE_SIZE_128
	var env := Environment.new()
	env.sky = himmel
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c2d0df")
	env.ambient_light_energy = 0.42
	env.fog_enabled = true
	env.fog_density = 0.0019
	env.fog_light_color = Color("adb9bc")
	env.fog_sky_affect = 0.03
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.94
	umwelt.environment = env
	add_child(umwelt)
	_teil("boden",Vector3(-250,-0.23,0),Vector3(730,0.4,1100),"6a714d")
	_teil("fluss",Vector3(141,-0.52,0),Vector3(56,0.3,1030),"40696a")
	_teil("wiese",Vector3(344,-0.42,0),Vector3(350,0.76,1040),"626e48")
	for i in 75:
		var winkel := TAU*i/75
		var dort := Vector3(cos(winkel)*432,-35,sin(winkel)*440)
		_teil("huegel",dort,Vector3(226,zufall.randf_range(112,184),239),"4f5c52",true)
	for i in 35:
		var m := (i+0.57)*Ring.LAENGE/35.0
		var k := -1.0 if i%2==0 else 1.0
		var aus := Ring.punkt(m,1.0)-Ring.mitte(m)
		var fuss := Ring.punkt(m,8.52*k)
		_teil("lampe",fuss+Vector3.UP*3.65,Vector3(0.13,7.3,0.13),"38454a")
		_teil("fuss",fuss+Vector3.UP*0.49,Vector3(0.26,0.98,0.26),"464952")
		_teil("arm",fuss+Vector3.UP*7.26-aus*k*0.78,Vector3(1.76,0.115,0.115),"38454a",false,Basis.looking_at(aus.cross(Vector3.UP)))
		_teil("licht",fuss+Vector3.UP*7.21-aus*k*1.6,Vector3(0.65,0.19,0.4),"455053")
		_teil("linse",fuss+Vector3.UP*7.1-aus*k*1.6,Vector3(0.57,0.051,0.34),"f8dca0")
	for i in 95:
		_baum(Vector3(zufall.randf_range(173,219),0,zufall.randf_range(-220,220)))
	for i in 19:
		_baum(Vector3(zufall.randf_range(110,112),0,i*16-146))
	for m: float in [1,17,28,47,85,101,149,186,211,235,284,334,399,420,814,875,899,926,938]:
		_baum(Ring.punkt(m,-9.6))
	for i in 48:
		_baum(Vector3(zufall.randf_range(-120,120),0,-212-zufall.randf_range(0,20)))
	for art in gruppe:
		var sammlung := MultiMesh.new()
		sammlung.transform_format = MultiMesh.TRANSFORM_3D
		sammlung.mesh = vorlagen[schluesse[art]]
		sammlung.instance_count = gruppe[art].size()
		for i in sammlung.instance_count:
			sammlung.set_instance_transform(i,gruppe[art][i])
		var gruppe3d := MultiMeshInstance3D.new()
		gruppe3d.multimesh = sammlung
		add_child(gruppe3d)


func _baum(fuss: Vector3) -> void:
	var h := zufall.randf_range(5.3,10.8)
	_teil("stamm",fuss+Vector3.UP*h*0.27,Vector3(0.29,h*0.56,0.28),"53463b")
	var typen := ["606e3d","475634","727b43","404c35","6c6d37"]
	var art := zufall.randi_range(0,4)
	for i in 21:
		var breite := h*zufall.randf_range(0.17,0.39)
		var versatz := Vector3(cos(i*2.4)*0.183,zufall.randf_range(0.5,0.78),sin(i*2.4)*0.18)*h
		if i==0:
			versatz = Vector3.UP*h*0.79
			breite = h*0.39
		var sorte := (art+i%2)%5
		_teil("krone%d"%sorte,fuss+versatz,Vector3(breite,breite*1.36,breite),typen[sorte],true,Basis(Vector3.FORWARD,zufall.randf_range(-0.74,0.74)))


func _teil(art: String,p: Vector3,m: Vector3,farbe: String,rund:=false,b:=Basis.IDENTITY) -> void:
	if not vorlagen.has(art):
		var form: PrimitiveMesh
		if rund:
			var blatt := SphereMesh.new()
			blatt.radial_segments = 8
			blatt.rings = 4
			blatt.height = 1.0
			form = blatt
		else:
			form = BoxMesh.new()
		var stoff := StandardMaterial3D.new()
		stoff.albedo_color = Color(farbe)
		stoff.roughness = 0.89
		if art.begins_with("krone"):
			var laub := ShaderMaterial.new()
			laub.shader = preload("res://ort/laub.gdshader")
			laub.set_shader_parameter("blatt",Color(farbe))
			form.material = laub
		else:
			form.material = stoff
		vorlagen[art] = form
	# Zusammenhängende Baumgruppen lassen sich als Ganzes ausblenden,
	# wenn ihre räumliche Zelle außerhalb des Blickfelds liegt.
	var feld := art
	if art.begins_with("krone") or art=="stamm":
		feld += "_%d_%d" % [floori(p.x/74.0),floori(p.z/74.0)]
	if not gruppe.has(feld):
		gruppe[feld] = []
		schluesse[feld] = art
	gruppe[feld].append(Transform3D(b*Basis.from_scale(m),p))
