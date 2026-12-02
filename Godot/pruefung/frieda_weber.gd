extends SceneTree
## Öffentliche Wege im Wohnhof und Stichproben zwischen Bgm.-Dr.-Hartmann-Straße und JWR.
const TEILSTRECKEN := {
	"Hartmannstraße": [Vector2(-1710.4, 85.0), Vector2(-1719.8, 59.4), Vector2(-1733.4, 21.2)],
	"Wohnhof": [Vector2(-1618.7,-38.0),Vector2(-1613.0,-21.5),Vector2(-1607.5,-5.0)],
	"Gehölzrand": [Vector2(-1592.2,-78.0),Vector2(-1594.8,-69.0),Vector2(-1597.2,-58.3),
		Vector2(-1597.0,-56.1),Vector2(-1595.1,-48.5),Vector2(-1591.6,-39.8)],
	"Schulzugang Platanenstraße": [Vector2(-1206.2,-310.0),Vector2(-1206.5,-315.0),
		Vector2(-1200.2,-316.0),Vector2(-1195.0,-316.6)]
}


func _initialize() -> void:
	_pruefe.call_deferred()


func _pruefe() -> void:
	var szene := Node3D.new()
	root.add_child(szene)
	current_scene = szene
	var welt: Node3D = load("res://szenen/welt.tscn").instantiate()
	szene.add_child(welt)
	welt.drehbuch.automatisch = false
	var fokus := Camera3D.new()
	fokus.position = Vector3(-1608, 29, -35)
	szene.add_child(fokus)
	fokus.make_current()
	welt.stadt.fokus = fokus
	var ende := Time.get_ticks_msec() + 35000
	while Time.get_ticks_msec() < ende:
		if welt.stadt.ist_geladen("S_N4_N1") and welt.stadt.ist_geladen("S_N4_P0") and welt.stadt.ist_geladen("S_N3_N1"):
			break
		await process_frame
	for i in 6:
		await physics_frame
	var anzahl := 0
	for id in ["S_N4_N1","S_N4_P0"]:
		var sektor: Node3D = welt.stadt.wurzel_von(id)
		if sektor != null and sektor.has_node("FriedaWeberWohnhof"):
			anzahl += sektor.get_node("FriedaWeberWohnhof").fronten
	var ok := anzahl == 23
	var raum := szene.get_world_3d().direct_space_state
	for name: String in TEILSTRECKEN:
		var punkte: Array = TEILSTRECKEN[name]
		var fehler := 0
		var strecke := 0.0
		var vorher := NAN
		for j in range(1,punkte.size()):
			var a: Vector2 = punkte[j-1]
			var b: Vector2 = punkte[j]
			var schritte := ceili(a.distance_to(b))
			strecke += a.distance_to(b)
			for n in range(1,schritte+1):
				var ort := a.lerp(b,float(n)/schritte)
				var q := PhysicsRayQueryParameters3D.create(Vector3(ort.x,48,ort.y),Vector3(ort.x,5,ort.y),1)
				var t := raum.intersect_ray(q)
				if t.is_empty():
					fehler += 1
					continue
				var y: float = t["position"].y
				if t["normal"].y < 0.73 or is_finite(vorher) and absf(y-vorher) > 0.45:
					print("BODENSPRUNG ", name, " bei ", ort, " Hoehe=", y, " zuletzt=", vorher)
					fehler += 1
				vorher = y
		print("WEGPROBE ",name," Meter=",snappedf(strecke,0.1)," Fehler=",fehler)
		ok = ok and fehler == 0
	print("WOHNHOF_TEST Eingaenge=", anzahl, " ok=",ok)
	welt.stadt.fokus = null
	while not welt.stadt._in_arbeit.is_empty():
		await process_frame
	szene.queue_free()
	await process_frame
	quit(0 if ok else 1)
