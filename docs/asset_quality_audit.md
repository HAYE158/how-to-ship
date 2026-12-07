# 3D 资产质量审计报告（自动生成）

- **生成脚本**：`tests/asset_audit_check.gd`（headless 自动化扫描）
- **引擎版本**：Godot 4.7.2
- **生成时间**：2026-12-07 10:18:15
- **参照规范**：`docs/小型动物模型规范.md`（v0.2）与统一材质模板 `assets/materials/stylized_base.tres`
- **审计阈值**：
  - 动物 / 道具单资产三角面上限：`≤ 3000` 面（预览聚合场景 `*_preview.tscn` 单独标注，不计入单资产超面数）
  - 贴图低分辨率阈值：`min(w, h) ≤ 64` 或 `w × h ≤ 4096`
  - 统一 PBR 风格：`roughness ∈ [0.78, 0.92]`、`metallic == 0.0`、`cull_mode != CULL_DISABLED`（单面）、`diffuse_mode == DIFFUSE_BURLEY`（注：Godot 4.7.2 中 `BaseMaterial3D.DIFFUSE_BURLEY = 0`，`DIFFUSE_LAMBERT = 1`）

## 1. 汇总统计

本次共扫描 **45** 个文件（其中正式/单体资产 **40** 个，预览聚合场景 **5** 个；加载失败 **0** 个）。下表面数与问题计数针对非预览资产统计：

| 目录分类 | 文件数（含预览） | 有效资产数 | 累计三角面 | 累计体积 (KB) | 纯原生占位 | 无贴图/低清 | PBR 偏离资产 | 超面数 (>3,000) | 缺少 LOD |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 动物 | 14 | 12 | 38770 | 1231.5 | 0 | 3 | 1 | 3 | 12 |
| beach_crab | 1 | 1 | 2633 | 136.8 | 0 | 0 | 0 | 0 | 0 |
| 道具 | 17 | 16 | 13248 | 1105.7 | 0 | 5 | 4 | 0 | 16 |
| 船 | 5 | 4 | 10781 | 382.6 | 0 | 1 | 1 | 0 | 4 |
| 角色 | 6 | 5 | 15684 | 413.0 | 1 | 2 | 0 | 0 | 5 |
| 营地 | 2 | 2 | 1318 | 16.3 | 1 | 1 | 0 | 0 | 2 |
| **合计** | **45** | **40** | **82434** | **3285.9** | **2** | **12** | **6** | **3** | **39** |

## 2. 全量资产明细

