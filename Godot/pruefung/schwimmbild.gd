extends "res://pruefung/alltagstest.gd"
## Mit --fixed-fps 30, --spielbeginn=frei und optional --bild=<Präfix>.
## --vorher vermisst den alten Stand. --kurz beschränkt die Fotos auf den Tag.
## --folge speichert jeden Bildtakt der beiden Erwachsenenzyklen für die Sichtkontrolle.
const ORT := Vector3(-232,0,88)
const LICHT := [["Tag",13.5,0.0],["Abend",19.75,0.0],["Nacht",23.0,0.0],["Regen",13.0,1.0]]
const GELENKE := ["upperarm_l","lowerarm_l","hand_l","upperarm_r","lowerarm_r","hand_r",
	"thigh_l","calf_l","foot_l","thigh_r","calf_r","foot_r","head"]
const SEGMENTE := [0,1,3,4,6,7,9,10]
var vorher := "--vorher" in OS.get_cmdline_user_args()
var kurz := "--kurz" in OS.get_cmdline_user_args()
var folge := "--folge" in OS.get_cmdline_user_args()
var s
var kamera: Camera3D
var pegel := 0.0
var nummer := 0


func _licht(lage: Array) -> void:
	welt.wetter.stunde = lage[1]
	welt.wetter.minuten_je_sekunde = 0.0
	welt.wetter.regen = lage[2]
	welt.wetter._regen_ziel = lage[2]
	welt.wetter._regen_uhr = INF
	welt.wetter.naesse = lage[2]
	welt.wetter._stelle()


func _blick(fern: bool, still: bool, kind: bool) -> void:
	# Entlang der Strecke sinkt der Wasserspiegel um rund 16 cm.
	pegel = s.wasser.pegel(s.global_position)
	if not is_finite(pegel):
		return
	var ziel := Vector3(s.global_position.x,pegel+0.07,s.global_position.z)
	var versatz := Vector3(3.2,1.75,-1.7)
	if still:
		versatz = Vector3(1.48,0.52,-2.0)
	if fern:
		versatz = Vector3(5.5,2.4,6.0)
	kamera.global_position = ziel+versatz*(0.78 if kind else 1.0)
	kamera.look_at(ziel)
	kamera.make_current()


func _eintauchen() -> void:
	pegel = s.wasser.pegel(ORT)
	s.global_position = ORT + Vector3.UP*(pegel+0.55)
	s.velocity = Vector3.ZERO
	welt.kamera.yaw = 0.0
	s._koerper.rotation.y = 0.0
	await _warte(93)
	_pruefe("Eintauchen",s.schwimmt and not s.waffe.visible,s.global_position)


func _messung(art: String, kind: bool) -> void:
	var sk: Skeleton3D = s._figur.find_children("*","Skeleton3D",true,false)[0]
	var knochen: Array[int] = []
	for name: String in GELENKE:
		var id := sk.find_bone(name)
		if id < 0:
			_pruefe("Skelett",false,name)
			return
		knochen.append(id)
	var still := art == "Treten"
	var brust := art == "Brust"
	var titel := ("Bini" if kind else "Tobi")+art
	var dauer := 40 if still else (120 if brust else 105)
	var max_sprung := 0.0
	var max_fehler := 0.0
	var max_links := -INF
	var max_rechts := -INF
	var luft := INF
	var zuege := 0
	var gleiten := 0
	var offen := false
	var seite := 0
	var wechsel := 0
	var letzte := PackedVector3Array()
	var laengen := {}
	var start: Vector3 = s.global_position
	var takt := Engine.get_physics_frames()
	for i in dauer:
		await process_frame
		_blick(false,still,kind)
		# Nur während dieses Signals stehen die endgültigen Posen des
		# Modifikators am Skelett, nach dem Zeichnen sind sie zurückgesetzt.
		await sk.skeleton_updated
		var punkte := PackedVector3Array()
		for id in knochen:
			var ort := sk.to_global(sk.get_bone_global_pose(id).origin)
			if not ort.is_finite():
				_pruefe(titel,false,["Gelenk",sk.get_bone_name(id),i])
				return
			var relativ: Vector3 = ort-s.global_position
			if not letzte.is_empty():
				max_sprung = maxf(max_sprung,letzte[punkte.size()].distance_to(relativ))
			punkte.append(relativ)
		for j: int in SEGMENTE:
			var laenge := punkte[j].distance_to(punkte[j+1])
			if i == 0:
				laengen[j] = laenge
			max_fehler = maxf(max_fehler,absf(laenge-laengen[j])/maxf(0.001,laengen[j]))
		letzte = punkte
		# Mund und Nasenspitze aus den beiden GLB-Grundmodellen, relativ zum Kopf.
		var kopf := sk.global_transform * sk.get_bone_global_pose(knochen[12])
		var mund := kopf*(Vector3(0,-0.022,0.083) if kind else Vector3(0,-0.032,0.116))
		var nase := kopf*Vector3(0,0,0.096 if kind else 0.129)
		luft = minf(luft,minf(mund.y,nase.y)-pegel)
		# Links und rechts müssen abwechselnd über Wasser kommen.
		var links: float = maxf(punkte[1].y,punkte[2].y)+s.global_position.y-pegel
		var rechts: float = maxf(punkte[4].y,punkte[5].y)+s.global_position.y-pegel
		max_links = maxf(max_links,links)
		max_rechts = maxf(max_rechts,rechts)
		if maxf(links,rechts)>0.03 and absf(links-rechts)>0.08:
			var oben := 1 if links>rechts else -1
			if seite != oben:
				wechsel += 1
				seite = oben
		# Ein kompletter Brustzug läuft von gespreizten Armen zu zwei
		# gleichzeitig vor dem Kopf liegenden Händen.
		var breite := absf(punkte[0].x-punkte[3].x)
		var spanne := absf(punkte[2].x-punkte[5].x)
		if spanne > breite*1.65:
			offen = true
		if spanne < breite*1.3 and maxf(punkte[2].z,punkte[5].z) < punkte[12].z-0.09:
			if offen:
				zuege += 1
				offen = false
			gleiten += 1
		if folge and not kind and not still:
			await _foto("Zug%03d" % nummer)
			nummer += 1
		elif i in [3,14,23,31]:
			await _foto(titel+str(i))
	var diff: Vector3 = s.global_position-start
	var tempo := Vector2(diff.x,diff.z).length() * Engine.physics_ticks_per_second / (Engine.get_physics_frames()-takt)
	var gut := tempo<0.1 if still else (tempo>=1.95 and tempo<=2.15 if brust else tempo>=3.15 and tempo<=3.35)
	_pruefe(titel+"_Tempo",gut and s.schwimmt and not s.waffe.visible,tempo)
	# Die Modelle haben zum Teil eine ungleichmäßige Grundskalierung.
	# In Weltkoordinaten ist deren Differenz die erlaubte Längenänderung.
	var mass := sk.global_basis.get_scale().abs()
	var grenze := mass[mass.max_axis_index()]/mass[mass.min_axis_index()]-1.0+0.002
	_pruefe(titel+"_Gelenke",max_fehler<=grenze and max_sprung<0.39,[dauer,max_fehler,grenze,max_sprung])
	if still:
		_pruefe(titel+"_Atemhoehe",luft>0.0,luft)
	elif brust:
		_pruefe(titel+"_Zug_Gleiten",zuege>=2 and gleiten>=10,[zuege,gleiten])
	else:
		_pruefe(titel+"_Armwechsel",wechsel>=5,[wechsel,max_links,max_rechts])


