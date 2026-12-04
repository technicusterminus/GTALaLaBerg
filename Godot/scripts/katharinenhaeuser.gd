extends HauptplatzFronten
## Katharinenstraße 21–25: Fassaden nach den dokumentierten Ortsaufnahmen.
## Die ursprüngliche Beschriftung von Nr. 25 zeigt den fotografierten Zustand.
const HAEUSER := [
	[Vector2(-404.96,399.45), Vector2(-407.37,404.22), "#d4ded0", 21],
	[Vector2(-407.37,404.22), Vector2(-409.19,407.81), "#eee0a5", 23],
	[Vector2(-409.19,407.81), Vector2(-412.28,414.55), "#b95d3b", 25],
]

func stelle(eltern: Node3D) -> void:
	var gruppe := Node3D.new()
	gruppe.name = "Katharinenstraße 21 bis 25"
	eltern.add_child(gruppe)
	for daten: Array in HAEUSER:
		var a: Vector2 = daten[0]
		var b: Vector2 = daten[1]
		_front(gruppe, "Katharinenstraße %d" % daten[3], a, b, func(_p): return 9.75)
		var breite := a.distance_to(b)
		var nummer: int = daten[3]
		_wand(breite, 4.55, daten[2])
		_leiste(0.0, 0.17, breite, 0.38, 0.42, "#5f6057")
		if nummer == 25:
			_laden(breite)
		else:
			_wohnhaus(breite, nummer)
		_leiste(0.0, 4.49, breite, 0.16, 0.43, "#e7dfcd" if nummer != 25 else "#e3b198")
		_rohr(breite * 0.47, 4.5)
		_abschliessen()
	for farbe: String in _gesamt:
		_modell._sammelnetz(gruppe, _gesamt[farbe], _fenstermaterial() if farbe == "Wohnfenster" else _ton(farbe))
	_gesamt.clear()

func _wohnhaus(b: float, nummer: int) -> void:
	_leiste(0.0, 2.40, b, 0.11, 0.42, "#eee9dc")
	for x: float in [-b * 0.24, b * 0.20]:
		_fenster(x, 3.43, 1.08, 1.45, "#f0ede3", 3, "#f1eee5")
	var tuer := b * 0.29
	_portal(tuer, 2.15, 1.04, 0.30 if nummer == 21 else 0.04, "#634231", "#ede6d6", true)
	_schrift(str(nummer), Vector3(tuer - 0.74, 2.10, 0.49), 0.004, "#383a35")
	var fenster_x := -b * 0.23
	_fenster(fenster_x, 1.32, 1.14, 1.31, "#eae7d9", 2)
	if nummer == 21:
		for s: float in [-1.0, 1.0]:
			_kasten(Vector3(fenster_x + s * 0.285, 1.32, 0.55), Vector3(0.55, 1.30, 0.06), "#71503d")
			for i in 4:
				_kasten(Vector3(fenster_x + s * 0.285, 0.84 + i * 0.31, 0.59), Vector3(0.49, 0.025, 0.025), "#583e31")
	else:
		_kasten(Vector3(fenster_x - 0.68, 1.32, 0.53), Vector3(0.29, 1.31, 0.05), "#64745a")

func _laden(b: float) -> void:
	for x: float in [-b * 0.27, 0.0, b * 0.27]:
		_fenster(x, 3.56, 1.05, 1.43, "#e9bba3", 3, "#77513b")
		for s: float in [-1.0, 1.0]:
			_kasten(Vector3(x + s * 0.67, 3.56, 0.49), Vector3(0.24, 1.45, 0.07), "#79503c")
	_kasten(Vector3(0, 1.30, 0.43), Vector3(b - 0.35, 2.15, 0.12), "#382f2b")
	for x: float in [-b * 0.29, 0.0, b * 0.29]:
		_scheibe(Vector3(x, 1.40, 0.51), Vector3(b * 0.25, 1.72, 0.035))
		_kasten(Vector3(x, 1.40, 0.55), Vector3(0.045, 1.75, 0.04), "#765440")
	_markise(0.0, 2.48, b - 0.45, "#d3aa58", false)
	_schrift("Lech-Finanz", Vector3(0.0, 2.69, 0.62), 0.006, "#fff3df")
	_schrift("25", Vector3(b * 0.44, 2.18, 0.49), 0.004, "#f9ede0")
