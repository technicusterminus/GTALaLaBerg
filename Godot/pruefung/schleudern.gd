extends SceneTree
## Godot --headless --path Godot -s res://pruefung/schleudern.gd -- --testkonto
## Ein Wagen schiebt die Figur vor sich her, auch an eine Wand oder über sie hinweg. Dabei darf niemand
## schneller oder höher fliegen, als ein Aufprall werfen kann.
const TEMPO := 16.0
const HOCH := 4.0


func _initialize() -> void:
	_los.call_deferred()


func _los() -> void:
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	var welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null or not welt.spieler.is_on_floor(): await physics_frame
	for i in 120: await physics_frame
	var s = welt.spieler
	var w = welt.auto
	var ort: Vector3 = s.global_position
	var fehler := 0
	var teil := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--teil="): teil = int(arg.trim_prefix("--teil="))
	var faelle := []
	for v in [1.5,3.0,4.3,7.0]:
		for quer in [0.0,0.55,0.95]:
			for hoch in [0.0,0.5]: faelle.append([v,quer,hoch])
	if "--nur=dach" in OS.get_cmdline_user_args(): faelle.clear()
	for nr in faelle.size():
		if nr%3 != teil: continue
		var f: Array = faelle[nr]
		s.leben = 100.0
		if s._liegt_noch > 0.0: s._aufstehen()
		s.setze_auf_boden(ort)
		var vor: Vector3 = Vector3.FORWARD
		w.freeze = false
		w.global_transform = Transform3D(Basis(),ort-vor*4.2+Vector3(f[1],0.25+f[2],0))
		w.linear_velocity = Vector3.ZERO
		w.angular_velocity = Vector3.ZERO
		await physics_frame
		var top := 0.0
		var hoehe := 0.0
		var wagen := 0.0
		var wo := ""
		for i in 170:
			# Der Fahrer bleibt auf dem Gas, egal was im Weg steht.
			w.linear_velocity = vor*f[0]+Vector3.UP*w.linear_velocity.y
			s.leben = 100.0
			await physics_frame
			var t: float = s.velocity.length()
			if t > top:
				top = t
				wo = "Bild %d v=%s plattform=%s boden=%s wand=%s liegt=%.2f y=%.2f" % [i,s.velocity,s.get_platform_velocity(),s.is_on_floor(),s.is_on_wall(),s._liegt_noch,s.global_position.y-ort.y]
			hoehe = maxf(hoehe,s.global_position.y-ort.y)
			wagen = maxf(wagen,w.linear_velocity.length())
		var gut := top < TEMPO and hoehe < HOCH and wagen < 30.0
		if not gut: fehler += 1
		print("SCHLEUDER %.1f m/s quer %.2f hoch %.1f ok=%s tempo=%.1f hoehe=%.1f wagen=%.1f  %s" % [f[0],f[1],f[2],gut,top,hoehe,wagen,wo])
	# Verkehrswagen, auf dem die Figur steht: Er springt auf eine andere Höhe oder ganz woandershin.
	w.global_position = ort+Vector3(60,1,0)
	var v: Node3D = welt.verkehr.autos.filter(func(x): return is_instance_valid(x) and not x.ist_geparkt())[teil]
	v.set_physics_process(false)
	for f: Array in [[0.0,0.0],[0.0,1.1],[0.0,-1.1],[0.0,3.0],[40.0,0.0],[3.0,0.5]]:
		if s._liegt_noch > 0.0: s._aufstehen()
		s.setze_auf_boden(ort)
		v.setze_lage(ort+Vector3(0,0.0,0),Vector3.RIGHT)
		for i in 3: await physics_frame
		s.global_position = ort+Vector3.UP*2.2
		s.velocity = Vector3.ZERO
		for i in 50: await physics_frame
		var oben: float = s.global_position.y-ort.y
		v.setze_lage(ort+Vector3(f[0],f[1],0),Vector3.RIGHT)
		# Im selben Augenblick verliert sie den Halt.
		for i in 3:
			await physics_frame
			s.velocity.y = maxf(s.velocity.y,3.0)
		var top := 0.0
		var hoehe := 0.0
		var wo := ""
		for i in 60:
			await physics_frame
			hoehe = maxf(hoehe,s.global_position.y-ort.y)
			if s.velocity.length() > top:
				top = s.velocity.length()
				wo = "Bild %d v=%s plattform=%s boden=%s" % [i,s.velocity,s.get_platform_velocity(),s.is_on_floor()]
		var gut: bool = top < TEMPO and hoehe < HOCH+maxf(0.0,f[1])
		if not gut: fehler += 1
		print("SCHLEUDER Dach quer %.1f hoch %.1f ok=%s steht_auf=%.2f tempo=%.1f hoehe=%.1f  %s" % [f[0],f[1],gut,oben,top,hoehe,wo])
	# Gegenprobe: Vom fahrenden Wagen springt man mit dessen Fahrt ab.
	s.setze_auf_boden(ort)
	v.setze_lage(ort,Vector3.RIGHT)
	for i in 3: await physics_frame
	s.global_position = ort+Vector3.UP*1.6
	for i in 40: await physics_frame
	for i in 30:
		v.setze_lage(ort+Vector3(0.1*i,0,0),Vector3.RIGHT)
		await physics_frame
	s.velocity.y = 3.0
	v.setze_lage(ort+Vector3(3.0,0,0),Vector3.RIGHT)
	await physics_frame
	await physics_frame
	var fahrt: float = s.velocity.x
	if absf(fahrt-6.0) > 1.5: fehler += 1
	print("SCHLEUDER Mitfahrt ok=",absf(fahrt-6.0) <= 1.5," tempo=",fahrt)
	print("SCHLEUDER Ende Fehler=",fehler)
	quit(mini(fehler,1))
