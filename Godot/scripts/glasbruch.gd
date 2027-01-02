extends MultiMeshInstance3D
## Kleine unregelmäßige Glasplättchen. Ein gemeinsames Netz, keine
## Kollisionskörper. Der Wagen fährt weiter, die Splitter fliegen frei.
const ZAHL := 108
const RATE := 22050
static var _scherbe: ArrayMesh
static var _klang: AudioStreamWAV
var _start := PackedVector3Array()
var _flug := PackedVector3Array()
var _drall := PackedVector3Array()
var _groesse := PackedFloat32Array()
var _zeit := 0.0


static func neu(wagen: Node3D, ort: Vector3, normale: Vector3, richtung: Vector3) -> void:
	var wolke := new()
	wagen.get_tree().current_scene.add_child(wolke)
	wolke.top_level = true
	wolke.global_transform = Transform3D(Basis.IDENTITY,ort)
	var tempo: Vector3 = wagen.linear_velocity if wagen is Auto else wagen._geschwindigkeit
	wolke._splittere(normale,richtung,tempo)
	wolke.add_to_group("glassplitter")


static func _form() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var e := [Vector3(-0.49,-0.32,0),Vector3(-0.36,0.28,0),Vector3(0.13,0.49,0),Vector3(0.52,-0.18,0)]
	for i in 4:
		st.add_vertex(e[i])
		st.add_vertex(e[(i+1)%4])
		st.add_vertex(Vector3(0,0,0.058))
	st.generate_normals()
	var glas := StandardMaterial3D.new()
	glas.vertex_color_use_as_albedo = true
	glas.cull_mode = BaseMaterial3D.CULL_DISABLED
	glas.roughness = 0.08
	glas.metallic = 0.36
	glas.emission_enabled = true
	glas.emission = Color(0.6,0.87,1.0)
	glas.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	glas.emission_energy_multiplier = 0.54
	st.set_material(glas)
	return st.commit()


static func _klirren() -> AudioStreamWAV:
	# Ein kurzer Bruchimpuls, danach zeitlich versetzte, abklingende Splitter.
	var zufall := RandomNumberGenerator.new()
	zufall.seed = 1904
	var wellen := PackedFloat32Array()
	wellen.resize(int(RATE*0.68))
	for i in 35:
		var ab := 0 if i==0 else int(pow(zufall.randf(),1.8)*RATE*0.47)
		var ton := zufall.randf_range(1450,8850)*TAU/RATE
		var pegel := 0.83 if i==0 else zufall.randf_range(0.06,0.18)*(1.0-float(ab)/wellen.size())
		var abfall := 0.997 if i==0 else zufall.randf_range(0.996,0.9988)
		for j in mini(3600,wellen.size()-ab):
			wellen[ab+j] += pegel*(zufall.randf_range(-1,1) if i==0 else sin(ton*j))
			pegel *= abfall
	var daten := PackedByteArray()
	daten.resize(wellen.size()*2)
	for j in wellen.size(): daten.encode_s16(j*2,roundi(clampf(wellen[j],-1,1)*31600.0))
	var tonspur := AudioStreamWAV.new()
	tonspur.format = AudioStreamWAV.FORMAT_16_BITS
	tonspur.mix_rate = RATE
	tonspur.data = daten
	return tonspur


func _splittere(n: Vector3, dir: Vector3, tempo: Vector3) -> void:
	if _scherbe == null:
		_scherbe = _form()
		_klang = _klirren()
	var streu := RandomNumberGenerator.new()
	var quer := n.cross(Vector3.UP).normalized()
	if quer.is_zero_approx(): quer = Vector3.RIGHT
	var hoch := quer.cross(n)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _scherbe
	multimesh.instance_count = ZAHL
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in ZAHL:
		var a := streu.randf_range(0,TAU)
		var seitlich := quer*cos(a)+hoch*sin(a)
		var stoss := n*streu.randf_range(0.3,2.1) if i%3 else dir*streu.randf_range(1.0,3.8)
		_start.append(seitlich*streu.randf_range(0.01,0.16))
		_flug.append(tempo+stoss+seitlich*streu.randf_range(0.5,4.4)+Vector3.UP*0.47)
		_drall.append(Vector3(streu.randf_range(-18,18),streu.randf_range(-25,25),streu.randf_range(-22,22)))
		_groesse.append(0.009+0.058*pow(streu.randf(),2.0))
		var farbe := Color(0.24,0.46,0.57).lerp(Color(0.94,1.0,1.0),streu.randf())
		multimesh.set_instance_color(i,farbe)
	_process(0.0)
	var ton := AudioStreamPlayer3D.new()
	ton.stream = _klang
	ton.unit_size = 8.0
	ton.max_distance = 62.0
	ton.volume_db = -4.0
	ton.pitch_scale = streu.randf_range(0.94,1.08)
	add_child(ton)
	ton.play()


func _process(dt: float) -> void:
	_zeit += dt
	if _zeit >= 0.8:
		queue_free()
		return
	var fall := Vector3.DOWN*4.905*_zeit*_zeit
	var rest := 1.0-smoothstep(0.31,0.71,_zeit)
	for i in ZAHL:
		var ort := _start[i]+_flug[i]*_zeit+fall
		var dreh := Basis.from_euler(_drall[i]*(_zeit+0.07))
		var mass := _groesse[i]*rest
		multimesh.set_instance_transform(i,Transform3D(dreh.scaled(Vector3(mass,mass*(0.6+0.13*(i%6)),mass)),ort))