| 分类 | 资产路径 | 体积 (KB) | 三角面 | 网格构成 (Array/Prim) | 材质数 | 贴图摘要 | LOD | 状态标记 |
|---|---|---:|---:|---|---:|---|---|---|
| 动物 | `assets/动物/animal_models_preview.tscn` | 4.6 | 10528 | 7 / 23 (+1) | 6 | 256x256(conch_albedo.png), 256x256(scallop_shell_albedo.png), 256x256(white_rabbit_albedo.png) | 无 | 预览场景 |
| 动物 | `assets/动物/conch.tscn` | 72.0 | 2810 | 3 / 0 | 1 | 256x256(conch_albedo.png) | 无 | 无LOD |
| 动物 | `assets/动物/flying_fish.tscn` | 33.3 | 1172 | 7 / 5 | 4 | 256x256(flying_fish_albedo.png) | 无 | 含原生几何, 无LOD |
| 动物 | `assets/动物/fox.tscn` | 175.5 | 1552 | 6 / 0 | 1 | 512x512(fox_albedo.png) | 无 | 无LOD |
| 动物 | `assets/动物/honey_badger.tscn` | 49.4 | 2840 | 4 / 20 | 7 | Shader(honey_badger.tscn::Shader_wrsmh), 256x256(honey_badger_albedo.png), Shader(honey_badger.tscn::Shader_ujmns) | 无 | 含原生几何, 无LOD |
| 动物 | `assets/动物/jellyfish.tscn` | 143.1 | 7760 | 4 / 4 | 3 | — | 无 | 含原生几何, 贴图问题, PBR偏离, 超面数, 无LOD |
| 动物 | `assets/动物/lobster.tscn` | 206.1 | 1824 | 9 / 0 | 1 | 512x512(lobster_albedo.png) | 无 | 无LOD |
| 动物 | `assets/动物/raccoon.tscn` | 206.9 | 1888 | 1 / 0 | 1 | 256x256(raccoon_albedo.png) | 无 | 无LOD |
| 动物 | `assets/动物/scallop_shell.tscn` | 70.0 | 2840 | 2 / 3 | 2 | 256x256(scallop_shell_albedo.png) | 无 | 含原生几何, 无LOD |
| 动物 | `assets/动物/sea_urchin.tscn` | 83.4 | 3700 | 1 / 1 | 2 | Shader(sea_urchin.tscn::Shader_oafxe) | 无 | 含原生几何, 贴图问题, 超面数, 无LOD |
| 动物 | `assets/动物/squirrel.tscn` | 126.7 | 1152 | 1 / 0 | 1 | 256x256(squirrel_albedo.png) | 无 | 无LOD |
| 动物 | `assets/动物/white_rabbit.tscn` | 24.2 | 2860 | 2 / 17 | 1 | 256x256(white_rabbit_albedo.png) | 无 | 含原生几何, 无LOD |
| 动物 | `assets/动物/wildlife_models_preview.tscn` | 8.6 | 46397 | 53 / 78 (+1) | 35 | Shader(honey_badger.tscn::Shader_wrsmh), 256x256(honey_badger_albedo.png), Shader(honey_badger.tscn::Shader_ujmns), Shader(wolf.tscn::Shader_uwrpb), Shader(wolf.tscn::Shader_oh40q), Shader(sea_urchin.tscn::Shader_oafxe), 256x256(flying_fish_albedo.png), 512x512(fox_albedo.png), 256x256(raccoon_albedo.png), 256x256(squirrel_albedo.png), 256x256(white_rabbit_albedo.png), 512x512(beach_crab_albedo.jpg), 512x512(lobster_albedo.png), 256x256(conch_albedo.png), 256x256(scallop_shell_albedo.png) | 无 | 预览场景 |
| 动物 | `assets/动物/wolf.tscn` | 27.6 | 8372 | 6 / 15 | 8 | Shader(wolf.tscn::Shader_uwrpb), Shader(wolf.tscn::Shader_oh40q) | 无 | 含原生几何, 贴图问题, 超面数, 无LOD |
| beach_crab | `assets/beach_crab/beach_crab.glb` | 136.8 | 2633 | 7 / 0 | 1 | 512x512(beach_crab_albedo.jpg) | 有 (import:generate_lods) | PASS |
| 道具 | `assets/道具/badger_meat.tscn` | 42.0 | 336 | 1 / 0 | 1 | 48x16(badger_meat.tscn::ImageTexture_gc8tv) | 无 | 贴图问题, 无LOD |
| 道具 | `assets/道具/bait_packet.tscn` | 57.8 | 852 | 2 / 0 | 1 | 512x512(bait_packet_albedo.png) | 无 | 无LOD |
| 道具 | `assets/道具/baseball_bat.tscn` | 41.9 | 1400 | 15 / 0 | 1 | 512x512(melee_weapons_albedo.png) | 无 | 无LOD |
| 道具 | `assets/道具/butterfly_knife.tscn` | 87.7 | 948 | 15 / 0 | 2 | 512x512(melee_weapons_albedo.png) | 无 | 无LOD |
| 道具 | `assets/道具/camp_key.tscn` | 100.2 | 912 | 1 / 0 | 1 | 48x16(camp_key.tscn::ImageTexture_hqahs) | 无 | 贴图问题, 无LOD |
| 道具 | `assets/道具/field_knife.tscn` | 209.5 | 1608 | 28 / 0 | 2 | 512x512(melee_weapons_albedo.png) | 无 | 无LOD |
| 道具 | `assets/道具/fishing_bobber.tscn` | 29.7 | 816 | 3 / 0 | 2 | 256x256(fishing_bobber_albedo.png) | 无 | 无LOD |
| 道具 | `assets/道具/folding_knife.tscn` | 100.0 | 884 | 15 / 0 | 2 | 512x512(melee_weapons_albedo.png) | 无 | 无LOD |
| 道具 | `assets/道具/fox_meat.tscn` | 42.0 | 336 | 1 / 0 | 1 | 48x16(fox_meat.tscn::ImageTexture_qu6pa) | 无 | 贴图问题, 无LOD |
| 道具 | `assets/道具/knife_preview.tscn` | 4.9 | 10482 | 59 / 3 (+1) | 9 | Shader(dockhand_skin.gdshader), 512x512(melee_weapons_albedo.png) | 无 | 预览场景 |
| 道具 | `assets/道具/pistol.tscn` | 20.8 | 172 | 2 / 0 | 1 | 256x256(firearms_albedo.png) | 无 | PBR偏离, 无LOD |
| 道具 | `assets/道具/raccoon_meat.tscn` | 42.0 | 336 | 1 / 0 | 1 | 48x16(raccoon_meat.tscn::ImageTexture_jqc5i) | 无 | 贴图问题, 无LOD |
| 道具 | `assets/道具/rifle.tscn` | 28.3 | 244 | 1 / 0 | 1 | 256x256(firearms_albedo.png) | 无 | PBR偏离, 无LOD |
| 道具 | `assets/道具/sniper.tscn` | 53.1 | 464 | 2 / 0 | 1 | 256x256(firearms_albedo.png) | 无 | PBR偏离, 无LOD |
| 道具 | `assets/道具/spring_knife.tscn` | 122.1 | 1336 | 20 / 4 | 3 | — | 无 | 含原生几何, 贴图问题, PBR偏离, 无LOD |
| 道具 | `assets/道具/wood_rod.tscn` | 78.8 | 1888 | 5 / 0 | 1 | 512x512(wood_rod_albedo.png) | 无 | 无LOD |
| 道具 | `assets/道具/wooden_stick.tscn` | 44.9 | 716 | 10 / 0 | 1 | 512x512(melee_weapons_albedo.png) | 无 | 无LOD |
| 船 | `assets/船/帆船/sailboat_preview.tscn` | 2.4 | 3843 | 65 / 109 | 21 | — | 无 | 预览场景 |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | 169.0 | 3831 | 65 / 108 | 20 | — | 无 | 含原生几何, 贴图问题, PBR偏离, 无LOD |
| 船 | `assets/船/木舟/canoe.tscn` | 139.8 | 3674 | 10 / 0 | 2 | 512x512(canoe_wood_albedo.png) | 无 | 无LOD |
| 船 | `assets/船/木舟/canoe_jetty.tscn` | 37.9 | 2672 | 28 / 0 | 1 | 512x512(canoe_wood_albedo.png) | 无 | 无LOD |
| 船 | `assets/船/木舟/canoe_oar.tscn` | 33.4 | 604 | 2 / 0 | 1 | 512x512(canoe_wood_albedo.png) | 无 | 无LOD |
| 角色 | `assets/角色/dock_cap.tscn` | 2.4 | 3120 | 0 / 5 | 3 | — | 无 | 纯原生占位, 贴图问题, 无LOD |
| 角色 | `assets/角色/dockhand.tscn` | 304.9 | 5312 | 1 / 0 | 1 | Shader(dockhand_skin.gdshader) | 无 | 无LOD |
| 角色 | `assets/角色/dockhand_preview.tscn` | 2.5 | 5314 | 1 / 0 (+1) | 2 | Shader(dockhand_skin.gdshader) | 无 | 预览场景 |
| 角色 | `assets/角色/hand_paddle.tscn` | 50.8 | 916 | 6 / 0 | 2 | 512x512(canoe_wood_albedo.png) | 无 | 无LOD |
| 角色 | `assets/角色/player.tscn` | 1.2 | 5312 | 1 / 0 | 1 | Shader(dockhand_skin.gdshader) | 无 | 无LOD |
| 角色 | `assets/角色/rain_vest.tscn` | 51.2 | 1024 | 3 / 0 | 3 | — | 无 | 贴图问题, 无LOD |
| 营地 | `assets/营地/campfire.tscn` | 12.3 | 1210 | 0 / 16 (+5) | 8 | Shader(campfire_surface.gdshader), Shader(campfire_flame.gdshader) | 无 | 含原生几何, 无LOD |
| 营地 | `assets/营地/respawn_cabin.tscn` | 3.9 | 108 | 0 / 9 | 3 | — | 无 | 纯原生占位, 贴图问题, 无LOD |

