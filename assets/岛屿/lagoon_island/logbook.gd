extends Control
## Two collectible pages. Render ink strokes in normalized page coordinates.
var owned := [false,false]
var page := 0
var pen := Color("244953")
var red := Color("b44930")
var paper := Color("f6e3b8")
var face := SystemFont.new()
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	face.font_names = PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC","SimHei"])
	hide()


func unlock(index: int) -> void:
	owned[index] = true
	page = index
	show()
	queue_redraw()


func toggle() -> void:
	if visible:
		hide()
	elif true in owned:
		show()
		queue_redraw()


func flip() -> void:
	if owned[1-page]:
		page = 1-page
		queue_redraw()


func _ink(coords: Array, tint: Color, width := 2.2) -> void:
	var path := PackedVector2Array()
	for i in range(0,coords.size(),2):
		var q := Vector2(coords[i],coords[i+1])
		if path.size()>0:
			var prev := path[-1]
			for j in range(1,ceili(q.distance_to(prev)/7.)):
				path.append(prev.move_toward(q,j*7.)+Vector2(rng.randf_range(-.85,.85),rng.randf_range(-.9,.9)))
		path.append(q)
	draw_polyline(path,tint,width,true)


func _text(at: Vector2, msg: String, px: int, shade: Color) -> void:
	draw_string(face,at,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,px,shade)


func _draw() -> void:
	rng.seed = 583+page
	var s := minf(size.x/1100.,size.y/835.)
	draw_rect(Rect2(Vector2.ZERO,size),Color("10273079"))
	draw_set_transform(size*.5-Vector2(438,312)*s,-.026,Vector2.ONE*s)
	draw_rect(Rect2(6,11,880,650),Color("15272b73"))
	draw_rect(Rect2(0,0,880,650),paper)
	for i in 3500:
		draw_circle(Vector2(rng.randf()*880,rng.randf()*650),rng.randf_range(.24,1.42),Color("8d553818"))
	draw_rect(Rect2(22,22,836,606),Color("936c437d"),false,1.8)
	_ink([52,120,825,120],pen)
	_text(Vector2(56,69),"雾湾航记     /     0"+str(page+1),19,red)
	_text(Vector2(54,104),"退潮以前" if page==0 else "北岭望海图",32,pen)
	for i in range(3):
		draw_arc(Vector2(782,77),30.+i*2,0,TAU,64,red,1.1,true)
	_ink([782,40,774,82,782,76,790,82,782,40],red)
	_ink([746,77,819,77,782,77,782,112],red,1.2)
	if page==0:
		_ink([246,327,285,379,569,379,634,309,559,328,397,343,246,327],pen,4.)
		_ink([413,343,409,156,542,305,414,309],pen,3.7)
		_ink([403,177,304,312,396,300,403,177],red,3.1)
		for j in range(10):
			_ink([400,190+j*10,395,295,322+j*7,299],Color("ac5d3b53"),1.2)
		for i in 14:
			var x := rng.randi_range(122,686)
			var y := rng.randi_range(390,420)
			_ink([x,y,x+33,y-5,x+74,y+1],pen,1.4)
		_text(Vector2(106,487),"最后一阵西风折断了桅杆。我们把余粮和这页纸封进木箱。",21,pen)
		_text(Vector2(106,533),"若还能回到这片海，记得在夜里慢慢划过西南礁。",21,pen)
		_text(Vector2(106,579),"蓝光合拢的地方，月鳍鱼就会浮上来。",21,red)
	else:
		var coast := [104,315,126,250,221,199,332,170,520,187,685,242,767,370,686,492,570,519,529,478,591,402,581,335,478,287,321,280,266,344,341,412,431,454,434,515,301,527,155,454,104,315]
		var patch := PackedVector2Array()
		for i in range(0,coast.size(),2):
			patch.append(Vector2(coast[i],coast[i+1]))
		draw_colored_polygon(patch,Color("acb88778"))
		_ink(coast,pen,3.7)
		for point in [Vector2(125,326),Vector2(579,302),Vector2(623,512)]:
			draw_dashed_line(Vector2(342,220),point,Color("a46243ac"),2.,8.,true,true)
			draw_arc(point,18,0,TAU,32,red,3.,true)
		_ink([268,251,325,180,340,218,374,186,412,249],pen,3.5)
		_ink([99,341,100,306,150,306,152,341,140,341,140,319,113,319,113,341],pen,3.5)
		_ink([558,320,558,297,580,276,602,297,602,320,558,320],red,3.5)
		_ink([593,518,643,518,634,532,606,532,593,518,619,518,619,484,641,510,620,510],pen,3.2)
		for at in [[77,381,"西岸石拱"],[620,313,"营地"],[655,543,"沉船"],[420,213,"北坡"],[379,359,"岛心湖"]]:
			_text(Vector2(at[0],at[1]),at[2],20,pen)
	_text(Vector2(696,598),"收录  "+str(owned.count(true))+" / 2",17,red)
