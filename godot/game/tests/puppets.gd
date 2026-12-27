## Film strip of puppets: rows = pictures, columns = stand, 4 steps of the walk, then the attack from wind-up to rest.
##   godot --path godot/game -s res://tests/puppets.gd -- out.png cls/warrior_1 en/goblin …
extends SceneTree


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var keys := a.slice(1)
	var bg := ColorRect.new()
	bg.color = Color("#5d7a4e")
	bg.size = Vector2(4000, 4000)
	root.add_child(bg)
	var n := Node2D.new()
	root.add_child(n)
	var gr := Node2D.new()
	n.add_child(gr)
	var st := Node2D.new()
	n.add_child(st)
	st.y_sort_enabled = true
	var CW := 118.0 * float(OS.get_environment("Z") if OS.has_environment("Z") else "1")
	var CH := CW * 1.27
	var ps := []
	for y in keys.size():
		var r := Puppet.rig_of(keys[y])
		if r == null:
			print("no rig ", keys[y])
			continue
		var cls: String = keys[y].get_slice("/", 1).get_slice("_", 0)
		var sty := Strike.style_of(cls) if keys[y].begins_with("cls") else "bow" if "arc" in keys[y] else "melee"
		if keys[y].get_slice("/", 1) in ["golem", "magma", "yeti", "flame", "shard", "lord_shard", "abyss"]:
			sty = "slam"
		for x in range(int(OS.get_environment("X0")) if OS.has_environment("X0") else 0, 12):
			var p := Puppet.new(r, st.get_canvas_item(), gr.get_canvas_item())
			p.pos = Vector2((x - (int(OS.get_environment("X0")) if OS.has_environment("X0") else 0) + 0.5) * CW, (y + 0.87) * CH)
			p.size = CW * 0.8 / r.body
			var mo := Motion.new()
			var s := Strike.new()
			if x >= 1 and x <= 4:
				mo.mv = 1.0
				mo.ph = x * PI / 2.0 - 0.6
				mo.lean = 0.12
				mo.wind = -1.0
			elif x >= 5:
				s.start(sty, 2.0)
				s.sc = 1.0
				s.el = [0.05, 0.099, 0.115, 0.14, 0.19, 0.27, 0.34][x - 5]
			mo.apply(p, s, 0.1)
			if x == 11:
				p.reset()
				p.gone = 0.45
			if r.kind == 1:
				p.arm = sin(x * 1.3)
			p.push()
			ps.append(p)
	for k in 6:
		await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
