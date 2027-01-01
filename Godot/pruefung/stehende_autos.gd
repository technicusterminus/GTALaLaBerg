extends "res://pruefung/b17.gd"
## Steht jemand grundlos auf der B 17? Beobachtet je 25 Sekunden den Verkehr im Umkreis von 200 m,
## vom Stadtkern bis Unterdießen. Erlaubt sind Rot, Bahnschranke und Parker am Bordstein.
##   --headless -s res://pruefung/stehende_autos.gd -- --testkonto --kein-mausfang --spielbeginn=frei [--orte=z,z,…] [--nord]
## Mit --nord auf dem zweiten Kurs: Kreisel, B 17 an der Stadtkante, Unterführung.
const LANGE := 15        ## Sekunden


func _statik() -> void:
	pass


func _fahrt() -> void:
	pass


func _verkehr() -> void:
	var bremse = load("res://scripts/verkehrsbremse.gd")
	var gleis = load("res://scripts/bahnuebergang.gd")
	while s._regelung==null:
		await physics_frame
	var nord := "--nord" in OS.get_cmdline_user_args()
	var r: RefCounted = s._nordregelung if nord else s._regelung
	w.verkehrsnaehe.bereit = true
	var orte := [450.0,1000.0,1700.0,2300.0,2711.0] if nord else [1540.0,1985.0,2250.0,2640.0,4200.0,7300.0]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--orte="):
			orte = Array(arg.trim_prefix("--orte=").split_floats(","))
	for z: float in orte:
		var i := 1
		for j in range(1,r._west):
			if absf(r.route[j].z-z)<absf(r.route[i].z-z):
				i = j
		var p: Vector3 = r.route[i]
		var vor: Vector3 = (r.route[i+1]-p).slide(Vector3.UP).normalized()
		hin(p+Vector3(-vor.z,0,vor.x)*12.0+Vector3.UP*7.0,p+vor*40.0)
		await warte(60*4)
		var halt := {}
		var gesehen := {}
		var steher := {}
		for t in 25:
			await warte(60)
			for a in w.verkehr.autos:
				if not is_instance_valid(a) or a.geparkt or a.am_strassenrand or a.position_jetzt().distance_to(p)>200.0:
					continue
				gesehen[a] = true
				var grund: bool = bremse.vor_ampel(a)<0.5 or gleis.bremse(a)<0.5
				halt[a] = halt.get(a,0)+1 if a.geschwindigkeit_ms().length()<0.6 and not grund else 0
				if halt[a]>=LANGE:
					steher[a] = [a.modell,a.position_jetzt().round()]
		pruefe("z=%.0f: niemand steht, %d Wagen gesehen" % [z,gesehen.size()],steher.is_empty(),steher.values())
