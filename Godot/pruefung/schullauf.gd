extends "res://pruefung/hauslauf.gd"
## Die Figur wird einmalig auf den Hof gestellt. Ab da ausschließlich Gehaktionen.
var werte:={}
var bilder:=""
var ausfuehrlich:=false

func _probe(titel:String,ok:bool,wert) -> void:
	werte[titel]=ok
	print("SCHULWEG ",titel," ok=",ok," ",wert)

func _aufnahme(titel:String) -> void:
	if bilder.is_empty():return
	for i in 4:await w.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var datei:=bilder+titel+".png"
	_probe("bild_"+titel,w.get_viewport().get_texture().get_image().save_png(datei)==OK,datei)

func _feste_teile() -> void:
	var raum:PhysicsDirectSpaceState3D=h.get_world_3d().direct_space_state
	for probe in [
		["seitenwand",Vector3(5,1.4,-5.27),Vector3(8,1.4,-5.27),0,6.6],
		["austritt",Vector3(1.06,5.02,-6.76),Vector3(1.06,3.2,-6.76),1,3.42],
		["bruestung",Vector3(2.6,4.0,-6.11),Vector3(2.6,4.0,-7.72),2,-7.153],
		["erdgeschoss",Vector3(5,1,-11),Vector3(5,-1,-11),1,0],
		["obergeschoss",Vector3(5,4.4,-11),Vector3(5,3,-11),1,3.42],
		["podest",Vector3(1.7,2.4,-11.2),Vector3(1.7,1.1,-11.2),1,1.71],
		["fenster",Vector3(15,1.5,-4.55),Vector3(16.37,1.5,-4.55),0,15.745]
	]:
		var treffer:=raum.intersect_ray(PhysicsRayQueryParameters3D.create(h.to_global(probe[1]),h.to_global(probe[2]),1))
		var v:float=h.to_local(treffer.position)[probe[3]] if not treffer.is_empty() else INF
		_probe(probe[0],absf(v-probe[4])<0.03,v)
	for klasse in h._raeume:
		var tisch:Vector3=klasse.to_global(Vector3(2.12,1.30,0))
		var hit:=raum.intersect_ray(PhysicsRayQueryParameters3D.create(tisch,tisch-Vector3.UP,1))
		var y:float=klasse.to_local(hit.position).y if not hit.is_empty() else INF
		_probe("tisch_"+String(klasse.name),absf(y-0.74)<0.012,y)

func _fernkamera() -> void:
	var blick:=Camera3D.new()
	w.add_child(blick)
	blick.global_position=h.to_global(Vector3(8,3,80))
	blick.make_current()
	for i in 4:await w.get_tree().process_frame
	await w.get_tree().physics_frame
	var tisch:Vector3=h.to_global(Vector3(13.31,1.30,-4.55))
	var strahl:=PhysicsRayQueryParameters3D.create(tisch,tisch-Vector3.UP,1)
	var hit:Dictionary=figur.get_world_3d().direct_space_state.intersect_ray(strahl)
	var y:float=h.to_local(hit.position).y if not hit.is_empty() else INF
	_probe("fernkamera",blick.current and h._nah.visible and h._raeume[0].visible and absf(y-0.74)<0.012,y)
	w.kamera.aktivieren()
	blick.queue_free()
	for i in 3:await w.get_tree().process_frame

func _klasse(index:int) -> bool:
	var z:float=-1.70-8.62*index
	var weg:=[Vector2(5.1,z),Vector2(7.55,z),Vector2(11.19,z),Vector2(11.19,z-2.85)]
	var ok:=await _folge(weg)
	var geschoss:int=roundi(_ort().y/3.42)
	_probe("zimmer_%d%d" % [geschoss,index+1],ok and absf(_ort().x-11.19)<0.15,_ort())
	if not ok:return false
	if index==0:await _aufnahme("Unterricht"+str(geschoss))
	if index==0 and geschoss==0:await _fernkamera()
	weg.pop_back()
	weg.reverse()
	return await _folge(weg)

