extends RefCounted
## Preview owns its meshes. Hovering never edits the player's weapon or inventory.
const Pistol := preload("island_pistol.gd")
const INK := Color("123537")
const PAPER := Color("fff4da")
const GOLD := Color("ffca71")
const MINT := Color("93dfbf")
const NOTES := {
	"plain":"标准配置，射速和换弹时间均衡。",
	"charm":"同部位三层持续扣血。Z 引爆全部，每枚 3 点，冷却 8 秒。",
	"trigger":"射速上限提高 20%，每发直伤降低 12%。",
	"extended":"多装 6 发，换弹慢 25%。装好后按 Z 换弹。",
}
var viewport: SubViewport
var pivot: Node3D
var model: Node3D
var dragging := false
var shown := ""
var configs := {}

func _bench(r: Rect2) -> Rect2:
	return Rect2(r.position+Vector2(26,100),Vector2(634,338))

func _row(r: Rect2,i: int) -> Rect2:
	return Rect2(r.position+Vector2(682,100+112*i),Vector2(412,100))

func at(p: Vector2,r: Rect2) -> int:
	for i in Pistol.IDS.size():
		if _row(r,i).has_point(p):
			return i
	return -1

func handle(event: InputEvent,r: Rect2) -> bool:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		dragging = event.pressed and _bench(r).has_point(event.position)
		return dragging
	if dragging and event is InputEventMouseMotion and pivot:
		pivot.rotation.y += event.relative.x*.012
		pivot.rotation.x = clampf(pivot.rotation.x+event.relative.y*.008,-1.,1.)
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		return true
	return false

func prepare(hud) -> void:
	if DisplayServer.get_name()=="headless":
		return
	if not viewport:
		viewport = SubViewport.new()
		viewport.own_world_3d = true
		viewport.transparent_bg = true
		viewport.size = Vector2i(1268,676)
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		hud.add_child(viewport)
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		camera.size = .30
		camera.position.z = 2.
		camera.environment = Environment.new()
		camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		camera.environment.ambient_light_color = Color("d5e7ec")
		camera.environment.ambient_light_energy = .75
		viewport.add_child(camera)
		for angle in [Vector3(-34,42,0),Vector3(-18,-135,0)]:
			var light := DirectionalLight3D.new()
			light.rotation_degrees = angle
			viewport.add_child(light)
		pivot = Node3D.new()
		viewport.add_child(pivot)
		model = preload("res://assets/道具/pistol.tscn").instantiate()
		model.rotation_degrees = Vector3(6,-76,0)
		model.position = -(model.basis*Vector3(0,.025,-.055))
		pivot.add_child(model)
	var id: String = Pistol.IDS[hud.run.index]
	if shown!=id:
		shown = id
		Pistol.fit(model,id)
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func draw(h) -> void:
	var r: Rect2 = h.panel_rect()
	var p := r.position
	var bench := _bench(r)
	var center := bench.get_center()
	var current: String = h.run.sidearm.equipped()
	var selected: String = Pistol.IDS[h.run.index]
	if not configs.has(selected):
		configs[selected] = Pistol.configuration(selected)
	var stats = configs[selected]
	h.draw_rect(Rect2(Vector2.ZERO,h.size),Color(0.01,.06,.07,.64))
	h._box(r,INK,24,Color("518579"))
	h._say(p+Vector2(32,45),"熊铁匠  /  手枪改装",30,GOLD)
	h._say(p+Vector2(32,78),h.run.subtitle,17,MINT)
	h._say(p+Vector2(696,53),"单槽装配   ·   免费更换",21,PAPER)
	h._center(h.close_area().get_center(),"×",34,PAPER,48)
	h._box(bench,Color("cce6d8"),16)
	h.draw_circle(center,155,Color("e3efda"))
	for i in 72:
		var v := Vector2.from_angle(i*TAU/72.)
		h.draw_line(center+v*145,center+v*(135 if i%6==0 else 141),Color("91b9a8"),2.)
	if viewport and shown==selected:
		h.draw_texture_rect(viewport.get_texture(),bench,false)
	else:
		h.draw_texture_rect(Pistol.ICONS[selected],Rect2(center-Vector2(140,140),Vector2(280,280)),false)
	h._say(bench.position+Vector2(20,27),"已装配" if current==selected else "预览",18,INK)
	h._say(bench.end-Vector2(114,24),"拖动旋转",18,INK)
	var labels := ["弹匣","换弹","射速上限","单发直伤"]
	var values := ["%d 发"%stats.mag_size,"%.2f 秒"%stats.reload_sec,"%.1f 发/秒"%stats.fire_rate,"88%" if selected=="trigger" else "100%"]
	for i in 4:
		var a := p+Vector2(104+i*159,468)
		h._center(a,labels[i],17,MINT,150)
		h._center(a+Vector2(0,32),values[i],23,GOLD if (selected=="extended" and i==0) or (selected=="trigger" and i==2) else PAPER,150)
	h._center(p+Vector2(343,537),NOTES[selected],19,PAPER,630)
	for i in Pistol.IDS.size():
		var id: String = Pistol.IDS[i]
		var row := _row(r,i)
		var active := id==selected
		h._box(row,Color("305653") if active else Color("0b292c"),14,GOLD if active else Color.TRANSPARENT)
		h.draw_texture_rect(Pistol.ICONS[id],Rect2(row.position+Vector2(14,8),Vector2(84,84)),false)
		h._say(row.position+Vector2(118,50),Pistol.NAMES[id],22,GOLD if active else PAPER)
		if id==current:
			h._say(row.position+Vector2(306,50),"✓ 已装",18,MINT)
	h.draw_line(p+Vector2(32,562),p+Vector2(1088,562),Color("436860"))
	h._say(p+Vector2(34,590),"↑ ↓  选择      鼠标左键 / E  确认      Esc  返回",18,MINT)
	var action := "装配" if selected!=current else ("当前配置" if current=="plain" else "卸下")
	h._center(p+Vector2(888,589),action+"   ·   "+Pistol.NAMES[selected],21,GOLD,400)

