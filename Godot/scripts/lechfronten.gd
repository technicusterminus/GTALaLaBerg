extends HauptplatzFronten
## Fassadenachsen aus dem Stadtmodell am östlichen Ende der Karolinenbrücke.
## Details nach dem Lechpanorama und den historischen Aufnahmen des Brückenkopfs.
const FRONTEN := [
	[Vector2(-92.44,226.23), Vector2(-90.83,235.05), 5.75, 11.54, "#e2d4b8", "#a39b87", 1, 4, "Cafe", "Am Lech"],
	[Vector2(-88.73,224.18), Vector2(-92.44,226.23), 6.27, 11.53, "#e2d4b8", "#a39b87", 1, 2, "Wohnung", ""],
	[Vector2(-77.79,213.53), Vector2(-83.21,216.25), 6.22, 15.98, "#d5baa2", "#e6dcce", 2, 3, "Buch", "Bücher"],
	[Vector2(-83.21,216.25), Vector2(-81.67,221.58), 6.22, 16.01, "#d5baa2", "#e6dcce", 2, 2, "Wohnung", ""],
	[Vector2(-81.67,221.58), Vector2(-79.52,228.31), 5.95, 15.84, "#d6c7ad", "#a89a85", 3, 3, "Wohnung", ""],
	[Vector2(-79.52,228.31), Vector2(-78.50,231.48), 5.85, 15.85, "#c5baa3", "#eee5d3", 3, 1, "Wohnung", ""],
	[Vector2(-91.40,187.77), Vector2(-90.09,196.30), 4.55, 12.15, "#dfdace", "#c2ae91", 2, 4, "Wohnung", ""],
	[Vector2(-87.02,195.51), Vector2(-90.09,196.30), 5.55, 12.21, "#dfdace", "#c2ae91", 2, 1, "Wohnung", ""],
	[Vector2(-79.15,193.92), Vector2(-87.02,195.51), 5.55, 12.23, "#d6b699", "#e3d8be", 2, 4, "Apotheke", "Am Brückenkopf"],
	[Vector2(-73.53,211.56), Vector2(-77.79,213.53), 6.22, 15.84, "#ddd5bd", "#bca68c", 2, 2, "Wohnung", ""],
	[Vector2(-77.23,235.46), Vector2(-73.22,243.43), 4.7, 18.62, "#d8c9ae", "#c2b7a3", 3, 4, "Wohnung", ""],
]

# Katharinenstraße, vom Brückenkopf in Richtung Kapelle. Achsen aus LoD2;
# Fensterteilung, Putz und Sockel nach dem Straßenbild der Vorstadt.
const KATHARINENSTRASSE := [
	[Vector2(-273.99,276.15), Vector2(-261.64,270.09), 3.65, 16.57, "#e3d6bf", "#ac9779", 3, 6, "Wohnung", ""],
	[Vector2(-279.36,265.25), Vector2(-273.99,276.15), 3.55, 16.55, "#d0baa0", "#e9ddc6", 3, 4, "Wohnung", ""],
	[Vector2(-295.93,286.57), Vector2(-283.22,280.54), 4.75, 12.70, "#ded9c6", "#c6b495", 1, 5, "Wohnung", ""],
	[Vector2(-294.67,312.64), Vector2(-308.72,319.31), 4.5, 14.89, "#d6bbab", "#e7dfcf", 2, 6, "Wohnung", ""],
	[Vector2(-308.72,319.31), Vector2(-318.19,323.80), 4.5, 15.01, "#ded0aa", "#a49579", 2, 4, "Wohnung", ""],
]

# Die niedrige Zeile zum Kapellenbereich bekommt schmale Faschen,
# abgesetzte Ortgänge und Naturstein an den Hauseingängen.
const KAPELLENWEG := [
	[Vector2(-345.23,356.42), Vector2(-356.03,361.70), 8.48, 13.95, "#d3b7a2", "#e6d9c4", 2, 4, "Wohnung", "", 6.03],
	[Vector2(-352.73,341.14), Vector2(-363.51,346.42), 8.23, 13.95, "#dfd7bd", "#b6a693", 2, 4, "Wohnung", "", 6.03],
]

func stelle(eltern: Node3D) -> void:
	_stelle_zeile(eltern, "Fassaden am östlichen Brückenkopf", FRONTEN)
	_stelle_zeile(eltern, "Katharinenvorstadt", KATHARINENSTRASSE)
	_stelle_zeile(eltern, "Häuser am Kapellenweg", KAPELLENWEG)
	preload("res://scripts/katharinenkapelle.gd").new().stelle(eltern)
	preload("res://scripts/mesnerhaus.gd").new().stelle(eltern)
	preload("res://scripts/katharinenhaeuser.gd").new().stelle(eltern)