func _durchgang() -> void:
	var start:=_ort()
	_feste_teile()
	w.innen.sektor_bereit("S_N3_N2")
	var anzahl:=0
	for kind in h.get_parent().get_children():
		if kind.get_script()==h.get_script():anzahl+=1
	_probe("eindeutig",anzahl==1 and h==w.innen.schule,anzahl)
	var fenster:bool=h.innen(h.to_global(Vector3(11,0,0.9)))
	var tor:bool=h.innen(h.to_global(Vector3(5.1,0,0.9)))
	var klasse:bool=h.innen(h.to_global(Vector3(11,3.42,-4)))
	var dach:bool=h.innen(h.to_global(Vector3(11,7,-4)))
	_probe("hofkamera",not fenster and tor and klasse and not dach,[fenster,tor,klasse,dach])
	var grenze:bool=w.stadt.sektor_an(figur.global_position)==Vector2i(-3,-1)
	if ausfuehrlich:
		var hofweg:=[Vector2(24,33),Vector2(23.62,27.1),Vector2(23,24),Vector2(21,19),Vector2(18,15),Vector2(14,12),Vector2(10,10),Vector2(7,8),Vector2(5.73,6),Vector2(5.27,4)]
		var da:=await _folge(hofweg)
		_probe("sektorwechsel",da and grenze and w.stadt.sektor_an(figur.global_position)==Vector2i(-3,-2),_ort())
		if not da:return
	if not await _weg(Vector2(5.10,1.02)):
		_probe("hofweg",false,_ort())
		return
	_probe("torkamera",w.kamera._kamera.near<0.1 and is_equal_approx(w.kamera._arm.spring_length,1.47),w.kamera._arm.spring_length)
	await _aufnahme("Ankunft")
	var eingang:=await _weg(Vector2(5.10,-0.85))
	_probe("durchgang",eingang and h.spalt>1.17 and h._sperren[0].disabled and h._sperren[1].disabled,_ort())
	if not eingang:return
	_probe("innenkamera",w.kamera._kamera.near<0.1 and w.kamera._arm.spring_length<1.6,w.kamera._arm.spring_length)
	await _aufnahme("Eintreten")
	if not await _klasse(0):return
	if ausfuehrlich:
		if not await _klasse(1):return
		if not await _folge([Vector2(5.1,-19.44),Vector2(11.2,-19.44),Vector2(5.1,-19.44)]):
			_probe("leseecke",false,_ort())
			return
		_probe("leseecke",true,_ort())
	var oben:=[Vector2(5.1,-5.15),Vector2(2.65,-5.15),Vector2(2.65,-8.70),Vector2(2.65,-11.08),Vector2(1.04,-11.08),Vector2(1.04,-5.14),Vector2(5.1,-5.14)]
	for ziel in oben:
		if not await _weg(ziel):
			_probe("treppe_auf",false,_ort())
			return
		if ziel==oben[2]:await _aufnahme("Aufgang")
		if ziel==oben[3]:_probe("zwischenpodest",absf(_ort().y-1.71)<0.05,_ort())
	_probe("treppe_auf",absf(_ort().y-3.42)<0.04,_ort())
	if not await _klasse(0):return
	if ausfuehrlich and not await _klasse(1):return
	oben.reverse()
	if not await _folge(oben):
		_probe("treppe_ab",false,_ort())
		return
	_probe("treppe_ab",absf(_ort().y)<0.04,_ort())
	var rueckweg:=[Vector2(5.10,-1.7),Vector2(5.10,1.1),Vector2(5.27,4)]
	if ausfuehrlich:
		rueckweg.append_array([Vector2(5.73,6),Vector2(7,8),Vector2(10,10),Vector2(14,12),Vector2(18,15),Vector2(21,19),Vector2(23,24),Vector2(23.62,27.1),Vector2(24,33)])
	rueckweg.append(Vector2(start.x,start.z))
	var raus:=await _folge(rueckweg)
	for i in 27:await w.get_tree().physics_frame
	_probe("rueckkehr",raus and start.distance_to(_ort())<0.2,start.distance_to(_ort()))
	_probe("aussenkamera",w.kamera._kamera.near>0.4 and w.kamera._arm.spring_length>4.3,w.kamera._arm.spring_length)
	_probe("tuer_zu",h.spalt==0.0 and not h._sperren[0].disabled and not h._sperren[1].disabled,h.spalt)
	_probe("nahtlos",groesster_schritt<0.25 and not sprung and innen,[groesster_schritt,zeit])

func besuch(welt,schule,pfad:="",lang:=false) -> Dictionary:
	w=welt
	h=schule
	figur=w.spieler
	bilder=pfad
	ausfuehrlich=lang
	var ursprung:Transform3D=figur.global_transform
	var tempo:Vector3=figur.velocity
	var halt:bool=figur.gesperrt
	var yaw:float=w.kamera.yaw
	var folge:float=w.kamera.folge_yaw
	var pitch:float=w.kamera.pitch
	figur.gesperrt=false
	w.kamera.yaw=h.global_rotation.y
	w.kamera.folge_yaw=NAN
	w.kamera.pitch=-0.14
	var fern:Vector3=h.to_global(Vector3(8,3,80))
	h.aktualisieren(fern,fern,0.0)
	_probe("moebel_fern",not h._nah.visible and h._nah.process_mode==Node.PROCESS_MODE_DISABLED,h._nah.visible)
	figur.global_position=h.to_global(Vector3(24,-0.37,37) if lang else Vector3(5.27,0.07,4.32))
	figur.velocity=Vector3.ZERO
	for i in 33:await w.get_tree().physics_frame
	await _durchgang()
	_los()
	_probe("vollstaendig",werte.has("nahtlos"),_ort())
	figur.global_transform=ursprung
	figur.velocity=tempo
	figur.gesperrt=halt
	w.kamera.yaw=yaw
	w.kamera.folge_yaw=folge
	w.kamera.pitch=pitch
	return werte
