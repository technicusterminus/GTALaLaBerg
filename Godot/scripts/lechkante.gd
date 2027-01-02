extends RefCounted
## Bruchstein und Schwemmkies vor dem Altstadtkai. Die Profile folgen den
## Schnittkanten von Ground, Plaza und Water aus S_N1_P0, jeweils x, y, z
## der oberen Böschungskante und der örtliche Wasserstand. Vorstehende
## Platzflächen haben eine eigene Stirnseite. Die Brückenöffnung bleibt frei.
const NORD := [
	Vector4(-135.42, 2.85, 48.55, 3.04), Vector4(-134.04, 3.34, 55, 3.06),
	Vector4(-131.16, 3.49, 68.52, 3.09), Vector4(-124.97, 3.36, 94.99, 3.14),
	Vector4(-123.53, 3.85, 102, 3.15), Vector4(-123.27, 3.97, 104, 3.15),
	Vector4(-122.92, 3.98, 107.92, 3.15), Vector4(-122.43, 4.04, 115.65, 3.15),
	Vector4(-122.08, 4.13, 117.03, 3.15), Vector4(-121.23, 4.29, 118.55, 3.15),
	Vector4(-120.13, 4.41, 120, 3.15), Vector4(-119.72, 4.38, 121, 3.15),
	Vector4(-119.45, 4.29, 121.93, 3.15), Vector4(-118.81, 4.03, 125, 3.15),
	Vector4(-118.21, 3.64, 128, 3.15), Vector4(-115.17, 3.69, 143.03, 3.13),
	Vector4(-109.97, 3.41, 165.01, 3.13), Vector4(-106.18, 3.73, 180, 3.15),
	Vector4(-105.32, 4.61, 184, 3.15), Vector4(-105, 4.48, 190, 3.15),
	Vector4(-105, 3.69, 196, 3.12), Vector4(-105, 3.17, 200, 3.10),
	Vector4(-105, 2.92, 200.24, 3.10)
]
const SUED := [
	Vector4(-93.45, 2.94, 230, 3.10), Vector4(-92.26, 3.49, 235.43, 3.14),
	Vector4(-87.88, 3.62, 250.89, 3.15), Vector4(-85.12, 3.34, 260, 3.11),
	Vector4(-85, 3.23, 264, 3.12), Vector4(-85, 3.26, 274, 3.14),
	Vector4(-85, 3.24, 280, 3.15), Vector4(-85, 2.98, 280.36, 3.15)
]
const SPITZE := [
	Vector4(-78.02, 4.51, 280, 3.16), Vector4(-77.39, 4.36, 281.78, 3.16),
	Vector4(-76.60, 4.13, 283.56, 3.17),
	Vector4(-75, 4.00, 287.91, 3.17), Vector4(-75, 3.72, 290, 3.17),
	Vector4(-75, 3.34, 297.88, 3.17), Vector4(-75, 3.23, 300, 3.17),
	Vector4(-75, 3.00, 300.26, 3.17)
]
const STIRNSEITEN := [
	[Vector4(-105.32, 2.92, 200, 3.10), Vector4(-105, 3.17, 200, 3.10),
		Vector4(-101.2, 4.00, 200, 3.14), Vector4(-100.8, 2.99, 200, 3.14)],
	[Vector4(-85.3, 2.98, 280, 3.15), Vector4(-85, 3.24, 280, 3.15),
		Vector4(-77.96, 4.51, 280, 3.16), Vector4(-77.62, 3.02, 280, 3.16)],
	[Vector4(-75.32, 3.00, 300, 3.17), Vector4(-75, 3.23, 300, 3.17),
		Vector4(-70, 3.61, 300, 3.17), Vector4(-69.62, 3.04, 300, 3.17)]
]

