extends Node3D
## Ortsgebundene Wege. Figuren, Animationen und Begegnungen nutzen denselben
## Wegfolger und dieselbe Sichtweitenbegrenzung wie im übrigen Stadtverkehr.
const DIALOGE := [
	["Danke fürs Begleiten!", "Gute Fahrt! Ruf mich später an."],
	["Wie schön, dass du da bist!", "Ich hab dir die Zeitung mitgebracht."],
	["Gehen wir noch ein paar Schritte?", "Ja, bis zur Linde und zurück."],
	["Bis morgen!", "Ich besuche dich nach der Arbeit."],
	["Weißt du, wo der Aufzug ist?", "Links hinter dem Empfang."],
	["Möchtest du eine Pause?", "Setzen wir uns kurz."],
]
var _wagen := preload("res://scripts/krankentransport.gd").new()
var _leute: Array[Passant] = []
var _takt := 0.0
var _runde := [0, 0, 0]
var _sprechpause := 0.0


func _ready() -> void:
	_wagen.name = "Krankentransport"
	_wagen.position = HALT
	_wagen.rotation.y = GIER
	add_child(_wagen)
	# Erst nach Anmeldung des neuen Bodenmeshs die Sohlenhöhe abfragen.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var wege := [
		# Die Begleitung bleibt am Rand der Rampe. Der Dialog des
		# Besucherpaars findet neben der Lichtschranke am Handlauf statt.
		[Vector2(-1.38,-7.78),Vector2(-1.50,-9.77),Vector2(-1.91,-11.08)],
		[Vector2(-2.19,-7.52),Vector2(-2.33,-8.34),Vector2(-1.86,-9.89)],
		[Vector2(1.68,-20.9),Vector2(1.77,-14.1),Vector2(1.95,-10.7),Vector2(1.94,-7.70)],
		[Vector2(1.22,-8.12),Vector2(1.21,-10.9),Vector2(1.24,-15.3),Vector2(1.0,-22.8)],
		[Vector2(-5.19,-21.9),Vector2(-5.17,-17.9),Vector2(-5.68,-15.88),Vector2(-6.68,-14.28)],
		[Vector2(-7.62,-13.29),Vector2(-5.42,-14.92),Vector2(-4.65,-18.9),Vector2(-4.49,-22.7)],
	]
	var routen: Array[PackedVector3Array] = []
	for linie: Array in wege:
		var route := PackedVector3Array()
		for i in range(1,linie.size()):
			var a: Vector2 = linie[i-1]
			var b: Vector2 = linie[i]
			var n := ceili(a.distance_to(b)/0.36)
			for j in range(0 if i == 1 else 1,n+1):
				var p := a.lerp(b,float(j)/n)
				var ort := to_global(Vector3(p.x,0,p.y))
				var frage := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*0.34,ort-Vector3.UP*0.55,1)
				var boden := get_world_3d().direct_space_state.intersect_ray(frage)
				if not boden.is_empty():
					ort.y = boden.position.y
				route.append(ort)
		routen.append(route)
	var rollen := ["Rollstuhlpatient","Begleitung","Besucher","Besucherin","Patient","Angehoerige"]
	var menschen := ["Rollstuhlfahrer","Frau_mittel","Mann_mittel","Frau_jung","Senior","Seniorin"]
	for i in routen.size():
		var gast := Passant.new()
		gast.name = rollen[i]
		gast.farbe = 216 + i
		gast.modellwunsch = Figur.MENSCHEN.find(menschen[i])
		gast.tempo_ms = [0.90,0.85,1.21,1.39,0.95,1.07][i]
		gast.weg.setze(routen[i],false)
		gast.weg.halten = i < 2
		gast.weg.bewege([0.32,0.09,2.44,1.05,3.45,0.61][i])
		gast.halt_am_ziel = Vector2(4.0 + i, 7.0 if i < 2 else 2.2 + i)
		add_child(gast)
		_leute.append(gast)


