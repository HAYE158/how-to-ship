extends SceneTree
## Run with --headless --script res://tools/lagoon/build_crab_pistol.gd.
## Add -- --plain to build the shared heavy pistol.
## -- --trigger and -- --extended build only the body, reusing the plain slide.
## Node evaluates only the offline modeller. No browser or Node runtime in the game.
const SOURCE := "res://docs/工单_19_参考/熊铁匠手枪改装.html"
const OUT := "res://assets/岛屿/lagoon_island/crab_pistol_"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var variant := "trigger" if args.has("--trigger") else ("extended" if args.has("--extended") else "")
	var plain := args.has("--plain") or not variant.is_empty()
	var prefix := "res://assets/道具/heavy_pistol_" if plain else OUT
	if not variant.is_empty():
		prefix = "res://assets/岛屿/lagoon_island/" + variant + "_pistol_"
	var js := """const src=require('fs').readFileSync(process.argv[1],'utf8');
const parts=new Function(src.slice(src.indexOf('function parts('),src.indexOf('function workshop('))+';return parts')();
console.log(JSON.stringify(parts(Number(process.argv[2]),'fin')));"""
	var output := []
	if OS.execute("node", ["-e", js, ProjectSettings.globalize_path(SOURCE), str(["", "trigger", "extended"].find(variant) if plain else 3)], output) != 0:
		push_error("Cannot read model from the work order preview")
		quit(1)
		return
	var triangles: Array = JSON.parse_string(output[0])
	for piece in ["body", "slide"]:
		if piece == "slide" and not variant.is_empty():
			continue
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Sample each flat face at the center of its swatch, including during recoil.
		var palette := PackedStringArray()
		if plain:
			for face in triangles:
				if not palette.has(face[9]):
					palette.append(face[9])
		for face in triangles:
			if (face.size() == 11) != (piece == "slide"):
				continue
			var a := _point(face, 0)
			var b := _point(face, 3)
			var c := _point(face, 6)
			var normal := (c - a).cross(b - a).normalized()
			if normal.is_zero_approx():
				continue
			surface.set_normal(normal)
			if plain:
				surface.set_uv(Vector2((palette.find(face[9]) + 0.5) / palette.size(), 0.5))
			else:
				surface.set_color(Color.html(face[9]))
			for point in [a, b, c]:
				surface.add_vertex(point)
		var mat := StandardMaterial3D.new()
		if plain:
			var image := Image.create(palette.size(), 1, false, Image.FORMAT_RGB8)
			for i in palette.size():
				image.set_pixel(i, 0, Color.html(palette[i]))
			var atlas := PortableCompressedTexture2D.new()
			atlas.keep_compressed_buffer = true
			atlas.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
			mat.albedo_texture = atlas
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		else:
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 0.63
		surface.set_material(mat)
		surface.index()
		var mesh := surface.commit()
		mesh.resource_name = ("HeavyPistol_" if plain else "CrabPistol_") + piece
		if ResourceSaver.save(mesh, prefix + piece + ".res", ResourceSaver.FLAG_COMPRESS) != OK:
			quit(1)
			return
		print(piece, " ", mesh.get_aabb())
	quit()

# Match the shared pistol's muzzle at (0, .095, -.18) and grip at (0, 0, .012).
func _point(f: Array, i: int) -> Vector3:
	return Vector3(f[i+2] * 0.00067, 0.095 + (f[i+1]-100) * 0.00079, -0.18 + (230-f[i]) * 0.00072)
