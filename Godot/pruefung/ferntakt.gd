extends SceneTree
## Godot --path Godot -s res://pruefung/ferntakt.gd -- --testkonto
## Ferne Gehende laufen gebündelt (passantentakt.gd). Sie müssen genauso weit kommen wie bei
## einzelnem Aufruf, in der Pause stehen und beim Näherkommen sofort jeden Takt laufen.
var _fehler := 0


func _initialize() -> void:
	_los.call_deferred()


func _soll(name: String, ok: bool) -> void:
	print("FERNTAKT %s ok=%s" % [name, ok])
	if not ok: _fehler += 1


func _los() -> void:
	var szene := Node3D.new()
	root.add_child(szene)
	current_scene = szene
	var kam := Camera3D.new()
	szene.add_child(kam)
	kam.make_current()
	var skript: GDScript = load("res://scripts/passant.gd")
	var leute: Array = []
	for i in 60:
		var p: Node3D = skript.new()
		p.weg.setze(PackedVector3Array([Vector3(0, 0, 100 + i * 9), Vector3(4000, 0, 100 + i * 9)]), false)
		p._naechste_pause = 1e9
		p.tempo_ms = 1.4
		szene.add_child(p)
		p._naechste_pause = 1e9
		leute.append(p)
	await create_timer(2.0).timeout
	var von: Array = leute.map(func(p): return p.weg.ort.x)
	var takt0: int = skript._uhr
	await create_timer(6.0).timeout
	var zeit: float = (skript._uhr - takt0) / float(Engine.physics_ticks_per_second)
	var schlimmste := 0.0
	var ruhend := 0
	for i in leute.size():
		schlimmste = maxf(schlimmste, absf(leute[i].weg.ort.x - von[i] - zeit * 1.4))
		ruhend += 0 if leute[i].is_physics_processing() else 1
	# Höchstens ein Fernschritt (48 Takte = 0,8 s = 1,1 m) darf am Rand fehlen.
	_soll("strecke_abweichung=%.2f_zeit=%.1f" % [schlimmste, zeit], schlimmste < 1.2)
	_soll("ruhende=%d" % ruhend, ruhend > 50)
	paused = true
	await create_timer(0.3).timeout
	von = leute.map(func(p): return p.weg.ort.x)
	await create_timer(3.0).timeout
	paused = false
	await create_timer(1.0).timeout
	schlimmste = 0.0
	for i in leute.size():
		schlimmste = maxf(schlimmste, leute[i].weg.ort.x - von[i])
	_soll("nach_pause_kein_sprung=%.2f" % schlimmste, schlimmste < 2.7)
	kam.global_position = leute[59].global_position + Vector3.UP * 2
	await create_timer(1.2).timeout
	_soll("nah_laeuft_jeden_takt", leute[59]._fern_takt == 1 and leute[59].is_physics_processing())
	kam.global_position = Vector3(0, 0, -900)
	await create_timer(1.0).timeout
	szene.remove_child(leute[10])
	await create_timer(1.2).timeout
	szene.add_child(leute[10])
	var x: float = leute[10].weg.ort.x
	await create_timer(3.0).timeout
	_soll("wieder_eingehaengt_laeuft", leute[10].weg.ort.x > x + 2.0)
	# Umzug: sofort wach, und der alte Eintrag im Fach darf keinen zweiten Takt auslösen.
	var u: Node3D = leute[40]
	var wach := 0
	for i in 5:
		u.wecke_sofort()
		wach += 1 if u.is_physics_processing() and u.ist_unterwegs() else 0
		await create_timer(0.3).timeout
	x = u.weg.ort.x
	var uhr0: int = skript._uhr
	await create_timer(5.0).timeout
	var soll: float = (skript._uhr - uhr0) / 60.0 * 1.4
	_soll("umzug_wach=%d_weg=%.2f_soll=%.2f" % [wach, u.weg.ort.x - x, soll], wach == 5 and absf(u.weg.ort.x - x - soll) < 1.2)
	var eintraege := 0
	for f: Array in skript._faecher.values(): eintraege += f.count(u)
	_soll("umzug_eintraege=%d" % eintraege, eintraege == 1)
	for i in 20: leute[i].queue_free()
	await create_timer(1.5).timeout
	_soll("geloeschte_stoeren_nicht", is_instance_valid(leute[30]))
	print("FERNTAKT_ENDE ok=%s" % (_fehler == 0))
	quit(_fehler)
