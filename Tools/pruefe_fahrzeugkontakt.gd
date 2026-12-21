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
	var ok:=true
	var letzter:= -1.0
	var a=world.auto
	for i in 135: await physics_frame
	var block=StaticBody3D.new()
	block.collision_layer=8
	block.collision_mask=0
	var form=CollisionShape3D.new()
	var zylinder=CylinderShape3D.new()
	zylinder.height=4
	zylinder.radius=0.235
	form.shape=zylinder
	block.add_child(form)
	world.add_child(block)
	var ort=Vector3(-1666,92,134)
	block.global_position=ort+Vector3.RIGHT*4
	var boden=StaticBody3D.new()
	var fahrbahn=CollisionShape3D.new()
	var box=BoxShape3D.new()
	box.size=Vector3(76,0.2,45)
	fahrbahn.shape=box
	boden.add_child(fahrbahn)
	world.add_child(boden)
	boden.global_position=ort-Vector3.UP*0.68
	world._steige_ein(a)
	for i in 3: await physics_frame
	for speed in [3.0,12.0,22.0]:
		a.global_position=ort
		a.rotation=Vector3(0,-PI/2,0)
		a.angular_velocity=Vector3.ZERO
		a.gravity_scale=0
		a.linear_velocity=Vector3.RIGHT*speed
		a._letzter_stoss=-10
		a._vorher=a.linear_velocity
		var vor=a.leben
		var max_x=0.0
		for i in 62:
			await physics_frame
			max_x=maxf(max_x,a.global_position.x-ort.x)
		var verlust:float=vor-a.leben
		ok=ok and max_x>1.3 and max_x<2.2 and verlust>letzter and (speed>3.0 or verlust==0.0)
		letzter=verlust
		print("TEST STAMM ",speed," Weg ",max_x," Schaden ",vor-a.leben," Leben ",a.leben)
	var leben:float=a.leben
	a.linear_velocity=Vector3.ZERO
	a.angular_velocity=Vector3.ZERO
	a.freeze=true
	a.global_position=Vector3(0,125,0)
	a.rotation.y=-PI/2
	var v=load("res://scripts/verkehrsauto.gd").new()
	world.add_child(v)
	var start=Vector3(-25,125,-1.5)
	v.setze_lage(start,Vector3.RIGHT)
	v.folge_weg(PackedVector3Array([start,start+Vector3.RIGHT*100]),50)
	for i in 420: await physics_frame
	ok=ok and v.position_jetzt().x < -4.5 and v.position_jetzt().x > -8 and v.geschwindigkeit_ms().length()<0.01 and is_equal_approx(leben,a.leben)
	print("TEST STOPP ",v.position_jetzt()," ",v.geschwindigkeit_ms()," ",a.leben)
	a.global_position+=Vector3.BACK*14
	for i in 135: await physics_frame
	print("TEST FREI ",v.position_jetzt()," ",v.geschwindigkeit_ms()," ",a.leben)
	ok=ok and v.position_jetzt().x>10 and is_equal_approx(leben,a.leben)
	var rad=load("res://scripts/wagenmesh.gd").radlagen(a.modell)[0]
	var ziel=a._huelle.to_global(Vector3(rad.x,rad.y,rad.z))
	ok=ok and a.reifentreffer(ziel,a.global_basis.x)
	for i in 210: await physics_frame
	ok=ok and a.reifen==[0.0,1.0,1.0,1.0] and absf(a._zug)>0.0
	print("TEST EINZELREIFEN ",a.reifen," Gesamt ",ok)
	quit(0 if ok else 1)
