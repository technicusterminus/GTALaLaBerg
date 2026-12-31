extends Sonderfahrzeug
## Sportmaschine. Fahrwerk am lokalen Ursprung, Nase nach +X.
var feld
var typ := 0
var hoehe := 0.0
var gas := 0.0
var fliegt := false
var luftzeit := 0.0
var propeller: Node3D
var aufgesetzt := false
var landestoss := 0.0
var verlassen := false
var randzeit := 0.0
var _motor: AudioStreamPlayer3D

func _ready() -> void:
	art = Art.FLUGZEUG
	sync_to_physics = false
	add_to_group("sonderfahrzeug")
	add_to_group("verletzbar")
	voll = 235
	leben = voll
	add_child(_koerper)
	add_child(_dreher)
	add_child(_heck)
	add_child(_feuer)
	_feuer.visible = false
	propeller = preload("res://scripts/flugmodell.gd").baue(_koerper,typ)
	for daten in [[Vector3(0,1.19,0),Vector3(5.8,1.48,1.24)],[Vector3(0.1,1.95 if typ else 0.84,0),Vector3(1.25,0.18,9.7)]]:
		var form := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = daten[1]
		form.shape = box
		form.position = daten[0]
		add_child(form)
	_motor = Ton.schleife(self,"SFX_Rotor",1.3)

func gesperrt_fuer_spieler() -> bool:
	return typ != 0 and not feld.kurs.bestanden()

func sperrtext() -> String:
	return feld.kurs.freigabehinweis("Lechblau") if gesperrt_fuer_spieler() else ""

func steuerungstext() -> String:
	return "Falkenrot" if typ==0 else "Lechblau"

func aussteigen_hinweis() -> String:
	if hoehe>0.6: return "Für den Absprung mindestens 25 m über Grund steigen."
	return "" if tempo<1.0 else "Erst anhalten"

func bereitstellen(ort:Vector3,winkel:float,v:float=0.0) -> void:
	_gier=winkel
	tempo=v
	_nick=0.0
	_roll=0.0
	_sinkflug=0.0
	luftzeit=0.0
	landestoss=0.0
	aufgesetzt=false
	gas=0.0
	verlassen=false
	kaputt=false
	leben=voll
	hoehe=maxf(0.0,ort.y-feld.grund(ort))
	fliegt=hoehe>1
	_setze_position(ort)

func _physics_process(dt:float) -> void:
	var pilot := fahrer!=null and not kaputt and not gesperrt
	if not pilot and not fliegt and tempo<0.01:
		if _motor: _motor.volume_db=-70
		return
	var schub := Input.get_axis("rueckwaerts","vorwaerts") if pilot else 0.0
	var ziehen := Input.is_action_pressed("springen") and pilot
	var lenken := Input.get_axis("rechts","links") if pilot else 0.0
	gas=move_toward(gas,maxf(schub,0.0),dt*1.65)
	var v_max := 49.0 if typ==1 else 58.0
	var abheben := 14.0 if typ==1 else 16.0
	var kraft := gas*(5.2 if typ==1 else 6.1)*(1.0-pow(tempo/v_max,2.0))
	var widerstand := (0.32+0.00028*tempo*tempo) if fliegt else (1.25 if pilot else 4.2)
	if schub<0: widerstand+=-schub*(1.65 if fliegt else 8.5)
	tempo=clampf(tempo+dt*(kraft-widerstand),0.0,v_max)
	_roll=lerpf(_roll,-lenken*0.68 if fliegt else 0.0,1.0-exp(-4.3*dt))
	if fliegt:
		_gier+=-sin(_roll)*clampf(18.0/maxf(tempo,15),0.48,1.0)*dt
	else:
		_gier+=lenken*dt*smoothstep(0,4,tempo)*clampf(9.0/maxf(tempo,1),0.25,1.05)
	if ziehen and tempo>=abheben and not fliegt:
		# Beim Rotieren die Rollhöhe verlassen, auch auf einer ansteigenden Graspiste.
		_sinkflug=2.2
		fliegt=true
		aufgesetzt=false
	var vz := -1.5
	if fliegt:
		luftzeit+=dt
		var auftrieb := smoothstep(abheben*0.63,abheben*1.35,tempo)
		vz=lerpf(-9.0,8.5 if ziehen else (-3.4 if schub<0 else (-1.9 if gas<0.18 else 0.0)),auftrieb)
		if not pilot: vz=-8.0
		if hoehe>175: vz=minf(vz,0.0)
	_sinkflug=lerpf(_sinkflug,vz,1.0-exp(-3.2*dt))
	var ort := _lage+vorwaerts()*tempo*dt+Vector3.UP*_sinkflug*dt
	var boden:float=feld.grund(ort)
	if not is_finite(boden):
		# Auf ungültiger Kachel keine Bewegung ins Leere.
		tempo=0.0
		if pilot: feld.rueckholen()
		else: feld.parken(self)
		return
	hoehe=ort.y-boden
	if hoehe<=0.035 and (not fliegt or _sinkflug<=0.0 or hoehe<0.0):
		if fliegt and luftzeit>0.45:
			landestoss=absf(_sinkflug)
			aufgesetzt=true
			if landestoss>6.8 or absf(_roll)>0.54:
				verletze(110.0,Vector3.UP,Schaden.Art.STURZ)
				tempo*=0.45
		luftzeit=0.0
		fliegt=false
		_sinkflug=0.0
		ort.y=boden+0.035
		hoehe=0.0
	_nick=lerpf(_nick,clampf(atan2(_sinkflug,maxf(tempo,12))*0.83,-0.27,0.27),1-exp(-5*dt))
	_setze_position(ort)
	propeller.rotate_x(dt*(14.0+gas*76.0 if pilot else tempo*0.6))
	if _motor:
		if pilot and not _motor.playing: _motor.play()
		_motor.pitch_scale=0.77+gas*0.76+tempo*0.006
		_motor.volume_db=-7.0+gas*5.0 if pilot else -60.0
	if pilot and kamera:
		kamera.folge_yaw=_gier-PI/2
	if verlassen and not fliegt and tempo<0.5:
		feld.parken(self)
