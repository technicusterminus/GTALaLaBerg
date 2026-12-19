extends SceneTree
## Mit dem stummen Godot-Tester im Projekt starten. Prüft das importierte
## Material, alle drei Versätze und einen kompletten Umlauf am Lechwehr.

func _initialize() -> void:
	_pruefe.call_deferred()


func _pruefe() -> void:
	var ton := preload("res://scripts/ton.gd")
	var ok := true
	for name in ["SFX_Lechwehr","SFX_Motor","SFX_Platz","SFX_Brunnen","SFX_Wind","SFX_Voegel","SFX_Verkehr"]:
		var roh := ton.strom(name)
		var klang := ton.strom(name,true)
		if roh == null or klang == null:
			push_error("Fehlender Ton " + name)
			quit(1)
			return
		print("SCHLEIFE ",name," Dauer=",roh.get_length()," Ende=",klang.loop_end," vorher=",roh.data.size()/2," Rate=",roh.mix_rate)
		ok = ok and klang.loop_end == roundi(roh.get_length()*roh.mix_rate)
		if name=="SFX_Lechwehr":
			ok = ok and absf(roh.get_length()-11.0)<0.005
	var stadt = load("res://scripts/stadt.gd").new()
	var daten: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://daten/sektoren.json"))
	stadt.sektorgroesse=daten.sektorgroesse
	for e in daten.sektoren:
		stadt._eintraege[Vector2i(e.index[0],e.index[1])]=e
	var kamera := Camera3D.new()
	root.add_child(kamera)
	kamera.current=true
	kamera.global_position=Vector3(-188,8,122)
	var atmo = load("res://scripts/stadtklang.gd").new()
	atmo.stadt=stadt
	root.add_child(atmo)
	var kanal := AudioServer.get_bus_index(ton.STRASSE)
	if kanal<1:
		push_error("Straßenbus fehlt")
		quit(1)
		return
	for i in 14:
		await create_timer(1.0).timeout
		var sekunden := PackedFloat32Array()
		for quelle in atmo._wasser:
			if quelle.playing:
				sekunden.append(quelle.get_playback_position())
		var pegel := AudioServer.get_bus_peak_volume_left_db(kanal,0)
		print("WEHR ",i+1," ",sekunden," dB=",pegel)
		ok = ok and sekunden.size()==3 and pegel > -78.0
	kamera.global_position=Vector3(-1690,29,-25)
	await create_timer(0.65).timeout
	for quelle in atmo._wasser:
		ok = ok and not quelle.playing
	atmo.free()
	stadt.free()
	ok = ok and AudioServer.get_bus_index(ton.STRASSE)<0
	print("SCHALLTEST ok=",ok)
	quit(0 if ok else 1)
