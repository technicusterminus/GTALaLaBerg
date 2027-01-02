extends SceneTree
## Start über teste_godot_verdeckt.py mit --spielbeginn=frei und optional --bild=...
var welt
var p
var fehler := 0
var bild := ""
var namen := ["Lech", "Klinikum", "Eintauchen", "Tiefe", "Treten", "Brust", "Kraul", "Stilwechsel", "Waffe", "Land", "Gangart", "Uferausstieg"]

func _initialize():
	call_deferred("_lauf")

func pruefe(i: int, wert, gut: bool):
	print("LECH ", namen[i], " ", "ok " if gut else "FEHLT ", wert)
	if not gut:
		fehler += 1

func zeit(n: int):
	for i in n:
		await physics_frame

func foto(name: String):
	if bild.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(bild + name + ".png")

func tempo() -> float:
	var start: Vector3 = p.global_position
	await zeit(60)
	var verschiebung: Vector3 = p.global_position - start
	return Vector2(verschiebung.x, verschiebung.z).length() * Engine.physics_ticks_per_second / 60.0

func _sprungproben(lech: Vector3, k: Camera3D) -> void:
	namen.append_array(["Absprung","Kein_Dauersprung","Eingabepuffer","Decke","Ufer_ohne_Anlauf"])
	welt.kamera.yaw = -PI/2
	p.global_position = lech-Vector3.UP*0.91
	p.velocity = Vector3.ZERO
	await zeit(8)
	k.position = lech+Vector3(1.7,1.3,5.5)
	k.look_at(lech+Vector3(1.7,1.3,0))
	Input.action_press("vorwaerts")
	Input.action_press("springen")
	await zeit(30)
	Input.action_release("vorwaerts")
	var weg: Vector3 = p.global_position-lech
	pruefe(12,weg,not p.schwimmt and weg.y>0.72 and weg.x>1.45)
	await foto("wassersprung")
	await zeit(92)
	Input.action_release("springen")
	pruefe(13,p.global_position,p.schwimmt and absf(p.global_position.y-lech.y+0.91)<0.12)

	# Ein kurzer Druck beim Eintauchen muss reichen, selbst wenn beim ersten
	# Schwimmtakt die Taste bereits losgelassen ist.
	p._schwimmende()
	p.global_position = lech-Vector3.UP*0.15
	p.velocity = Vector3.DOWN*3
	Input.action_press("springen")
	await zeit(1)
	Input.action_release("springen")
	await zeit(16)
	pruefe(14,p.velocity,not p.schwimmt and p.velocity.y>2 and p.global_position.y>lech.y)

	# Definierte Prüfgeometrie mitten im Fluss, damit die kurze Reichweite und
	# die neue Sprungweite unabhängig von der Form des echten Ufers geprüft sind.
	p.global_position = lech-Vector3.UP*0.91
	p.velocity = Vector3.ZERO
	var steg := StaticBody3D.new()
	welt.add_child(steg)
	for lage: Vector3 in [Vector3(2.74,0.22,0),Vector3(0,1.39,0)]:
		var form := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.08,0.26,3)
		form.shape = box
		form.position = lech+lage
		steg.add_child(form)
	await zeit(8)
	var gesperrt: Vector3 = p._ufer_suchen(lech.y,Vector3.RIGHT,true)
	pruefe(15,gesperrt,not gesperrt.is_finite())
	steg.get_child(1).queue_free()
	await zeit(4)
	Input.action_press("springen")
	await zeit(1)
	Input.action_release("springen")
	await zeit(45)
	weg = p.global_position-lech
	pruefe(16,weg,p.is_on_floor() and not p.schwimmt and weg.x>1.65 and weg.x<2.31 and absf(weg.y-0.35)<0.06)
	steg.queue_free()
	await zeit(2)