func _lichtreihe(art: String) -> void:
	if bild.is_empty():
		return
	for lage: Array in LICHT:
		_licht(lage)
		for fern in [false,true]:
			for i in 5:
				await process_frame
				_blick(fern,art=="Treten",false)
			await _foto(art+lage[0]+("Fern" if fern else "Nah"))
		if kurz:
			break
	_licht(LICHT[0])


func _stile(kind: bool) -> void:
	await _messung("Treten",kind)
	if not kind:
		await _lichtreihe("Treten")
	Input.action_press("vorwaerts")
	await _warte(60)
	await _messung("Brust",kind)
	if not kind:
		await _lichtreihe("Brust")
	Input.action_press("rennen")
	await _warte(54)
	await _messung("Kraul",kind)
	if not kind:
		await _lichtreihe("Kraul")
	Input.action_release("rennen")
	await _warte(36)
	Input.action_release("vorwaerts")
	await _warte(66)
	_pruefe("Aufrichten",s.schwimmt and absf(s._figur.rotation.x)<0.48 and s.velocity.length()<0.45,s._figur.rotation)


func _lauf() -> void:
	if not "--testkonto" in OS.get_cmdline_user_args():
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null:
		await physics_frame
	await _warte(85)
	welt.polizei.set_physics_process(false)
	s = welt.spieler
	s.waehle_modell(0,1.8,1)
	var land := Vector3(-122.0,0.0,88.0)
	pegel = s.wasser.pegel(ORT)
	kamera = Camera3D.new()
	welt.add_child(kamera)
	welt.stadt.fokus = kamera
	welt.hud.hide()
	welt.karte.hide()
	_licht(LICHT[0])
	kamera.fov = 34.0
	kamera.position = ORT+Vector3(7,4,3)
	kamera.look_at(ORT)
	kamera.make_current()
	await _warte(125)
	await _eintauchen()
	await _stile(false)
	if not vorher:
		# Wechsel im Wasser, dann erneutes Eintauchen nach einem Landgang.
		s.waehle_modell(10,1.19,2)
		await _warte(60)
		_pruefe("Modellwechsel",s.schwimmt and is_instance_valid(s._zug) and s._zug.active,s._figur.mensch_name)
		# Beide Körpergrößen auf derselben, knapp 50 m langen Wasserstrecke.
		s.global_position = ORT+Vector3.UP*(s.wasser.pegel(ORT)-0.91)
		await _warte(30)
		await _stile(true)
		s.setze_auf_boden(land)
		await _warte(60)
		_pruefe("Land",s.is_on_floor() and not s.schwimmt and s.waffe.visible and s._figur.position.is_zero_approx(),s._figur.position)
		await _eintauchen()
		await _messung("Treten",true)
	_pruefe("Maus_frei",Input.mouse_mode != Input.MOUSE_MODE_CAPTURED,Input.mouse_mode)
	print("SCHWIMMBILD Ende vorher=",vorher," fehler=",fehler)
	quit(0 if vorher or fehler == 0 else 1)
