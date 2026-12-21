extends SceneTree
## Vergleich mit festen Blickpunkten am Lech und über der Flur, auch im alten Spiel lauffähig.
const LUFT := [
	["Piste",Vector3(-3050,186,6440),Vector3(-2530,52,6340)],
	["Dorf",Vector3(-3440,224,7470),Vector3(-3610,56,7810)],
	["Felder",Vector3(-3170,208,5455),Vector3(-2910,46,5140)],
	["Nord",Vector3(-3410,191,2850),Vector3(-3600,31,2470)],
	["Wald",Vector3(-2690,161,4150),Vector3(-3110,42,4050)]
]
const WASSER := [
	["Inselpfad",Vector3(15.72,25.798434,631.3073),Vector3(7.72,10.798434,619.3073)],
	["Inselnord",Vector3(6,27,593),Vector3(7,11,569)],
	["Ostpfad",Vector3(85.52804,41.279364,1062),Vector3(77.52804,26.279364,1050)],
	["Ostknick",Vector3(61,43,1053),Vector3(55,25,1030)],
	["Nordpfad",Vector3(-368,10,-378),Vector3(-375.4,3.2,-379.8)],
	["Nordbogen",Vector3(-369,5.6,-335),Vector3(-389.6,2.39,-349.6)],
	["Waldsaum",Vector3(-69,9.1,741),Vector3(-85,6.1,750)],
	["Ostbank",Vector3(-287,12,1434),Vector3(-265,8.7,1430)],
	["Kieshang",Vector3(-346,15,1865),Vector3(-370,11.8,1880)],
	["Uferweg",Vector3(-355,39,1880),Vector3(-381,13.4,1880)],
	["Pfad",Vector3(-372,17,1874),Vector3(-382,13.6,1883)],
]
var welt
var k:=Camera3D.new()
var bild:=""
var fehler:=0

func _initialize():
	call_deferred("_lauf")

func warte(n:int):
	for i in n:await physics_frame

func aufnahme(titel:String):
	await RenderingServer.frame_post_draw
	var foto:=root.get_texture().get_image()
	if foto.is_empty() or foto.save_png(bild+titel+".png")!=OK:fehler+=1
	print("FLUR ",titel," Kacheln=",welt.sued.aktiv.size()," Sektoren=",welt.stadt._geladen.size()," FPS=",Engine.get_frames_per_second())

func punkt(d:Array,land:bool):
	k.position=d[1]
	k.look_at(d[2])
	k.make_current()
	welt.stadt.fokus=k
	var name:String=d[0]
	await warte(5)
	if land:
		var richtung:=Vector2(k.position.x,k.position.z)
		var e:Vector2i=welt.sued._ecke(richtung)
		for j in 160:
			await physics_frame
			if welt.sued.aktiv.has(e) and j>95:break
		if not welt.sued.aktiv.has(e):fehler+=1
		if "weite" in welt.sued:
			var doppelt:=0
			for r in welt.sued.weite.flaechen:
				if welt.sued.weite.flaechen[r].visible==welt.sued.aktiv.has(r):doppelt+=1
			if doppelt>0:fehler+=1
			print("FLUR Fehlende/mehrfache Flächen ",doppelt)
	else:
		var id:String=welt.stadt.eintrag_fuer(d[2]).get("id","")
		for j in 480:
			if welt.stadt.ist_geladen(id):break
			await physics_frame
		if not welt.stadt.ist_geladen(id):
			print("FLUR Sektor fehlt ",id)
			fehler+=1
		if name in ["Inselpfad","Inselnord"]:
			# Die westliche Wasserfläche gehört bereits zum Nachbarsektor.
			# Beim Kamerasprung aus dem Fuchstal müssen beide Ufer da sein.
			for nachbar in ["S_N1_P1","S_N1_P0","S_P0_P0"]:
				for j in 600:
					if welt.stadt.ist_geladen(nachbar):break
					await physics_frame
				if not welt.stadt.ist_geladen(nachbar):
					print("FLUR Nachbar fehlt ",nachbar)
					fehler+=1
		await warte(50)
	await aufnahme(name)
	if "--lichtreihe" in OS.get_cmdline_user_args() and name in ["Felder","Waldsaum","Nordbogen","Kieshang"]:
		for lage in [["Tag",14.0,0.0],["Abend",19.3,0.0],["Nacht",23.0,0.0],["Regen",14.0,1.0]]:
			wetter(lage[1],lage[2])
			k.position=d[1]
			k.look_at(d[2])
			await warte(14)
			await aufnahme(name+lage[0]+"Fern")
			k.position=d[1].lerp(d[2],0.65)
			k.look_at(d[2])
			await warte(14)
			await aufnahme(name+lage[0]+"Nah")
		wetter(15.5,0.0)

