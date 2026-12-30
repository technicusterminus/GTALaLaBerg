extends Node3D
## Der parkende Riedl bleibt ein fester Kollisionskörper. Nur seine Insassen
## setzen ihn in Bewegung. Alle Positionen für Ein- und Ausstieg sind Weltorte.

const RIEDL := preload("res://auto/riedl.tscn")
const Stadtwagen := preload("res://linie/freier_riedl.gd")
const BODEN := -0.14
var wagen: Stadtwagen
var aktiv := false
var _pause := false
var _seite := 1.0
var _tempo := Vector3.ZERO
var _drall := Vector3.ZERO
var _blick := Vector3.RIGHT
var _winkel := 0.0
var _abstand := 7.3
var _hoehe := 2.45
var _ansicht := 0
var _kontakt := MeshInstance3D.new()
var _person := CapsuleShape3D.new()
var _linse := SphereShape3D.new()


func baue() -> void:
	_eingabe()
	_person.radius=0.37
	_person.height=1.82
	_linse.radius=0.26
	var szene:=RIEDL.instantiate()
	szene.set_script(Stadtwagen)
	wagen=szene as Stadtwagen
	wagen.freeze_mode=RigidBody3D.FREEZE_MODE_STATIC
	wagen.freeze=true
	wagen.get_node("Motor").volume_db=-80.0
	add_child(wagen)
	wagen.neu_aufgestellt.connect(_hinten)
	var flaeche:=PlaneMesh.new()
	flaeche.size=Vector2(3.35,6.45)
	var schatten:=ShaderMaterial.new()
	schatten.shader=preload("res://auto/kontakt.gdshader")
	flaeche.material=schatten
	_kontakt.mesh=flaeche
	_kontakt.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_kontakt)
	neu()


func _eingabe() -> void:
	# Gemeinsame physische Tasten mit dem Fußweg, eigene Aktionen für den Wagen.
	var tasten:={"gas":[KEY_W,KEY_UP],"bremse":[KEY_S,KEY_DOWN],
		"links":[KEY_A,KEY_LEFT],"rechts":[KEY_D,KEY_RIGHT],
		"handbremse":[KEY_SPACE],"zuruecksetzen":[KEY_R],
		"ansicht":[KEY_V],"rueckblick":[KEY_C],"blick_links":[KEY_J],"blick_rechts":[KEY_L]}
	var knoepfe:={"handbremse":JOY_BUTTON_X,"zuruecksetzen":JOY_BUTTON_DPAD_DOWN,
		"ansicht":JOY_BUTTON_DPAD_UP,"rueckblick":JOY_BUTTON_RIGHT_STICK}
	var achsen:={"gas":[JOY_AXIS_LEFT_Y,JOY_AXIS_TRIGGER_RIGHT],"bremse":[JOY_AXIS_LEFT_Y,JOY_AXIS_TRIGGER_LEFT],
		"links":[JOY_AXIS_LEFT_X],"rechts":[JOY_AXIS_LEFT_X],
		"blick_links":[JOY_AXIS_RIGHT_X],"blick_rechts":[JOY_AXIS_RIGHT_X]}
	for ak: String in tasten:
		if not InputMap.has_action(ak):
			InputMap.add_action(ak,0.19)
		for code in tasten[ak]:
			var taste:=InputEventKey.new()
			taste.physical_keycode=code
			if not InputMap.action_has_event(ak,taste):
				InputMap.action_add_event(ak,taste)
		if knoepfe.has(ak):
			var knopf:=InputEventJoypadButton.new()
			knopf.button_index=knoepfe[ak]
			if not InputMap.action_has_event(ak,knopf):
				InputMap.action_add_event(ak,knopf)
		for index in achsen.get(ak,[]):
			var achse:=InputEventJoypadMotion.new()
			achse.axis=index
			achse.axis_value=-1 if ak in ["links","blick_links"] or (ak=="gas" and index==JOY_AXIS_LEFT_Y) else 1
			if not InputMap.action_has_event(ak,achse):
				InputMap.action_add_event(ak,achse)


func _hinten() -> void:
	_blick=Vector3.RIGHT
	_winkel=0.0


func _betrieb() -> void:
	var laeuft:=aktiv and not _pause
	wagen.freeze=not laeuft
	wagen.set_physics_process(laeuft)
	wagen.klang.volume_db=0.0 if laeuft else -80.0
	wagen.klang.stream_paused=not laeuft
	wagen.klang.set_process(laeuft)
	set_physics_process(laeuft)


func neu() -> void:
	aktiv=false
	_pause=false
	_ansicht=0
	_seite=1.0
	_betrieb()
	wagen.abstellen()
	wagen.global_transform=Transform3D(Basis(Vector3.UP,-PI/2),Stadtwagen.PARKPLATZ)
	wagen.reset_physics_interpolation()
	_hinten()
	_schatten()


func pausieren(pause: bool) -> void:
	if _pause==pause: return
	if pause and aktiv:
		_tempo=wagen.linear_velocity
		_drall=wagen.angular_velocity
	_pause=pause
	_betrieb()
	if aktiv and not pause:
		wagen.linear_velocity=_tempo
		wagen.angular_velocity=_drall
		wagen.sleeping=false


