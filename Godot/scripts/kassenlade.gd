extends Node3D
## Kleine Ladenkasse, der Ursprung liegt auf der Theke. Die Kassenaktion
## liefert den Fortschritt direkt, auch beim Abbrechen und beim Wiedersehen.
var lade := MeshInstance3D.new()
var geld := MeshInstance3D.new()
var anzeige := Label3D.new()
var _text := ""
var _wuerfel: PackedVector3Array
var _netz := SurfaceTool.new()
var _stoff := StandardMaterial3D.new()


func baue(ort: int) -> void:
	var farbe := "bd3943" if ort == 1 else ("156d6f" if ort == 5 else "b67531")
	_text = "MARKT  01" if ort == 1 else ("LEINEN  03" if ort == 5 else "KASSE  02")
	var block := BoxMesh.new()
	block.size = Vector3.ONE
	_wuerfel = block.get_faces()
	_stoff.vertex_color_use_as_albedo = true
	_stoff.roughness = 0.42
	_stoff.metallic = 0.19
	# Bodenplatte, seitliche Wangen und Deckel mit einem echten Hohlraum.
	_beginn()
	_teil("252a31", Vector3(0,1,0), Vector3(47,2,39))
	for seite in [-1,1]:
		_teil("3c444b", Vector3(seite*22.2,6.5,0), Vector3(2.6,9,39))
	_teil("151a20", Vector3(0,6.5,-18.7), Vector3(42,9,1.6))
	_teil("434a50", Vector3(0,12,0), Vector3(47,2,39))
	_teil(farbe, Vector3(0,13.4,0), Vector3(46.7,0.8,38.8))
	_teil("252b30", Vector3(0,14.4,0), Vector3(46,1.2,38))
	# Bonrolle, Papierausgabe und geneigte Tastatur.
	_teil("414b53", Vector3(-12.2,18.3,1.3), Vector3(14,6.6,22))
	_teil("14191e", Vector3(-12.2,21.8,-1.8), Vector3(11,0.5,1.7))
	_teil("efe7d2", Vector3(-12.2,25.4,-3.3), Vector3(8.7,7.6,0.22), -0.4)
	for i in 4:
		_teil("988e7c", Vector3(-12.2,24.0+i*0.94,-2.46-i*0.397), Vector3(5.8 if i<3 else 3.1,0.26,0.12), -0.4)
	_teil("151e24", Vector3(8.8,17.4,4.2), Vector3(22.8,4.4,21), 0.19)
	for j in 4:
		for i in 5:
			var taste := "9fadb3" if i < 3 else ("626c73" if i == 3 else farbe)
			_teil(taste, Vector3(0.5+i*4.15,21.8-j*0.827,-1.1+j*4.3), Vector3(3.55,1.72,3.54), 0.19)
	# Zwei Füße für die Kundenanzeige, ein leicht zurückgeneigtes Display.
	for x in [-12,12]:
		_teil("323c42", Vector3(x,23,-12.5), Vector3(2.8,16,3.4))
	_teil("242932", Vector3(0,34,-12.5), Vector3(44,13,4), -0.18)
	_teil("101f27", Vector3(0,34.4,-10.51), Vector3(41,10,0.35), -0.18)
	_teil(farbe, Vector3(0,40.5,-13.68), Vector3(43.6,0.36,3.8), -0.18)
	var sockel := MeshInstance3D.new()
	add_child(sockel)
	_fertig(sockel)
	anzeige.position = Vector3(0,0.345,-0.101)
	anzeige.rotation.x = -0.18
	anzeige.pixel_size = 0.00087
	anzeige.font_size = 58
	anzeige.outline_size = 0
	anzeige.double_sided = false
	anzeige.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(anzeige)

	# Lade und Inhalt folgen demselben Hub. Die leere Lade bleibt nach
	# der Auszahlung noch sichtbar, solange die Spielszene sie offen hält.
	_beginn()
	_teil("191d22", Vector3(0,3.1,0), Vector3(41.2,1.4,36))
	_teil("464e53", Vector3(0,6.4,18.75), Vector3(41.5,8,1.8))
	_teil("15191c", Vector3(0,6.7,19.7), Vector3(17,2.4,0.6))
	_teil("bac2c2", Vector3(0,7.8,20.2), Vector3(17.7,0.52,1.8))
	for i in 5:
		_teil("3c4248", Vector3(-20+i*10,5.3,6.4), Vector3(0.5,3.2,22))
	_teil("363e42", Vector3(0,5.3,-4.7), Vector3(40,3.2,0.6))
	add_child(lade)
	_fertig(lade)
	_beginn()
	for i in 4:
		var x := -15 + i*10
		var h := 4.7 + 0.4*(i%3)
		_teil("dfddc5", Vector3(x,3.8+(h-3.8)/2,7), Vector3(8.5,h-3.8,17))
		_teil(["68af94","dfad62","a994c2","6bafd0"][i], Vector3(x,h,7), Vector3(8.6,0.21,17))
		_teil("f1e4bb", Vector3(x,h+0.14,6.8), Vector3(8.7,0.12,3.3))
		_teil("f7eccc", Vector3(x-2.1,h+0.14,12), Vector3(1.7,0.12,2.9))
	lade.add_child(geld)
	_fertig(geld)
	stelle(0.0, false)


func stelle(fortschritt: float, gesperrt: bool) -> void:
	var t := clampf(fortschritt, 0.0, 1.0)
	lade.position.z = 0.27 * smoothstep(0.0, 1.0, t)
	geld.visible = not gesperrt
	var text := _text
	var ton := Color("78f7c0")
	if gesperrt:
		text = "GESPERRT"
		ton = Color("ff7558")
	elif t > 0.0:
		text = "KASSE %d %%" % roundi(t*100)
		ton = Color("ffd779")
	if anzeige.text != text:
		anzeige.text = text
		anzeige.modulate = ton


## Maße in Zentimetern. Pro beweglicher Gruppe entsteht nur ein Netz.
func _beginn() -> void:
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	_netz.set_smooth_group(-1)


func _teil(farbe: String, mitte: Vector3, masse: Vector3, neigung := 0.0) -> void:
	var richtung := Basis(Vector3.RIGHT, neigung)
	_netz.set_color(Color(farbe))
	for ecke in _wuerfel:
		_netz.add_vertex((mitte + richtung * (ecke * masse)) * 0.01)


func _fertig(ziel: MeshInstance3D) -> void:
	_netz.generate_normals()
	_netz.set_material(_stoff)
	ziel.mesh = _netz.commit()
	_netz.clear()