func _physics_process(delta: float) -> void:
	if _leute.size() == 6 and phase != Phase.WARTEN and phase != Phase.ZIEL:
		_transport(delta)
	_takt -= delta
	if _takt > 0.0 or _leute.size() < 6:
		return
	_takt = 0.23
	var kamera := get_viewport().get_camera_3d()
	if not kamera or kamera.global_position.distance_squared_to(global_position) > 110.0*110.0:
		return
	if phase == Phase.WARTEN and _leute[1].weg.am_ende:
		_leute[1].tempo_ms = 0.0
	if phase == Phase.WARTEN and _leute[0].weg.am_ende and _leute[1].weg.am_ende:
		_wagen.offen = true
	_sprechpause -= 0.23
	if _sprechpause > 0.0:
		return
	for i in 3:
		var a := _leute[2*i]
		var b := _leute[2*i+1]
		if i == 0 and (phase != Phase.WARTEN or not _wagen.offen):
			continue
		if i == 2 and a.weg.wenden == 0:
			continue
		if not a.hat_figur() or not b.hat_figur() or not a.ist_gespraechsbereit() or not b.ist_gespraechsbereit():
			continue
		if a.global_position.distance_squared_to(b.global_position) > 1.64*1.64:
			continue
		if i == 0:
			_wechsel(Phase.ABSCHIED)
		var satz: Array = DIALOGE[i + 3 * (_runde[i] % 2)]
		_sprechpause = 6.4
		_runde[i] += 1
		a.begegne(b,satz[0],5.6,"Reden")
		b.begegne(a,"",5.6,"Idle")
		get_tree().create_timer(2.5,false).timeout.connect(_antwort.bind(a,b,satz[1]))
		break


func _antwort(a: Passant, b: Passant, text: String) -> void:
	if is_instance_valid(a) and is_instance_valid(b) and a.redet_mit(b) and b.redet_mit(a):
		a.begegne(b,"",3.0,"Idle")
		b.begegne(a,text,3.0,"Reden")


enum Phase { WARTEN, ABSCHIED, AUSFAHREN, AUFFAHREN, HEBEN, EINSTEIGEN, VERSTAUEN, SCHLIESSEN, FAHRT, ZIEL }
var phase := Phase.WARTEN
var zeit := 0.0
var strecke := 0.0
var _tempo := 0.0
var _start: Transform3D
var _pflaster: ShaderMaterial
var _ausweichzeit := 0.0
const HALT := Vector3(-7.34,0.154,-9.88)
const GIER := 0.218
const RADIUS := 6.95
const BOGEN := RADIUS * (PI/2.0 + GIER)
const AUSFAHRT := BOGEN + 6.00
const KURVE := AUSFAHRT + PI*2.5
const ABBIEGEN := KURVE + 21.5
const BUCHT := ABBIEGEN + PI*2.6
const ENDE := BUCHT + 6.2


func _wechsel(neu: Phase) -> void:
	phase = neu
	zeit = 0.0


func _transport(delta: float) -> void:
	zeit += delta
	var gast := _leute[0]
	var x := _wagen.HUB_X
	match phase:
		Phase.ABSCHIED:
			if gast.im_gespraech() or _wagen.oeffnung < 1.0:
				return
			if not gast.hat_figur() or not gast.weg.am_ende or gast.in_panik() or gast.ist_ausgeschaltet() or gast._figur.liegt():
				_wechsel(Phase.WARTEN)
				return
			gast.gespraech_beenden()
			gast.set_physics_process(false)
			gast.sync_to_physics = false
			gast.collision_layer = 0
			gast.collision_mask = 0
			gast.remove_from_group("passanten")
			gast.remove_from_group("verletzbar")
			gast._figur.spiele("Sitzen")
			_start = gast.transform
			_wechsel(Phase.AUSFAHREN)
		Phase.AUSFAHREN:
			var t := smoothstep(0.0,1.35,zeit)
			_wagen.lift(t,0)
			gast.transform = _start.interpolate_with(_wagen.transform * Transform3D(
				Basis(Vector3.UP,PI/2),Vector3(5.56,0,0)),t)
			if t >= 1: _wechsel(Phase.AUFFAHREN)
		Phase.AUFFAHREN:
			var t := smoothstep(0.0,2.6,zeit)
			var pos := lerpf(5.56,x,t)
			_sitz(pos,0.041*smoothstep(0.25,0.67,t))
			if t >= 1: _wechsel(Phase.HEBEN)
		Phase.HEBEN:
			var t := smoothstep(0.0,2.45,zeit)
			_wagen.lift(1,t)
			_sitz(x,_wagen._hub.position.y)
			if t >= 1: _wechsel(Phase.EINSTEIGEN)
		Phase.EINSTEIGEN:
			var t := smoothstep(0.0,3.1,zeit)
			_sitz(lerpf(x,1.04,t),_wagen.BODEN)
			if t >= 1: _wechsel(Phase.VERSTAUEN)
		Phase.VERSTAUEN:
			var t := smoothstep(0.0,1.52,zeit)
			_wagen.lift(1.0-t,1.0-t)
			if t >= 1:
				_wagen.offen = false
				_wechsel(Phase.SCHLIESSEN)
		Phase.SCHLIESSEN:
			if _wagen.oeffnung <= 0 and zeit > 2.25:
				_leute[1].tempo_ms = 0.85
				_leute[1].weg.halten = false
				_pflaster = get_parent().get_node("Klinikvorfahrt").material_override
				_wechsel(Phase.FAHRT)
		Phase.FAHRT:
			_fahrt(delta)
			_sitz(1.04,_wagen.BODEN)


