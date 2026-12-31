extends "res://auto/riedl.gd"
## Die Werkstatt der Stadt liegt an der 102. Antrieb und Reifen bleiben die des Werkrings.

const PARKPLATZ := Vector3(16.0,0.205,-2.30)
var kopfstand := 0.0


func _physics_process(dt: float) -> void:
	kopfstand = kopfstand+dt if global_basis.y.y<0.24 and linear_velocity.length_squared()<2.25 else 0.0
	if kopfstand>2.5:
		_zurueck=true
	super._physics_process(dt)


func _integrate_forces(zustand: PhysicsDirectBodyState3D) -> void:
	if not _zurueck:
		return
	super._integrate_forces(zustand)
	zustand.transform=Transform3D(Basis(Vector3.UP,-PI/2),PARKPLATZ)
	kopfstand=0.0


func abstellen() -> void:
	_zurueck=false
	kopfstand=0.0
	steering=0
	_lenkung=0
	_schaltzeit=0
	_haltezeit=0
	_griff=GRIFF
	rueckwaerts=false
	bremst=false
	gang=1
	schlupf=0
	drehzahl=810
	linear_velocity=Vector3.ZERO
	angular_velocity=Vector3.ZERO
	engine_force=0
	for rad in raeder:
		rad.wheel_friction_slip=GRIFF
		rad.brake=25.0
	aufbau.licht(false,false)
	klang.fahren(810,0,0,0)