func _lauf():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bild="):
			bild = arg.trim_prefix("--bild=")
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null:
		await physics_frame
	p = welt.spieler
	var land: Vector3 = p.global_position
	var lech := Vector3(-232, 0, 88)
	var vorhanden: bool = "wasser" in p
	var pegel: float = p.wasser.pegel(lech) if vorhanden else -INF
	pruefe(0,pegel,is_finite(pegel))
	pruefe(1,land,vorhanden and not is_finite(p.wasser.pegel(land)))
	var k := Camera3D.new()
	welt.add_child(k)
	k.make_current()
	welt.stadt.fokus = k
	welt.hud.hide()
	welt.karte.hide()
	welt.wetter.stunde = 13
	welt.wetter.minuten_je_sekunde = 0
	k.position = lech + Vector3(5,3,1)
	k.look_at(lech)
	await zeit(120)
	if not is_finite(pegel):
		for i in range(2,10):
			pruefe(i,"kein Wasseranschluss",false)
		await foto("ufer")
	else:
		lech.y = pegel
		k.position = lech + Vector3(4,1.3,1)
		k.look_at(lech)
		p.global_position = lech + Vector3.UP * 0.6
		p.velocity = Vector3.ZERO
		await zeit(60)
		pruefe(2,p.schwimmt,p.schwimmt)
		var tiefe: float = pegel - p.global_position.y
		pruefe(3,tiefe,tiefe >= 0.8 and tiefe <= 1.05)
		var still := await tempo()
		pruefe(4,still,still < 0.1)
		await foto("ufer")
		var vorher: int = p.waffe.schuesse
		var gesperrt: bool = not p.feuere_auf(p.global_position+Vector3.RIGHT*8)
		Input.action_press("feuer")
		Input.action_press("vorwaerts")
		var brust := await tempo()
		pruefe(5,brust,brust >= 1.95 and brust <= 2.15)
		k.look_at(p.global_position + Vector3.UP)
		await foto("brust")
		Input.action_press("rennen")
		var kraul := await tempo()
		pruefe(6,kraul,kraul >= 3.15 and kraul <= 3.35)
		var sprint: bool = p._zug != null and p._zug.kraul
		k.position = p.global_position + Vector3(4,2,1)
		k.look_at(p.global_position + Vector3.UP)
		await foto("kraul")
		Input.action_release("rennen")
		Input.action_release("feuer")
		await zeit(30)
		Input.action_release("vorwaerts")
		pruefe(7,sprint,sprint and p._zug != null and not p._zug.kraul)
		pruefe(8,p.waffe.schuesse,gesperrt and p.waffe.schuesse == vorher and not p.waffe.visible)
		await _sprungproben(lech,k)
		var raus := 0
		for punkt in [Vector3(-127.2,0,88),Vector3(-281,0,120)]:
			var ost: bool = punkt.x > -200
			var wasser: float = p.wasser.pegel(punkt)
			if not is_finite(wasser):
				print("UFER kein Wasser ", punkt)
				continue
			punkt.y = wasser
			k.position = punkt + Vector3(0,2.4,6)
			k.look_at(punkt + Vector3(2 if ost else -2,0,0))
			p.global_position = punkt + Vector3.UP*0.1
			p.velocity = Vector3.ZERO
			welt.kamera.yaw = -PI/2 if ost else PI/2
			await zeit(60)
			var drin: bool = p.schwimmt
			Input.action_press("vorwaerts")
			Input.action_press("rennen")
			await zeit(125)
			Input.action_release("rennen")
			Input.action_release("vorwaerts")
			await zeit(30)
			var gelandet: bool = drin and p.is_on_floor() and not p.schwimmt and p.waffe.visible and absf(p.global_position.x-punkt.x)>2.0
			print("UFER ",punkt," nach ",p.global_position," an Land ",gelandet)
			if gelandet:
				raus += 1
			var seite:="ost" if ost else "west"
			await foto(seite)
			if "--lichtreihe" in OS.get_cmdline_user_args():
				var start:Transform3D=k.transform
				for lage in [["Tag",13.0,0.0],["Abend",19.75,0.0],["Nacht",23.0,0.0],["Regen",13.0,1.0]]:
					welt.wetter.stunde=lage[1]
					welt.wetter.regen=lage[2]
					welt.wetter._regen_ziel=lage[2]
					welt.wetter.naesse=lage[2]
					welt.wetter._stelle()
					k.transform=start
					await zeit(16)
					await foto(seite+lage[0]+"Nah")
					k.position=punkt+Vector3(-10 if ost else 10,7,18)
					k.look_at(punkt)
					await zeit(16)
					await foto(seite+lage[0]+"Fern")
				k.transform=start
				welt.wetter.regen=0.0
				welt.wetter._regen_ziel=0.0
				welt.wetter.naesse=0.0
				welt.wetter._stelle()
		pruefe(11,raus,raus == 2)
		p.setze_auf_boden(land)
		await zeit(60)
		pruefe(9,p.global_position,not p.schwimmt and p.waffe.visible and p.is_on_floor())
	pruefe(10,root.has_node("Gamepad"),"_gang" in p and root.has_node("Gamepad") and not root.has_node("Spielpad"))
	print("LECH fehler=",fehler)
	quit(0 if fehler == 0 else 1)