func _sitz(x: float, y: float) -> void:
	var gast := _leute[0]
	var ort := _wagen.transform * Vector3(x,y,0)
	if phase in [Phase.AUFFAHREN,Phase.EINSTEIGEN]:
		gast._figur.rolle(ort.distance_to(gast.position))
	gast.transform = Transform3D(Basis(Vector3.UP, _wagen.rotation.y+PI/2),ort)


# Kreisbogen um die Bauminsel, Tangente zur Ausfahrt, Abbiegen auf die Zufahrt.
func _spur(s: float) -> Vector3:
	var w := GIER-minf(s,BOGEN)/RADIUS
	var p := HALT+RADIUS*Vector3(sin(w)-sin(GIER),0,cos(w)-cos(GIER))
	p.z -= clampf(s-BOGEN,0,AUSFAHRT-BOGEN)
	var kurve := clampf((s-AUSFAHRT)/5.0,0,PI/2)
	p += Vector3(5.0*(cos(kurve)-1.0)-clampf(s-KURVE,0,ABBIEGEN-KURVE),0,-5.0*sin(kurve))
	# In den freien Seitenarm einbiegen, damit die Zufahrt befahrbar bleibt.
	var bucht := clampf((s-ABBIEGEN)/5.2,0,PI/2)
	p += Vector3(-5.2*sin(bucht),0,5.2*(1-cos(bucht))+maxf(0,s-BUCHT))
	p.y -= 0.15*smoothstep(AUSFAHRT+3.7,KURVE+0.6,s)
	p.y -= 0.043*smoothstep(KURVE+1.4,KURVE+14.0,s)
	return p


func _fahrt(delta: float) -> void:
	_ausweichzeit -= delta
	if _ausweichzeit <= 0:
		_ausweichzeit = 0.15
		# Fußgänger und Spielerfahrzeuge vor dem Bug abwarten.
		for objekt: Node3D in get_tree().get_nodes_in_group("verletzbar"):
			if not objekt is PhysicsBody3D or objekt.collision_layer == 0:
				continue
			var p := _wagen.to_local(objekt.global_position)
			var radius := 2.45 if objekt is VehicleBody3D else 0.44
			if absf(p.y)<2.4 and absf(p.z)<1.24+radius and p.x<0 and p.x> -3.72-radius:
				_ausweichzeit = 0.42
				_tempo = 0
				return
	elif _tempo == 0:
		return
	var ziel := minf(4.82 if KURVE<strecke and strecke<ABBIEGEN-4.0 else 3.25,sqrt(3.0*maxf(0,ENDE-strecke)))
	_tempo = move_toward(_tempo,ziel,1.56*delta)
	var ds := minf(ENDE-strecke,_tempo*delta)
	strecke += ds
	var vor := _spur(strecke+0.01)-_spur(strecke-0.01)
	_wagen.position = _spur(strecke)
	_wagen.rotation.y = atan2(vor.z,-vor.x)
	var lenkung := -0.32 if strecke < BOGEN else 0.0
	if (strecke>AUSFAHRT and strecke<KURVE) or (strecke>ABBIEGEN and strecke<BUCHT):
		lenkung = 0.43
	_wagen.rollen(ds,lenkung)
	var rechts := _wagen.basis.x
	_pflaster.set_shader_parameter("fahrzeug",Vector4(_wagen.position.x,_wagen.position.z,rechts.x,rechts.z))
	if strecke >= ENDE-0.001:
		_wagen.rollen(0,0)
		_wechsel(Phase.ZIEL)
