# 《如何开船》协作日志

最新记录放在最前面，编号接续[原日志 LOG-038](ai-log-xianyan/ai-log-xianyan-2026-12-07.md)。当前状态看[开发索引](dev.md)。此前按成员归档的 [xianyan](ai-log-xianyan/) 和 [haye](ai-log-haye/) 记录保留原位。

## LOG-054 · 2026-12-19 · 工单 07 §05 俯视手绘地图与传送总开关落地

**开始时的基线**　在 `LOG-053`（通用进食动画 + §03 一级小屋重低音球状烟团）未提交工作区上继续推进工单 07 最后一项 **§05 俯视手绘地图与传送总开关**。仓库内此前无可用旧底图（原 `island_map_bw_*` 已不在库内）；`island_run.gd` 中 `menu("map")`、`H`/`X`/`F3` 与系统摆位共用 `travel()`，`lagoon.gd` 中 `C/G/O/P/U/I/Y/F1–F4` 绕过 `travel()` 直接写 `walker.position`。未提交 Git。

**本轮做了什么**

- **真实地形正交俯拍 → 手绘海图管线**：
  - 新增 [capture_island_chart.gd](../tools/lagoon/capture_island_chart.gd)：关闭雾与 SSAO 后以正北朝上（`CAM_CENTER = (-15, 180, 2)`、`ORTHO_SIZE = 272`）正交俯拍真实椰影湾场景，并导出 `256×256` 真实射线高程网格与浅水区掩码到 `.checks/lagoon/chart/`（完整覆盖西岸潮池 `-126.0` 至东岸礁石 `116.2`）。
  - 新增 [build_island_chart.py](../tools/lagoon/build_island_chart.py)：基于 `PIL / numpy / cv2` 将实景俯拍融合真实等高线、浅海等深波纹、有机曲线海浪笔触、暖羊皮纸肌理、深棕墨线海岸与左下角黄铜指针罗盘，生成 [island_chart.png](../assets/岛屿/lagoon_island/island_chart.png)（`1024×1024`，`1132 KB`）与零开销世界坐标↔UV 映射常量脚本 [island_chart_meta.gd](../assets/岛屿/lagoon_island/island_chart_meta.gd)（正逆转换误差 `< 2 cm`）。首轮目检发现东岸轻度裁边与海浪虚线过于规则后，扩大 `ORTHO_SIZE` 并改用随机有机弧线与暖棕海岸墨线后二次目检确认居中对称。
- **手绘航图界面与动态指示**：
  - [island_hud.gd](../assets/岛屿/lagoon_island/island_hud.gd)：将 `page == "map"` 升级为宽幅海图弹窗 `_draw_map()`（左侧正方形海图 + 右侧 10 地标距离列表 + 底部传送策略状态条）；实时叠加 **10 个 `TRIPS` 地标图钉**（选中项金色脉冲环 + 浮动名牌）、**金色目标菱形**、**青色木舟位置 / 红色沉船叉号**、**根据 `cam.global_basis` 与实时水平 FOV 角度计算的发光视野扇形及朝向箭头**、以及与图面配色完全一致的矢量图标图例；支持直接点击地标图钉交互。
- **传送总开关 `MAP_TELEPORT`（统一收敛所有主动传送入口）**：
  - [island_features.gd](../assets/岛屿/lagoon_island/island_features.gd)：新增 `const MAP_TELEPORT := true`（测试期默认开启；正式 Demo 置 `false`；OP 模式自动放行）。
  - [island_run.gd](../assets/岛屿/lagoon_island/island_run.gd)：新增 `map_teleport_override`、`teleport_enabled()` 与 `_teleport(dest)`；保留 `travel()` 给读档、死亡回营、结局返营与安全保底等系统摆位；玩家主动的地图确认/点击、`KEY_H`、`KEY_X`、`KEY_F3` 全部改为调用 `_teleport()`（关闭时仅弹提示不移动）；暂停菜单「岛屿航图」副标题随开关动态切换为「前往地标 / 查看地形与方位」。
  - [lagoon.gd](../assets/岛屿/lagoon_island/lagoon.gd)：`C / G / O / P / U / I / Y / F1–F4` 全部受 `campaign.teleport_enabled()` 约束，关闭时弹提示且不修改 `walker.position`。
- **专项校验与目检**：
  - 新增 [map_check.gd](../tools/lagoon/map_check.gd)（18 条断言，覆盖底图加载、10 地标边界、UV 往返误差 `< 2 cm`、`M` 打开与正方形视口、四向箭头朝向、开启时点图钉传送、模拟 Demo 关闭锁定时 `M` 可读而列表确认/图钉点击/`H/X/F3`/地标快捷键全部拦截、系统 `travel()` 与 OP 模式放行）并登记到 [verify.ps1](../tools/lagoon/verify.ps1)（23 → **24 项**）。
  - 排查并修复无头模式下 `Input.parse_input_event` 鼠标坐标受虚拟窗口拉伸偏移的问题：改用 `root.push_input(ev, true)` 后，`map_check.gd` 在 `--headless` 与 `--fullscreen` 双模式均 18/18 通过。
  - 离屏渲染目检 `.checks/lagoon/demo_map_open.jpg`、`demo_map_boat.jpg`、`demo_map_locked.jpg`：山巅平台、瀑布洞口、木舟栈桥、青色木舟、西岸潮池、沉船海岸与真实地形像素级重合，视野扇形与镜头一致，矢量图例与底部锁态提示条清晰无重叠。

**测试结果（全部本地实跑）**

- `map_check.gd` 双模式：**18 / 18 PASS**（`--headless` 与 `--fullscreen` 均 0 Error / 0 Warning）。
- 椰影湾全量回归 [verify.ps1](../tools/lagoon/verify.ps1)（24 项分两段无重叠全覆盖，本次 §05 未改动任何海岸共享脚本）：
  - 前 17 项（`normal`、`island` `195.85 FPS / 148.07 s`、`reuse`、`options`、`tide`、`canopy`、`forage`、`explore`、`voyage`、`reef`、`boat_op`、`boss_rework`、`boss_contact`、`rock_collision`、`roast`、`cooking`、`hut_landing`）：**17 / 17 PASS**（0 Error / 0 Warning）。
  - 后 7 项（`-Only map,save_system,pistol_upgrade,vitals,fauna_contact,shore,check`）：**7 / 7 PASS**（`PASS - 0 Error, 0 Warning`，`SELF-CHECK = 212.25 FPS / p95 6.985 ms`）。