## 3. 问题分类清单

### 3.1 纯原生几何体占位清单（2 个）

仅使用 `BoxMesh` / `SphereMesh` / `CylinderMesh` / `CapsuleMesh` / `PrismMesh` / `TorusMesh` 拼装的资产：

| 分类 | 资产路径 | 节点数 | 三角面 | 原生网格类型 | 体积 (KB) |
|---|---|---:|---:|---|---:|
| 角色 | `assets/角色/dock_cap.tscn` | 5 | 3120 | SphereMesh | 2.4 |
| 营地 | `assets/营地/respawn_cabin.tscn` | 9 | 108 | BoxMesh | 3.9 |

**附：混合使用 `ArrayMesh` 与原生几何体的资产（10 个）**：

- `assets/动物/flying_fish.tscn`（ArrayMesh=7, 原生=5 [SphereMesh]，总面数 1172）
- `assets/动物/honey_badger.tscn`（ArrayMesh=4, 原生=20 [SphereMesh]，总面数 2840）
- `assets/动物/jellyfish.tscn`（ArrayMesh=4, 原生=4 [SphereMesh]，总面数 7760）
- `assets/动物/scallop_shell.tscn`（ArrayMesh=2, 原生=3 [SphereMesh]，总面数 2840）
- `assets/动物/sea_urchin.tscn`（ArrayMesh=1, 原生=1 [SphereMesh]，总面数 3700）
- `assets/动物/white_rabbit.tscn`（ArrayMesh=2, 原生=17 [SphereMesh]，总面数 2860）
- `assets/动物/wolf.tscn`（ArrayMesh=6, 原生=15 [SphereMesh]，总面数 8372）
- `assets/道具/spring_knife.tscn`（ArrayMesh=20, 原生=4 [CylinderMesh]，总面数 1336）
- `assets/船/帆船/single_mast_sailboat.tscn`（ArrayMesh=65, 原生=108 [BoxMesh, CylinderMesh]，总面数 3831）
- `assets/营地/campfire.tscn`（ArrayMesh=0, 原生=16 [CylinderMesh, QuadMesh, SphereMesh]，总面数 1210）