func _stelle_zeile(eltern: Node3D, titel: String, fronten: Array) -> void:
	var gruppe := Node3D.new()
	gruppe.name = titel
	eltern.add_child(gruppe)
	for f: Array in fronten:
		var a: Vector2 = f[0]
		var b: Vector2 = f[1]
		var achse := a.direction_to(b)
		var ort := (a + b) * 0.5
		if a == Vector2(-88.73, 224.18):
			# Die alte Mauer springt am Eck vor. Die neue Putzfläche liegt
			# durchgehend davor und endet mit einer schmalen Ecklaibung.
			ort += Vector2(-achse.y, achse.x) * 0.32
		_haus = Node3D.new()
		_haus.position = Vector3(ort.x, f[2], ort.y)
		_haus.rotation.y = -achse.angle()
		gruppe.add_child(_haus)
		var breite := a.distance_to(b)
		var hoehe: float = f[3] - f[2]
		_buergerhaus(breite, hoehe, f[4], f[5], f[6], f[7], f[8], f[9])
		if a == Vector2(-88.73, 224.18):
			var putz := _putz(f[4])
			for seite in [-1.0, 1.0]:
				_modell._quader(_haus, Vector3(seite * breite * 0.5, hoehe * 0.5 - 0.3, -0.01),
						Vector3(0.044, hoehe + 0.6, 0.69), putz)
		# Traufblech und Dachrinne folgen jeder einzelnen Gebäudekante.
		_leiste(0.0, hoehe + 0.025, breite, 0.075, 0.43, "#67594e")
		if f.size() > 10:
			var giebelhoehe: float = f[10]
			if giebelhoehe > 0.0:
				_giebelkante(breite, hoehe, giebelhoehe, f[4])
			_eingangspflaster(_haus, breite * 0.23, eltern)
		_abschliessen()
	for farbe: String in _gesamt:
		_modell._sammelnetz(gruppe, _gesamt[farbe], _fenstermaterial() if farbe == "Wohnfenster" else _ton(farbe))
	_gesamt.clear()

func _giebelkante(breite: float, tra_hoehe: float, giebelhoehe: float, putz: String) -> void:
	_polygon(PackedVector2Array([Vector2(-breite * 0.5, tra_hoehe - 0.025),
			Vector2(breite * 0.5, tra_hoehe - 0.025), Vector2(0.0, tra_hoehe + giebelhoehe)]),
			0.24, _putz(putz))
	var first := Vector3(0.0, tra_hoehe + giebelhoehe, 0.23)
	for seite: float in [-1.0, 1.0]:
		var traufe := Vector3(seite * breite * 0.5, tra_hoehe, 0.23)
		var leiste := _modell._stab(traufe, first, 0.09, 0.08)
		_modell._sammelnetz(_haus, [leiste], _ton("#705c49"))
	_fenster(0.0, tra_hoehe + 0.63, 0.58, 0.76, "#c8b496", 2, "#d5c5ac")


static func _eingangspflaster(haus: Node3D, tuer: float, sektor: Node3D) -> void:
	# Erst nach Registrierung der Bodenformen messen. Die Platten legen
	# sich auf den bestehenden Untergrund und verändern dessen Kollision nicht.
	var baum := haus.get_tree()
	await baum.physics_frame
	await baum.physics_frame
	if not is_instance_valid(haus) or not haus.is_inside_tree() or sektor.is_queued_for_deletion():
		return
	var raum := haus.get_world_3d().direct_space_state
	var netz := SurfaceTool.new()
	netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bauteil := Brueckenmodell.new()
	var platten := 0
	for reihe in 4:
		for spalte in 3:
			var x := tuer + (spalte - 1) * 0.43
			var z := 0.52 + reihe * 0.42
			var ecken := PackedVector3Array()
			for ecke: Vector2 in [Vector2(-0.208,-0.202),Vector2(0.208,-0.202),Vector2(0.208,0.202),Vector2(-0.208,0.202)]:
				var ort := haus.to_global(Vector3(x + ecke.x, 0.0, z + ecke.y))
				var abfrage := PhysicsRayQueryParameters3D.create(ort + Vector3.UP * 1.1, ort - Vector3.UP * 5.0, 1)
				var treffer := raum.intersect_ray(abfrage)
				if treffer.is_empty() or Gras.auf_fahrbahn(sektor, treffer.position):
					break
				ecken.append(haus.to_local(treffer.position + Vector3.UP * 0.024))
			if ecken.size() == 4:
				bauteil._viereck(netz, ecken[0], ecken[1], ecken[2], ecken[3])
				platten += 1
	if platten:
		netz.generate_normals()
		var pflaster := bauteil._modell(haus, netz.commit(), Brueckenmodell._material("#948b7b"))
		pflaster.name = "Pflaster am Hauseingang"
