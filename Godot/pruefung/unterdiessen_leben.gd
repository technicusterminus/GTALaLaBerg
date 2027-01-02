extends SceneTree
## Leben in Unterdießen: fahrende Wagen bleiben auf der Fahrbahn und kommen voran, Passanten gehen,
## Parker stehen auf dem Boden. Aufruf mit -s und -- --spielbeginn=frei --testkonto [--bild=PRÄFIX].
const DAUER := 45.0
var w: Node
var k := Camera3D.new()
var bild := ""
var fehler := 0


func _initialize() -> void:
	call_deferred("_lauf")


func _pruefe(name: String, ok: bool, wert: Variant) -> void:
	fehler += int(not ok)
	print("DORFLEBEN %s ok=%s %s" % [name,ok,wert])


func _davor(a: Node3D) -> String:
	var namen := PackedStringArray()
	for b in w.verkehr.autos:
		if b!=a and b.position_jetzt().distance_to(a.position_jetzt())<14.0:
			namen.append("Wagen %.1f m" % b.position_jetzt().distance_to(a.position_jetzt()))
	for p in w.verkehr.passanten:
		if is_instance_valid(p) and p.global_position.distance_to(a.position_jetzt())<14.0:
			namen.append("Passant %.1f m" % p.global_position.distance_to(a.position_jetzt()))
	return ", ".join(namen)


func _foto(name: String, auge: Vector3, ziel: Vector3) -> void:
	if bild.is_empty():
		return
	k.look_at_from_position(auge,ziel)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(bild+name+".png")


func _lauf() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bild="):
			bild = arg.trim_prefix("--bild=")
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	w = current_scene
	w.drehbuch.automatisch = false
	while w.auto==null:
		await physics_frame
	w.hud.hide()
	w.wetter.stunde = 11.0
	w.add_child(k)
	k.fov = 59.0
	k.make_current()
	w.spieler.set_physics_process(false)
	w.spieler.visible = false
	var mitte := Vector3(-3560,0,7716)
	mitte.y = w.sued.grund(mitte)
	w.spieler.global_position = mitte+Vector3.UP*25.0
	k.look_at_from_position(mitte+Vector3.UP*2.4,mitte+Vector3(20,1.5,6))
	var karte := Image.new()
	karte.load_png_from_buffer(FileAccess.get_file_as_bytes("res://strecke/unterdiessen_boden.bin"))
	var frist := Time.get_ticks_msec()+25000
	while w.sued.dorfbau.offen()>0 or w.sued.dorfbau.get_child_count()<20:
		if Time.get_ticks_msec()>frist:
			break
		await create_timer(0.2).timeout
	var wagen: Array = w.verkehr.autos.filter(func(a): return a.has_meta("dorf"))
	var ab := {}
	var weg := {}
	var steht := {}
	var daneben := 0
	var proben := 0
	var hoch := 0.0
	var leute_max := 0
	var gegangen := {}
	var beginn := Time.get_ticks_msec()
	while Time.get_ticks_msec()-beginn<DAUER*1000.0:
		await create_timer(0.5).timeout
		for a in wagen:
			var p: Vector3 = a.position_jetzt()
			if ab.has(a):
				var s: float = p.distance_to(ab[a])
				weg[a] = weg.get(a,0.0)+s
				steht[a] = 0.0 if s>0.3 else steht.get(a,0.0)+0.5
				steht["max"] = maxf(steht.get("max",0.0),steht[a])
				if steht[a]==6.0:
					print("DORFLEBEN steht ",wagen.find(a)," bei ",p," vor ihm ",_davor(a))
			ab[a] = p
			# Abstand zum Fahrbahnrand in Metern, innen positiv
			var b := Vector2i(floori((p.x+4000.0)/0.4),floori((p.z-7200.0)/0.4))
			proben += 1
			if (karte.get_pixelv(b).r8-128)*3.2/127.0<0.45:
				daneben += 1
				if daneben%8==1:
					print("DORFLEBEN daneben ",wagen.find(a)," bei ",p," Versatz %.2f überholt %s" % [a._seitversatz,a._ueberholt])
			var luft := absf(p.y-w.sued.grund(p))
			if luft>0.45 and luft>hoch:
				print("DORFLEBEN Höhe ",wagen.find(a)," bei ",p," %.2f Weghöhe %.2f" % [luft,a.weg.ort.y-w.sued.grund(a.weg.ort)])
			hoch = maxf(hoch,luft)
		var leute := 0
		for p in w.verkehr.passanten:
			if is_instance_valid(p) and p.global_position.distance_to(mitte)<160.0:
				leute += 1
				if gegangen.has(p):
					gegangen[p][1] += minf(p.global_position.distance_to(gegangen[p][0]),3.0)
					gegangen[p][0] = p.global_position
				else:
					gegangen[p] = [p.global_position,0.0]
		leute_max = maxi(leute_max,leute)
	_pruefe("wagen",wagen.size()==9,wagen.size())
	_pruefe("wagen_bleiben",wagen.all(func(a): return Rect2(-4000,7200,1080,1040).has_point(Vector2(a.weg.ort.x,a.weg.ort.z))) and not w.verkehrsnaehe._pool.any(func(a): return is_instance_valid(a) and a.has_meta("dorf")),w.verkehrsnaehe._pool.size())
	_pruefe("wagen_fahren",wagen.all(func(a): return weg.get(a,0.0)>DAUER*2.5),wagen.map(func(a): return roundi(weg.get(a,0.0))))
	_pruefe("wagen_auf_fahrbahn",daneben<=proben/50,"%d von %d Proben" % [daneben,proben])
	_pruefe("wagen_am_boden",hoch<0.45,"%.2f m" % hoch)
	_pruefe("wagen_stecken_nicht",steht.get("max",0.0)<12.0,"%.1f s" % steht.get("max",0.0))
	_pruefe("passanten",leute_max>=5,leute_max)
	var geher := gegangen.values().filter(func(g): return g[1]>6.0).size()
	_pruefe("passanten_gehen",geher>=4,[geher,gegangen.size()])
	var parker := 0
	var geerdet := 0
	for feld: Array in w.verkehr.parkfelder.values():
		for p: Dictionary in feld:
			if Rect2(-4000,7200,1080,1040).has_point(Vector2(p.lage.origin.x,p.lage.origin.z)):
				parker += 1
				if absf(p.lage.origin.y-w.sued.grund(p.lage.origin))<0.4:
					geerdet += 1
	_pruefe("parker",parker>=80 and geerdet==parker,[geerdet,parker])
	if not bild.is_empty():
		var nah: Node3D = null
		for p in w.verkehr.passanten:
			if is_instance_valid(p) and (nah==null or p.global_position.distance_to(mitte)<nah.global_position.distance_to(mitte)):
				nah = p
		if nah!=null:
			await _foto("passant",nah.global_position+Vector3(4.5,1.9,5.5),nah.global_position+Vector3.UP*1.1)
		var a: Node3D = wagen[0]
		for b: Node3D in wagen:
			if b.position_jetzt().distance_to(mitte)<a.position_jetzt().distance_to(mitte):
				a = b
		await _foto("wagen",a.position_jetzt()+Vector3(7,2.4,7),a.position_jetzt()+Vector3.UP*0.8)
	print("DORFLEBEN ende fehler=%d" % fehler)
	quit(fehler)
