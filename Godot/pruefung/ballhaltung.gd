extends "res://pruefung/alltagstest.gd"
## Echte Armaturen über viele Animationstakte und bei jedem Ballwechsel prüfen.
func _lauf() -> void:
	if not "--testkonto" in OS.get_cmdline_user_args(): quit(1); return
	var spiel = load("res://scripts/minispiele/ballspiel.gd").new()
	spiel.neu([],2,1,1471)
	var leute := []
	var cam := Camera3D.new()
	root.add_child(cam)
	var sonne := DirectionalLight3D.new()
	root.add_child(sonne)
	sonne.rotation_degrees = Vector3(-48,24,0)
	var feld = load("res://scripts/minispiele/feld.gd").new()
	feld.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(feld)
	feld.spiel = spiel
	feld._ball_bauen()
	feld.add_child(feld.kamera)
	feld.kamera.fov = 43.0
	cam.make_current()
	var blickfehler := 0
	var max_kugel := 0.0
	for i in 4:
		var person = load("res://scripts/minispiele/spielerfigur.gd").new()
		root.add_child(person)
		person.baue(i)
		leute.append(person)
	await process_frame
	var max_mass := 0.0
	var max_arm := 0.0
	var max_ball := 0.0
	var max_griff := 0.0
	var proben := 0
	var bilder := {}
	for t in 3600:
		if spiel.sieger >= 0: spiel.neu([],2,1,1471+t)
		spiel.schritt(1.0/60)
		feld._rolle(1.0/60)
		feld._kamera(1.0/60)
		var kamera: Camera3D = feld.kamera
		var mass: Vector3 = feld.ball.basis.get_scale()
		max_kugel = maxf(max_kugel,mass.distance_to(Vector3.ONE))
		if not kamera.is_position_in_frustum(spiel.ball) or not kamera.is_position_in_frustum(spiel.zielkorb(spiel.angriff())):
			blickfehler += 1
		for i in 4:
			var a = spiel.feld[i]
			if not kamera.is_position_in_frustum(a.ort) or not kamera.is_position_in_frustum(a.ort+Vector3.UP*2.2):
				blickfehler += 1
			var person = leute[i]
			person.stelle(a,spiel.ball,spiel.besitz == i,1.0/60)
			var sk: Skeleton3D = person._sk
			var abstand := INF
			for arm in person._arme:
				if arm.has(-1): quit(1); return
				for j in 3:
					var b: Transform3D = sk.get_bone_global_pose(arm[j])
					if not b.is_finite(): quit(1); return
					max_mass = maxf(max_mass,(b.basis.get_scale()-Vector3.ONE).length())
					if j == 2:
						abstand = minf(abstand,spiel.ball.distance_to(sk.to_global(b.origin)))
						continue
					var lang := b.origin.distance_to(sk.get_bone_global_pose(arm[j+1]).origin)
					var ruhe := sk.get_bone_global_rest(arm[j]).origin.distance_to(sk.get_bone_global_rest(arm[j+1]).origin)
					max_arm = maxf(max_arm,absf(lang-ruhe))
			if i == spiel.besitz and a.aktion == "laden" and a.wurfzeit > 0.2:
				max_griff = maxf(max_griff,abstand)
				proben += 1
			if i == spiel.besitz and a.aktion == "dribbeln" and a.dribbel > 0.98:
				max_ball = maxf(max_ball,abstand)
		if t in [10,100,500,1500,3599]:
			print("HALTUNG ",t," Maß ",max_mass," Arm ",max_arm," Kontakt ",max_griff," Dribbeln ",max_ball)
		if not bild.is_empty() and spiel.besitz >= 0:
			var nr: int = spiel.besitz
			var s = spiel.feld[nr]
			var titel: String = s.aktion + str(nr)
			if not bilder.has(titel) and ((s.aktion == "laden" and s.wurfzeit>0.52) or (s.aktion == "dribbeln" and s.dribbel>0.98 and t>50)):
				bilder[titel] = true
				cam.position = s.ort + Vector3.UP*1.35 + s.blick.rotated(Vector3.UP,0.68)*2.1
				cam.look_at(s.ort+Vector3.UP*1.08)
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(bild + titel + ".png")
	print("HALTUNG Ende ",proben," Wurfgriffe ",bilder.keys())
	print("HALTUNG Kugel ",max_kugel," Blickfehler ",blickfehler)
	quit(0 if blickfehler==0 and max_kugel<0.00001 and max_mass<0.002 and max_arm<0.001 and max_griff<0.36 and max_ball<0.32 and proben>0 else 1)
