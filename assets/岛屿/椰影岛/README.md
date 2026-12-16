# 椰影岛地图素材

> 这里记录 2026-12-08 的地图资产。当前按 F5 进入[椰影湾主场景](../lagoon_island/main.tscn)，运行方式见[工程首页](../../../README.md)。

Blender 生成的低多边形地图，2026-12-08。坐标：+X 东，+Y 上，−Z 北，单位米，海平面 Y=0。

| 文件 | 用途 |
|---|---|
| `coconut_island_terrain.glb` | 地形 + 海床（一个网格），导入后生成三角网格碰撞 |
| `coconut_island_structures.glb` | 小屋、篝火、枕木、钓竿架、栈桥、木箱（11 个节点） |
| `instances/*.glb` | 椰子树 / 浆果灌木 / 岩石，各 2–3 个变体，用 MultiMesh 按 JSON 里的变换摆放 |
| `coconut_island_markers.json` | 标记点（出生、向导、营地、栈桥、Boss 位、礁石点）、实例变换、分区轮廓线 |
| `T_Palette_LowPoly.png` | 24 色调色板图集（GLB 里已内嵌，这份是源文件） |

- 浅水带：静水海岸线外 10 m。深海三头鲨点在 `MK_DeepSeaShark`。
- 海面不在 GLB 里，用 `assets/水/coastal_water` 着色器。
- 两个地图级 GLB 超出单资产审计上限（面数、体积、轴心），它们是整张地图，按地图对待。
- 源文件（Blender 脚本、`.blend`、布局图、完整说明）在 `D:\这是待会会用上的神奇妙妙道具\模型生成\coconut_island\`。