### 3.2 无 `albedo_texture` 或贴图分辨率过低清单（12 个资产）

检查标准：缺失 `albedo_texture`（含默认空材质/纯色/纯顶点色），或分辨率 `min(w, h) ≤ 64` / `w × h ≤ 4096`：

| 分类 | 资产路径 | 节点 | 材质 | 问题描述 |
|---|---|---|---|---|
| 动物 | `assets/动物/jellyfish.tscn` | `Bell` | `Translucent turquoise bell` | 无 albedo_texture （启用了 vertex_color_use_as_albedo） |
| 动物 | `assets/动物/jellyfish.tscn` | `Lobe0` | `b6cad9` | 无 albedo_texture （纯色 albedo=b6cad9） |
| 动物 | `assets/动物/jellyfish.tscn` | `RuffledBellEdge` | `ffffff` | 无 albedo_texture （启用了 vertex_color_use_as_albedo） |
| 动物 | `assets/动物/sea_urchin.tscn` | `RadialSpines` | `ffffff` | 无 albedo_texture （启用了 vertex_color_use_as_albedo） |
| 动物 | `assets/动物/wolf.tscn` | `TaperedMuzzle` | `ffffff` | 无 albedo_texture （启用了 vertex_color_use_as_albedo） |
| 动物 | `assets/动物/wolf.tscn` | `Nose` | `242932` | 无 albedo_texture （纯色 albedo=242932） |
| 动物 | `assets/动物/wolf.tscn` | `LeftForepaw` | `525e68` | 无 albedo_texture （纯色 albedo=525e68） |
| 动物 | `assets/动物/wolf.tscn` | `LeftCheek` | `b8b9ac` | 无 albedo_texture （纯色 albedo=b8b9ac） |
| 动物 | `assets/动物/wolf.tscn` | `LeftEye` | `26292d` | 无 albedo_texture （纯色 albedo=26292d） |
| 动物 | `assets/动物/wolf.tscn` | `LeftEyeGlint` | `f7e9d7` | 无 albedo_texture （纯色 albedo=f7e9d7） |
| 道具 | `assets/道具/badger_meat.tscn` | `Model` | `StandardMaterial3D@Model[s0]` | 贴图分辨率过低 (48x16, ≤64 或像素≤4096) |
| 道具 | `assets/道具/camp_key.tscn` | `Model` | `StandardMaterial3D@Model[s0]` | 贴图分辨率过低 (48x16, ≤64 或像素≤4096) |
| 道具 | `assets/道具/fox_meat.tscn` | `Model` | `StandardMaterial3D@Model[s0]` | 贴图分辨率过低 (48x16, ≤64 或像素≤4096) |
| 道具 | `assets/道具/raccoon_meat.tscn` | `Model` | `StandardMaterial3D@Model[s0]` | 贴图分辨率过低 (48x16, ≤64 或像素≤4096) |
| 道具 | `assets/道具/spring_knife.tscn` | `BlueHousingBack` | `Grip finishes` | 无 albedo_texture （启用了 vertex_color_use_as_albedo） |
| 道具 | `assets/道具/spring_knife.tscn` | `BackLowerBolt` | `Muted nickel fasteners` | 无 albedo_texture （纯色 albedo=9bb2bb） |
| 道具 | `assets/道具/spring_knife.tscn` | `SideRail0` | `Satin metal` | 无 albedo_texture （启用了 vertex_color_use_as_albedo） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `SheerBand` | `Paint` | 无 albedo_texture （纯色 albedo=236b6d） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `IvoryBootstripe` | `Stripe` | 无 albedo_texture （纯色 albedo=f1e1b4） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `Bilge` | `Chine` | 无 albedo_texture （纯色 albedo=185252） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `Underbody` | `Bottom` | 无 albedo_texture （纯色 albedo=993f2c） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `WoodTransom` | `SternWood` | 无 albedo_texture （纯色 albedo=985d36） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `Rudder` | `Varnish` | 无 albedo_texture （纯色 albedo=8d5030） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `RudderHinge00` | `Metal` | 无 albedo_texture （纯色 albedo=4b5151） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `Plank00` | `DeckB` | 无 albedo_texture （纯色 albedo=d39b61） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `Plank00Caulk` | `Seams` | 无 albedo_texture （纯色 albedo=583e31） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `Plank01` | `DeckC` | 无 albedo_texture （纯色 albedo=b9834f） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `Plank02` | `DeckA` | 无 albedo_texture （纯色 albedo=c58e56） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `FloorSlat00` | `Oak` | 无 albedo_texture （纯色 albedo=bb814b） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `HatchHinge00` | `Brass` | 无 albedo_texture （纯色 albedo=cf9b4d） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `ClothPanel00` | `Canvas` | 无 albedo_texture （纯色 albedo=f6e9cc） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `ClothPanel02` | `CanvasWarm` | 无 albedo_texture （纯色 albedo=eee0bf） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `ClothPanel05` | `CanvasSeam` | 无 albedo_texture （纯色 albedo=ddc79e） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `ClothPanel07` | `CanvasAccent` | 无 albedo_texture （纯色 albedo=c16a43） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `Forestay` | `Stay` | 无 albedo_texture （纯色 albedo=4e5652） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `BoomVang` | `Rope` | 无 albedo_texture （纯色 albedo=c9aa71） |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `MastheadPennant` | `Pennant` | 无 albedo_texture （纯色 albedo=bb532c） |
| 角色 | `assets/角色/dock_cap.tscn` | `Crown` | `rubber` | 无 albedo_texture （纯色 albedo=293c46） |
| 角色 | `assets/角色/dock_cap.tscn` | `Band` | `trim` | 无 albedo_texture （纯色 albedo=f8ba5d） |
| 角色 | `assets/角色/dock_cap.tscn` | `Badge` | `thread` | 无 albedo_texture （纯色 albedo=e4e8cb） |
| 角色 | `assets/角色/rain_vest.tscn` | `VestShell` | `Rain shell` | 无 albedo_texture （纯色 albedo=287e7c） |
| 角色 | `assets/角色/rain_vest.tscn` | `Hem` | `Reflective gold` | 无 albedo_texture （纯色 albedo=e3ae59） |
| 角色 | `assets/角色/rain_vest.tscn` | `Zipper` | `Dark zipper` | 无 albedo_texture （纯色 albedo=314651） |
| 营地 | `assets/营地/respawn_cabin.tscn` | `Floor` | `StandardMaterial3D@Floor[s0]` | 无 albedo_texture （纯色 albedo=7a4d29） |
| 营地 | `assets/营地/respawn_cabin.tscn` | `LeftRoof` | `StandardMaterial3D@LeftRoof[s0]` | 无 albedo_texture （纯色 albedo=59301c） |
| 营地 | `assets/营地/respawn_cabin.tscn` | `Ramp` | `StandardMaterial3D@Ramp[s0]` | 无 albedo_texture （纯色 albedo=472b1a） |

