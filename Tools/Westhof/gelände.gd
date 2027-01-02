extends SceneTree
## Eigenständige Werkzeugprüfung. Terrain3D liest Höhen, Voxel Tools prüft
## im gleichen Koordinatensystem die Zufahrt und die freie Fläche über dem H.
func _initialize() -> void:
	_pruefe.call_deferred()

func _pruefe() -> void:
	var basis := OS.get_cmdline_user_args()[0].path_join("westhof.r32")
	var daten := FileAccess.get_file_as_bytes(basis)
	if daten.size() != 128*128*4:
		quit(2)
		return
	if ClassDB.class_exists("Terrain3D"):
		var terrain = ClassDB.instantiate("Terrain3D")
		terrain.region_size = 128
		terrain.free_editor_textures = false
		var auge := Camera3D.new()
		root.add_child(auge)
		root.add_child(terrain)
		await process_frame
		var bild := Image.create_from_data(128,128,false,Image.FORMAT_RF,daten)
		var karten: Array[Image] = [bild,null,null]
		terrain.data.import_images(karten,Vector3.ZERO,0.0,1.0)
		await process_frame
		var delta := 0.0
		var profile := PackedFloat32Array()
		for i in 48:
			for j in 87:
				var p := Vector3(22+j,0,39+i)
				var h: float = terrain.data.get_height(p)
				if not is_finite(h):
					quit(3)
					return
				delta = maxf(delta,absf(h-bild.get_pixel(j+22,i+39).r))
				profile.append(h)
		print("TERRAIN3D Proben ",profile.size()," größte Abweichung ",delta," H-Mitte ",terrain.data.get_height(Vector3(77,0,60)))
		if delta > 0.01:
			quit(4)
			return
		var datei := FileAccess.open(basis.get_base_dir().path_join("hofprofil.bin"),FileAccess.WRITE)
		datei.store_buffer(profile.to_byte_array())
		datei.close()
		var emitter = ClassDB.instantiate("EffekseerEmitter3D")
		emitter.autoplay = false
		root.add_child(emitter)
		emitter.position = Vector3(77,28.5,60)
		await process_frame
		print("EFFEKTE ",emitter.get_class()," auf dem Platz ",emitter.global_position)
		emitter.free()
		terrain.queue_free()
		await process_frame
	elif ClassDB.class_exists("VoxelBuffer"):
		var feld = ClassDB.instantiate("VoxelBuffer")
		feld.create(128,64,128)
		var hoehen := daten.to_float32_array()
		for z in range(39,87):
			for x in range(22,109):
				var belegt := clampi(ceili((hoehen[z*128+x]-27.0)*4),0,64)
				for y in belegt:
					feld.set_voxel(1,x,y,z,0)
		var zahl := 0
		var treffer := 0
		for z in range(53,68):
			for x in range(70,85):
				for y in range(6,64):
					zahl += 1
					treffer += int(feld.get_voxel(x,y,z,0) != 0)
		for x in range(93,106):
			for z in range(58,67):
				var hoehe := hoehen[z*128+105]-28.5+0.006
				var start := ceili((1.5+hoehe*(x-93)/12.0)*4)
				for y in range(start,start+17):
					zahl += 1
					treffer += int(feld.get_voxel(x,y,z,0) != 0)
		print("VOXEL Volumenzellen ",zahl," im Rohgelände ",treffer)
		quit(0 if treffer==0 else 6)
		return
	else:
		quit(7)
		return
	quit(0)
