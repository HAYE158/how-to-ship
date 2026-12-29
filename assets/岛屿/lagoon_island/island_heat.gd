extends RefCounted
## Single source for cooked ingredients and the worst burnt portion of a meal.
const Items := preload("res://scripts/prototype/shore_items.gd")
const I := Items.Id
const SURFACE := preload("roast_surface.gdshader")
const LABEL := ["生","熟了","熟透了","有一点烤焦了","烤焦了"]
const SHORT := ["生","熟","熟透","微焦","焦透"]
const TINT := [Color.WHITE,Color("ffdb9a"),Color("f69744"),Color("b05731"),Color("60575a")]
const LAST := 4


static func level(id: int, saved: int) -> int:
	if Items.is_cooked(id):
		return clampi(saved,1,LAST)
	if Items.is_feast(id) and saved in [3,4]:
		return saved
	return 0


static func category(id: int) -> String:
	if id in [I.ORDINARY_CRAB,I.ROAST_FISH]:
		return "seafood"
	var raw = Items.ROAST.find_key(id)
	return String(Items.ingredient_category(id if raw==null else int(raw)))


static func label(id: int, degree: int) -> String:
	var grade := level(id,degree)
	return Items.LABELS[id]+(" · "+SHORT[grade] if grade else "")


static func style(model: Node3D, id: int, degree: int, animate := false) -> Array[ShaderMaterial]:
	var materials: Array[ShaderMaterial] = []
	var grade := level(id,degree)
	if not model or (not animate and (not grade or (grade==1 and id in [I.GOOD_CRAB,I.ORDINARY_CRAB]))):
		return materials
	var parts := model.find_children("*","MeshInstance3D",true,false)
	if model is MeshInstance3D:
		parts.push_front(model)
	for node: MeshInstance3D in parts:
		if not node.mesh:
			continue
		var bounds := node.mesh.get_aabb()
		var override := node.material_override
		for index in node.mesh.get_surface_count():
			var original := node.get_active_material(index)
			var finish := ShaderMaterial.new()
			materials.append(finish)
			finish.shader = SURFACE
			if original is StandardMaterial3D:
				finish.set_shader_parameter("base",original.albedo_color)
				finish.set_shader_parameter("skin",original.albedo_texture)
				finish.set_shader_parameter("vertex_tint",original.vertex_color_use_as_albedo)
			elif original is ShaderMaterial and original.shader==preload("res://assets/营地/roasting_crab.gdshader"):
				finish.set_shader_parameter("skin",original.get_shader_parameter("shell_texture"))
			else:
				finish.set_shader_parameter("vertex_tint",true)
			finish.set_shader_parameter("center",bounds.get_center())
			finish.set_shader_parameter("span",maxf(.001,bounds.get_longest_axis_size()))
			finish.set_shader_parameter("browning",.27 if grade==1 else 1.)
			finish.set_shader_parameter("char_amount",[0.,0.,0.,.59,1.][grade])
			if override or node.mesh.get_surface_count()==1:
				node.material_override = finish
				break
			node.set_surface_override_material(index,finish)
	return materials
