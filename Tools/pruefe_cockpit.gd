extends SceneTree
## python Tools/teste_godot_verdeckt.py GODOT.exe --sichtbar --windowed --resolution 1280x720
##   --path Godot --script ../Tools/pruefe_cockpit.gd -- --foto --leistungstest --bild=C:/Temp/probe.png
## Am Klinikum. Keine Bildschirmkopien oder Logausgaben in den Messfenstern.

func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--foto") or not args.has("--testkonto") or args.has("--rauchtest"):
		push_error("Cockpittest braucht --foto und das Testkonto.")
		quit(1)
		return
	seed(428)
	# Erst nach der Initialisierung der Autoloads (Konto) kompilieren.
	var skript := load("res://../Tools/cockpit_fahrt.gd") as Script
	if skript == null or not skript.can_instantiate():
		quit(1)
		return
	var welt: Node = skript.new()
	welt.name = "Welt"
	var szene := PackedScene.new()
	var fehler := szene.pack(welt)
	welt.free()
	if fehler != OK or change_scene_to_packed(szene) != OK:
		quit(1)
