class_name Ton
extends RefCounted
## Klaenge laden und abspielen. Die WAV-Dateien stammen aus Tools/Sounds (vom Converter
## nach daten/ton kopiert). Was klaenge.gd selbst hat (Hupe, Martinshorn, Raketenstart …), geht vor.

const Klaenge := preload("res://scripts/klaenge.gd")
static var _cache := {}
const STRASSE := &"LaLaBerg_Strasse"


## Der Klang name (ohne .wav); mit schleife = true als Endlosschleife.
static func strom(name: String, schleife := false) -> AudioStreamWAV:
	var eigen := Klaenge.hole(name.trim_prefix("SFX_"))
	if eigen != null and (eigen.loop_mode != AudioStreamWAV.LOOP_DISABLED) == schleife:
		return eigen
	var schluessel := "%s|%s" % [name, schleife]
	if _cache.has(schluessel):
		return _cache[schluessel]
	var pfad := "res://daten/ton/%s.wav" % name
	var s: AudioStreamWAV = null
	if ResourceLoader.exists(pfad):
		var roh := load(pfad) as AudioStreamWAV
		if roh != null and schleife:
			s = roh.duplicate() as AudioStreamWAV
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			# Godot importiert WAV auch komprimiert. Schleifenpunkte sind
			# Sampleframes, unabhängig von Dateigröße und Kanalzahl.
			s.loop_end = roundi(roh.get_length() * roh.mix_rate)
		else:
			s = roh
	_cache[schluessel] = s
	return s


## Ein einzelner Knall oder Schritt an einem Ort der Welt.
static func einmal(baum: SceneTree, name: String, ort: Vector3, db := 0.0,
		tonhoehe := 1.0) -> void:
	var s := strom(name)
	if s == null or baum.current_scene == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = db
	if name in ["SFX_Schritt","SFX_Schritt_Gras","SFX_Glocke"] and AudioServer.get_bus_index(STRASSE)>=0:
		p.bus=STRASSE
	p.pitch_scale = tonhoehe
	p.unit_size = 18.0
	p.max_distance = 300.0
	baum.current_scene.add_child(p)
	p.global_position = ort
	p.finished.connect(p.queue_free)
	p.play()


## Eine Klangschleife, die an eltern haengt (Motor, Sirene, Rotor). Der Spieler startet
## sie nicht selbst: der Aufrufer ruft play() und stop() wie noetig. null ohne Datei.
static func schleife(eltern: Node3D, name: String, db := 0.0) -> AudioStreamPlayer3D:
	var s := strom(name, true)
	if s == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = db
	if name in ["SFX_Motor","SFX_Sirene"] and AudioServer.get_bus_index(STRASSE)>=0:
		p.bus=STRASSE
	p.unit_size = 14.0
	p.max_distance = 260.0
	eltern.add_child(p)
	return p