### 3.3 PBR 参数偏离统一风格清单（6 个资产 / 26 个材质项）

检查标准：`roughness ∈ [0.78, 0.92]`、`metallic == 0.0`、`cull_mode != CULL_DISABLED`、`diffuse_mode == DIFFUSE_BURLEY(0)`：

| 分类 | 资产路径 | 节点 | 材质 | 偏离项 |
|---|---|---|---|---|
| 动物 | `assets/动物/jellyfish.tscn` | `Bell` | `Translucent turquoise bell` | roughness=0.54 (要求 0.78–0.92)；cull_mode=CULL_DISABLED (双面渲染) |
| 道具 | `assets/道具/pistol.tscn` | `Body` | `FirearmsAtlas` | roughness=0.62 (要求 0.78–0.92)；metallic=0.18 (要求 0.0) |
| 道具 | `assets/道具/rifle.tscn` | `Body` | `FirearmsAtlas` | roughness=0.62 (要求 0.78–0.92)；metallic=0.18 (要求 0.0) |
| 道具 | `assets/道具/sniper.tscn` | `Body` | `FirearmsAtlas` | roughness=0.62 (要求 0.78–0.92)；metallic=0.18 (要求 0.0) |
| 道具 | `assets/道具/spring_knife.tscn` | `BackLowerBolt` | `Muted nickel fasteners` | roughness=0.55 (要求 0.78–0.92)；metallic=0.31 (要求 0.0) |
| 道具 | `assets/道具/spring_knife.tscn` | `SideRail0` | `Satin metal` | roughness=0.46 (要求 0.78–0.92)；metallic=0.34 (要求 0.0) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `SheerBand` | `Paint` | roughness=0.77 (要求 0.78–0.92) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `IvoryBootstripe` | `Stripe` | roughness=0.77 (要求 0.78–0.92) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `Bilge` | `Chine` | roughness=0.77 (要求 0.78–0.92) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `Underbody` | `Bottom` | roughness=0.77 (要求 0.78–0.92) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `WoodTransom` | `SternWood` | roughness=0.77 (要求 0.78–0.92) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `Rudder` | `Varnish` | roughness=0.77 (要求 0.78–0.92) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `RudderHinge00` | `Metal` | roughness=0.77 (要求 0.78–0.92)；metallic=0.54 (要求 0.0) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `Plank00` | `DeckB` | roughness=0.77 (要求 0.78–0.92) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `Plank00Caulk` | `Seams` | roughness=0.77 (要求 0.78–0.92) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `Plank01` | `DeckC` | roughness=0.77 (要求 0.78–0.92) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `Plank02` | `DeckA` | roughness=0.77 (要求 0.78–0.92) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `FloorSlat00` | `Oak` | roughness=0.77 (要求 0.78–0.92) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `HatchHinge00` | `Brass` | roughness=0.77 (要求 0.78–0.92)；metallic=0.40 (要求 0.0) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `ClothPanel00` | `Canvas` | roughness=0.77 (要求 0.78–0.92)；cull_mode=CULL_DISABLED (双面渲染) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `ClothPanel02` | `CanvasWarm` | roughness=0.77 (要求 0.78–0.92)；cull_mode=CULL_DISABLED (双面渲染) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `ClothPanel05` | `CanvasSeam` | roughness=0.77 (要求 0.78–0.92)；cull_mode=CULL_DISABLED (双面渲染) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `ClothPanel07` | `CanvasAccent` | roughness=0.77 (要求 0.78–0.92)；cull_mode=CULL_DISABLED (双面渲染) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `Forestay` | `Stay` | roughness=0.77 (要求 0.78–0.92) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `BoomVang` | `Rope` | roughness=0.77 (要求 0.78–0.92) |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | `MastheadPennant` | `Pennant` | roughness=0.77 (要求 0.78–0.92)；cull_mode=CULL_DISABLED (双面渲染) |

