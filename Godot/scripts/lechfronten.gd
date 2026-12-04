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

func stelle(eltern: Node3D) -> void:
	_stelle_zeile(eltern, "Fassaden am östlichen Brückenkopf", FRONTEN)
	_stelle_zeile(eltern, "Katharinenvorstadt", KATHARINENSTRASSE)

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
		_abschliessen()
	for farbe: String in _gesamt:
		_modell._sammelnetz(gruppe, _gesamt[farbe], _fenstermaterial() if farbe == "Wohnfenster" else _ton(farbe))
	_gesamt.clear()
