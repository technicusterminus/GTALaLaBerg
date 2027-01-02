extends SceneTree
func _initialize() -> void:
	_lauf.call_deferred()
func _lauf() -> void:
	var basis := Node3D.new()
	root.add_child(basis)
	current_scene = basis
	await physics_frame
	print("PHYSIK ",ProjectSettings.get_setting("physics/3d/physics_engine")," aktiv ",basis.get_world_3d().direct_space_state.get_class())
	var pruefung = load("res://pruefung/wandkontakt.gd")
	if not pruefung or not pruefung.can_instantiate(): quit(2); return
	var werte: Dictionary = await pruefung.pruefe(basis)
	print("WANDTEST ",werte)
	quit(0 if werte.size()==10 and not werte.values().has(false) else 1)
