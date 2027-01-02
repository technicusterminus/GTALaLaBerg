extends Node
## Die Zufahrt ist öffentlich. Erst hinter dem Tor und auf dem übrigen
## Kasernengrund gilt der Alarm. Hohe Überflüge bleiben frei.
const Hof := preload("res://scripts/westhof.gd")
const LAGER := preload("res://scripts/waffenlager.gd").AUSGABE
const POSTEN := [Vector3(8,0,13),Vector3(-16,0,-8),Vector3(-54,0,11),Vector3(-84,0,17),
	Vector3(-114,0.9,10),Vector3(-72,0,-19),Vector3(-136,0.9,-39),
	Vector3(-12,1.3,64),Vector3(-72,1.3,102),Vector3(-12,1.3,191),Vector3(-72,1.3,204),Vector3(-151,0.9,59),Vector3(-177,0.9,62),
	Vector3(-150,0.9,162),Vector3(-151,0.9,201),Vector3(-182,0.9,16)]
var leitstelle: Polizei
var _alarmfall := -1
var _nachschub := 0.0
const TOR := Vector3(15,0,2)
const WEGE := [Vector3(14.55,0,-1.46),Vector3(11.25,0,5.46)]
var _wachen: Array[Polizist] = []
var _wachzeit := 0.0


func _ready() -> void:
	# Beim Übergang von der Patrouille in die Verfolgung ist die
	# örtliche Wache noch vor dem ersten Takt der Leitstelle da.
	process_physics_priority = -1


static func innen(lokal: Vector3) -> bool:
	if lokal.y < -1.5 or lokal.y > 12.0 or lokal.x > 16 or lokal.x < -240:
		return false
	var punkt := Vector2(lokal.x,lokal.z)
	for feld: Rect2 in Hof.FELDER:
		if feld.has_point(punkt): return true
	return false


func _physics_process(dt: float) -> void:
	_nachschub = maxf(0.0,_nachschub-dt)
	var l := leitstelle
	if l == null or l.pausiert or l._uebergabe != null or not is_instance_valid(l.fokus):
		return
	var ort := l.fokus.global_position-Hof.ORT
	if _alarmfall >= 0 and _alarmfall != l._fall:
		_abziehen()
		_alarmfall = -1
	if l.fokus is Spieler and l.fokus.ist_ausgeschaltet():
		return
	var betreten := innen(ort)
	if _alarmfall < 0 and not betreten and not _torwache(ort,dt):
		return
	if betreten or _alarmfall < 0:
		if l.sterne != 5: l.setze_sterne(5)
		l._ungesehen = 0.0
	if _alarmfall < 0:
		_alarmfall = l._fall
		_alarm(ort)



func _stelle(punkt: Vector3) -> Polizist:
	var wache := Polizist.new()
	wache.polizei = leitstelle
	wache.militaer = true
	wache.add_to_group("militaer")
	get_parent().add_child(wache)
	wache.global_position = Hof.ORT+punkt+Vector3.UP*0.06
	wache.rotation.y = -PI*0.5
	_wachen.append(wache)
	return wache


func _abziehen() -> void:
	for wache in _wachen:
		if is_instance_valid(wache) and not wache.ist_ausgeschaltet():
			wache.queue_free()
	_wachen.clear()


