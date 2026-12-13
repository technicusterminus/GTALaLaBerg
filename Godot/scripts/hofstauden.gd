extends RefCounted
## Kleine Stauden und Kräuter für die Terrassen. Pro Hof ein Netz, mit
## festen Wurzeln und zunehmender Auslenkung zu den Triebspitzen hin.
var _st := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()
var _anzahl := 0


func _init() -> void:
	_rng.seed = 16781
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func _spitze(a: Vector3, b: Vector3, c: Vector3, ton: Color, wind: float, start: float) -> void:
	_st.set_uv(Vector2(0,start))
	_st.set_color(ton*0.56)
	_st.add_vertex(a)
	_st.set_uv(Vector2(0,wind))
	_st.set_color(ton)
	_st.add_vertex(b)
	_st.add_vertex(c)


func stauden(mitte: Vector3, breite: float, tiefe: float, h: float, farbe: String) -> void:
	var ton := Color(farbe).srgb_to_linear()
	var stiele := maxi(5,ceili(breite*tiefe*29))
	for j in stiele:
		_anzahl += 1
		var p := mitte+Vector3(_rng.randf_range(-0.49,0.49)*breite,0,_rng.randf_range(-0.49,0.49)*tiefe)
		var hoehe := h*_rng.randf_range(0.64,1.15)
		var laub := Color("#587731").srgb_to_linear().lerp(Color("#91a34d").srgb_to_linear(),_rng.randf())
		var a := _rng.randf()*TAU
		for k in 7:
			var r := Vector3(cos(a),0,sin(a))
			var m := p+(Vector3.UP*0.32+r*0.19)*hoehe
			var b := r.cross(Vector3.UP)*0.034
			_spitze(p,m+b,m-b,laub,0.22,0.0)
			_spitze(p+(r*_rng.randf_range(0.27,0.48)+Vector3.UP*_rng.randf_range(0.32,0.86))*hoehe,m-b,m+b,laub,0.22,0.53)
			a += 2.4
		var kopf := p+Vector3(0.10*cos(a),hoehe,0.08*sin(a))
		for achse: Vector3 in [Vector3.RIGHT,Vector3.BACK]:
			_spitze(kopf,p-achse*0.009,p+achse*0.009,laub,0.0,0.8)
		var bluete := ton.lerp(Color.WHITE,_rng.randf()*0.13)
		for k in 8:
			var r := Vector3(cos(a),_rng.randf_range(0.27,0.82),sin(a))
			var b := r.cross(Vector3.UP)*0.019
			var spitze := kopf+r*0.059
			_spitze(kopf,spitze+b,spitze-b,bluete,0.8,0.8)
			a += PI/4.0


func stelle(haus: Node3D) -> void:
	if _anzahl==0:
		return
	var pflanze := MeshInstance3D.new()
	pflanze.name = "Stauden"
	_st.generate_normals()
	pflanze.mesh = _st.commit()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shader/gartenwind.gdshader")
	pflanze.material_override = material
	pflanze.visibility_range_end = 50.0
	pflanze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	haus.add_child(pflanze)