### 3.4 超面数或缺少 LOD 清单

#### (a) 动物 / 道具超面数资产（> 3000 面，共 3 个）

| 分类 | 资产路径 | 三角面 | 超出预算 | 体积 (KB) | LOD 状态 |
|---|---|---:|---:|---:|---|
| 动物 | `assets/动物/jellyfish.tscn` | 7760 | +4760 | 143.1 | 无 |
| 动物 | `assets/动物/sea_urchin.tscn` | 3700 | +700 | 83.4 | 无 |
| 动物 | `assets/动物/wolf.tscn` | 8372 | +5372 | 27.6 | 无 |

#### (b) 缺少 LOD 的含网格资产（共 39 个）

| 分类 | 资产路径 | 三角面 | 体积 (KB) | 建议 |
|---|---|---:|---:|---|
| 动物 | `assets/动物/conch.tscn` | 2810 | 72.0 | 优先减面或补 LOD1（高频/高面） |
| 动物 | `assets/动物/flying_fish.tscn` | 1172 | 33.3 | 低面可暂缓，同屏成群时建议 LOD/MultiMesh |
| 动物 | `assets/动物/fox.tscn` | 1552 | 175.5 | 优先减面或补 LOD1（高频/高面） |
| 动物 | `assets/动物/honey_badger.tscn` | 2840 | 49.4 | 优先减面或补 LOD1（高频/高面） |
| 动物 | `assets/动物/jellyfish.tscn` | 7760 | 143.1 | 优先减面或补 LOD1（高频/高面） |
| 动物 | `assets/动物/lobster.tscn` | 1824 | 206.1 | 优先减面或补 LOD1（高频/高面） |
| 动物 | `assets/动物/raccoon.tscn` | 1888 | 206.9 | 优先减面或补 LOD1（高频/高面） |
| 动物 | `assets/动物/scallop_shell.tscn` | 2840 | 70.0 | 优先减面或补 LOD1（高频/高面） |
| 动物 | `assets/动物/sea_urchin.tscn` | 3700 | 83.4 | 优先减面或补 LOD1（高频/高面） |
| 动物 | `assets/动物/squirrel.tscn` | 1152 | 126.7 | 低面可暂缓，同屏成群时建议 LOD/MultiMesh |
| 动物 | `assets/动物/white_rabbit.tscn` | 2860 | 24.2 | 优先减面或补 LOD1（高频/高面） |
| 动物 | `assets/动物/wolf.tscn` | 8372 | 27.6 | 优先减面或补 LOD1（高频/高面） |
| 道具 | `assets/道具/badger_meat.tscn` | 336 | 42.0 | 极低面可免 LOD |
| 道具 | `assets/道具/bait_packet.tscn` | 852 | 57.8 | 低面可暂缓，同屏成群时建议 LOD/MultiMesh |
| 道具 | `assets/道具/baseball_bat.tscn` | 1400 | 41.9 | 低面可暂缓，同屏成群时建议 LOD/MultiMesh |
| 道具 | `assets/道具/butterfly_knife.tscn` | 948 | 87.7 | 低面可暂缓，同屏成群时建议 LOD/MultiMesh |
| 道具 | `assets/道具/camp_key.tscn` | 912 | 100.2 | 低面可暂缓，同屏成群时建议 LOD/MultiMesh |
| 道具 | `assets/道具/field_knife.tscn` | 1608 | 209.5 | 优先减面或补 LOD1（高频/高面） |
| 道具 | `assets/道具/fishing_bobber.tscn` | 816 | 29.7 | 低面可暂缓，同屏成群时建议 LOD/MultiMesh |
| 道具 | `assets/道具/folding_knife.tscn` | 884 | 100.0 | 低面可暂缓，同屏成群时建议 LOD/MultiMesh |
| 道具 | `assets/道具/fox_meat.tscn` | 336 | 42.0 | 极低面可免 LOD |
| 道具 | `assets/道具/pistol.tscn` | 172 | 20.8 | 极低面可免 LOD |
| 道具 | `assets/道具/raccoon_meat.tscn` | 336 | 42.0 | 极低面可免 LOD |
| 道具 | `assets/道具/rifle.tscn` | 244 | 28.3 | 极低面可免 LOD |
| 道具 | `assets/道具/sniper.tscn` | 464 | 53.1 | 低面可暂缓，同屏成群时建议 LOD/MultiMesh |
| 道具 | `assets/道具/spring_knife.tscn` | 1336 | 122.1 | 低面可暂缓，同屏成群时建议 LOD/MultiMesh |
| 道具 | `assets/道具/wood_rod.tscn` | 1888 | 78.8 | 优先减面或补 LOD1（高频/高面） |
| 道具 | `assets/道具/wooden_stick.tscn` | 716 | 44.9 | 低面可暂缓，同屏成群时建议 LOD/MultiMesh |
| 船 | `assets/船/帆船/single_mast_sailboat.tscn` | 3831 | 169.0 | 优先减面或补 LOD1（高频/高面） |
| 船 | `assets/船/木舟/canoe.tscn` | 3674 | 139.8 | 优先减面或补 LOD1（高频/高面） |
| 船 | `assets/船/木舟/canoe_jetty.tscn` | 2672 | 37.9 | 优先减面或补 LOD1（高频/高面） |
| 船 | `assets/船/木舟/canoe_oar.tscn` | 604 | 33.4 | 低面可暂缓，同屏成群时建议 LOD/MultiMesh |
| 角色 | `assets/角色/dock_cap.tscn` | 3120 | 2.4 | 优先减面或补 LOD1（高频/高面） |
| 角色 | `assets/角色/dockhand.tscn` | 5312 | 304.9 | 优先减面或补 LOD1（高频/高面） |
| 角色 | `assets/角色/hand_paddle.tscn` | 916 | 50.8 | 低面可暂缓，同屏成群时建议 LOD/MultiMesh |
| 角色 | `assets/角色/player.tscn` | 5312 | 1.2 | 优先减面或补 LOD1（高频/高面） |
| 角色 | `assets/角色/rain_vest.tscn` | 1024 | 51.2 | 低面可暂缓，同屏成群时建议 LOD/MultiMesh |
| 营地 | `assets/营地/campfire.tscn` | 1210 | 12.3 | 低面可暂缓，同屏成群时建议 LOD/MultiMesh |
| 营地 | `assets/营地/respawn_cabin.tscn` | 108 | 3.9 | 极低面可免 LOD |

