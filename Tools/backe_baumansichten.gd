extends SceneTree
const ARTEN := ["Baum_Linde","Baum_Ahorn","Baum_Birke","Baum_Fichte","Strauch"]
const KACHEL := 256
func _initialize() -> void:
	_bilder.call_deferred()
func _bilder() -> void:
	var port:=SubViewport.new()
	port.size=Vector2i(KACHEL,KACHEL)
	port.transparent_bg=true
	port.own_world_3d=true
	port.msaa_3d=Viewport.MSAA_4X
	port.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var umgebung:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=0.85
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	umgebung.environment=env
	port.add_child(umgebung)
	var sonne:=DirectionalLight3D.new()
	sonne.light_energy=0.42
	sonne.rotation_degrees=Vector3(-65,32,0)
	port.add_child(sonne)
	var kamera:=Camera3D.new()
	kamera.projection=Camera3D.PROJECTION_ORTHOGONAL
	port.add_child(kamera)
	kamera.make_current()
	var atlas:=Image.create(8*KACHEL,ARTEN.size()*2*KACHEL,false,Image.FORMAT_RGBA8)
	for art in ARTEN.size():
		var modell:=MeshInstance3D.new()
		modell.mesh=Moebel.modell(ARTEN[art])
		port.add_child(modell)
		var box:=modell.get_aabb()
		# Die Raumdiagonale gibt allen Blickwinkeln denselben Abbildungsmaßstab.
		kamera.size=box.size.length()*1.03
		for ebene in 2:
			var hoehe:=deg_to_rad(4.0 if ebene==0 else 62.0)
			for i in 8:
				var winkel:=i*TAU/8.0
				var richtung:=Vector3(sin(winkel)*cos(hoehe),sin(hoehe),cos(winkel)*cos(hoehe))
				kamera.position=box.get_center()+richtung*23.0
				kamera.look_at(box.get_center())
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var bild:=port.get_texture().get_image()
				bild.convert(Image.FORMAT_RGBA8)
				atlas.blit_rect(bild,Rect2i(0,0,KACHEL,KACHEL),Vector2i(i*KACHEL,(art*2+ebene)*KACHEL))
		modell.free()
	var code:=atlas.save_png(OS.get_cmdline_user_args()[0])
	print("BAUMANSICHTEN ",code)
	port.free()
	quit(code)