func _frei(a: Vector3,b: Vector3) -> bool:
	var q:=PhysicsRayQueryParameters3D.create(a,b,1,[wagen.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func nah(p: Vector3) -> bool:
	if aktiv or _pause: return false
	var lokal:=wagen.to_local(p)
	if absf(lokal.y)>1.0 or absf(lokal.z+0.35)>1.68 or absf(lokal.x)>3.0 or absf(lokal.x)<0.80:
		return false
	var seite:=signf(lokal.x)
	var griff:=wagen.to_global(Vector3(seite*0.92,0.6,-0.35))
	if not _frei(p+Vector3.UP*0.84,griff): return false
	_seite=seite
	return true


func einsteigen() -> void:
	if aktiv or _pause: return
	aktiv=true
	_betrieb()
	wagen.sleeping=false
	_blick=-wagen.global_basis.z.slide(Vector3.UP).normalized()
	_winkel=0.0


func _ausstieg(seite: float,laengs: float) -> Vector3:
	var p:=wagen.to_global(Vector3(seite*2.00,0.0,laengs))
	var welt:=get_world_3d().direct_space_state
	var boden:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.37,p-Vector3.UP*1.04,1,[wagen.get_rid()])
	var hit:=welt.intersect_ray(boden)
	if hit.is_empty() or hit.normal.y<0.82: return Vector3.INF
	p=hit.position
	# Vor der 102 trägt die gemeinsame Bodenplatte auch den gepflasterten Gehweg.
	if absf(p.x)<=47.0 and p.z>=-0.60 and p.z<=5.12:
		p.y=maxf(0,p.y)
	var mitte:=p+Vector3.UP*0.97
	var griff:=wagen.to_global(Vector3(seite*0.92,0.6,-0.35))
	if not _frei(griff,mitte): return Vector3.INF
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=_person
	q.transform=Transform3D(Basis.IDENTITY,mitte)
	q.collision_mask=1
	q.exclude=[wagen.get_rid()]
	if not welt.intersect_shape(q,1).is_empty(): return Vector3.INF
	return p


func aussteigen() -> Vector3:
	if not aktiv or _pause or wagen.linear_velocity.length_squared()>0.36 or wagen.global_basis.y.y<0.85:
		return Vector3.INF
	for laengs: float in [-0.35,0.74]:
		for seite: float in [_seite,-_seite]:
			var p:=_ausstieg(seite,laengs)
			if not p.is_finite(): continue
			wagen.abstellen()
			aktiv=false
			_betrieb()
			return p
	return Vector3.INF


func kmh() -> int:
	return roundi(wagen.linear_velocity.slide(Vector3.UP).length()*3.6)


func _schatten() -> void:
	var p:=wagen.global_position
	_kontakt.global_transform=Transform3D(Basis(Vector3.UP,wagen.global_rotation.y),Vector3(p.x,BODEN+0.025,p.z))
	_kontakt.visible=p.y<1.6


func _physics_process(_dt: float) -> void:
	if not aktiv or _pause: return
	if Input.is_action_just_pressed("ansicht"): _ansicht=(_ansicht+1)%3
	_schatten()


func kamera(dt: float) -> Transform3D:
	var t:=wagen.global_transform
	var vor:=-t.basis.z.slide(Vector3.UP).normalized()
	if vor.is_zero_approx(): vor=_blick
	var v:=wagen.linear_velocity.slide(Vector3.UP)
	var schnell:=smoothstep(4,34,v.length())
	if v.dot(vor)>2.0: vor=vor.lerp(v.normalized(),schnell*0.31).normalized()
	if _blick.dot(vor)< -0.87: _blick=vor
	_blick=_blick.slerp(vor,1.0-exp(-dt*7.5)).normalized()
	var seitlich:=Input.get_axis("blick_rechts","blick_links")
	_winkel=lerpf(_winkel,seitlich*1.79,1.0-exp(-dt*8.0))
	var sicht:=_blick.rotated(Vector3.UP,_winkel)
	if Input.is_action_pressed("rueckblick"): sicht=-_blick
	var distanz: float=[7.3,9.7,5.95][_ansicht]
	var hoehe: float=[2.45,4.2,1.64][_ansicht]
	_abstand=lerpf(_abstand,distanz+schnell*0.82,1-exp(-dt*5.7))
	_hoehe=lerpf(_hoehe,hoehe,1-exp(-dt*5.7))
	var fokus:=t.origin+Vector3.UP*1.27
	var richtung:=-sicht*_abstand+Vector3.UP*_hoehe-sicht.cross(Vector3.UP)*0.63
	# Das gesamte Kameravolumen vor der Wand halten, auch in schrägen Kurven.
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=_linse
	q.transform=Transform3D(Basis.IDENTITY,fokus)
	q.motion=richtung
	q.collision_mask=1
	q.exclude=[wagen.get_rid()]
	var anteil:=get_world_3d().direct_space_state.cast_motion(q)[0]
	var auge:=fokus+richtung*anteil
	var ziel:=t.origin+Vector3.UP*0.68+sicht*(1.4+anteil*1.62)
	return Transform3D(Basis.IDENTITY,auge).looking_at(ziel)
