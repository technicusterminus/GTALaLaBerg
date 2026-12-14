extends RefCounted
## Baut im Ladethread ein indiziertes Netz je räumlicher Gebäudegruppe.
## UV bleibt für die Ladenfronten erhalten. UV2 speichert Oberflächen- und Fassadenart.
const GITTER := 104.0
const ARTEN := {
	"Wall": Vector2(3,0), "Giebel": Vector2(3,0), "Gesims": Vector2(3,0),
	"WandModern": Vector2(3,1), "WandHalle": Vector2(3,2), "WandSchuppen": Vector2(3,3),
	"WandBeton": Vector2(3,4), "WandKirchenglas": Vector2(3,5),
	"Haube": Vector2(14,0), "WandKirchenputz": Vector2(3,6), "WandKirchenfenster": Vector2(3,7), "Roof": Vector2(4,0), "Echtdach": Vector2(10,0),
	"Flachdach": Vector2(11,0), "Lichtband": Vector2(12,0), "Tor": Vector2(13,0),
	"Garagentor": Vector2(13,0), "Kamin": Vector2(7,0), "Sockel": Vector2(7,0),
	"Laden": Vector2(8,0), "Tuer": Vector2(9,0)
}
var punkte := PackedVector3Array()
var indizes := PackedInt32Array()
var farben := PackedColorArray()
var uv := PackedVector2Array()
var arten := PackedVector2Array()


static func sammle(gruppen: Dictionary, abschnitt: Dictionary, meta: Dictionary) -> void:
	var pos: PackedVector3Array = abschnitt.pos
	var idx: PackedInt32Array = abschnitt.idx
	var quelle_uv: PackedVector2Array = abschnitt.get("uv",PackedVector2Array())
	var typ: Vector2 = ARTEN[meta.a]
	var c: Array = meta.c
	var farbe := Color(c[0],c[1],c[2])
	var abbildung := {}
	for i in range(0,idx.size(),3):
		var m := (pos[idx[i]] + pos[idx[i+1]] + pos[idx[i+2]]) / 3.0
		var zelle := Vector2i(floori(m.x/GITTER),floori(m.z/GITTER))
		if not abbildung.has(zelle):
			abbildung[zelle] = {}
			if not gruppen.has(zelle):
				gruppen[zelle] = new()
		var block = gruppen[zelle]
		var lokal: Dictionary = abbildung[zelle]
		for j in 3:
			var v := idx[i+j]
			if not lokal.has(v):
				lokal[v] = block.punkte.size()
				block.punkte.append(pos[v])
				block.farben.append(farbe)
				block.arten.append(typ)
				block.uv.append(Vector2.ZERO if quelle_uv.is_empty() else quelle_uv[v])
			block.indizes.append(lokal[v])


func stelle(wurzel: Node3D, material: Material, fernmaterial: Material, sicht: float) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = punkte
	arrays[Mesh.ARRAY_INDEX] = indizes
	arrays[Mesh.ARRAY_COLOR] = farben
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = arten
	var netz := ArrayMesh.new()
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	netz.surface_set_material(0,material)
	var instanz := MeshInstance3D.new()
	instanz.mesh = netz
	instanz.visibility_range_end = sicht
	wurzel.add_child(instanz)
	# An den Toren und am Rathaus sind Zifferblätter, Bögen und Bemalung
	# auch Teil der Fernansicht. Diese Gruppen behalten den Stadtshader.
	var box := netz.get_aabb()
	var lage := Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))
	if lage.intersects(Rect2(38,-31,23,24)) or lage.intersects(Rect2(365,95,45,37)) or lage.intersects(Rect2(-62,-45,26,29)):
		return
	# Beide Instanzen haben exakt dieselben Projektionsgrenzen. Der zusätzliche
	# halbe Durchmesser hält die Nahansicht auch am vorderen Blockrand sicher.
	var wechsel := 240.0 + box.size.length() * 0.5
	if wechsel >= sicht:
		return
	instanz.visibility_range_end = wechsel
	instanz.visibility_range_end_margin = 0.0
	var ferne := MeshInstance3D.new()
	ferne.mesh = netz
	ferne.material_override = fernmaterial
	ferne.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ferne.visibility_range_begin = wechsel
	ferne.visibility_range_begin_margin = 0.0
	ferne.visibility_range_end = sicht
	wurzel.add_child(ferne)
