extends SceneTree
## Feste Motive und Laufprüfung am tatsächlichen Haus. --vorher ist auch auf dem alten Stand nutzbar.
const T := Transform3D(Basis(Vector3.UP,1.88843),Vector3(-1605.127,27.54,-46.065))
const BLICKE := [
	["Eingang",Vector3(-1.92,1.58,10.05),Vector3(0.25,1.5,5.6)],
	["Garten",Vector3(1.63,1.53,-9.41),Vector3(-0.15,1.31,-5.45)],
	["Zeile",Vector3(6,4.4,14),Vector3(-3.2,2.7,4.8)],
	["Diele",Vector3(1.11,1.55,5.36), Vector3(0.26,1.03,1.32)],
	["Wohnen",Vector3(0.69,1.55,0.06),Vector3(-0.38,1.06,-3.6)],
	["Essen",Vector3(-0.23,1.46,-0.88),Vector3(-1.05,1.32,3.8)],
	["Treppe",Vector3(0.73,1.49,4.97),Vector3(1.71,1.63,1.62)],
	["Oben",Vector3(0.67,4.46,-1.23),Vector3(-0.35,4.02,2.6)],
	["Zimmer",Vector3(0.36,4.38,-1.8),Vector3(-1.26,3.96,-4.66)],
	["Keller",Vector3(0.84,-1.34,4.26),Vector3(-0.68,-1.84,0.01)]
]
var welt
var k:=Camera3D.new()
var bild:=""
var fehler:=0

func _initialize():
	_lauf.call_deferred()

func warte(n:int):
	for i in n:await physics_frame

func wetter(stunde:float,regen:float):
	welt.wetter.stunde=stunde
	welt.wetter.minuten_je_sekunde=0
	welt.wetter.regen=regen
	welt.wetter._regen_ziel=regen
	welt.wetter.naesse=regen
	welt.wetter._stelle()

func foto(motiv:Array, licht:String):
	k.global_position=T*motiv[1]
	k.look_at(T*motiv[2])
	k.make_current()
	for i in 5:await process_frame
	await RenderingServer.frame_post_draw
	var datei:String=bild+motiv[0]+licht+".png"
	if root.get_texture().get_image().save_png(datei)!=OK:fehler+=1
	print("HAUS Foto ",motiv[0],licht)

func _lauf():
	var args:=OS.get_cmdline_user_args()
	if not "--testkonto" in args:
		quit(1)
		return
	for a in args:
		if a.begins_with("--bild="):bild=a.trim_prefix("--bild=")
	if not load("res://pruefung/hauslauf.gd").can_instantiate():
		quit(1)
		return
	for pfad in ["reihenhaus","innenraeume","welt","welt_rauchtest"]:
		var skript=load("res://scripts/"+pfad+".gd")
		if skript==null or not skript.can_instantiate():
			quit(1)
			return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt=current_scene
	if not "drehbuch" in welt:
		quit(1)
		return
	welt.drehbuch.automatisch=false
	while welt.auto==null:await physics_frame
	welt.hud.hide()
	welt.karte.hide()
	welt.add_child(k)
	k.far=2400
	k.near=0.045
	k.fov=69
	k.global_position=T*Vector3(0,1.6,8)
	welt.stadt.fokus=k
	k.make_current()
	wetter(15.5,0)
	for i in 800:
		await physics_frame
		if i>200 and welt.stadt.umgebung_geladen() and welt.stadt._in_arbeit.is_empty():break
	await warte(70)
	for j in [-9.0,-7.3,-6.2,-5.95,-5.8,-5.6,-4.3,1.0,4.1,5.3,5.6,5.95,6.2,7.3,8.0]:
		var punkt:=T*Vector3(1.13*signf(j),0,j)
		var treffer:=k.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(punkt+Vector3.UP*1.1,punkt-Vector3.UP*5,1))
		print("HAUS Boden ",j," ",treffer.get("position",Vector3.INF))
	if not "--nur-gehen" in args:
		for lage in [["",15.5,0.0],["Abend",19.3,0.0],["Nacht",23.0,0.0],["Regen",12.0,1.0]]:
			wetter(lage[1],lage[2])
			await warte(16)
			for i in BLICKE.size():
				if i>=3 and "--vorher" in args:break
				if lage[0]!="" and not i in [0,1,2,4]:continue
				await foto(BLICKE[i],lage[0])
			if "--kurz" in args:break
	wetter(15.5,0)
	if not "--vorher" in args:
		print("HAUS Tiere ",welt.innen.zuhause.tiere.size())
		k.clear_current()
		welt.kamera.aktivieren()
		welt.stadt.fokus=welt.spieler
		var pruefer=load("res://pruefung/hauslauf.gd").new()
		pruefer.foto=bild
		var result:Dictionary=await pruefer.pruefe(welt,welt.innen.zuhause)
		for wert in result.values():
			if not wert:fehler+=1
	await warte(56)
	print("HAUS Ende Fehler=",fehler)
	quit(0 if fehler==0 else 1)
