@tool
class_name StylizedPalette
extends ColorPalette
## 《如何开船》统一 24 色海岛低多边形暖调实用调色板资源。
## 继承自 Godot 4.7 内置 ColorPalette（支持编辑器取色器直接载入 `colors`），
## 同时导出 `PALETTE`、`names`、`display_names`、`categories` 便于脚本查询与顶点色吸附。

@export var PALETTE: PackedColorArray = PackedColorArray():
	set(value):
		PALETTE = value
		colors = value

@export var names: PackedStringArray = PackedStringArray()
@export var display_names: PackedStringArray = PackedStringArray()
@export var categories: PackedStringArray = PackedStringArray()
@export var hex_codes: PackedStringArray = PackedStringArray()


func get_color_count() -> int:
	return PALETTE.size() if PALETTE.size() > 0 else colors.size()


func get_color_by_name(color_name: String, fallback: Color = Color.WHITE) -> Color:
	var idx: int = names.find(color_name)
	var arr: PackedColorArray = PALETTE if PALETTE.size() > 0 else colors
	if idx >= 0 and idx < arr.size():
		return arr[idx]
	return fallback


func find_nearest_index(color: Color, weighted_srgb: bool = true) -> int:
	var arr: PackedColorArray = PALETTE if PALETTE.size() > 0 else colors
	if arr.is_empty():
		return -1
	var best_idx: int = 0
	var best_dist: float = INF
	var r1: float = color.r
	var g1: float = color.g
	var b1: float = color.b
	for i: int in range(arr.size()):
		var p: Color = arr[i]
		var dr: float = r1 - p.r
		var dg: float = g1 - p.g
		var db: float = b1 - p.b
		var dist: float
		if weighted_srgb:
			var rmean: float = 0.5 * (r1 + p.r)
			dist = (2.0 + rmean) * dr * dr + 4.0 * dg * dg + (3.0 - rmean) * db * db
		else:
			dist = dr * dr + dg * dg + db * db
		if dist < best_dist:
			best_dist = dist
			best_idx = i
	return best_idx


func snap_color(color: Color, weighted_srgb: bool = true, preserve_alpha: bool = true) -> Color:
	var idx: int = find_nearest_index(color, weighted_srgb)
	if idx < 0:
		return color
	var arr: PackedColorArray = PALETTE if PALETTE.size() > 0 else colors
	var out: Color = arr[idx]
	if preserve_alpha:
		out.a = color.a
	return out
