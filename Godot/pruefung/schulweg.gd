extends SceneTree
## Die Aufnahmen zeigen das Spiel mit geladenen Sektoren an denselben Standpunkten.
const LAGE:=Transform3D(Basis(Vector3.UP,0.0058845),Vector3(-1145.92102,20.28,-534.44397))
const HOF:=[Vector3(10.84,1.65,11.50),Vector3(6.78,2.52,0)]
const TOR:=[Vector3(7.72,1.66,4.80),Vector3(4.86,1.45,-1.23)]
const SCHULE:=[Vector3(28.1,10.38,29.3),Vector3(5.2,2.7,-9.6)]
var welt
var bild:=""
var k:=Camera3D.new()
var fehler:=0

func _initialize():
	_lauf.call_deferred()

func foto(name:String,ort:Array):
	k.global_position=LAGE*ort[0]
	k.look_at(LAGE*ort[1])
	k.make_current()
	for i in 16:await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(bild+name+".png")!=OK:fehler+=1
	print("SCHULE Foto ",name)

func _lauf():
	var args:=OS.get_cmdline_user_args()
	if not "--testkonto" in args:
		quit(1)
		return
	for a in args:
		if a.begins_with("--bild="):bild=a.trim_prefix("--bild=")
	for pfad in ["welt","welt_rauchtest","platanenschule"]:
		if not load("res://scripts/"+pfad+".gd").can_instantiate():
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
	k.fov=68
	k.far=2400
	k.near=0.055
	k.global_position=LAGE*HOF[0]
	k.make_current()
	welt.stadt.fokus=k
	welt.wetter.minuten_je_sekunde=0
	_wetter(14,0.0)
	for i in 850:
		await physics_frame
		if i>220 and welt.stadt.umgebung_geladen() and welt.stadt._in_arbeit.is_empty():break
	var vorher:bool="--vorher" in args
	for licht in [] if "--nur-gehen" in args else [["",14.0,0.0],["Abend",19.8,0.0],["Nacht",23.0,0.0],["Regen",13.5,1.0]]:
		_wetter(licht[1],licht[2])
		await foto("Schule"+licht[0],SCHULE)
		await foto("Hof"+licht[0],HOF)
		await foto("Tor"+licht[0],TOR)
		if not vorher:await innenbilder(licht[0])
		if "--kurz" in args:break
	_wetter(14,0.0)
	for x in [3.9,5.1,6.1]:
		for z in [-22,-12,-6,-2,0,1.1,3.8,6,9,13,16,19,24,29,33,36,39]:
			var p:=LAGE*Vector3(x,0,z)
			var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.8,p-Vector3.UP*2,1)
			var boden:=k.get_world_3d().direct_space_state.intersect_ray(q)
			if not boden.is_empty():print("SCHULE Boden ",x," ",z," ",boden.position.y-LAGE.origin.y)
	if not vorher and not "--nur-bilder" in args:await nachher()
	print("SCHULE Ende Fehler=",fehler)
	quit(0 if fehler==0 else 1)

func _wetter(stunde:float,regen:float):
	welt.wetter.stunde=stunde
	welt.wetter.naesse=regen
	welt.wetter.regen=regen
	welt.wetter._regen_ziel=regen
	welt.wetter._stelle()

func innenbilder(licht:String):
	await foto("Flur"+licht,[Vector3(4.85,1.59,-0.73),Vector3(5.61,1.37,-8.7)])
	await foto("Lech"+licht,[Vector3(8.13,1.59,-0.97),Vector3(11.84,1.24,-6.02)])
	await foto("Treppe"+licht,[Vector3(3.21,1.6,-4.88),Vector3(2.40,2.2,-9.6)])
	await foto("Kunst"+licht,[Vector3(14.98,5.08,-1.12),Vector3(10.85,4.65,-6.01)])
	if licht.is_empty():
		await foto("Garderobe",[Vector3(5.67,1.55,-10.0),Vector3(4.34,1.30,-15.08)])
		await foto("Lesen",[Vector3(7.6,1.62,-18.48),Vector3(11.48,1.01,-23.48)])
		await foto("Mathe",[Vector3(8.30,1.46,-9.61),Vector3(11.84,1.41,-15.02)])
		await foto("Heimat",[Vector3(11.0,5.02,-9.48),Vector3(11.25,4.63,-16.91)])
		await foto("Tafel",[Vector3(11.56,1.5,-5.34),Vector3(10.57,1.38,-8.75)])
		await foto("Podest",[Vector3(0.65,5.03,-5.73),Vector3(1.59,3.54,-11.31)])
		await foto("VonInnen",[Vector3(2.9,1.4,-5.19),Vector3(5.1,1.41,0.07)])

func nachher():
	var haus=welt.innen.schule
	if not is_instance_valid(haus):
		fehler+=1
		return
	k.clear_current()
	welt.kamera.aktivieren()
	welt.stadt.fokus=welt.spieler
	var lauf=load("res://pruefung/schullauf.gd").new()
	var werte:Dictionary=await lauf.besuch(welt,haus,bild,true)
	for key in werte:
		if not werte[key]:fehler+=1