static var _hang: ArrayMesh
static var _bloecke: MultiMesh
var _zufall := RandomNumberGenerator.new()
var _punkte := PackedVector3Array()
var _normalen := PackedVector3Array()
var _tangenten := PackedFloat32Array()
var _uv := PackedVector2Array()
var _feuchte := PackedVector2Array()
var _dreiecke := PackedInt32Array()
var _lagen: Array[Transform3D] = []
var _farben := PackedColorArray()
var _pegel := PackedFloat32Array()


static func baue(sektor: Node3D, stein: Mesh) -> void:
	# Bei erneutem Sektorbesuch nur die zwei Instanzen einhängen.
	if _hang == null:
		new()._berechne(stein)
	var kies := MeshInstance3D.new()
	kies.name = "Lechkante"
	kies.mesh = _hang
	kies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sektor.add_child(kies)
	var steine := MultiMeshInstance3D.new()
	steine.name = "Uferbruchsteine"
	steine.multimesh = _bloecke
	var kalk := ShaderMaterial.new()
	kalk.shader = preload("res://shader/uferstein.gdshader")
	kalk.set_shader_parameter("am_kai", true)
	steine.material_override = kalk
	steine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sektor.add_child(steine)


func _berechne(stein: Mesh) -> void:
	_zufall.seed = 190117
	for profil: Array in [NORD, SUED, SPITZE]:
		_streifen(profil, Vector3.LEFT)
	for profil: Array in STIRNSEITEN:
		_streifen(profil, Vector3.BACK)
	var felder := []
	felder.resize(Mesh.ARRAY_MAX)
	felder[Mesh.ARRAY_VERTEX] = _punkte
	felder[Mesh.ARRAY_NORMAL] = _normalen
	felder[Mesh.ARRAY_TANGENT] = _tangenten
	felder[Mesh.ARRAY_TEX_UV] = _uv
	felder[Mesh.ARRAY_TEX_UV2] = _feuchte
	felder[Mesh.ARRAY_INDEX] = _dreiecke
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shader/kiesbank.gdshader")
	mat.set_shader_parameter("am_kai", true)
	mat.set_shader_parameter("bodenfarbe", preload("res://texturen/foto_boden_farbe.jpg"))
	mat.set_shader_parameter("bodenrelief", preload("res://texturen/foto_boden_relief.jpg"))
	_hang = ArrayMesh.new()
	_hang.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, felder)
	_hang.surface_set_material(0, mat)
	_bloecke = MultiMesh.new()
	_bloecke.transform_format = MultiMesh.TRANSFORM_3D
	_bloecke.use_colors = true
	_bloecke.use_custom_data = true
	_bloecke.mesh = stein
	_bloecke.instance_count = _lagen.size()
	for i in _lagen.size():
		_bloecke.set_instance_transform(i, _lagen[i])
		_bloecke.set_instance_color(i, _farben[i])
		_bloecke.set_instance_custom_data(i, Color(_pegel[i], 0, 0, 0))


func _streifen(profil: Array, hinaus: Vector3) -> void:
	var lauf := 0.0
	for i in range(1, profil.size()):
		var a: Vector4 = profil[i-1]
		var b: Vector4 = profil[i]
		var laenge := Vector2(a.x-b.x, a.z-b.z).length()
		var teile := ceili(laenge/0.55)
		for j in range(0 if i == 1 else 1, teile+1):
			var t := float(j)/teile
			var p := a.lerp(b, t)
			var s := lauf+t*laenge
			var kante := Vector3(p.x, p.y, p.z)
			var hoehe := p.y-p.w
			var breite := 0.80 + 0.29*sin(s*0.43) + 0.18*sin(s*1.35) + 0.52*maxf(0.0, hoehe)
			var flach := clampf(hoehe*2.7, 0.0, 1.0)
			var knie := kante + hinaus*breite*0.38
			knie.y -= hoehe*0.48 + _zufall.randf_range(-0.066, 0.066)*flach
			var saum := kante + hinaus*breite*_zufall.randf_range(0.72, 1.05)
			saum.y = p.w + minf((0.028+0.078*sin(s*2.08)+_zufall.randf_range(-0.035,0.035))*flach, hoehe)
			var boden := kante + hinaus*(breite+0.38)
			boden.y = p.w-0.42
			var punkte := PackedVector3Array([_anschluss(kante, hinaus), kante, knie, saum, boden])
			_querschnitt(punkte, hinaus, s, p.w)
			if flach > 0.0:
				_steine(punkte, p.w, s)
		lauf += laenge