# Das sichtbare Netz für jeden korrigierten Sektor mit dem im Spiel
# geladenen Boden abgleichen. Auch vorberechnete Pakete müssen passen.
func pruefe_pfade():
	var wege:Dictionary=load("res://scripts/weganschluss.gd").daten
	var raum:PhysicsDirectSpaceState3D=k.get_world_3d().direct_space_state
	for id in wege:
		var netz:PackedVector3Array=wege[id].punkte.duplicate()
		load("res://scripts/strassenprofil.gd").runde(id,netz)
		var mitte:=netz[netz.size()/2]
		k.position=mitte+Vector3(8,15,12)
		k.look_at(mitte)
		k.make_current()
		welt.stadt.fokus=k
		for j in 600:
			await physics_frame
			if welt.stadt.ist_geladen(id):break
		if not welt.stadt.ist_geladen(id):
			print("FLUR FEHLT ",id)
			fehler+=1
			continue
		await warte(10)
		var n:=0
		var fehlt:=0
		var abstand:=0.0
		for i in range(0,netz.size(),3):
			var a:=netz[i]
			var b:=netz[i+1]
			var c:=netz[i+2]
			if absf((b-a).cross(c-a).y)<0.04:continue
			var p:=(a+b+c)/3.0
			var strahl:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.09,p-Vector3.UP*0.20,1)
			var treffer:=raum.intersect_ray(strahl)
			n+=1
			var delta:=INF if treffer.is_empty() else absf(treffer.position.y-p.y)
			if delta>0.015:
				if fehlt<3:print("FLUR Abweichung ",id," ",p," ",delta," ",treffer.get("position")," ",treffer.get("collider"))
				fehlt+=1
			abstand=maxf(abstand,delta)
		if n==0 or fehlt>0:fehler+=1
		print("FLUR Bodentest ",id," Proben=",n," Abweichungen=",fehlt," max_m=",abstand)
		await aufnahme(id)

func wetter(stunde:float,regen:float):
	welt.wetter.stunde=stunde
	welt.wetter.minuten_je_sekunde=0
	welt.wetter.regen=regen
	welt.wetter._regen_ziel=regen
	welt.wetter.naesse=regen
	welt.wetter._stelle()

func _lauf():
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--bild="):bild=a.trim_prefix("--bild=")
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt=current_scene
	welt.drehbuch.automatisch=false
	while welt.auto==null:await physics_frame
	if welt.sued.direkt:
		while not welt.sued.bereit:await physics_frame
	welt.hud.hide()
	welt.karte.hide()
	welt.sued.kurs.anzeige.get_parent().hide()
	welt.add_child(k)
	k.far=3000
	k.fov=65
	wetter(15.5,0)
	if "--ufer" not in args:
		for d in LUFT:await punkt(d,true)
	if "--luft" not in args:
		for d in WASSER:await punkt(d,false)
	if "--pfade" in args:await pruefe_pfade()
	# Die letzte Aufnahme läuft im Rückruf des Renderers. Vor dem Beenden
	# die angefangenen Sektoren samt zeitversetzter Ausstattung fertigstellen.
	var ruhig:=0
	for i in 900:
		await process_frame
		if welt.stadt.umgebung_geladen() and welt.stadt._in_arbeit.is_empty() and not welt.stadt._weitere_ausstattung:
			ruhig+=1
			if ruhig>=48:break
		else:
			ruhig=0
	if ruhig<48:
		print("FLUR Restarbeiten beim Beenden ",welt.stadt._in_arbeit.keys())
		fehler+=1
	await physics_frame
	print("FLUR Ende Fehler=",fehler)
	quit(0 if fehler==0 else 1)