## 4. 工单 D 整改优先级建议

结合 PRD v0.2.11《模型与贴图的实体对应》与 `docs/小型动物模型规范.md`（v0.2），建议按以下四个优先级推进工单 D：

| 优先级 | 整改项 | 涉及范围 | 推荐工具与执行动作 |
|---|---|---|---|
| **P0（实体化替换）** | 替换纯原生几何体占位模型 | 上表 §3.1 共 **2** 个纯原生占位资产（优先玩家高频可见的道具/角色/营地/船只部件） | 制作或引入低多边形网格 + 单张 ≤512×512 sRGB albedo 贴图；经 `tools/glb_clean.py` 与 `tools/inspect_glb.py` 验收后入库 |
| **P1（v0.2 贴图补齐）** | 补齐缺失 `albedo_texture` 与升级低清贴图 | 上表 §3.2 共 **12** 个资产 | 统一基于 `assets/materials/stylized_palette.tres`（24 色）绘制/导出 `256×256` 或 `512×512` sRGB 无 Alpha albedo；低清内嵌图（≤64px）按系列合并至图集或升至 256–512px |
| **P2（面数与 GLB 清洗）** | 治理超面数动物/道具与原始 GLB 规范化 | 上表 §3.4(a) 共 **3** 个超 3,000 面资产（重点关注 `beach_crab.glb` 尺寸/轴心/1024 贴图与 5,628 面） | 使用 `python tools/glb_clean.py <src.glb> --out assets/models/<name> --palette 32` 清洗缩放、归底与缩图；Blender Decimate 压至 ≤3,000 面或显式提供 LOD1 |
| **P3（材质风格统一 & LOD）** | 统一 PBR 参数与高频模型 LOD 配置 | 上表 §3.3 共 **6** 个资产（**26** 个材质项）；§3.4(b) 中 >1,500 面的无 LOD 资产 | 材质对齐 `assets/materials/stylized_base.tres`（`DIFFUSE_BURLEY`、`roughness=0.85`、`metallic=0.0`、`metallic_specular=0.25`、单面）；使用顶点色的模型运行 `tools/godot/snap_vertex_colors.gd` 吸附色板；对 >1,500 面 `.tscn` 导出 `.glb` 开启 `meshes/generate_lods` 或配置 `visibility_range` |

### 附：预览聚合场景（共 5 个，未计入单体超面数统计）

- `assets/动物/animal_models_preview.tscn`（总面数 10528，体积 4.6 KB）
- `assets/动物/wildlife_models_preview.tscn`（总面数 46397，体积 8.6 KB）
- `assets/道具/knife_preview.tscn`（总面数 10482，体积 4.9 KB）
- `assets/船/帆船/sailboat_preview.tscn`（总面数 3843，体积 2.4 KB）
- `assets/角色/dockhand_preview.tscn`（总面数 5314，体积 2.5 KB）
