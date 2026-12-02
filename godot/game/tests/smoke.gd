## Headless checks for stage 1. Run: godot --headless --path godot/game -s res://tests/smoke.gd
extends SceneTree

func _init() -> void:
	var fails := 0
	var w := WorldMap.new()
	w.seed_v = 12345
	# reference values from the web vnoise() with WSEED=12345
	for p in [[3.3, 7.9], [-2.5, 11.1], [14.28, 0.5]]:
		print("vnoise(%s,%s)=%.12f" % [p[0], p[1], w.vnoise(p[0], p[1])])
	var t0 := Time.get_ticks_msec()
	w.generate(12345)
	print("generate ms=", Time.get_ticks_msec() - t0)
	# rock rim blocks, town square is open, campfire cell blocks
	if not w.is_solid_cell(0, 0): fails += 1; print("FAIL corner open")
	if w.is_solid_cell(WorldMap.CX + 3, WorldMap.CY): fails += 1; print("FAIL town blocked")
	if not w.is_solid_cell(WorldMap.CX, WorldMap.CY): fails += 1; print("FAIL campfire open")
	# walking east from the centre, through the east gate of the town wall, stops before the rim
	var x := (WorldMap.CX + 1.5) * WorldMap.T
	var y := (WorldMap.CY + 0.5) * WorldMap.T
	for i in 20000:
		if w.hits(x + 2.0, y, Rules.P_RADIUS): break
		x += 2.0
	var tiles := x / WorldMap.T - WorldMap.CX
	# the warped rim can sit past the map edge on some bearings; either one must stop the hero
	print("stopped at %.1f tiles east (R5 %.1f, map edge %d)" % [tiles, WorldMap.R[4], WorldMap.N / 2])
	if tiles < 150 or tiles > 200: fails += 1; print("FAIL rim")
	print("regions near centre/east:", w.region[WorldMap.CY * WorldMap.N + WorldMap.CX], " ", w.region[WorldMap.CY * WorldMap.N + WorldMap.CX + 100])
	# first-run language from the system locale: Korean, Chinese (any script), everything else English
	var DataScript: GDScript = load("res://autoload/data.gd")
	for c in [["ko_KR", "ko"], ["ko", "ko"], ["zh_CN", "zh"], ["zh_TW", "zh"], ["zh-Hant-HK", "zh"], ["en_US", "en"], ["ja_JP", "en"], ["fr", "en"], ["", "en"]]:
		var got: String = DataScript.lang_for(c[0])
		print("locale %s -> %s" % [c[0], got])
		if got != c[1]: fails += 1; print("FAIL locale ", c[0])
	print("RESULT ", "OK" if fails == 0 else "FAIL %d" % fails)
	w.free()
	quit(fails)
