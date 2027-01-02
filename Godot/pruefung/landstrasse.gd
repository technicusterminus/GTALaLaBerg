extends SceneTree
## Landstraßen außerhalb der Stadt abfahren, ohne zu fahren: je 2 m in beiden Fahrspuren ein Strahl nach
## unten (Stufen, Löcher) und einer nach vorn auf Stoßstangenhöhe (Bäume, Masten, Geländekanten).
##   --testkonto --kein-mausfang --spielbeginn=frei   [--linie=NAME,x,z,x,z,...]
const LINIEN := [
	["B17_Stadtkante",[-1700.0,1997.0,-1674.0,2075.0,-1639.0,2151.0,-1623.2,2180.0]],
]
var w
var fehler := 0
var _wer := ""
var _lichte := INF            ## kleinste lichte Höhe unter Brücken


func _initialize() -> void:
	call_deferred("_lauf")


func _lauf() -> void:
	var linien := []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--linie="):
			var t := arg.trim_prefix("--linie=").split(",")
			var p := []
			for i in range(1,t.size()):
				p.append(t[i].to_float())
			linien.append([t[0],p])
	if linien.is_empty():
		linien = LINIEN.duplicate()
		linien.append(["B17_Nord",_zug("B 17",2180.0,3000.0)])
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	w = current_scene
	w.drehbuch.automatisch = false
	while w.auto==null:
		await physics_frame
	w.spieler.set_physics_process(false)
	w.spieler.visible = false
	# Fahrende Wagen sind keine Hindernisse der Straße.
	for a in w.verkehr.autos:
		if is_instance_valid(a):
			a.process_mode = Node.PROCESS_MODE_DISABLED
			a.position = Vector3(0,-500,0)
	for l: Array in linien:
		await _pruefe(l[0],l[1])
	print("LANDSTRASSE ende fehler=",fehler)
	quit(0 if fehler==0 else 1)


static func _zug(name: String, von: float, bis: float) -> Array:
	var p := []
	for z: Dictionary in preload("res://scripts/b17.gd").plan().zuege:
		if z.name==name:
			for i in range(0,z.p.size(),2):
				if z.p[i+1]*0.01>=von and z.p[i+1]*0.01<=bis:
					p.append_array([z.p[i]*0.01,z.p[i+1]*0.01])
	return p


func _pruefe(name: String, p: Array) -> void:
	var punkte := PackedVector2Array()
	for i in range(0,p.size()-2,2):
		var a := Vector2(p[i],p[i+1])
		var b := Vector2(p[i+2],p[i+3])
		var n := maxi(1,roundi(a.distance_to(b)/2.0))
		for k in n:
			punkte.append(a.lerp(b,float(k)/n))
	var raum: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	var letzte := [NAN,NAN]
	var stufe := 0.0
	var wo := Vector2.ZERO
	var loch := 0
	_lichte = INF
	var anstoss := {}
	for i in punkte.size()-1:
		var o := punkte[i]
		if i%40==0:
			w.spieler.global_position = Vector3(o.x,80,o.y)
			for k in 400:
				await physics_frame
				if k>45 and _boden(raum,o)<INF and _boden(raum,punkte[mini(i+39,punkte.size()-1)])<INF:
					break
		var vor := (punkte[i+1]-o).normalized()
		var quer := Vector2(-vor.y,vor.x)
		for s in 2:
			var q := o+quer*(1.5 if s==0 else -1.5)
			var y := _boden(raum,q)
			if y==INF:
				loch += 1
				letzte[s] = NAN
				continue
			if is_finite(letzte[s]) and absf(y-letzte[s])>stufe:
				stufe = absf(y-letzte[s])
				if stufe>0.15:
					print("LANDSTRASSE  Stufe %.2f auf %.2f bei %s: %s" % [stufe,y,q,_wer])
				wo = q
			letzte[s] = y
			var frage := PhysicsRayQueryParameters3D.create(Vector3(q.x,y+0.7,q.y),Vector3(q.x+vor.x*2.2,y+0.7,q.y+vor.y*2.2),9)  # 8 = Baumstämme
			var treffer := raum.intersect_ray(frage)
			if not treffer.is_empty():
				anstoss[str(treffer.collider.name)+" "+str(Vector2i(q))] = true
	var gut := loch==0 and stufe<0.3 and anstoss.is_empty() and _lichte>4.0
	fehler += 0 if gut else 1
	print("LANDSTRASSE %s ok=%s Punkte=%d Löcher=%d größte Stufe je 2 m %.2f bei %s lichte Höhe %.2f Hindernisse=%s" % [
			name,gut,punkte.size(),loch,stufe,wo,_lichte,anstoss.keys().slice(0,8)])


func _boden(raum: PhysicsDirectSpaceState3D, o: Vector2) -> float:
	var t := raum.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(o.x,75,o.y),Vector3(o.x,-20,o.y),1))
	if t.is_empty():
		return INF
	# Liegt unter dem Treffer mit mindestens 2,6 m Luft (mehr als jeder Überbau dick ist) noch eine Fläche, war es eine Brücke.
	var oben := float(t.position.y)
	_wer = str(t.collider.get_parent().name)+"/"+str(t.collider.name)
	for k in 3:
		var u := raum.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(o.x,oben-0.05,o.y),Vector3(o.x,oben-14.0,o.y),1))
		if u.is_empty():
			break
		if oben-float(u.position.y)>2.6:
			var decke := raum.intersect_ray(PhysicsRayQueryParameters3D.create(u.position+Vector3.UP*0.3,u.position+Vector3.UP*14.0,1))
			_lichte = minf(_lichte,(float(decke.position.y) if not decke.is_empty() else oben)-float(u.position.y))
			return u.position.y
		oben = u.position.y
	return t.position.y
