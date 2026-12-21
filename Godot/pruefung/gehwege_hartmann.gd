extends SceneTree
var world
func _initialize():
	call_deferred("go")
func go():
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	world=current_scene
	world.drehbuch.automatisch=false
	var p=world.spieler
	while world.auto==null: await physics_frame
	var cam=world.kamera
	var fehler := 0
	for seite in [0.0,-1.42,-2.1,1.42,2.1]:
		var start=Vector3(-1591.2,0,-74.9)+Vector3(-0.2903,0,0.957)*13.0+Vector3(0.957,0,0.2903)*seite
		p.setze_auf_boden(start)
		p.velocity=Vector3.ZERO
		for i in 30: await physics_frame
		for rueck in [false,true]:
			var von=p.global_position
			var blockiert=0
			var still=0
			Input.action_press("vorwaerts")
			for i in 176:
				var vor=p.global_position
				cam.yaw = (-2.83 if i<86 else 2.847)+PI if rueck else (2.847 if i<90 else -2.83)
				await physics_frame
				still=still+1 if vor.distance_to(p.global_position)<0.002 else 0
				blockiert=maxi(still,blockiert)
			Input.action_release("vorwaerts")
			var weg=(p.global_position.z-von.z)*(-1 if rueck else 1)
			print("WEG ",seite," rueck=",rueck," meter=",weg," still=",blockiert)
			if weg<8.0 or blockiert>6: fehler+=1
	print("KANTENTEST fehler=",fehler)
	for h in [0.12,0.18,0.22,1.2]:
		var start=Vector3(-1620,65,112)
		var boden=StaticBody3D.new()
		world.add_child(boden)
		for j in 2:
			var cs=CollisionShape3D.new()
			cs.shape=BoxShape3D.new()
			cs.shape.size=Vector3(5,1,6)
			cs.position=start+Vector3(0,-0.5+h*j,-6*j)
			boden.add_child(cs)
		p.global_position=start+Vector3.UP*0.08
		p.velocity=Vector3.ZERO
		cam.yaw=0
		for i in 20: await physics_frame
		Input.action_press("vorwaerts")
		for i in 85: await physics_frame
		Input.action_release("vorwaerts")
		print("BORD ",h," ",start.z-p.global_position.z," hoehe ",p.global_position.y-start.y)
		var laenge=start.z-p.global_position.z
		if (h<1 and laenge<5) or (h>1 and laenge>3): fehler+=1
		boden.queue_free()
		await physics_frame
	print("PARKBODEN ",world.verkehr.ausgerichtet," korrigiert=",world.verkehr.korrigiert)
	print("GESAMTWEGE ",fehler)
	quit(fehler)
