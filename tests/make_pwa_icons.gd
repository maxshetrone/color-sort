extends SceneTree
## Dev tool: rasterizes icon.svg into the PWA icon sizes referenced by the
## Web export preset (icons/icon_144.png, icon_180.png, icon_512.png).
## Run: godot --headless --path . --script res://tests/make_pwa_icons.gd

const SIZES := [144, 180, 512]
const SRC := "res://icon.svg"
const OUT_DIR := "res://icons"
const SRC_SIZE := 128.0


func _initialize() -> void:
	var svg: String = FileAccess.get_file_as_string(SRC)
	if svg.is_empty():
		printerr("could not read " + SRC)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var ok: bool = true
	for s_v in SIZES:
		var s: int = int(s_v)
		var img := Image.new()
		var err: int = img.load_svg_from_string(svg, float(s) / SRC_SIZE)
		if err != OK:
			printerr("svg rasterize failed for %d: %d" % [s, err])
			ok = false
			continue
		if img.get_width() != s or img.get_height() != s:
			img.resize(s, s)
		var path: String = "%s/icon_%d.png" % [OUT_DIR, s]
		var serr: int = img.save_png(path)
		if serr != OK:
			printerr("save failed for %s: %d" % [path, serr])
			ok = false
		else:
			print("saved %s (%dx%d)" % [path, img.get_width(), img.get_height()])
	print("PWA_ICONS_DONE " + ("OK" if ok else "FAILED"))
	quit(0 if ok else 1)