## Ein Rundgang ganz hinter den Pfeilern. Die Fahrgasse bleibt zwischen
## beiden Posten auf mehr als sechs Metern frei, auch beim Richtungswechsel.
func _torwache(ort: Vector3, dt: float) -> bool:
	var d := ort.distance_squared_to(TOR)
	if d > 205.0*205.0:
		if not _wachen.is_empty(): _abziehen()
		return false
	if _wachen.is_empty() and d < 160.0*160.0:
		_wachzeit = 0.0
		for p: Vector3 in WEGE:
			var neu := _stelle(p)
			neu.set_physics_process(false)
			neu.remove_from_group("fusspolizei")
			neu.add_to_group("torwache")
	_wachzeit = fmod(_wachzeit+dt,12.0)
	for i in _wachen.size():
		var wache := _wachen[i]
		if not is_instance_valid(wache) or wache.is_queued_for_deletion(): continue
		# Ein unmittelbarer Angriff auf einen Posten löst ebenfalls Alarm aus.
		if wache.ist_ausgeschaltet() or wache._stolpert_bis>0.0: return true
		var t := fmod(_wachzeit+i*6.0,12.0)
		var ziel: Vector3 = Hof.ORT+Vector3(11.25 if t>=2.0 and t<8.0 else 14.55,0,WEGE[i].z)
		var weg := (ziel-wache.global_position).slide(Vector3.UP)
		var laeuft := weg.length_squared()>0.015
		var richtung := weg.normalized() if laeuft else Vector3.RIGHT
		var v := richtung*1.14 if laeuft else Vector3.ZERO
		wache.velocity = v+Vector3.UP*(wache.velocity.y-wache._schwerkraft*dt if not wache.is_on_floor() else -0.10)
		wache.move_and_slide()
		wache.rotation.y = lerp_angle(wache.rotation.y,atan2(-richtung.x,-richtung.z),minf(1.0,dt*6.0))
		if wache._figur != null:
			wache._figur.spiele("Walk" if laeuft else "Idle",0.9 if laeuft else 1.0)
	return false


func _alarm(ort: Vector3) -> void:
	Schaden.rueckmeldung(get_tree(),"Westhof · Militäralarm · 5 Sterne")
	for i in range(_wachen.size()-1,-1,-1):
		var wache := _wachen[i]
		if not is_instance_valid(wache) or wache.is_queued_for_deletion() or wache.ist_ausgeschaltet():
			_wachen.remove_at(i)
	var posten := POSTEN.duplicate()
	posten.sort_custom(func(a: Vector3,b: Vector3): return a.distance_squared_to(ort)<b.distance_squared_to(ort))
	for punkt: Vector3 in posten:
		if punkt.distance_squared_to(ort)<9.0*9.0: continue
		_stelle(punkt)
		if _wachen.size() == 4: break
	for i in _wachen.size():
		var wache := _wachen[i]
		wache.zugriff = i==0 or i==3
		if wache.is_in_group("torwache"):
			wache.remove_from_group("torwache")
			wache.add_to_group("fusspolizei")
		wache._bis = wache._jetzt()+Polizist.LEBENSDAUER
		wache.set_physics_process(true)


func am_lager(s: Spieler) -> bool:
	return s.kann_interagieren() and s.global_position.distance_squared_to(Hof.ORT+LAGER)<4.0


func ausgeben(s: Spieler) -> bool:
	if not am_lager(s): return false
	if _nachschub > 0.0: return true
	for i in Waffe.NAMEN.size():
		if not Konto.hat_waffe(i): Konto.gib_waffe(i)
		s.waffe.magazin[i] = s.waffe.kapazitaet(i)
	s.waffe.ladeende = 0.0
	_nachschub = 30.0
	Schaden.rueckmeldung(get_tree(),"Waffenlager · Alle Magazine aufgefüllt")
	return true


func hinweis(s: Spieler) -> String:
	if am_lager(s):
		return "F  Waffen und Munition nehmen" if _nachschub<=0.0 else "Nachschub in %d s" % ceili(_nachschub)
	var ort := s.global_position-Hof.ORT
	if ort.x>=16.0 and ort.x<=34.0 and absf(ort.z-2.0)<8.0 and absf(ort.y)<4.0:
		return "Sperrgebiet Westhof · Ab dem Tor 5 Sterne"
	return ""


## Nur über das Testkonto. Der reguläre Stadtstart bleibt beim Klinikum.
func teststart(welt) -> void:
	var ort := Hof.ORT+Vector3(23,0.55,2)
	welt.sued.grund(ort)
	welt.spieler.global_position = ort
	welt.spieler.velocity = Vector3.ZERO
	welt.kamera.yaw = PI/2.0
	welt.kamera.pitch = -0.13
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--maschine="):
			var name_teil := a.trim_prefix("--maschine=")
			var flieger := welt.get_node_or_null(name_teil) as Sonderfahrzeug
			if flieger and not flieger.gesperrt_fuer_spieler():
				welt._steige_ein_sonder(flieger)
	print("ELLIGHOFEN Teststart ",welt.polizei.fokus.name," ",welt.polizei.fokus.global_position)
