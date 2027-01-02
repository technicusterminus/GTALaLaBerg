extends SceneTree
## Zum Selbstspielen: startet das normale Spiel, aber gleich in Unterdießen, mit Auto daneben.
## Aufruf über Tools/spiele.ps1. Flüchtiges Konto (--testkonto), der eigene Spielstand bleibt unberührt.
##   --ziel=dorf        einer der Orte unten     --probe=DATEI.png  prüft, fotografiert und endet
const ORTE := {
	"dorf": Vector2(-3596.0,7706.0),
}


func _initialize() -> void:
	call_deferred("_lauf")


func _lauf() -> void:
	var ziel := "dorf"
	var probe := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ziel="):
			ziel = arg.trim_prefix("--ziel=")
		if arg.begins_with("--probe="):
			probe = arg.trim_prefix("--probe=")
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	var w = current_scene
	w.drehbuch.automatisch = false
	while w.auto==null:
		await physics_frame
	# Die Straße am Zielort: nächster Knoten des Wegenetzes und die Richtung zum übernächsten.
	var p: Vector2 = ORTE.get(ziel,ORTE.dorf)
	var strasse: Vector3 = w.polizei.naechster_punkt(Vector3(p.x,0,p.y))
	var vor := Vector3.FORWARD
	for weit: float in [12.0,20.0,35.0]:
		for i in 8:
			var q: Vector3 = w.polizei.naechster_punkt(strasse+Vector3(weit,0,0).rotated(Vector3.UP,i*PI/4))
			if q.distance_to(strasse)>6.0 and vor==Vector3.FORWARD:
				vor = (q-strasse).slide(Vector3.UP).normalized()
	var rechts := vor.cross(Vector3.UP)
	w.spieler.setze_auf_boden(strasse-vor*1.0-rechts*1.2)
	var boden := {}
	for i in 1200:
		await physics_frame
		var ort: Vector3 = strasse+rechts*1.6
		var s := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*40.0,ort+Vector3.DOWN*40.0,1,[w.auto.get_rid(),w.spieler.get_rid()])
		boden = w.get_world_3d().direct_space_state.intersect_ray(s)
		if i>60 and not boden.is_empty() and not w.spieler._warte_boden:
			break
	if boden.is_empty():
		push_warning("Kein Boden am Testort "+ziel)
		return
	# Das Auto erst jetzt holen: Vorher fände die Figur sein Dach statt der Straße.
	w.auto.freeze = true
	w.auto.global_transform = Transform3D(Basis.looking_at(vor,Vector3.UP),boden.position+Vector3.UP*0.6)
	w.auto.linear_velocity = Vector3.ZERO
	w.auto.angular_velocity = Vector3.ZERO
	w.auto.reset_physics_interpolation()
	w.auto.freeze = false
	w.kamera.yaw = atan2(-vor.x,-vor.z)
	print("TESTFAHRT ort=%s figur=%s auto=%s" % [ziel,w.spieler.global_position,w.auto.global_position])
	if probe=="":
		return
	await create_timer(9.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(probe)
	var weg: float = w.spieler.global_position.distance_to(w.auto.global_position)
	print("TESTFAHRT probe abstand=%.1f neigung=%.2f figur=%s auto=%s ok=%s" % [weg,w.auto.global_basis.y.y,
			w.spieler.global_position,w.auto.global_position,weg<6.0 and w.auto.global_basis.y.y>0.95])
	quit(0)