- 海岸测试场回归（[LOG-053](#log-053--2026-12-19--通用进食动画咬食音效与工单-07-03-一级小屋重低音球状烟团) 刚跑过 **6 / 6 PASS**）：本轮未改动任何海岸共享脚本，无需重复跑。

**没测什么**

- 尚未经玩家在真实手柄 / `1280×720` 小窗下实机体验海图点击与缩放观感（仅自动化与 `1920×1080` 全屏截图确认）。
- 正式 Demo 发布前需手动将 `island_features.gd` 的 `MAP_TELEPORT` 设为 `false`（或接入导出构建开关）。

**下次接手**　工单 07 全部 10 项 + 附加项已 100% 落地并通过自动化回归。建议玩家用 `F5` 集中终验一遍（`M` 手绘海图、小键盘 `*` OP 切换、§03 落屋重低音球状烟团、§06 烤架订单与通用进食动作），确认满意后按批次提交 Git，再规划下一阶段（如第 2 岛、联机接入或 `island_run.gd` / `shore_prototype.gd` 巨型脚本拆分）。

## LOG-053 · 2026-12-19 · 通用进食动画、咬食音效与工单 07 §03 一级小屋重低音球状烟团

**开始时的基线**　在 `LOG-052`（运行期底层重构与无边框全屏）未提交工作区上继续开发。玩家反馈「吃熟肉的动画没做，做好后分析并推进下一批工作」。本轮完成全食材通用进食动画与咬食音效，并推进工单 07 **§03 一级小屋落地重低音与非粒子球状烟团**；未提交 Git。

**本轮做了什么**

- **通用进食动画与咬食音效（熟肉 / 生肉 / 虾蟹 / 鱼 / 便当 / 大餐，第一与第三人称同步）**：
  - [player.gd](../assets/角色/player.gd)：新增 `_eat_ratio`（默认 `-1.0`）与 `set_eat_progress(ratio)`，在 `_replace_held_item()` 时重置；`_pose_carried_item()` 在进食期间将第一人称 `_view_item` + `_view_arms.pose_carry(palm)` 与第三人称 `_world_arms.right_grip` 抬向嘴部（`eat_raise`），叠加两口咀嚼摆动（`eat_bob`）、内倾（`eat_rot`）与渐缩（`eat_scale`）。
  - [ecology.gd](../assets/岛屿/lagoon_island/ecology.gd)：新增 `_bite_sfx_played`、`_eat_cam_dip`、`_hand_base_scale` 与 `_clear_eat_cam_dip()`；`equip()` 重置状态与镜头俯仰偏移；`_feed()` 对非果实驱动 `player.set_eat_progress(ratio)`、对 `hand` 果实补咀嚼摆动与渐缩、叠加微幅 `cam.v_offset` 点头（最大 `-0.022`），并在 `eat_u >= 0.42` 播放 `"bite"` 音效，结束或切槽中断时完整复位。保留 `MOUTH := 0.48` 兼容既有 36 帧测试节奏。
  - [island_sound.gd](../assets/岛屿/lagoon_island/island_sound.gd)：新增 `"bite"` 咬食脆响样本（`0.16 s`、`210 Hz` 基底、`rms = 0.125`）。
- **工单 07 §03 一级小屋落地重低音与非粒子球状烟团（`HUT_LANDING_V2`）**：
  - [island_features.gd](../assets/岛屿/lagoon_island/island_features.gd)：新增 `const HUT_LANDING_V2 := true`。
  - [island_sound.gd](../assets/岛屿/lagoon_island/island_sound.gd)：新增独立样本键 `"hut_land"`（`1.65 s`、`46 → 32 Hz` 下滑低音 + 双级低通 `sub_low` 闷响，RMS 归一且去除清脆高频；预热入 `_ready()`），旧 `"land"` 原样保留不改既有调用者。
  - 新增 [rolling_dust.gdshader](../assets/岛屿/lagoon_island/rolling_dust.gdshader)：非粒子风格化球状尘团着色器（`diffuse_burley, specular_disabled`），采用基于 `normalize(VERTEX)` 的三维无接缝谐波扰动（修复球体 UV 接缝裂纹）。
  - [island_effects.gd](../assets/岛屿/lagoon_island/island_effects.gd)：保留 `dust()` 不动供 Boss/蜜獾复用；新增 `ground_burst(at, radius, count=22, duration=2.9, door_dir)`，生成 22 个相互叠合的低面数 `SphereMesh` 烟团（0 个 `CPUParticles3D` / `GPUParticles3D`），沿地基外缘（`start_r = 1.98..2.25 m`）出生，仅做水平 Y 轴翻卷（避免侧倾像枕头）、贴地外滚并渐薄消散；门廊前侧（`-Z`）烟团更靠外、更小、消散更早，确保门口与门廊不被长期遮挡。
  - [island_run.gd](../assets/岛屿/lagoon_island/island_run.gd)：接入 `Features.HUT_LANDING_V2`，在小屋接地时刻（`cut >= 5.0`）切换为 `effects.ground_burst(HUT, reach, 22, 2.9, -lodge.global_basis.z)` 与 `sound.play_at("hut_land", HUT, 0.0, 18.0)`（已核对 `respawn_cabin.tscn` 门廊朝向局部 `-Z`）。
- **专项检查与离屏视觉修正**：
  - 新增 [hut_landing_check.gd](../tools/lagoon/hut_landing_check.gd)（17 条断言，覆盖开关、新旧音色频谱对比、`"bite"` 合成、熟兔第一/第三人称抬手进食、大餐切槽取消不扣物、落地前无尘、22 球非粒子生成、门前提前消散、`3.5 s` 清空与旧 `dust()` 未变）并登记到 [verify.ps1](../tools/lagoon/verify.ps1)（22 → **23 项**）。
  - 离屏渲染目检 `.checks/lagoon/demo_eat_cooked_meat.jpg`（熟兔与衣袖臂明显抬向嘴部，中心进度环正常）及 `demo_hut_01/05/10/20.jpg`（首版发现球体 UV 接缝裂纹、侧倾枕头感和轻微叠门廊，修复为三维谐波 + 纯 Y 旋转 + `start_r` 外扩 22 球后复拍确认接缝消失、烟团贴地柔和、门口清晰）。

**测试与声学实测（全部本地实跑）**

- **新旧落地音频对比（`hut_landing_check.gd`）**：
  - 旧 `"land"`：`rms = 0.132`，`hf_ratio = 0.574`，`zcr = 4934.6 Hz`，`1.36 s`
  - 新 `"hut_land"`：`rms = 0.211`，`hf_ratio = 0.027`（`-95.3%`），`zcr = 135.2 Hz`（`-97.3%`），`1.65 s`
  - 新 `"bite"`：`rms = 0.125`，`hf_ratio = 1.179`，`zcr = 6362.5 Hz`，`0.16 s`
- 椰影湾全量回归 [verify.ps1](../tools/lagoon/verify.ps1)：**23 / 23 PASS（0 Error, 0 Warning）**（耗时 `10m42s`；1080p `--fullscreen` 下 `ISLAND = 194.52 FPS`，`SELF-CHECK = 209.18 FPS / p95 7.005 ms`）。
- 海岸测试场全量回归 [run_checks.ps1](../tools/run_checks.ps1)（因改动共享 `player.gd` 必跑）：**6 / 6 PASS**（耗时 `2m23s`，含双进程 LAN 与资产审计）。

**没测什么**

- 尚未经玩家实机佩戴耳机试听 `"hut_land"` 与 `"bite"` 响度/低频体感及键鼠下进食/落屋观感（当前为自动化频谱与离屏截图验收）。
- `demo_hut_35.jpg` 通过了 `3.5 s` 节点清空断言，修复后未二次人工打开复看。

**下次接手**　玩家可按小键盘 `*` 选「起点 5 · 烤架有食材」左键吃熟兔/大餐验收进食动作与咬食声，选「起点 4 · 小屋吊装前」在地基木牌按 `E` 听重低音并从低机位看 22 团无接缝球状烟团；工单 07 仅剩最后一项 **§05 俯视手绘地图与传送总开关**。

## LOG-052 · 2026-12-19 · 运行期底层重构（缓存复用 / 远距休眠 / 零分配热路径）与无边框全屏

**开始时的基线**　在 `LOG-051`（§06 完整单烤 + 烤架订单）未提交工作区上继续重构。玩家反馈「改成无边框全屏」并要求「重构一下底层架构，减少用量，增加效率」；经对齐，本轮聚焦**零玩法与零协议变更的运行期底层性能重构**，保留前后基准实测与双端全量门禁对比。本轮未提交 Git。

**本轮做了什么**

- **无边框全屏与门禁分辨率自适应**：
  - [project.godot](../project.godot)：`[display]` 增加 `window/size/mode=3`（`WINDOW_MODE_FULLSCREEN`，非独占无边框全屏）。
  - [verify.ps1](../tools/lagoon/verify.ps1)：为 `island` / `check` 增加主屏分辨率探测（`≤ 1920×1080` 自动传 `--fullscreen`，更高分辨率传 `--windowed --resolution 1920x1080`），单条命令可在不同显示器上直接跑绿。
- **共享特效与粒子资源缓存（消除每枪 / 每次碎屑的网格与材质抖动）**：
  - [shore_shot_fx.gd](../scripts/prototype/shore_shot_fx.gd)：惰性构建并缓存共享 `Mesh`（10 个基础几何体）与共享 `StandardMaterial3D`（按配色/材质复用），改用每实例独立的 `GeometryInstance3D.transparency` 做淡出动画（重叠射击互不干扰），并将 `spark`/`crit`/`foliage` 多粒子合并到单个 `Tween`。保持 4/5 参签名与全部时长/配色不变。
  - [island_effects.gd](../assets/岛屿/lagoon_island/island_effects.gd)：缓存昼/夜两份 `dust_mat` 替代每次 `.duplicate()`，为 `clouds` 增加最多 64 个节点的复用池 `_puff_pool`；缓存 `chunks()` 的 `Curve`、程序化碎块网格模板（按细长/边数）与 `tint` 材质。
  - [island_art.gd](../assets/岛屿/lagoon_island/island_art.gd)：`splash()` 缓存共享 `Curve` 与按颜色索引的 `SphereMesh`。
- **局部水场 `Image` 复用与远距休眠**：
  - [island_flow.gd](../assets/岛屿/lagoon_island/island_flow.gd)：每个 `Field` 复用单个持久 `Image`（`set_data` 替代 30 Hz `Image.create_from_data`）；提取 `step()` 内邻居 `bed`/`base` 局部引用；仅在 `night` 变化时更新三份材质的 `darkness` uniform；限制单帧 `bank` 最大补算步数为 2；增加独立远距休眠（同时检查玩家与相机距 `BROOK_CENTER` `< 42 m`、`POOL` `< 48 m`），远距时停止 `step()` 与 GPU `RGBAF` 纹理上传（保留已有场数据供 `surface()` / `current()` 读取）。
- **每帧热点零堆分配与缓存**：
  - [island_focus.gd](../assets/岛屿/lagoon_island/island_focus.gd)：缓存各候选节点 `MeshInstance3D` 列表（`_mesh_cache`，带有效性校验与定期清理，并暴露 `invalidate()` 供烤架重建后刷新），消除每物理帧重复递归 `find_children()`；`sites` 与 `finds` 分开遍历消除每帧数组拼接；提前 `distance_squared_to` / `dot` / `offset` 剪枝。
  - [island_camp.gd](../assets/岛屿/lagoon_island/island_camp.gd)：`refresh_cooking_visuals()` 重建后调用 `run.focus.invalidate(grill_node)`；玩家距烤架 `> 32 m` 时跳过夹单绳纸牌摆动三角函数更新。
  - [island_run.gd](../assets/岛屿/lagoon_island/island_run.gd)：`ray()` 复用单个 `_ray_query` 与 `_ray_exclude`；`in_sight()` 改用 `distance_squared_to`。
  - [shore_pack.gd](../assets/岛屿/lagoon_island/shore_pack.gd)：`tick()` 用 `_last_slots` 定长 `PackedInt32Array` 逐元素比对替代每帧 `str(slots)` 字符串分配。
  - [ecology.gd](../assets/岛屿/lagoon_island/ecology.gd) 与 [island_hud.gd](../assets/岛屿/lagoon_island/island_hud.gd)：`_panel()` 改为整数键嵌套字典缓存 `StyleBoxFlat`（消除每物理帧 6 次 `StyleBoxFlat.new()`）；`_box()` 去除每次调用新建 `[color, radius, border]` 临时数组键。

**前后实测对比（全部本地实跑）**

| 基准项 | 重构前 | 重构后 | 变化 |
|---|---|---|---|
| `check`（209 s 1080p 全屏真渲染巡游） | `187.28 FPS` / `p95 8.721 ms`（`39,142` 帧） | **`211.69 FPS` / `p95 6.932 ms`（`44,244` 帧）** | **帧率 `+13.0%`、`p95 -20.5%`** |
| `island`（1080p 全屏全流程主线） | `170.35 FPS`（`7127cf0`）/ `176.32 FPS`（§06） | **`179.06 FPS`** | **`+5.1%`（vs 基线）** |
| `shot_fx_20`（20 枪含多材质命中） | `7,017 µs` / `1,356` 对象 | **`2,860 µs` / `928` 对象**（稳态，每枪 0 网格/材质新建） | **`-59.2%` CPU、`-31.6%` 对象** |
| `flow_sea_120`（出海/栈桥/山顶 120 步） | `176,026 µs`（满载模拟 + 传 GPU） | **`158 µs`**（双场休眠，0 上传） | **`-99.91%` CPU** |
| `flow_far_120`（营地篝火 120 步） | `176,026 µs` | **`106,497 µs`**（瀑潭休眠，上传减半） | **`-39.5%` CPU** |
| `effects_10`（10 组尘雾+碎屑） | `1,858 µs` / `180` 对象 | **`1,252 µs` / `142` 对象** | **`-32.6%` CPU、`-21.1%` 对象** |
| `splash_20`（20 次水花粒子） | `719 µs` / `100` 对象 | **`529 µs` / `43` 对象**（稳态 20 对象） | **`-26.4%` CPU、`-57.0%` 对象** |
| `ray_500`（500 次射线查询） | `1,236 µs` | **`927 µs`** | **`-25.0%` CPU** |
| `focus_scan_300`（300 帧焦点扫描） | `58,037 µs` | **`56,733 µs`** | **`-2.2%` CPU（消除递归树遍历与数组拼接）** |

**验证结果（零误差 / 零警告）**

- 椰影湾全量回归 [verify.ps1](../tools/lagoon/verify.ps1)：**22 / 22 PASS**（0 Error / 0 Warning，耗时 10 分 46 秒），首次单条命令全绿。
- 海岸测试场全量回归 [run_checks.ps1](../tools/run_checks.ps1)：**6 / 6 PASS**（2 分 22 秒，含双进程 LAN 与资产审计）。
- 离屏渲染检查 `ShotFX`：烟团、黄铜抛壳、弱点青色火花与水花柱/涟漪渲染正常，动画结束后 `remaining_children = 0`。

**没测什么 / 后续可选**

- 本轮仅重构运行期底层热路径，未拆解巨型脚本（`shore_prototype.gd` 2,444 行、`shore_wildlife.gd` 1,721 行、`island_run.gd` 1,675 行）；后续如需降低维护成本与 AI 上下文消耗，可单独排期拆分。
- `ecology.gd` 的 `_paint()` 与 `island_hud.gd` 的 `StyleBoxFlat` 缓存未在无头脚本里直接触发 `_draw()` 计时，但已随全量渲染 `island` / `check` 验证无视觉异常。
- 未进行电池模式实机帧率复测。

**下次接手**　玩家实机终验无边框全屏、§06 烤架订单与重构后流畅度；满意后提交 Git 或继续推进工单 07 剩余项（§03 一级小屋重低音球状烟团、§05 俯视手绘地图与传送总开关）。

## LOG-051 · 2026-12-18 · 工单 07 §06 完整单烤与烤架订单全流程落地 + 7127cf0 全量复验

**开始时的基线**　从远端 `origin/main` 拉取 `7127cf0`（`LOG-044`～`LOG-050`），先修好 `tools/run_checks.ps1` 的 `-Godot` 覆盖 bug 并对 `7127cf0` 补跑双端全量门禁（海岸 6/6、首岛 21/21 全绿；在 1080p 屏幕下验证了 `island`/`check` 需 `--fullscreen` 避免 Windows 窗口标题栏裁切到 `1920×1061`）。随后按用户确认推进工单 07 §06 全流程，本轮未提交 Git。

**用户确认的三条定案**

1. 本轮先专注做完 **§06（完整单烤 + 烤架订单全流程）**，待实机验收后再推进 §03 与 §05。
2. **零级篝火统一改为长按单烤**：果实/生肉/兔子/虾蟹/鱼均长按烤出各自对应熟食；旧便当（`SEA_BOX / LAND_BOX / MIX_BOX`）仅保留旧编号存档兼容，可读、可吃、可卖，不再从篝火短按生成。
3. **白耳朵（兔子向导）收购烤架大餐**：按基础价收购**任意**烤架大餐，随机说出三句气泡之一（「哇，真是太美味了！」「谢谢，我最喜欢吃这个了」「要是有瓶啤酒就更好了」），且**不影响夹单绳上的现有订单**。

**本轮做了什么**

- **门禁脚本修复**：[run_checks.ps1](../tools/run_checks.ps1) 将 `$script:godot` 改名为 `$script:godotBin`，修复 PowerShell 大小写不敏感清空 `-Godot` 参数的问题。
- **低多边形大餐模型与正交透明图标**：新增 [render_cooking_assets.gd](../tools/lagoon/render_cooking_assets.gd)，生成 4 道烤架大餐实体模型（`assets/岛屿/lagoon_island/meal_fruit_bbq.scn`、`meal_fruit_seafood.scn`、`meal_fruit_feast.scn`、`meal_meat_bbq.scn`）与 13 张 256×256 透明正交图标（4 道大餐 + 9 种单件熟食 `roast_*.png`，替换此前烤浆果借用原料图标的占位），经 Godot `--import` 导入并逐张目检确认居中无裁边。
- **统一食材/食谱表与全食谱进食**：
  - [shore_items.gd](../scripts/prototype/shore_items.gd)：在 `enum Id` 末尾追加 `46..57`（8 种单件熟食 + 4 道大餐；生蟹单烤复用已有 `GOOD_CRAB` 编号 `3`），统一 `FOOD`（生肉/虾蟹 `health = 0`、水果少量、单件熟食中等、大餐大量、旧便当可读可食）、补齐完整 `ROAST` 映射与 `ingredient_category()` / `is_edible()` / `is_feast()` / `tint_cooked()`（使用 `material_override` + 源材质缓存，规避 Godot 4.7 无头 dummy 渲染器 `set_surface_override_material` 空材质报错）。
  - [shore_hotbar.gd](../scripts/prototype/shore_hotbar.gd) 注册 13 张新图标；[player.gd](../assets/角色/player.gd) 对手持熟食施加烤色；[ecology.gd](../assets/岛屿/lagoon_island/ecology.gd) 放开全部 `Items.is_edible()` 进食（6 种生/熟果沿用 `cam` 手模，其余食物复用 `player.gd` 托举模型）。
- **一级烤架与夹单绳订单系统**：
  - 新增 [island_cooking.gd](../assets/岛屿/lagoon_island/island_cooking.gd)：4 道固定餐名 + 多套可变类别配比（同名异配）、最多 2 张活动订单、20 秒补单倒计时、投料即扣与开烤前原样退料、10 秒可离开且不可退料烤制、满栏成品暂留烤架保护、夹单绳 `1.5×` 直接交付、白耳朵三句随机台词与完整 `serialize()` / `deserialize()`。
  - [island_camp.gd](../assets/岛屿/lagoon_island/island_camp.gd)、[island_focus.gd](../assets/岛屿/lagoon_island/island_focus.gd)、[island_hud.gd](../assets/岛屿/lagoon_island/island_hud.gd)、[island_run.gd](../assets/岛屿/lagoon_island/island_run.gd)、[shore_pack.gd](../assets/岛屿/lagoon_island/shore_pack.gd)：篝火统一长按单烤、制饵小锅限定生果实、夹单绳升级为 2 个带 `Label3D` 的可交互订单牌（`order0 / order1`）、铁网实时摆出已投食材与烤好成品、HUD 新增烤架 10 秒倒计时条与动态宽度提示框、新增 `"grill"` 订单板菜单、白耳朵按基础价收任意大餐并随机播三句气泡。
  - [island_state.gd](../assets/岛屿/lagoon_island/island_state.gd)：`SCHEMA_VERSION` 5 → 6，持久化 `cooking` 字段（v1..v5 旧档无损读取）。
  - [island_op.gd](../assets/岛屿/lagoon_island/island_op.gd)：OP 起点 5（`op_grill`）预置同名异配双单（水果海鲜大餐 `果1 鲜2` + `果2 鲜1`）与全套水果/海鲜/肉类原料。
- **自动化测试与视觉实检**：
  - 新增 [cooking_check.gd](../tools/lagoon/cooking_check.gd)（29 条断言）并登记到 [verify.ps1](../tools/lagoon/verify.ps1)（21 → 22 项）；更新 [roast_check.gd](../tools/lagoon/roast_check.gd)（27 条，覆盖统一单烤与生肉 0 回血）、[island_check.gd](../tools/lagoon/island_check.gd)（主线 5 次售卖改为长按单烤）与 [tide_check.gd](../tools/lagoon/tide_check.gd)（适配 `Node3D` 根的熟蟹/熟虾阴影检查）。
  - 离屏真渲染查看 `demo_grill_orders.jpg` / `demo_grill_ready.jpg`，发现夹单绳订单牌初版偏高后微调了挂高与 `Label3D` 字号并二次截图确认 3 行文字全部清晰落框。

**测了什么（全部本地实跑）**

- **改前 `7127cf0` 基线全量复验**：海岸 6/6 PASS（`-Godot` 传参，2 分 25 秒）；首岛 21/21 PASS（0 Error / 0 Warning，含 1080p `--fullscreen` 下 `island` `170.35 FPS` 与 `check` `187.28 FPS / p95 8.721 ms`）。
- **改后 §06 全量验证**：
  - 首岛核心/受影响专项全部通过（0 Error / 0 Warning）：`roast`（27 条）、`cooking`（29 条，无头 + 离屏真渲染双通）、`save_system`（45 条）、`vitals`（23 条）、`reuse`、`options`、`tide`、`boat_op`、`boss_rework`、`boss_contact`、`pistol_upgrade`、`fauna_contact`。
  - 首岛全流程主线 `island`（1080p `--fullscreen`）：**ISLAND-CHECK PASS**，67 条全过（含全部 5 次统一长按单烤售卖），`elapsed=148.74 s`，`rendered=176.32 FPS`，0 Error / 0 Warning。
  - 海岸测试场全量回归 [run_checks.ps1](../tools/run_checks.ps1)（6 项，含双进程 LAN 与资产审计）：**6 / 6 PASS**（2 分 24 秒），`git diff docs/asset_quality_audit.md` 为空。
  - 全库文档链接检查：`python tools/check_doc_links.py` 通过（0 缺失、0 歧义）。

**没测什么**

- 改后未重复跑与烹饪无关的 `canopy`、`forage`、`explore`、`voyage`、`reef`、`rock_collision`、`shore` 与 209 秒 `check` 巡游（这 8 项已在同日改前基线实跑全绿）。
- 尚未经玩家实机键鼠/手柄试玩验收长按单烤手感、夹单绳交互距离与 4 道大餐定价/饱食度数值（均为测试初值）。

**下次接手**　玩家可按小键盘 `*` 选「起点 5 · 烤架有食材」直接验收 §06 同名异配双单、10 秒烤制、夹单绳 `1.5×` 交付与白耳朵三句气泡，并在篝火前验收统一长按单烤；确认满意后继续按工单推进 **§03 一级小屋重低音与球状烟团** 与 **§05 俯视手绘地图**。

## LOG-050 · 2026-12-18 · 工单 07 §06 篝火单烤第一步落地

**开始时的基线**　`main` 的 HEAD 仍为 `402e994`，工作区有 LOG-047/048/049 未提交的改动。LOG-049 那一轮末尾已写好 §06 第一步的 18 处代码，但没有运行过任何测试。本轮没有提交 Git。

**用户要求**　（承接上一条）把两条问题填进工单末尾后继续按工单做。工单 07「建议实施顺序」第 3 条的前半是：先让一种食材完成「拿起 → 长按烤熟 → 吃下 → 观察两条数值」。测试只跑修改部分。

**核对**

- 上一轮写入的代码逐个读过。发现两处要改：[shore_pack.gd](../assets/岛屿/lagoon_island/shore_pack.gd) 的 `swap_held()` 没有和 `held()` 用同一条「手持额外物」判断；[island_focus.gd](../assets/岛屿/lagoon_island/island_focus.gd) 的营地焦点只在营地道具胜出时更新，长按时转开镜头不会中断。
- [Design](../design.md) 的存档兼容行写明 §06 引入新物品时 `SCHEMA_VERSION` 4 → 5，特性开关行写明 `COOKING_V2` 随批次加入。两项都按计划做了。
- 测试输入：注入的按键事件要到帧末才进入输入状态，脚本里等两个物理帧再读 `Input.is_physical_key_pressed`（临时探测脚本已移入回收站）。

**本轮做了什么**

- [shore_items.gd](../scripts/prototype/shore_items.gd)：新增物品编号 `45`「烤浆果」、`ROAST` 对应表、`is_roastable()` / `is_cooked()`；烤浆果饱食度 `18`、生命 `6`（生浆果 `12` / `2`）。
- [ecology.gd](../assets/岛屿/lagoon_island/ecology.gd)：可食列表加烤浆果；掉落高度按列表位置取，越界回落到默认高度。
- [shore_pack.gd](../assets/岛屿/lagoon_island/shore_pack.gd)：`swap_held()` 原位替换手持物，规则与 `held()` 一致。
- [island_camp.gd](../assets/岛屿/lagoon_island/island_camp.gd)：`HOLD_SECONDS = 1.2`；`scan(dt)` 处理长按，松开、焦点离开、持有物变化、忙碌、持有钥匙都中断且不扣物；`use()` 对可烤食材只起手不结算；制饵不收熟食；受 `COOKING_V2` 控制。
- [island_focus.gd](../assets/岛屿/lagoon_island/island_focus.gd)：营地焦点每帧跟随当前胜出者；手持可烤食材时篝火提示改为「按住烤熟」。
- [island_hud.gd](../assets/岛屿/lagoon_island/island_hud.gd)：提示框下画长按进度条。
- [island_run.gd](../assets/岛屿/lagoon_island/island_run.gd)：`camp.scan(dt)`。
- [island_features.gd](../assets/岛屿/lagoon_island/island_features.gd)：`COOKING_V2 := true`。
- [island_state.gd](../assets/岛屿/lagoon_island/island_state.gd)：`SCHEMA_VERSION` 4 → 5。
- [shore_hotbar.gd](../scripts/prototype/shore_hotbar.gd)：烤浆果暂借原料图标。
- 新增 [roast_check.gd](../tools/lagoon/roast_check.gd)（23 条断言），登记到 [verify.ps1](../tools/lagoon/verify.ps1)（20 → 21 项）。
- 文档同步：[工单 07](工单_07_椰影湾试玩反馈与下一轮调整.md)、[Design](../design.md)、[开发索引](dev.md)、[交付说明](../art_source/岛屿/交付说明.md)。PRD 未改。

**测了什么**（只跑修改部分）

- `roast`：无头 23 条全部通过，输出 `ROAST-CHECK PASS`。另在离屏真实渲染窗口跑一遍通过；截图 `.checks/lagoon/demo_roast_hold.jpg` 里提示「按住烤熟」和进度条都在。
- `save_system`：45 条通过（存档版本 4 → 5）。
- 海岸回归：只跑四个单进程检查（水域、生态、枪械、营地），4 项全部通过。`run_checks.ps1` 的 `-Godot` 参数无效（开发索引已有记录），本轮用 `GODOT_BIN` 环境变量运行。

**没测什么**

- 首岛全量 `verify.ps1`、主线 `island`、联机双进程检查和资产审计没有重跑。
- 没有实机试玩：长按手感、吃下后两条数值的观感都没验证。
- 走远中断和手柄长按没有单独测（与转开镜头同一条判断、同一条轮询）。
- `COOKING_V2` 关掉后的旧行为没有单独测。

**已知边界**

- 烤浆果沿用原料模型和原料图标，没有烤色，只靠名字区分。
- 存档升到 `5` 后，旧版本（`4`）的构建再读这些存档会进入只读保护。
- 旧的「手持生鲜短按 `E` 做便当」保留；手持熟食在篝火按 `E` 仍会走旧的库存加工。

**下次接手**　用户实机验收 §06 第一步（长按手感、两条数值），并决定旧的短按便当路径保留还是换成只做单烤。之后按工单顺序做 §06 烤架订单，先验证同名异配的两张订单。

## LOG-049 · 2026-12-18 · 工单 07 §09 Boss 碰撞统一与 §10 石块碰撞落地

**开始时的基线**　`main` 的 HEAD 仍为 `402e994`，工作区有 LOG-047/048 未提交的 §07、§08 改动。本轮没有提交 Git。

**用户反馈**　① 实机测蜜獾和钳将军，只有 Boss 脚底有圈时才有碰撞伤害，要求把所有碰撞伤害统一成和狐狸一致；② 瀑布周边和洞窟里的石块没有碰撞体积，要加上；③ 把两条填进工单末尾，再继续按工单做。测试只跑修改部分。

**核对**

- Boss：改前逐阶段实测（临时探针，贴身时记录生命值和两种圈）。蜜獾入场不扣、逼近扣 `10`（无圈）、蓄力扣 `10`（橙圈）；钳将军入场不扣、逼近扣 `12`（无圈）、蓄力扣 `12`（橙圈）、出招只扣出招的 `28`、破绽不扣（青圈）、回撤不扣（无圈）。漏的是「回撤」阶段。
- 石块：无头模式读不到散布实例的变换，改用真实渲染窗口导出。页岩 `SpringShale_*` `152` 个、钟乳 `Calcite_*` `88` 个都没有碰撞；`P_Rock2/3/4` 已有；`PoolSlab_*`（西岸潮池）不在范围。

**用户定案**　Boss 露出破绽（青圈）时贴身不扣血，只在逼近、蓄力、回撤时扣。

**本轮做了什么**

- [island_encounter.gd](../assets/岛屿/lagoon_island/island_encounter.gd)：`_check_land_body_contact()` 的阶段从「逼近、蓄力」改为「逼近、蓄力、回撤」，并加上与狐狸一致的豁免（复活中、冲刺中、在船上、骑乘、枕木休息）。入场、破绽、击败后不结算，出招不叠加，三头鲨不加。
- 新增 [island_rocks.gd](../assets/岛屿/lagoon_island/island_rocks.gd)，由 [lagoon.gd](../assets/岛屿/lagoon_island/lagoon.gd) 挂到 `Island/Rocks`：启动时给 `SpringShale_*` 和 `Calcite_*` 的每个实例生成凸包（共 `240` 个，实测 `43 ms`）。凸包点烘入实例拉伸，碰撞体不带缩放；无头模式跳过。`_check_spring()` 改为返回结论。
- 新增 [boss_contact_check.gd](../tools/lagoon/boss_contact_check.gd)（18 条断言）和 [rock_collision_check.gd](../tools/lagoon/rock_collision_check.gd)（真实渲染），登记到 [verify.ps1](../tools/lagoon/verify.ps1)（18 → 20 项）。`verify.ps1` 新增 `-Only 名称,名称` 只跑指定项，并核对实际运行数量。
- 文档同步：[工单 07](工单_07_椰影湾试玩反馈与下一轮调整.md) §09/§10、[Design](../design.md)、[开发索引](dev.md)。PRD 未改。
- 本轮的临时勘察脚本（`rock_dump.gd`、`rock_probe.gd`、`boss_phase_probe.gd`）已移入回收站。

**测了什么**（只跑修改部分）

- `boss_contact`：`BOSS-CONTACT-CHECK PASS`（18 条）。
- `boss_rework`：回归通过（本轮改了它覆盖的函数）。
- `rock_collision`：`ROCK-COLLISION-CHECK PASS`。`240/240` 生成且实体、表皮与凸包吻合；瀑布净空 `flow_clear=true`；`ROUTE` 两段试走走通；蜜獾场地 `blocked=0`。
- `boat_op`：无头回归通过，确认无头模式下岛心没有多出碰撞体。
- 过程中两次修正：第一次直接给碰撞体带实例缩放，物理引擎不接受非均匀缩放，改为烘入凸包点；第一次的表皮检测打在凸包顶点上，被 `5 cm` 倒圆误判，改为打在最大的面上。

**没测什么**

- 首岛全量 `verify.ps1` 与海岸回归没有重跑。
- 没有实机试玩：§09 改后的手感、§10 站上石块的手感都没验证。
- 已知边界：很尖的钟乳尖端因倒圆会比看到的短几厘米到几十厘米；`PoolSlab_*` 仍无碰撞。

**下次接手**　用户实机验收 §09（无圈/橙圈扣、青圈不扣）和 §10（挡得住、站得上、路通）。之后按工单顺序做 §06 篝火单烤：先让一种食材完成「拿起 → 长按烤熟 → 吃下 → 观察两条数值」。

## LOG-048 · 2026-12-18 · 工单 07 §08 攻击性生物碰撞伤害落地

**开始时的基线**　`main` 的 HEAD 仍为 `402e994`，工作区有 LOG-047 未提交的 §07 改动。本轮只加 §08，没有提交 Git。

**用户反馈**　试玩 §07 第 6 步「受伤延迟」没法测：带攻击性的生物出手延迟很高。要求检查工单 07 有没有「增加带攻击性生物的碰撞伤害」这一栏，没有就加进工单并同步 Design，PRD 不写；测试只跑修改部分。随后用户定案：接触伤害只在动物想攻击玩家时生效。

**核对**　工单 07 没有这一栏（§02 的「增加碰撞伤害」只针对 Boss，且已实现）。首岛会攻击玩家的非 Boss 生物只有狐狸：先被玩家打过才还手，咬一口要贴身约 `0.96 m`、间隔 `1.3 s`。原型里的敌对渔获没有接进首岛（`spawn_catch` / `hostile` 在首岛目录没有引用）；普通蜜獾不攻击；水母是接触眩晕加中毒。

**本轮做了什么**

- [island_fauna.gd](../assets/岛屿/lagoon_island/island_fauna.gd)：新增 `AGGRESSIVE / CONTACT_RADIUS / CONTACT_HEIGHT / CONTACT_DAMAGE / CONTACT_COOLDOWN_MS` 与 `_contact()`，在 `advance()` 的 `_tick_animal()` 之前结算，只在 `site.aggressor != 0`（正在追击玩家）时生效。接触伤害与狐狸咬击共用 `site.attack_ready_at`，不叠加。走 `host.damage()`，因此会重计 §07 的受伤延迟。
- [island_features.gd](../assets/岛屿/lagoon_island/island_features.gd)：新增 `FAUNA_CONTACT := true`。
- 新增 [fauna_contact_check.gd](../tools/lagoon/fauna_contact_check.gd)（12 条断言）并登记到 [verify.ps1](../tools/lagoon/verify.ps1)（17 → 18 项）。
- 文档同步：[工单 07](工单_07_椰影湾试玩反馈与下一轮调整.md)（新增 §08）、[Design §4.20](../design.md#420-工单-07-第三四批实现方案计划稿未实施)、[开发索引](dev.md)。PRD 按用户要求未改。

**用户定案**　接触伤害只在动物想攻击玩家时生效：狐狸被打过、正在追击玩家时贴身才扣血；没惹过的狐狸碰到不掉血。普通蜜獾未纳入。

**测了什么**　只跑了新增专项（按用户要求不跑全量）：`fauna_contact_check.gd` 无头运行 13 条断言全部通过，输出 `FAUNA-CONTACT-CHECK PASS`。过程中两次因测试前置条件失败后修正：第一次是贴上去时狐狸刚出生的 `0.8 s` 出手保护还没过；第二次是按用户定案把规则改成「只在追击玩家时扣血」后，测试要先把狐狸放回自己的领地再激怒。第一版（任何活狐狸碰到都扣血）已废弃。

**没测什么**

- 首岛全量 `verify.ps1` 与海岸回归都没有重跑。静态核对 `reuse_check`、`staging_check`、`staging_edges_check`、`tide_check` 四份涉及狐狸的既有测试：玩家与活狐狸的距离都在 `2 m` 以上，预期不受影响，但未实跑。
- 没有实机试玩；数值 `5 / 0.85 m / 1 s` 是测试初值。

**下次接手**　用户实机确认狐狸追击时碰到即扣血、没惹过不掉血；确认普通蜜獾是否纳入。之后回到 §06 篝火单烤与烤架订单。

## LOG-047 · 2026-12-18 · 工单 07 饱食度回血落地与 blender-mcp 注册

**开始时的基线**　`main` 的 HEAD 仍为 `402e994`，工作区有上一轮未提交的 4 份文档改动（`PRD.md`、`design.md`、`docs/dev.md`、`docs/ai-log.md`）。本轮新增代码、专项测试与文档改动，没有提交 Git。

**用户本轮确认的三条取舍**

1. 枕木休息期间饱食度完全不掉（连步行每秒 `0.2` 的基础衰减也暂停），也不叠加自动回血。
2. 饱食度恰好 `50` 不回血：`50` 是地板，只有高出 `50` 的部分能换血，回血不会把饱食度扣到 `50` 以下。
3. 把 blender-mcp 注册到 MCode。

**本轮做了什么**

- 新增 [island_features.gd](../assets/岛屿/lagoon_island/island_features.gd)，目前只有 `VITALS_REGEN := true`。
- [ecology.gd](../assets/岛屿/lagoon_island/ecology.gd)：新增常量 `HP_MAX / SATIETY_FLOOR / HUNGER_PER_SEC / REGEN_HP_PER_SEC / SATIETY_PER_HP / REGEN_DELAY`、状态 `hurt_clock` 与 `regen_active`，以及 `hurt()`、`restart_regen()`、`_resting()`、`_vitals(delta)`。`hurt_clock` 在 `not walking` 提前返回之前累加；枕木休息时不再扣饱食度；`_vitals()` 排在 `_feed()` 之后。
- [island_run.gd](../assets/岛屿/lagoon_island/island_run.gd)：`damage()` 与溺水扣血调用 `life.hurt()`；`_apply_loaded_state()` 调用 `life.restart_regen()`。
- [island_encounter.gd](../assets/岛屿/lagoon_island/island_encounter.gd)：Boss `_hurt_player()` 调用 `run.life.hurt()`。
- 新增 [vitals_check.gd](../tools/lagoon/vitals_check.gd)（23 条断言）并登记到 [verify.ps1](../tools/lagoon/verify.ps1)（16 → 17 项）。
- 调整两处既有测试的前置条件，不改断言：[island_options_check.gd](../tools/lagoon/island_options_check.gd) 在精确生命窗口前把饱食度压到 `40`；[save_system_check.gd](../tools/lagoon/save_system_check.gd) 在快照前用 `hurt_clock = 0` 压住回血。两处都是因为 §07 的回血会改动它们要测的精确数值。
- 文档同步：[PRD](../PRD.md)（v0.2.35）、[Design §4.20](../design.md#420-工单-07-第三四批实现方案计划稿未实施)、[开发索引](dev.md)、[工单 07](工单_07_椰影湾试玩反馈与下一轮调整.md) 和 [交付说明](../art_source/岛屿/交付说明.md)。

**MCP 现状**

- godot-mcp：配置仍在（`godot`），`tool_search("mcp__godot")` 仍返回 0 个工具，当前会话没有确认可用。
- blender-mcp：已注册 `blender`（stdio，命令 `C:\Users\张人仁\.local\bin\mcp-for-blender.exe`，无参数，不写凭据），读回成功。冒烟测试里服务器连上 `localhost:9876` 并读回 `Blender 5.3.1`、插件协议 18，说明 Blender 已在运行且插件服务已启动。`tool_search("mcp__blender")` 同样返回 0 个工具，当前会话没有确认可用。
- 本机 Blender 5.3 的 `scripts\addons\blender_mcp.py` 与用户提供的 `addon.py` SHA-256 完全一致；4.5 没有安装该插件。

**测了什么**

- `vitals_check.gd` 单独运行：23 条断言全部通过。
- `island_options_check.gd` 与 `save_system_check.gd` 调整后单独重跑：全部通过。
- 首岛全量门禁 `verify.ps1`（17 项）改后重跑：全部通过，脚本末尾输出 `PASS - 0 Error, 0 Warning`；其中 `check` 自检为 1920×1080、VSync 关闭、35090 帧 / 209.007 秒、平均 167.89 FPS、p95 9.141 ms。日志在 `.checks/lagoon/`。
- 文档链接检查：`52 markdown files | 0 fixable | 0 missing | 0 ambiguous`。

**没测什么**

- 没有实机试玩。`1.5 HP/s`、`0.15 饱食度/HP`、`3 s` 延迟都是测试初值。
- 海岸测试场本轮不受影响（只改了首岛脚本，没有动共享脚本），未重跑 `tools/run_checks.ps1`。
- 没有提交 Git。

**下次接手**　§06 篝火单烤与烤架订单；§03、§05 仍待开工。

## LOG-046 · 2026-12-18 · 第二轮取舍确认与 godot-mcp 构建

**开始时的基线**　`main` 的 HEAD 仍为 `402e994`，工作区有本轮未提交的 4 份文档改动（`PRD.md`、`design.md`、`docs/dev.md`、`docs/ai-log.md`）。不改代码与资源。

**用户确认的取舍（第二轮）**

1. §07：休息期间不叠加自动回血，休息期间也不消耗饱食度。
2. §06：大餐直接与烤架上方夹单绳上的订单交互交付，按基础价的 `1.5` 倍结款；也可以按基础价卖给兔子向导，没有加价，但随机播出三句气泡之一：「哇，真是太美味了！」「谢谢，我最喜欢吃这个了」「要是有瓶啤酒就更好了」。
3. §05：确认按真实地形重画手绘风底图，并叠加玩家朝向箭头与视野扇形（按「确认」两字理解为确认整条方案）。

**本轮做了什么**

- 三条取舍写进 [Design §4.20](../design.md#420-工单-07-第三四批实现方案计划稿未实施)、[PRD](../PRD.md)（第十版阶段进展表、§2 制作与去向、§7.4）和[开发索引](dev.md)。§06 原来的提案 ①（在订单板交单、不再绕白耳朵）被用户决定替换；基础价价目表、兔子向导收货范围、卖给兔子向导后订单是否关闭列为待确认。
- 用 `npm.cmd install` 构建了 `Godot_v4.7.2-stable_win64\godot-mcp-main`（Coding-Solo godot-mcp v0.1.1）：44 个依赖，退出码 0，`build/index.js` 与 `build/scripts/godot_operations.gd` 已生成。
- 冒烟测试：`GODOT_PATH` 指向 Godot 控制台版，向 `node build/index.js` 发送 MCP `initialize`、`tools/list`、`get_godot_version`。握手成功（`godot-mcp 0.1.0`），列出 14 个工具，版本查询返回 `4.7.2.stable.official.ed1daf0bf`。

**MCP 现状**

- godot-mcp：已构建、已实测，**未注册**到 MCode（`mcp_server_list` 为空）。注册需要用户明确同意；拟用名称 `godot`、命令 `C:\Program Files\nodejs\node.exe`、参数 `…\godot-mcp-main\build\index.js`、环境变量 `GODOT_PATH` 指向 Godot 控制台版。
- blender-mcp（ahujasid `mcp-for-blender` v2.5.0）：已作为 uv 工具安装，不需要构建；本机仍没有 Blender，也没有启用 `addon.py`，暂时不能用。安装 Blender 需要用户批准。
- 用户报告的 MCP 报错查不到记录：没有 2026-11-26 之后的 npm 日志，PowerShell 历史里没有 npm / mcp / blender 命令，MCode 里没有注册过 MCP。最可能的原因是在 PowerShell 里敲 `npm` 时运行 `npm.ps1` 被执行策略拦截（本机已复现），改用 `npm.cmd` 即可。

**没有做的**

- 没有开工实现 §07、§06、§03、§05，没有改代码或资源，没有提交 Git。
- 没有注册任何 MCP 服务器，没有安装 Blender。

**下次接手**　等用户回答三件事：是否把 godot-mcp 注册到 MCode、是否安装 Blender、游戏下一步从哪一项开工。

## LOG-045 · 2026-12-18 · 取舍确认、文档同步与基线回归

**开始时的基线**　`main` 的 HEAD 为 `402e994`，工作区只有上一轮未提交的 4 份文档改动（`PRD.md`、`design.md`、`docs/dev.md`、`docs/ai-log.md`）。本轮不改代码与资源。

**用户确认的取舍**

1. §07：枕木休息保持免费回血，不消耗饱食度。
2. §06：本批做到篝火单烤 + 烤架订单全流程，不做熟过头与烧焦。
3. §05：俯视地图以手绘风底图为主，并叠加玩家朝向箭头与视野扇形。

**本轮做了什么**

- [Design §4.20](../design.md#420-工单-07-第三四批实现方案计划稿未实施) 写入三条取舍；§07 补上受伤记账（新增 `life.hurt()`，不用掉血推断）、`50` 作为地板的语义和验证要点；§06 补上已定范围与五条提案；§05 写入底图方案（按真实地形重画手绘风，是我的方案、标注待确认）和箭头、扇形的提案。枕木休息期间是否叠加自动回血同样按提案记录。
- [PRD](../PRD.md) 升至 v0.2.34：第十版阶段进展新增一行「第三、四批已确认的范围（待实现）」，§7.4 写入枕木免费回血与 `50` 边界待确认。
- [开发索引](dev.md) 标注三条取舍已确认、尚未开工，并记下回归脚本的使用注意。
- 核对 MCP 现状：项目内没有 `addons/godot_mcp/`，`project.godot` 也没有引用（LOG-043 提到的本地插件目录现在不存在）；godot-mcp 仍未构建、未注册，blender-mcp 仍未注册。

**验证结果（自动检查）**

- 椰影湾全量回归（`tools/lagoon/verify.ps1`）：**16 / 16 PASS**（0 Error / 0 Warning），含此前没记录过的 `check` 自检（1920×1080 窗口、VSync 关闭，37529 帧 / 209 秒，平均 179.56 FPS，p95 8.45 ms）。日志在 `.checks/lagoon/`。
- 海岸测试场全量回归（`tools/run_checks.ps1`）：**6 / 6 PASS**。日志在 `.checks/20261218-161746/`。其中的资产审计顺手重写了 `docs/asset_quality_audit.md`（只有篝火 `campfire.tscn` 体积 12.3 → 12.1 KB 这一处），已还原为提交版本，工作区不留这次重写。
- 文档链接检查：`python tools/check_doc_links.py` → 52 份 Markdown，0 缺失、0 歧义。

**排查发现（未修）**

- `tools/run_checks.ps1` 的 `-Godot` 参数无效：第 31 行的参数 `$Godot` 会被第 42 行的 `$script:godot = $null` 清空（PowerShell 变量名不区分大小写），脚本只能靠 `GODOT_BIN`、PATH 或仓库根目录找到 Godot。该行来自 2026-12-07 的 `9e5708f`。本轮用 `$env:GODOT_BIN` 绕过，没有改脚本。
- 本机 `GODOT_BIN` 指向不存在的路径 `…\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`（目录名多了一个 `.exe`）。
- 这台机器的 PowerShell 默认禁止执行 `.ps1`，要用 `powershell -ExecutionPolicy Bypass -File …`（只对本次进程放行）；直接 `&` 调用会报错但退出码仍是 0，容易误以为跑过。

**没有做的**

- 没有开工实现 §07、§06、§03、§05，没有改任何代码或资源，没有提交 Git。
- 两个 MCP 都没有构建或注册。

**下次接手**　等用户说开工后按 Design §4.20 的顺序做：先 §07 饱食度回血（新增 `vitals_check.gd` 并登记到 `verify.ps1`），再做 §06 篝火单烤；开工前先确认是否顺手修 `run_checks.ps1` 的 `-Godot`。

## LOG-044 · 2026-12-18 · 工单 07 第三、四批规划与文档同步

**开始时的基线**　`main` 的 HEAD 为 `402e994`（LOG-043 文档归档），工作区干净。本轮只读文件、查询环境，未运行游戏，未改代码与资源。

**本轮做了什么**

- 按[工单 07](工单_07_椰影湾试玩反馈与下一轮调整.md)剩余项核对现有实现：`island_run.gd`（吊装、传送、受伤与枕木休息）、`island_effects.gd` 与 `island_sound.gd`（扬尘与落地声）、`shore_pack.gd` 与 `island_camp.gd`（加工与交互锚点）、`ecology.gd`（进食）、`island_state.gd`（存档字段）、`verify.ps1`（共 16 项）。
- 新增 [Design §4.20](../design.md#420-工单-07-第三四批实现方案计划稿未实施)：第三批（§03、§06、§07）与第四批（§05）的实现方案，标注为计划稿、未实施；同步 Design 文首指引与元信息。
- [PRD](../PRD.md) 升至 v0.2.33：需求补记一节区分已落地与待实现，§7.4 写入 `>= 50` 触发的定案，§9 标注第十版已实现，并增加计划稿入口。
- [开发索引](dev.md)在「下一轮待做」后增加计划稿入口。

**环境与工具**

- godot-mcp：位于 Godot 同目录的 `godot-mcp-main`（Coding-Solo，v0.1.1），只有源码，没有 `build/`；本机有 Node.js。未构建、未注册。
- blender-mcp：位于 `模型生成/mcp-for-blender-main`（ahujasid 的第三方项目），`mcp-for-blender` v2.5.0 已作为 uv 工具安装；本机没有找到 Blender。未注册。
- 当前 MCode profile 没有注册任何 MCP 服务器。

**验证与边界**　运行 `python tools/check_doc_links.py`：52 份 Markdown，0 缺失、0 歧义；本轮新增的章节锚点已逐一核对。未运行游戏、未跑回归、未改代码与资源、未提交 Git。

**待用户确认**　枕木休息是否消耗饱食度；§06 本批范围、交单地点与计价；§05 底图方案；两个 MCP 的接入时机。

**下次接手**　确认取舍后按 Design §4.20 的顺序实施：先补跑 16 项基线回归，再做 §07 与篝火单烤。

## LOG-043 · 2026-12-17 · 工单 07 前两批、3 槽位存档与手枪交互升级

**开始时的基线**　本地同步远端 `origin/main` 至 `c5aac0c`（椰影湾第九版代码与文档归档）。本地 `project.godot`、`addons/godot_mcp/` 与 `assets/水/coastal_water_preview.tscn` 为开发调试本地文件，未纳入功能改动。

**玩家已确认的取舍与试玩修正**

1. 在 [剧情与数值分析页](../narrative_and_faust_analysis.html) 新增与 TTK 沙盒联动的**载具耐久拉表与三头鲨生存模拟器**（`#sec-sandbox-hull`）。
2. 工单 07 未决项拍板：① **§05 地图传送**：测试期保留总开关，正式 Demo 禁用主动传送；② **§07 饱食度回血**：`>= 50` 触发自动回血，`< 50` 停止；③ 按批次先实现并试玩，暂不提交 Git。
3. 实机试玩连续反馈并当场修复：
   - OP 快捷键由 `F8`（Godot 停止运行）→ `F9`（Godot 暂停进程）最终定为 **小键盘 `*`（`KEY_KP_MULTIPLY`）**；
   - 修复海中游近木舟无法爬回与未解锁木舟零提示（放宽四向爬船包络至 `±2.9m × ±3.9m`，不吞 `boat` 焦点的 `E` 键，补清晰提示）；
   - 修复水面无法起跳导致难上礁石/岸边（[lagoon.gd](../assets/岛屿/lagoon_island/lagoon.gd) 水面起跳 `6.6 m/s`、`0.35 s` 冷却、无空中二段跳）；
   - 修复击败钳将军并解锁船后再次召唤钳将军导致无法上船/掌舵（解除 `duel.kind == 2` 硬限制，改为按 `data.boat` 放行，并把 Boss 战期间 OP 标识移至右上角避免遮挡血条）；
   - 去掉鼠标右键闪避，仅保留 `Ctrl`（手柄 LB）闪避，腾出鼠标右键给手枪轻度举枪瞄准（ADS）。
4. 存档机制定案：**椰影湾 3 槽位 + 暂停菜单（`Esc`）管理 + 通用 `SaveStore` 底层（供后续联机 L-12 复用）+ 保存非战斗实时坐标、生命/饱食度与木舟停泊位**，槽位 1 自动兼容迁移旧版 `coconut_bay_v3.json`。
5. 手枪全面优化（P0 + P1 + P2）并加入环境物品射击交互（枪击树上椰子/树果/灌木浆果掉落可拾取等）。

**本次实际改动清单**

| 模块 | 改动文件 | 主要内容 |
|---|---|---|
| 数值分析页 | [narrative_and_faust_analysis.html](../narrative_and_faust_analysis.html) | 新增 `#sec-sandbox-hull` 载具耐久度拉表、五档载具与三头鲨各头咬船生存计算器，并与 TTK 沙盒联动。 |
| 工单 07 第一批：自由甲板、水中起跳、OP 与木舟耐久 | [canoe.gd](../scripts/vehicles/canoe.gd)、[shore_prototype.gd](../scripts/prototype/shore_prototype.gd)、[island_op.gd](../assets/岛屿/lagoon_island/island_op.gd)、[lagoon.gd](../assets/岛屿/lagoon_island/lagoon.gd)、[voyage.gd](../assets/岛屿/lagoon_island/voyage.gd)、[night_fishing.gd](../assets/岛屿/lagoon_island/night_fishing.gd)、[island_run.gd](../assets/岛屿/lagoon_island/island_run.gd)、[island_focus.gd](../assets/岛屿/lagoon_island/island_focus.gd)、[island_controls.gd](../assets/岛屿/lagoon_island/island_controls.gd)、[island_hud.gd](../assets/岛屿/lagoon_island/island_hud.gd)、[island_angling.gd](../assets/岛屿/lagoon_island/island_angling.gd) | 抽离共享木舟耐久/沉没/四向水中爬船/甲板边界逻辑并接入双端；取消首岛 `DECK` 逐帧锁位，支持自由甲板走动、随时跳水不重置船、四向水中爬船、水面跳跃、船上 `Q` 防误丢与偏离泊位提示；新增小键盘 `*` 隔离 OP 面板（5 个测试起点、生命/饱食度调节、模拟咬船/沉船、重置）；实现 `100` 耐久、沉船禁爬与栈桥 `E` 同局无复制重召（补 `PhysicsServer3D` 服务端重置）。 |
| 工单 07 第二批：钳将军与夺命三头鲨重做 | [island_tides.gd](../assets/岛屿/lagoon_island/island_tides.gd)、[island_encounter.gd](../assets/岛屿/lagoon_island/island_encounter.gd) | 钳将军改为「水面隆起 → 15 股错峰外挤破水 → `1.35s` 余波涟漪」三段式演出；蜜獾与钳将军升级平滑转向、侧移与左右钳自适应，移除定时假命中，改为真实碰撞与 `TRACK/TELL` 贴身碰撞（`OPEN` 期关闭、单招严格去重）；三头鲨改为实时绕船游弋、左咬 `-25` / 中激流 `-10` / 右重撞 `-30` + 船体冲量、侧舷预警、甲板对侧避伤、改航咬空 `0` 伤、浅水缩短冲撞（`0.58×`）与半伤（`0.5×`）、致命咬沉不秒人且游出深海脱战。 |
| 通用存档底层与 3 槽位热重载 | [save_store.gd](../scripts/save/save_store.gd)、[island_state.gd](../assets/岛屿/lagoon_island/island_state.gd)、[shore_pack.gd](../assets/岛屿/lagoon_island/shore_pack.gd)、[island_run.gd](../assets/岛屿/lagoon_island/island_run.gd)、[island_hud.gd](../assets/岛屿/lagoon_island/island_hud.gd)、[canoe.gd](../scripts/vehicles/canoe.gd) | 新增共享 `SaveStore`（原子写盘 + 回读校验 + `.previous` 轮转 + 损坏/高版本 `write_locked` 拒写 + `WorldSave`/`PlayerRecord` 预留）；椰影湾升级 3 槽位（`user://worlds/slot_1..3/save.json`），槽位 1 自动迁移旧档；保存非战斗实时坐标、生命/饱食度、在船状态与木舟停泊位，支持暂停菜单（`Esc`）手动保存、热重载切槽、新建、带二次确认的重置/删除及 25 秒安全自动存档。 |
| 手枪升级与环境射击交互 | [shore_shot_fx.gd](../scripts/prototype/shore_shot_fx.gd)、[shore_hud.gd](../scripts/prototype/shore_hud.gd)、[player.gd](../assets/角色/player.gd)、[shore_prototype.gd](../scripts/prototype/shore_prototype.gd)、[island_sound.gd](../assets/岛屿/lagoon_island/island_sound.gd)、[island_sidearm.gd](../assets/岛屿/lagoon_island/island_sidearm.gd)、[island_encounter.gd](../assets/岛屿/lagoon_island/island_encounter.gd)、[island_hud.gd](../assets/岛屿/lagoon_island/island_hud.gd)、[ecology.gd](../assets/岛屿/lagoon_island/ecology.gd)、[island_run.gd](../assets/岛屿/lagoon_island/island_run.gd) | 统一手枪与 Boss 受击节奏（`0.20s ≤ 0.222s`）消除连点吞子弹；合并 Boss 战双准星；接通镜头弹簧回正后坐、右键 `1.08×` 轻度 ADS、12 发弹匣与自动/智能 `R` 换弹（切槽打断不补弹）、潮印枪口蓝光与强化弹效；升级星芒火光/动态光/薄烟/黄铜抛壳/高速曳光/分层 4 变体枪声/弱点金叉暴击与蟹壳跳弹；新增射击树上椰子/树果/浆果击落为可拾取实体掉落、踢飞地面掉落物、篝火火花与水面/岩壁/沙地材质反馈。同时修复外部相机下第一人称枪口误取腰间挂点与拔枪自动缩角两处旧缺陷。 |
| 自动化专项与门禁 | [boat_op_check.gd](../tools/lagoon/boat_op_check.gd)、[boss_rework_check.gd](../tools/lagoon/boss_rework_check.gd)、[save_system_check.gd](../tools/lagoon/save_system_check.gd)、[pistol_upgrade_check.gd](../tools/lagoon/pistol_upgrade_check.gd)、[verify.ps1](../tools/lagoon/verify.ps1) | 新增 4 项椰影湾无头专项测试（共 195 项新断言）并登记进 `verify.ps1`。 |

**验证结果（自动检查 vs 实机试玩分别记录）**

- **海岸原型全量回归**（`tools/run_checks.ps1`）：**6 / 6 PASS**（`shore_water_zones`、`shore_ecology`、`shore_firearm`、`shore_camp`、`asset_audit`、`shore_lan` 含木舟双人乘客与换座）。
- **椰影湾全量回归**：**12 / 12 PASS**（0 Error / 0 Warning）——`pistol_upgrade`（30/30）、`save_system`（45/45）、`boat_op`（58/58）、`boss_rework`（62/62），以及 `reuse`、`options`、`tide`、`reef`、`staging_edges`、`voyage`、`normal`、`island`（三 Boss 全程通关）。
- **玩家已试玩并确认修复**：OP 快捷键改小键盘 `*`、海中爬船、水面起跳、再召钳将军登船、去除右键闪避。
- **待玩家实机最终复验**：钳将军破水自然度、三头鲨咬船摇晃与侧舷可读性、3 槽位热切手感、手枪视听与枪击树果掉落手感。

**未实施与下次接手**　尚未实施工单 07 **第三批**（§03 一级小屋重低音与球状烟团、§06 零级篝火长按单烤与一级烤架外卖订单、§07 饱食度 `>= 50` 自动消耗回血）与 **第四批**（§05 俯视地图与传送开关）；本轮代码、专项回归与文档已随本轮提交归档至 `main`。

## LOG-042 · 2026-12-16 · 两段录像改为仅本地保存

- 用户确认从最后一次归档提交中移除演出实录和交互复测视频。两段原件保留在本地，由 [.gitignore](../.gitignore) 精确排除。截图、日志与其他资源保留。
- [工单 06](工单_06_椰影湾演出与交互反馈.md)、[交付说明](../art_source/岛屿/交付说明.md)及 [Design](../design.md) 改为引用仓库中的截图与测试记录。此变更不涉及玩法。
- 核对本地文件哈希、Git 跟踪范围和文档链接。仅替换最后的归档提交，若远端主分支已变化则停止推送。

## LOG-041 · 2026-12-16 · 第九版 Git 归档

- **范围**　通过已有 SSH 远端 `origin` 同步 `HAYE158/how-to-ship` 的 `main`。保留 `art_source/` 下的正式归档，含用户确认保留的 11 张与检查目录同内容的配图。排除 `.check/` 和 `.checks/`，本地截图保留。
- **提交**　`170f28c` 收录既有第九版程序、场景、资源、工具与测试，并补充 `.check/` 忽略规则。本次文档提交收录项目说明、工单、正式实机资料及[开发索引](dev.md)。此次归档没有实施工单 07。
- **核对**　对照远端起点 `7ff8792`、归档范围和文档链接。上传结果以远端分支记录为准。本次不涉及玩法试验，工单 06 仍待调整。

## LOG-040 · 2026-12-16 · 第九版试玩反馈与三项定案

**玩家已确认**

1. 沿用测试场木舟，甲板自由走动，随时可以跳下水，也能从水里爬回来。
2. 首岛木舟有耐久。三头鲨咬坏船会导致沉没，回营后可以重新召船。更新了过去「船损留给后续岛屿」的约定。
3. 白耳朵任务按亲手击倒普通兔计数，取消必须拾取的旧条件。对应 LOG-039 末尾的疑问。

**反馈和证据**　[工单 07](工单_07_椰影湾试玩反馈与下一轮调整.md)依次记录船、Boss、小屋落地、OP、俯视地图、烹饪与订单、饱食度回血。两处场景确实引用同一份木舟，甲板角色固定和离船仅限泊位来自首岛控制逻辑。玩家当时无法下船的完整条件尚未复现。PRD §9 已有三头分工、停船换位与浅水策略，明确咬船及首岛耐久来自本次反馈。

**文件与范围**　新增工单 07，修改[工单 06](工单_06_椰影湾演出与交互反馈.md)、[首页](../README.md)、[开发索引](dev.md)、[任务池](task.md)、[PRD](../PRD.md)、[Design](../design.md)、[交付说明](../art_source/岛屿/交付说明.md)和本日志。PRD 更新至 v0.2.31，Design §4.18 为开发前补记。游戏仍为第九版。

**验证**　核对场景资源、输入与角色位置、船权、战斗、营地、进食和旧回归证据。检查 52 份 Markdown，未发现相对链接缺失或歧义，渲染后 37 处章节跳转均有效。只更新文档，未改游戏、资源或存档，未重跑游戏测试，未提交 Git。

**下一步建议**　先用隔离测试进度复现船上操作。船损数值与重召等待、OP 工具范围、订单结款、回血比例及 50% 临界值都未确定。建议顺序和用例见工单，未排期。

## LOG-039 · 2026-12-16 · 确认分工与整理第九版文档

**用户决定**

- 采用搭档模式 C。用户参与体验、取舍和试玩，从能看懂并验证的小改动开始逐步接手。Codex 前期承担主要实现、解释和验证。
- 用户已试玩椰影湾第九版并发现问题。[工单 06](工单_06_椰影湾演出与交互反馈.md)从「待体验验收」改为「待调整」。没有把先前的自动化通过记为玩家通过。

**开始时的工程**

本机 `main` 的 HEAD 为 `7ff8792`。本轮开始前已有未提交的 PRD、Design、岛屿资源、脚本、测试、工单和日志。本次按工作区核对，以改动前的文档副本区分本次编辑。第九版功能、交互复测及视频均为已有成果。保留 PRD v0.2.30 与 Design v0.25 的功能版本号。

**实际文档改动**　相对于本轮开始时的工作区，新增 3 份、修改 14 份 Markdown。

| 文件 | 这次做了什么 |
|---|---|
| 新增 [README](../README.md)、[开发索引](dev.md) 和本日志 | 给首次试玩和后续接手分别提供入口，补充场景、脚本、测试与历史文档的对应关系。 |
| [AGENTS](../AGENTS.md) | 写入搭档模式、反馈与复测记录方式。保留测试场复用和双路径验证约定。 |
| [PRD](../PRD.md)、[Design](../design.md) | 分开首岛现状、历史原型与正式版规划。校正虾蟹拾取、制饵、首胜条件及存档说明，将长期待调参数分组，标出钥匙、肉价与隐藏任务的实现差异。将 Design 中 18 处指向 PRD 旧行号的链接改为章节链接。 |
| [工单 06](工单_06_椰影湾演出与交互反馈.md)、[交付说明](../art_source/岛屿/交付说明.md) | 更新试玩状态，区分旧版 11 项总日志、后加的 `reuse` 专项与现有 12 项脚本。分列首岛、测试场和其他专项的范围。 |
| [长期任务池](task.md)、[12 月 7 日 Dev](dev-xianyan/dev-xianyan-2026-12-07.md) | 补上单机已实现部分与剩余范围，标明旧 F5 入口所属日期。保留原排期和历史结论。 |
| [场景流程](岛屿场景优化流程.md)、[探索路线](潟湖岛探索设计_待审批.md)、[椰影岛素材](../assets/岛屿/椰影岛/README.md) | 理清第六、七、九版源图及打包顺序，标明 A–G 已批准，区分早期地图和当前场景。 |
| [调色板](stylized_palette.md)、[模板入口](../docs_prompt/README.md) | 更新模型规范引用，修正模板目录和项目文件的对应关系。修复 [Design 模板](../docs_prompt/02-design.md) 和 [README 模板](../docs_prompt/04-readme.md) 中嵌套代码块提前结束的问题，清理示例路径。 |

**验证与边界**

核对 `project.godot`、场景挂载、运行时组件、按键与存档分支、测试脚本及既有日志。本机示例程序执行 `--version` 返回 `4.7.2.stable.official.ed1daf0bf`。执行 `python tools/check_doc_links.py`，并用 Pandoc 按 GitHub 风格渲染 Markdown 后复核相对路径和章节跳转。

检查覆盖 51 份 Markdown。文件链接无缺失或歧义，渲染后 27 处章节跳转均能找到目标。对比开始时的清单，非 Markdown 文件的 Git 状态未变化。

工程内只改 Markdown。未启动游戏、重建地图、重跑玩法回归、修改玩家存档或提交 Git。12 月 15 日的数据均来自原记录。

**下次接手**　按工单反馈补齐复现条件，再安排对应调整与复验。另有一处独立差异，白耳朵任务的实际计数时点与旧需求不同，见 [PRD §3](../PRD.md#3-营地升级与岛内-npc)。该差异没有被认定为本次试玩问题。
