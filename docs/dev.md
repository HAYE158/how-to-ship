# 《如何开船》开发现状与文档索引

**2026-12-19 · 椰影湾第十版基线**　[工单 07](工单_07_椰影湾试玩反馈与下一轮调整.md)十项已落地。07 收尾补齐订单配比、存档保护、白耳朵计数与发布版传送限制，详见 [LOG-055](ai-log.md#log-055--2026-12-19--工单-07-边界修正与复验)。初次试玩见[项目首页](../README.md)。

## 下次从这里接手

**工单 08 · F 已可试玩**　[双 Boss 实战](工单_08_椰影湾战斗演出与系统调整.md#f-批双-boss-实战试玩)用 `-- --op --combat-lab` 直达。先测小刀引撞、卡沙连射，再对照半血、自然归海和远海召唤。`J` 重开，`[` / `]` 换场。数值等玩家反馈，见 [LOG-076](ai-log.md#log-076--2026-12-21--双-boss-实战与潮汐进退场)。

**工单 10 · 仅登记**　[反胃时的角色表现](工单_10_椰影湾试玩修改.md#01-反胃时的角色表现)后续改为模型泛紫、黑线贴身。本轮保留现状。

**工单 08 · E 已可试玩**　[岛上威胁](工单_08_椰影湾战斗演出与系统调整.md#e-批岛上威胁试玩)用 `-- --op --danger-lab` 直达。测试狐狸落影、精英领地、低血与反胃。正式写入升到 v12。见 [LOG-075](ai-log.md#log-075--2026-12-21--岛上威胁与受击反馈)。

**工单 08 · D 已可试玩**　[三格自由料理](工单_08_椰影湾战斗演出与系统调整.md#d-批三格自由料理试玩)用 `-- --op --grill-lab` 直达。小键盘 `*` →「营地与养成」还能单测装备混烤。见 [LOG-074](ai-log.md#log-074--2026-12-21--三格自由料理与旧单迁移)。

**08 / 09 本地合并**　保留 08 的人称和火候，接入 [09 剧情](工单_09_方向A船长驾校剧情骨架与碎片化叙事.md)、窗口切换、分组 OP 和兔子教练面板。小键盘 `*` →「营地与养成」找起点 9、10，→「钓鱼与水域」找起点 6–8。`V` 切人称，`Tab` 在航海册翻页、北坡观景台远眺。详见 [LOG-073](ai-log.md#log-073--2026-12-21--整合工单-08-与-09)。

**工单 08 · C 已可试玩**　用 `-- --op --heat-lab` 或[起点 9、10](工单_08_椰影湾战斗演出与系统调整.md#c-批营地与火候试玩)试篝火续烤和焦食入餐。已补柜、炉、两柱碰撞，固定灌木果实。见 [LOG-072](ai-log.md#log-072--2026-12-21--营地碰撞采果与火候)。

**B 批复验 · 船上转镜与人称**　站在甲板默认第一人称，坐下掌舵默认第三人称。按 `V` / Back 切换，观景台用 `Tab` 远眺。看[高帧率检查](../tools/lagoon/view_check.gd)与 [LOG-071](ai-log.md#log-071--2026-12-20--船上转镜与人称切换)。

**工单 08 · B 已可试玩**　[起点 7、8](工单_08_椰影湾战斗演出与系统调整.md#b-批视角与落水试玩)测划桨环视、脱战维修与零体力自救。用 `-- --op --water-lab` 直达。改动与复验见 [LOG-064](ai-log.md#log-064--2026-12-20--视角落水与木舟维修)。双 Boss 数值与难度继续等玩家反馈。

**工单 08 · A2 已可试玩**　[洞窟蟹钳](工单_08_椰影湾战斗演出与系统调整.md#e1-洞窟蟹钳)已接入首岛。OP 起点 6 或 `-- --op --claw-lab` 提供三枚印。见[收竿](../assets/岛屿/lagoon_island/island_angling.gd)、[横扫与喷泡](../assets/岛屿/lagoon_island/island_claw.gd)、[装备归属](../assets/岛屿/lagoon_island/shore_pack.gd)、[自动检查](../tools/lagoon/claw_check.gd)与 [LOG-063](ai-log.md#log-063--2026-12-20--洞窟蟹钳)。

**工单 08 · A 批待试玩**　[双 Boss 操作与实机对照](工单_08_椰影湾战斗演出与系统调整.md#a-批双-boss-试玩)已接入 OP。用 `-- --op --boss-lab` 直达 14 个预设。记录演出意见后再讨论调校。第四轮取消顶点停顿，改为快速腾起、自由下落，触地时玩家镜头下沉回弹，见 [LOG-062](ai-log.md#log-062--2026-12-20--钳将军自由下落与落地回震)。第二轮补了陨石接地扬尘、气泡预警与破水水柱，见 [LOG-060](ai-log.md#log-060--2026-12-19--钳将军扬尘与破水)。首批记录见 [LOG-059](ai-log.md#log-059--2026-12-19--工单-08-双-boss-演出试玩)。阶段衔接与退场已接入 F 批。

**07 体验复验**　[玩家终验路线](工单_07_椰影湾试玩反馈与下一轮调整.md#玩家终验路线)按五个 OP 起点安排。剩余体验项包括船和 Boss 手感、落屋视听、烤架提示、地图可读性，以及正式导出包与实体手柄复验。

**版本兼容**　存档首次正式写入时升级到 v12，兼容 v1–v11，包括 08 火候版和 09 航海册版两种 v9。旧程序不能回读新档。Release 版自动关闭主动传送，调试版保留 `MAP_TELEPORT`。后续规划见[长期任务池](task.md)。

1. 读[协作约定](../AGENTS.md)和[最新协作日志](ai-log.md)，核对本地变更。
2. 按小键盘 `*` 进入 OP。按 `Esc` → 存档管理 → 读取槽位可退出 OP。OP 内不允许覆盖、重置或删除正式存档。
3. 根据下表定位脚本。需要扩展 Demo 时先沿[海岸测试场地](../assets/水/测试场地.tscn)查挂载资源和运行时创建的组件。修改共享内容（如 `canoe.gd`、`player.gd`、`shore_shot_fx.gd`、`save_store.gd`）后，两边分别验证。
4. 交付时把实际修改、验证和遗留写入日志。玩法定案更新 [PRD](../PRD.md)，实现约定更新 [Design](../design.md)，操作变更更新[交付说明](../art_source/岛屿/交付说明.md)。试玩结论回到对应工单。

## 目前可玩的范围

| 范围 | 已有实现与边界 |
|---|---|
| F5 首岛 | [工程配置](../project.godot)启动[椰影湾](../assets/岛屿/lagoon_island/main.tscn)。单人、3 槽位本地存档（`Esc` 管理，槽位 1 自动迁移旧档，Schema v12）。火边取竿，钓虾蟹，在零级篝火长按 `E` `1.2 s` 烤熟任意生食材（果实/生肉/兔子/虾蟹/鱼），松开再按可续烤至熟透、微焦、焦透，生肉/虾蟹直食仅加饱食度不加血，全部可食食物（含熟肉/虾蟹/便当/大餐）已具备第一/第三人称抬手咀嚼进食动画与 `"bite"` 音效；一级烤架可无单制作七种餐品，支持中途抽料重烤、装备返还、最多 2 张同名异配外卖订单、10 秒可离开烤制、夹单绳 `1.5×` 交付（20 秒补单）与兔子教练原价收购（三句随机气泡、不关闭订单）；一级小屋落地播低沉重低音 `"hut_land"` 与 22 球无接缝非粒子翻卷烟团；按 `M` 打开由真实地形生成的俯视手绘海图（含 10 地标图钉、目标菱形、木舟位置、实时朝向箭头与视野扇形，主动传送由 `MAP_TELEPORT` 总开关统一控制）；获船后支持甲板自由走动、跳水、水面起跳、四向水中爬船与木舟耐久/沉船栈桥重召；手枪支持右键轻度瞄准、12 发弹匣与智能 `R`、弱点金叉与枪击树果掉落；小键盘 `*` 打开隔离 OP 测试面板。受伤后饱食度高于 `50` 自动回血，枕木休息期间饱食度不掉；狐狸追击与 Boss 逼近/蓄力/回撤贴身扣血；瀑布与洞窟 240 块石头有碰撞体积。 |
| 三个进度条件 | 山顶蜜獾首胜掉钥匙，拾取后回营建屋。钳将军可提前遇见，首胜且小屋落地后才开放木舟和铁匠。出海在深海空钩持正式竿抛竿引出三头鲨（可咬船扣耐久/沉船，浅水冲撞缩短减伤），胜利获得离岛资格，Demo 到结算为止。 |
| F6 海岸测试场 | 单独打开测试场景运行。包含已有的联机原型与共享木舟、枪械、水中爬船逻辑。双进程的选物、换座和归属测试只覆盖测试场，首岛尚未接入多人组房和队友救援。 |
| 仍在规划 | 正式版 1–4 人、五岛、Steam 联机等见 PRD。第 2 岛的船网、追猎者和第 3 岛的飞天鱼竿都不在本次试玩范围内。 |

## 改动前查哪段代码

[main.tscn](../assets/岛屿/lagoon_island/main.tscn)挂载 [lagoon.gd](../assets/岛屿/lagoon_island/lagoon.gd)。它在 `_ready()` 中组装生态、探索、航行和水流，正常游玩时再创建 [island_run.gd](../assets/岛屿/lagoon_island/island_run.gd) 的 `Campaign` 实例。只看编辑器的场景树会漏掉这些组件。

| 要查的行为 | 首岛入口 | 复查路径 |
|---|---|---|
| 输入、镜头、操作提示、海图与 OP | [输入适配](../assets/岛屿/lagoon_island/island_controls.gd) → [主流程](../assets/岛屿/lagoon_island/island_run.gd) → [HUD](../assets/岛屿/lagoon_island/island_hud.gd)（含手绘海图 [island_chart_meta.gd](../assets/岛屿/lagoon_island/island_chart_meta.gd)）/ [OP 面板](../assets/岛屿/lagoon_island/island_op.gd) | [俯视海图与传送](../tools/lagoon/map_check.gd)、[分支与手柄模拟](../tools/lagoon/island_options_check.gd)、[木舟与 OP](../tools/lagoon/boat_op_check.gd) |
| 多槽位存档、白边、拾取与投递 | [通用底层](../scripts/save/save_store.gd) → [存档状态](../assets/岛屿/lagoon_island/island_state.gd) → [选中](../assets/岛屿/lagoon_island/island_focus.gd) / [背包](../assets/岛屿/lagoon_island/shore_pack.gd) | [存档系统](../tools/lagoon/save_system_check.gd)、[拾取边界](../tools/lagoon/staging_edges_check.gd)、[交互复测](../tools/lagoon/reuse_check.gd) |
| 手枪手感、ADS、换弹与环境射击 | [手枪适配](../assets/岛屿/lagoon_island/island_sidearm.gd) → [共享特效](../scripts/prototype/shore_shot_fx.gd) / [玩家动作](../assets/角色/player.gd) / [主流程](../assets/岛屿/lagoon_island/island_run.gd) | [手枪与环境交互](../tools/lagoon/pistol_upgrade_check.gd)、[测试场枪械](../tests/shore_firearm_check.gd) |
| 采集、动物、钓鱼 | [生态](../assets/岛屿/lagoon_island/ecology.gd)、[动物](../assets/岛屿/lagoon_island/island_fauna.gd)、[抛竿与渔获](../assets/岛屿/lagoon_island/island_angling.gd) | [采集](../tools/lagoon/forage_check.gd)、[岸抛](../tools/lagoon/cast_check.gd)、[接触伤害](../tools/lagoon/fauna_contact_check.gd) |
| 08 OP 演出 | [调度](../assets/岛屿/lagoon_island/boss_rehearsal.gd) → [蜜獾](../assets/岛屿/lagoon_island/boss_badger.gd) / [钳将军](../assets/岛屿/lagoon_island/boss_general.gd) → [岩面](../assets/岛屿/lagoon_island/boss_summit.gd) / [预警与特效](../assets/岛屿/lagoon_island/boss_signals.gd) / [钳将军扬尘与水柱](../assets/岛屿/lagoon_island/boss_breakwater.gd) | [单招与中断检查](../tools/lagoon/boss_preview_check.gd) |
| 营地、夜潮、Boss 破水与碰撞 | [营地](../assets/岛屿/lagoon_island/island_camp.gd)、[潮汐](../assets/岛屿/lagoon_island/island_tides.gd)、[遭遇](../assets/岛屿/lagoon_island/island_encounter.gd) | [Boss 重做](../tools/lagoon/boss_rework_check.gd)、[Boss 贴身](../tools/lagoon/boss_contact_check.gd)、[主线](../tools/lagoon/island_check.gd)、[首胜顺序](../tools/lagoon/tide_check.gd) |
| 岛上威胁 | [共享动物](../scripts/prototype/shore_wildlife.gd)、[精英领地](../assets/岛屿/lagoon_island/island_elites.gd)、[受击反馈](../assets/岛屿/lagoon_island/damage_feedback.gd) | [E 批专项](../tools/lagoon/danger_check.gd)及海岸生态与联机 |
| 三格料理与退还 | [烤架状态](../assets/岛屿/lagoon_island/island_cooking.gd)、[炭火与装盘](../assets/岛屿/lagoon_island/grill_display.gd) | [D 批专项](../tools/lagoon/grill_check.gd)，含交付、原物、弹药、蟹钳编号与 v1–v11 样档 |
| 单件火候、焦食效果与采果 | [火候](../assets/岛屿/lagoon_island/island_heat.gd)、[烤斑](../assets/岛屿/lagoon_island/roast_surface.gdshader)、[食效](../assets/岛屿/lagoon_island/food_effects.gd)、[采果](../assets/岛屿/lagoon_island/ecology.gd) | [C 批专项](../tools/lagoon/camp_heat_check.gd)，含设施碰撞、双面订单与隔离存档 |
| 篝火单烤、烤架订单与进食 | [烤架订单](../assets/岛屿/lagoon_island/island_cooking.gd) + [营地](../assets/岛屿/lagoon_island/island_camp.gd)（长按单烤与夹单绳 3D 展示）→ [行囊](../assets/岛屿/lagoon_island/shore_pack.gd)（原位替换、白耳朵大餐三句气泡与定价）→ [生态](../assets/岛屿/lagoon_island/ecology.gd)（全食谱进食）；物品表在 [shore_items.gd](../scripts/prototype/shore_items.gd)，开关在 [island_features.gd](../assets/岛屿/lagoon_island/island_features.gd) | [单烤检查](../tools/lagoon/roast_check.gd)、[烤架订单](../tools/lagoon/cooking_check.gd) |
| 瀑布与洞窟石块碰撞 | [石块碰撞](../assets/岛屿/lagoon_island/island_rocks.gd)（由 `lagoon.gd` 挂到 `Island/Rocks`） | [石块碰撞检查](../tools/lagoon/rock_collision_check.gd)（需真实渲染） |
| 水流、演出、回营 | [溪潭](../assets/岛屿/lagoon_island/island_flow.gd)、[特效](../assets/岛屿/lagoon_island/island_effects.gd)、[球状烟团着色器](../assets/岛屿/lagoon_island/rolling_dust.gdshader)、[音效](../assets/岛屿/lagoon_island/island_sound.gd)、[布娃娃](../assets/岛屿/lagoon_island/island_ragdoll.gd) | [落屋与进食](../tools/lagoon/hut_landing_check.gd)、[演出](../tools/lagoon/staging_check.gd)、[性能](../tools/lagoon/staging_perf_check.gd) |
| 落水、借力、脱战维修 | [首岛水中状态](../assets/岛屿/lagoon_island/island_water.gd) / [共享玩家](../assets/角色/player.gd) / [木舟](../scripts/vehicles/canoe.gd) | [B 批专项](../tools/lagoon/survival_check.gd)、[死亡边界](../tools/lagoon/staging_edges_check.gd) |
| 共享木舟、探索、航行与夜钓 | [木舟控制器](../scripts/vehicles/canoe.gd) → [航行](../assets/岛屿/lagoon_island/voyage.gd) / [夜钓与甲板](../assets/岛屿/lagoon_island/night_fishing.gd) / [探索](../assets/岛屿/lagoon_island/exploration.gd) | [木舟与 OP](../tools/lagoon/boat_op_check.gd)、[航行](../tools/lagoon/voyage_check.gd)、[外礁](../tools/lagoon/reef_check.gd)、[探索](../tools/lagoon/explore_check.gd) |

**存档隔离**　正常游玩通过 [SaveStore](../scripts/save/save_store.gd) 读写 `user://worlds/slot_1..3/save.json` 与 `user://worlds/index.json`（槽位 1 自动迁移旧版 `user://coconut_bay_v3.json` 且保留旧档；异常损坏或高版本自动进入只读保护）。`--fresh` 与 OP 模式（小键盘 `*` / `--op`）将 `state.path` 置空不写入正式槽位。带 `demo_check` 标记的测试场景使用独立测试路径（`island_check_v1.json`、`staging_v9.json` 或 `save_system_check_worlds`），同一测试存档的用例要串行运行。不要用清空玩家存档的办法重测。

## 怎样读测试结果

- **首岛**　[总回归](../tools/lagoon/verify.ps1)共 **36 项**（含[招式](../tools/lagoon/boss_moves_check.gd)、[进退场](../tools/lagoon/crab_lifecycle_check.gd)、[岛上威胁](../tools/lagoon/danger_check.gd)、[三格料理](../tools/lagoon/grill_check.gd)和[剧情碎片检查](../tools/lagoon/lore_check.gd)）。启动支持 `-- --windowed`（`1280×720` 带标题栏窗口）/ `-- --fullscreen`（及 `-- -w` / `-- -f`）与运行期 `F11` / `Alt+Enter` 切换（详见[交付说明](../art_source/岛屿/交付说明.md)）；常规渲染测试（含 `rock_collision` 与 `map_window`）默认以 **`960×540` / `1280×720` 带标题栏小窗口**运行（直接命令行跑 `tools/lagoon/` 下非 1080p 脚本也会自动切小窗口，不改正常 `F5` 无边框全屏）；`island` / `check` 两项 1080p 性能基准默认走 `--verify-offscreen` 离屏不占屏（仅加 `-Visible1080p` 才在前台显示）；`run_checks.ps1` 全程 `--headless`。可用 `-Offscreen` 隐藏全部渲染测试，或用 `-Only boss_moves,crab_lifecycle,danger,grill,cooking,lore,camp_heat,view,survival,boat_op,reef,claw,boss_preview` 选跑。主线与自检仍要求 1920×1080、关闭垂直同步且至少 60 FPS。09 分支原实测见 [LOG-066](ai-log.md#log-066--2026-12-20--工单-09-bc-批碎片化叙事航海册-v9-与-0-字造景)。
- **专项**　岸抛、夜潮性能、演出及其边界和性能另跑。固定步长可查行为，帧率只引用实际渲染记录。第九版未复测电池模式。
- **共享逻辑**　[海岸回归](../tools/run_checks.ps1)和[双端测试](../tests/shore_lan_check.gd)独立于首岛。`run_checks.ps1` 的 `-Godot` 参数覆盖问题已于 2026-12-18 修复（`$script:godotBin`），现在可直接用 `-Godot` 或 `GODOT_BIN` 指定 Godot。已有[房主](../art_source/岛屿/第九版实机/交互复测/lan_host.txt)和[访客](../art_source/岛屿/第九版实机/交互复测/lan_guest.txt)日志，未覆盖跨机器延迟。[12 月 7 日基线](test_baseline.md)供历史对照。
- **试玩**　自动化用例能证明对应条件下的结果。玩家报告的问题、舒适度和最终验收以工单反馈为准。

## 文档索引

| 需要查什么 | 读哪些文件 |
|---|---|
| 单机规则与实现 | [PRD](../PRD.md) 开头的第九版和第八版保留规则，[Design](../design.md) §4.15–4.17。更早条目与目标架构按标注使用。 |
| 版本演进 | [工单 02 美术](工单_02_潟湖岛美术.md) → [03 洞湖与生态](工单_03_潟湖岛洞湖与生态.md) → [04 第七版](工单_04_椰影湾Demo交互与营地.md) → [05 第八版](工单_05_椰影湾水域生态与自然遭遇.md) → [06 第九版](工单_06_椰影湾演出与交互反馈.md)。[07 试玩反馈](工单_07_椰影湾试玩反馈与下一轮调整.md)记录现状和实机复验路径，[08 战斗演出与系统](工单_08_椰影湾战斗演出与系统调整.md)推进中，[09 方向 A 剧情与碎片化叙事](工单_09_方向A船长驾校剧情骨架与碎片化叙事.md) A/B/C 三批已全部落地（见 [LOG-066](ai-log.md#log-066--2026-12-20--工单-09-bc-批碎片化叙事航海册-v9-与-0-字造景)），待实机终验。选型编号只在各自工单内有效。 |
| 地图与美术 | [场景流程](岛屿场景优化流程.md)、[已批准的七条探索路线](潟湖岛探索设计_待审批.md)、[早期椰影岛素材](../assets/岛屿/椰影岛/README.md)、[模型规范](小型动物模型规范.md)、[调色板](stylized_palette.md)、[自动生成的资产审计](asset_quality_audit.md)。 |
| 后续设计 | [长期任务池](task.md)、[动物动作](长期优化计划.md)、[改件计划](长期优化计划_枪械改件与改件技能.md)、[飞天鱼竿](长期优化计划_飞天鱼竿.md)、[剧情研讨](../narrative_and_faust_analysis.html)。提案和任务优先级不代表当期排期。 |
| 历史和模板 | [每日任务](daily_task/)、[按日期归档的 Dev](dev-xianyan/)、[xianyan 日志](ai-log-xianyan/)、[haye 日志](ai-log-haye/)、[通用模板](../docs_prompt/README.md)。查过去的决定时再展开。 |
