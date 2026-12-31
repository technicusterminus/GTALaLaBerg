extends VehicleBody3D
## Riedl 26. Alle Kräfte wirken auf Räder und Schwerpunkt.
signal instrumente(kmh: float, gang: int, drehzahl: float, hand: bool)
signal neu_aufgestellt
signal haftung_verloren(aktiv: bool, links: VehicleWheel3D, rechts: VehicleWheel3D)

const START := Vector3(-97.35,0.43,85)
const GRIFF := 1.48
const STUFEN := [127.0,78.0,53.0,39.0,31.0]
var raeder: Array[VehicleWheel3D] = []
var drehzahl := 810.0
var gang := 1
var schlupf := 0.0
var bremst := false
var rueckwaerts := false
var _griff := GRIFF
var _haltezeit := 0.0
var _schaltzeit := 0.0
var _zurueck := false
var _lenkung := 0.0
@onready var aufbau = $Aufbau
@onready var klang = $Motor


func _ready() -> void:
	for i in 4:
		var seite := -1 if i%2==0 else 1
		var vorne := i<2
		var rad := VehicleWheel3D.new()
		rad.name = "Rad%d" % (i+1)
		rad.position = Vector3(seite*0.79,0,-1.405 if vorne else 1.405)
		rad.wheel_radius = 0.34
		rad.wheel_rest_length = 0.12
		rad.suspension_travel = 0.22
		rad.suspension_stiffness = 38.0 if vorne else 36.0
		rad.suspension_max_force = 12400
		rad.damping_compression = 2.45
		rad.damping_relaxation = 3.15
		rad.wheel_roll_influence = 0.43
		rad.wheel_friction_slip = GRIFF
		rad.use_as_steering = vorne
		rad.use_as_traction = not vorne
		add_child(rad)
		rad.add_child(aufbau.rad(seite))
		raeder.append(rad)


func _integrate_forces(zustand: PhysicsDirectBodyState3D) -> void:
	if not _zurueck:
		return
	zustand.transform = Transform3D(Basis.IDENTITY,START)
	zustand.linear_velocity = Vector3.ZERO
	zustand.angular_velocity = Vector3.ZERO
	_lenkung = 0.0
	steering = 0.0
	engine_force = 0.0
	brake = 0.0
	_griff = GRIFF
	drehzahl = 810.0
	gang = 1
	_haltezeit = 0.0
	_schaltzeit = 0.0
	rueckwaerts = false
	_zurueck = false
	reset_physics_interpolation()
	neu_aufgestellt.emit()


func _physics_process(dt: float) -> void:
	if Input.is_action_just_pressed("zuruecksetzen") or global_position.y< -4.0:
		_zurueck = true
	var v := linear_velocity.slide(Vector3.UP)
	var vor := v.dot(-global_basis.z)
	var seitlich := v.dot(global_basis.x)
	var kmh := v.length()*3.6
	schlupf = rad_to_deg(atan2(absf(seitlich),maxf(1.0,absf(vor))))
	var wunsch := Input.get_axis("rechts","links")
	var limit := lerpf(0.55,0.088,smoothstep(0.0,96.0,kmh))
	_lenkung = move_toward(_lenkung,wunsch*limit,dt*(1.9 if absf(wunsch)<0.02 else 1.27))
	steering = _lenkung
	var gas := Input.get_action_strength("gas")
	var stopp := Input.get_action_strength("bremse")
	var hand := Input.is_action_pressed("handbremse")
	# Erst anhalten. Gedrückt halten wechselt nach einer kurzen Pause den Gang.
	var wechsel := gas if rueckwaerts else stopp
	if wechsel>0.1 and absf(vor)<0.24 and not hand:
		_haltezeit += dt
		if _haltezeit>0.28:
			rueckwaerts = not rueckwaerts
			gang = 1
			_haltezeit = 0.0
	else:
		_haltezeit = 0.0
	var last := stopp if rueckwaerts else gas
	var pedal := gas if rueckwaerts else stopp
	if hand or pedal>0.02 or _zurueck:
		last = 0.0
	_schaltzeit = maxf(0.0,_schaltzeit-dt)
	if not rueckwaerts and _schaltzeit==0.0:
		var alt := gang
		if gang<5 and kmh*STUFEN[gang-1]>lerpf(2900.0,5700.0,last):
			gang += 1
		elif gang>1 and kmh*STUFEN[gang-1]<1550:
			gang -= 1
		if alt!=gang:
			_schaltzeit = 0.22
	var ziel := maxf(810.0+last*540.0,absf(vor)*3.6*(146.0 if rueckwaerts else STUFEN[gang-1]))
	drehzahl = move_toward(drehzahl,minf(ziel,6250.0),dt*7400.0)
	var kraft := 3060.0*pow(0.81,gang-1)*(0.91+0.12*sin(drehzahl/6200.0*PI))
	if rueckwaerts:
		kraft = 1910.0*(1.0-smoothstep(28.0,39.0,kmh))
	# Fahrzeugnase ist -Z. Die positive Antriebsrichtung in Godot ist +Z.
	engine_force = (1.0 if rueckwaerts else -1.0)*last*kraft*(0.2 if _schaltzeit>0.0 else 1.0)
	if kmh>171.0:
		engine_force = 0.0
	bremst = pedal>0.02 or hand
	var betrag := pedal*57.0
	if last<0.02 and kmh<1.6:
		betrag = maxf(betrag,20.0)
	_griff = move_toward(_griff,0.43 if hand else GRIFF,dt*(9.0 if hand else 3.6))
	for i in 4:
		var rad := raeder[i]
		rad.brake = betrag*(1.09 if i<2 else 0.91)
		if i>=2:
			rad.wheel_friction_slip = _griff
			if hand:
				rad.brake = maxf(rad.brake,53.0)
	var boden := raeder[2].is_in_contact() or raeder[3].is_in_contact()
	if boden and kmh>0.5:
		var widerstand := 222.0+v.length_squared()*0.43
		if last<0.01:
			widerstand += minf(kmh*15.0,630.0)
		apply_central_force(-v.normalized()*widerstand)
	haftung_verloren.emit(hand and boden and kmh>14.0 and schlupf>=5.0,raeder[2],raeder[3])
	aufbau.licht(bremst,rueckwaerts)
	klang.fahren(drehzahl,last,v.length(),smoothstep(8.0,32.0,schlupf) if hand and boden and kmh>16.0 else 0.0)
	instrumente.emit(kmh,-1 if rueckwaerts else gang,drehzahl,hand)
