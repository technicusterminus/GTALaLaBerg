extends SceneTree
## Unterdießen: Blicke von denselben Standorten und in dieselbe Richtung wie die Ortsansicht.
##   --testkonto --kein-mausfang --spielbeginn=frei   --bild=ORDNER/   --nur=platz,feuerwehr
## Freier Standort auf der ganzen Karte statt der Liste: --ort=NAME,x,z,Blickrichtung,Neigung,Augenhöhe
# Name, Breite, Länge, Blickrichtung in Grad, Neigung in Grad
const BLICKE := [
	["platz",47.97933,10.82763,300.0,0.0],
	["gemeinde",47.98027,10.82930,230.0,0.0],
	["kreuzung",47.98035,10.82874,180.0,0.0],
	["feuerwehr",47.98135,10.82839,90.0,0.0],
	["stadel",47.97941,10.82639,200.0,0.0],
	["bahnhofstr_ost",47.98002,10.83196,90.0,0.0],
	["bahnhofstr_west",47.97998,10.83446,270.0,0.0],
	["wiesbach",47.97874,10.82727,190.0,0.0],
	["ellighofer",47.98292,10.82831,180.0,0.0],
	["sued",47.97766,10.83110,330.0,0.0],
	["haltestelle",47.978739,10.827390,235.0,0.0],
	["kirche",47.97985,10.82720,250.0,8.0],
]
var w
var k := Camera3D.new()
var bild := ""
var nur := PackedStringArray()
var frei := []


func _initialize() -> void:
	call_deferred("_lauf")


static func ort(breite: float, laenge: float) -> Vector2:
	return Vector2((laenge-10.86890)*74560.7-605.0,-(breite-48.04870)*111191.2+100.0)


func _lauf() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bild="):
			bild = arg.trim_prefix("--bild=")
		if arg.begins_with("--nur="):
			nur = arg.trim_prefix("--nur=").split(",")
		if arg.begins_with("--ort="):
			var t := arg.trim_prefix("--ort=").split(",")
			frei.append([t[0],Vector2(t[1].to_float(),t[2].to_float()),t[3].to_float(),t[4].to_float(),t[5].to_float()])
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	w = current_scene
	w.drehbuch.automatisch = false
	while w.auto==null:
		await physics_frame
	w.hud.hide()
	w.add_child(k)
	k.fov = 59.0            # senkrecht; waagrecht 90 Grad bei 16:9 wie in der Ortsansicht
	k.far = 6000.0
	k.make_current()
	w.spieler.set_physics_process(false)
	var liste := frei
	if frei.is_empty():
		for e: Array in BLICKE:
			if nur.is_empty() or e[0] in nur:
				liste.append([e[0],ort(e[1],e[2]),e[3],e[4],2.4])
	for e: Array in liste:
		var p: Vector2 = e[1]
		# Erst die Umgebung laden, dann den Boden suchen: in der Stadt liefert ihn nur die Kollision.
		w.spieler.global_position = Vector3(p.x,70.0,p.y)
		for i in 400:
			await physics_frame
			if i>20 and is_finite(w.sued.grund(Vector3(p.x,60,p.y))):
				break
		var auge := Vector3(p.x,w.sued.grund(Vector3(p.x,60,p.y))+e[4],p.y)
		var a := deg_to_rad(e[2])
		var n := deg_to_rad(e[3])
		w.spieler.global_position = auge+Vector3.UP*30.0
		w.spieler.visible = false
		k.look_at_from_position(auge,auge+Vector3(sin(a)*cos(n),sin(n),-cos(a)*cos(n)))
		# Erst fotografieren, wenn zwei Sekunden lang keine Kachel mehr dazukommt.
		var still := 0
		var zahl := -1
		var frist := Time.get_ticks_msec()+20000
		while still<40 and Time.get_ticks_msec()<frist:
			await create_timer(0.05).timeout
			var jetzt: int = w.sued.aktiv.size()*100000+w.sued.get_child_count()
			var dorf: Node = w.sued.get("dorfbau")
			if dorf!=null:
				jetzt += dorf.offen()*7
			still = still+1 if jetzt==zahl else 0
			zahl = jetzt
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(bild+e[0]+".png")
		print("DORF ",e[0]," boden=%.2f kacheln=%d aufrufe=%d" % [auge.y-float(e[4]),w.sued.aktiv.size(),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	quit(0)