func _anschluss(kante: Vector3, hinaus: Vector3) -> Vector3:
	# Die beiden Erdkeile ragen über die Mauerflucht hinaus. Dem ansteigenden
	# Boden bis an den Sockel folgen, damit oben kein Rasendreieck stehen bleibt.
	var z := kante.z
	if hinaus == Vector3.LEFT and z >= 102.0 and z <= 121.93:
		var x := lerpf(-124.97, -119.45, (z-94.99)/26.94)
		var y := lerpf(3.97, 4.49, (z-102.0)/19.93)
		return Vector3(maxf(x, kante.x+0.10), y, z)
	if hinaus == Vector3.LEFT and z >= 184.0 and z <= 200.0:
		var x := lerpf(-104.07, -99.38, (z-188.33)/19.29)
		# Bei z 190 steigt hinter der Erdfläche der gepflasterte Absatz an.
		var y := 4.64 - 0.011*(z-184.0) + 0.105*smoothstep(188.0, 191.0, z) - 0.060*maxf(0.0, z-191.0)
		return Vector3(maxf(x, kante.x+0.10), y, z)
	# Die Platzfläche liegt am südlichen Absatz bis 18 cm unter der Kante.
	return kante-hinaus*0.23-Vector3.UP*0.24


func _querschnitt(punkte: PackedVector3Array, hinaus: Vector3, s: float, pegel: float) -> void:
	var quer := 0.0
	var richtung := Vector3.UP.cross(hinaus)
	for i in punkte.size():
		var p := punkte[i]
		var tangent := punkte[mini(i+1, 4)]-punkte[maxi(i-1, 0)]
		if i > 0:
			quer += p.distance_to(punkte[i-1])
		var n := _punkte.size()
		if s > 0.0 and i > 0:
			_dreiecke.append_array(PackedInt32Array([n-6,n-1,n, n-6,n,n-5]))
		_punkte.append(p)
		_normalen.append(tangent.cross(richtung).normalized())
		_tangenten.append_array(PackedFloat32Array([richtung.x, richtung.y, richtung.z, -1.0]))
		_uv.append(Vector2(s, quer))
		_feuchte.append(Vector2(p.y-pegel, 0.35 if i == 0 else (0.78 if i == 1 else 1.0)))


func _steine(punkte: PackedVector3Array, pegel: float, s: float) -> void:
	# Lockere Gruppen vom trockenen Hang bis über die Wasserlinie.
	var gruppe := sin(s*0.86)+sin(s*2.29) > 0.12
	for i in (4 if gruppe else 1):
		var block := gruppe and i == 0
		var r := _zufall.randf_range(0.21, 0.52) if block else _zufall.randf_range(0.038, 0.17)
		var band := _zufall.randf_range(1.05, 3.24)
		if block:
			band = _zufall.randf_range(2.18, 3.30)
		var ort := punkte[int(band)].lerp(punkte[int(band)+1], fmod(band, 1.0))
		ort.y -= r*0.16
		var mass := Vector3(r*_zufall.randf_range(0.76, 1.32), r*_zufall.randf_range(0.48, 0.94), r)
		var drehung := Basis(Vector3.UP, _zufall.randf_range(0, TAU))
		_lagen.append(Transform3D(drehung*Basis.from_scale(mass), ort))
		_pegel.append(pegel)
		var ton := Color(0.10, 0.12, 0.115).lerp(Color(0.25, 0.218, 0.167), _zufall.randf())
		var licht := _zufall.randf_range(0.65, 1.12)
		_farben.append(Color(ton.r*licht, ton.g*licht, ton.b*licht))
