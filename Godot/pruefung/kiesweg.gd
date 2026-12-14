extends SceneTree
## Godot --headless --path Godot -s res://pruefung/kiesweg.gd
## Beide Ausgänge müssen mit der Spielerkapsel ohne Sprung erreichbar sein.

# Entspricht Spieler.GEHEN. Beim Start über -s ist dessen Konto-Autoload
# noch nicht registriert, deshalb die Kapsel unabhängig vom Spiel laden.
const GEHEN := 4.5

func _initialize() -> void:
	_probe.call_deferred()


# Mittellinie aus hofpflaster() in katharinenvorstadt.gdshaderinc.
func _punkt(x: float) -> Vector3:
	var z := 0.42*x-3.55+0.73*sin(x*0.29)+1.5876*smoothstep(3.5,17.5,x)
	return Vector3(-305.34-0.895*x-0.446*z,0,293.2+0.446*x-0.895*z)


func _probe() -> void:
	var stadt := Stadt.new()
	var kamera := Camera3D.new()
	root.add_child(kamera)
	kamera.position = Vector3(-312,8,294)
	stadt.fokus = kamera
	root.add_child(stadt)
	var frist := Time.get_ticks_msec()+45000
	while not stadt.ist_geladen("S_N1_P0"):
		if Time.get_ticks_msec()>frist:
			printerr("Sektor für den Kiesweg fehlt")
			quit(1)
			return
		await process_frame
	var figur := CharacterBody3D.new()
	var kapsel := CollisionShape3D.new()
	var form := CapsuleShape3D.new()
	form.radius = 0.35
	form.height = 1.8
	kapsel.shape = form
	kapsel.position.y = 0.9
	figur.add_child(kapsel)
	root.add_child(figur)
	var ok := true
	for start: float in [-0.8,18.6]:
		figur.position = _punkt(start)+Vector3.UP*7.1
		figur.velocity = Vector3.ZERO
		var ende := 18.6 if start<0 else -0.8
		var x := start
		for i in 12*Engine.physics_ticks_per_second:
			await physics_frame
			var delta := figur.get_physics_process_delta_time()
			var boden := figur.position*Vector3(1,0,1)
			if boden.distance_to(_punkt(ende))<0.17:
				break
			if boden.distance_to(_punkt(x))<0.24:
				x = move_toward(x,ende,0.16)
			var v := boden.direction_to(_punkt(x))*GEHEN
			figur.velocity.x = move_toward(figur.velocity.x,v.x,40.0*delta)
			figur.velocity.z = move_toward(figur.velocity.z,v.z,40.0*delta)
			if not figur.is_on_floor():
				figur.velocity += figur.get_gravity()*delta
			figur.move_and_slide()
		var rest := (figur.position*Vector3(1,0,1)).distance_to(_punkt(ende))
		print("KIESWEG ",start," bis ",ende," Rest ",rest," Position ",figur.position)
		ok = ok and rest<0.17
	stadt.fokus = null
	while not stadt._in_arbeit.is_empty():
		await process_frame
	stadt.queue_free()
	kamera.queue_free()
	figur.queue_free()
	await process_frame
	quit(0 if ok else 1)
