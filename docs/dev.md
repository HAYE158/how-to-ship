# 《如何开船》开发现状与文档索引

**2026-12-18 · 椰影湾第十版开发中 · 工单 07 前两批、3 槽位存档、手枪交互升级、§07 饱食度回血、§08 攻击性生物碰撞伤害、§09 Boss 碰撞统一、§10 石块碰撞与 §06 篝火单烤第一步已落地，待实机终验与后续批次。** [工单 07](工单_07_椰影湾试玩反馈与下一轮调整.md)跟踪七条反馈与逐批进展，[工单 06](工单_06_椰影湾演出与交互反馈.md)保留第九版交付证据，[协作日志 LOG-043](ai-log.md#log-043--2026-12-17--工单-07-前两批3-槽位存档与手枪交互升级)记录本轮全部改动与双端测试结果。第一次试玩从[项目首页](../README.md)开始。

## 下次从这里接手

**已完成并通过自动化验收（待实机终验）**　工单 07 第一批（§01 自由甲板/跳水/四向水中爬船/水面起跳/船上 `Q` 防误丢、§04 小键盘 `*` 隔离 OP 模式、§02 木舟 `100` 耐久/沉没/栈桥重召）、第二批（§02 钳将军三段式破水、Boss 灵活转向与真实碰撞去重、三头鲨绕船咬船/甲板对侧避伤/浅水受限/沉船重召）、通用底层 `SaveStore` + 椰影湾 3 槽位实时快照存档、以及手枪全套视听/ADS/12 发换弹/弱点暴击/射击树果掉落交互。

**下一轮待做（工单 07 第三、四批）**　§07 饱食度回血与 §08 攻击性生物碰撞伤害已在 2026-12-18 落地（`50` 为地板、恰好 `50` 不回血；枕木休息期间饱食度完全不掉也不叠加自动回血；狐狸追击玩家时贴身接触扣 `5` 点生命，与咬击共用冷却）。§09 Boss 碰撞统一与 §10 瀑布/洞窟石块碰撞已在 2026-12-18 落地（逼近、蓄力、回撤贴身扣血，破绽期不扣；`240` 个石块实例有碰撞体）。§06 第一步（零级篝火长按单烤）已在 2026-12-18 落地：手持红串浆果长按 `E` `1.2 s`（测试值）烤成「烤浆果」，吃下饱食度 `+18`、生命 `+6`，旧的短按便当路径保留，存档版本升到 `5`。剩余：第三批的 §03 一级小屋落地重低音与非粒子球状烟团、§06 一级烤架持续外卖订单；第四批的 §05 俯视地图（测试期保留传送总开关，正式 Demo 禁用主动传送）。实现方案（计划稿）见 [Design §4.20](../design.md#420-工单-07-第三四批实现方案计划稿未实施)。§06 与 §05 的取舍已在 2026-12-18 确认（§06 单烤 + 订单全流程，夹单绳订单交付 `1.5` 倍、兔子向导原价带三句气泡；§05 按真实地形重画手绘风底图并加朝向箭头与视野扇形），其余提案待确认；用户已让按工单顺序继续，**下一步是 §06 烤架订单，先验证同名异配的两张订单**。

1. 读[协作约定](../AGENTS.md)和[协作日志 LOG-043](ai-log.md#log-043--2026-12-17--工单-07-前两批3-槽位存档与手枪交互升级)。本轮改动与文档已归档至 `main`。
2. 实机快速验收直接按 **小键盘 `*`** 打开隔离 OP 面板，覆盖五个预设起点、咬船/沉船与手枪射击树果；再按 `Esc` 验收 3 槽位存读与二次确认删档。
3. 根据下表定位脚本。需要扩展 Demo 时先沿[海岸测试场地](../assets/水/测试场地.tscn)查挂载资源和运行时创建的组件。修改共享内容（如 `canoe.gd`、`player.gd`、`shore_shot_fx.gd`、`save_store.gd`）后，两边分别验证。
4. 交付时把实际修改、验证和遗留写入日志。玩法定案更新 [PRD](../PRD.md)，实现约定更新 [Design](../design.md)，操作变更更新[交付说明](../art_source/岛屿/交付说明.md)。试玩结论回到对应工单。

## 目前可玩的范围

| 范围 | 已有实现与边界 |
|---|---|
| F5 首岛 | [工程配置](../project.godot)启动[椰影湾](../assets/岛屿/lagoon_island/main.tscn)。单人、3 槽位本地存档（`Esc` 管理，槽位 1 自动迁移旧档）。火边取竿，钓虾蟹，向白耳朵投递结款；获船后支持甲板自由走动、跳水、水面起跳、四向水中爬船与木舟耐久/沉船栈桥重召；手枪支持右键轻度瞄准、12 发弹匣与智能 `R`、弱点金叉与枪击树果掉落；小键盘 `*` 打开隔离 OP 测试面板。受伤后饱食度高于 `50` 自动回血（测试值 `1.5 HP/s`、每点生命耗 `0.15` 饱食度、受伤后 `3 s` 延迟），枕木休息期间饱食度不掉；狐狸追击玩家时贴身接触扣血（测试值 `5`、冷却 `1 s`）；Boss 逼近、蓄力、回撤时贴身扣血，破绽期不扣；瀑布与洞窟的 `240` 块石头有碰撞体积；篝火前手持红串浆果长按 `E` 可烤成「烤浆果」（测试值 `1.2 s`，吃下饱食度 `+18`、生命 `+6`）。订单派送、俯视地图与小屋重低音球状烟团待后续批次。 |
| 三个进度条件 | 山顶蜜獾首胜掉钥匙，拾取后回营建屋。钳将军可提前遇见，首胜且小屋落地后才开放木舟和铁匠。出海在深海空钩持正式竿抛竿引出三头鲨（可咬船扣耐久/沉船，浅水冲撞缩短减伤），胜利获得离岛资格，Demo 到结算为止。 |
| F6 海岸测试场 | 单独打开测试场景运行。包含已有的联机原型与共享木舟、枪械、水中爬船逻辑。双进程的选物、换座和归属测试只覆盖测试场，首岛尚未接入多人组房和队友救援。 |
| 仍在规划 | 正式版 1–4 人、五岛、Steam 联机等见 PRD。第 2 岛的船网、追猎者和第 3 岛的飞天鱼竿都不在本次试玩范围内。 |

## 改动前查哪段代码

[main.tscn](../assets/岛屿/lagoon_island/main.tscn)挂载 [lagoon.gd](../assets/岛屿/lagoon_island/lagoon.gd)。它在 `_ready()` 中组装生态、探索、航行和水流，正常游玩时再创建 [island_run.gd](../assets/岛屿/lagoon_island/island_run.gd) 的 `Campaign` 实例。只看编辑器的场景树会漏掉这些组件。

| 要查的行为 | 首岛入口 | 复查路径 |
|---|---|---|
| 输入、镜头、操作提示与 OP | [输入适配](../assets/岛屿/lagoon_island/island_controls.gd) → [主流程](../assets/岛屿/lagoon_island/island_run.gd) → [HUD](../assets/岛屿/lagoon_island/island_hud.gd) / [OP 面板](../assets/岛屿/lagoon_island/island_op.gd) | [分支与手柄模拟](../tools/lagoon/island_options_check.gd)、[木舟与 OP](../tools/lagoon/boat_op_check.gd) |
| 多槽位存档、白边、拾取与投递 | [通用底层](../scripts/save/save_store.gd) → [存档状态](../assets/岛屿/lagoon_island/island_state.gd) → [选中](../assets/岛屿/lagoon_island/island_focus.gd) / [背包](../assets/岛屿/lagoon_island/shore_pack.gd) | [存档系统](../tools/lagoon/save_system_check.gd)、[拾取边界](../tools/lagoon/staging_edges_check.gd)、[交互复测](../tools/lagoon/reuse_check.gd) |
| 手枪手感、ADS、换弹与环境射击 | [手枪适配](../assets/岛屿/lagoon_island/island_sidearm.gd) → [共享特效](../scripts/prototype/shore_shot_fx.gd) / [玩家动作](../assets/角色/player.gd) / [主流程](../assets/岛屿/lagoon_island/island_run.gd) | [手枪与环境交互](../tools/lagoon/pistol_upgrade_check.gd)、[测试场枪械](../tests/shore_firearm_check.gd) |
| 采集、动物、钓鱼 | [生态](../assets/岛屿/lagoon_island/ecology.gd)、[动物](../assets/岛屿/lagoon_island/island_fauna.gd)、[抛竿与渔获](../assets/岛屿/lagoon_island/island_angling.gd) | [采集](../tools/lagoon/forage_check.gd)、[岸抛](../tools/lagoon/cast_check.gd)、[接触伤害](../tools/lagoon/fauna_contact_check.gd) |
| 营地、夜潮、Boss 破水与碰撞 | [营地](../assets/岛屿/lagoon_island/island_camp.gd)、[潮汐](../assets/岛屿/lagoon_island/island_tides.gd)、[遭遇](../assets/岛屿/lagoon_island/island_encounter.gd) | [Boss 重做](../tools/lagoon/boss_rework_check.gd)、[Boss 贴身](../tools/lagoon/boss_contact_check.gd)、[主线](../tools/lagoon/island_check.gd)、[首胜顺序](../tools/lagoon/tide_check.gd) |
| 篝火单烤与进食 | [营地](../assets/岛屿/lagoon_island/island_camp.gd)（长按计时）→ [行囊](../assets/岛屿/lagoon_island/shore_pack.gd)（原位替换）→ [生态](../assets/岛屿/lagoon_island/ecology.gd)（进食结算）；物品表在 [shore_items.gd](../scripts/prototype/shore_items.gd)，开关在 [island_features.gd](../assets/岛屿/lagoon_island/island_features.gd) | [单烤检查](../tools/lagoon/roast_check.gd) |
| 瀑布与洞窟石块碰撞 | [石块碰撞](../assets/岛屿/lagoon_island/island_rocks.gd)（由 `lagoon.gd` 挂到 `Island/Rocks`） | [石块碰撞检查](../tools/lagoon/rock_collision_check.gd)（需真实渲染） |
| 水流、演出、回营 | [溪潭](../assets/岛屿/lagoon_island/island_flow.gd)、[特效](../assets/岛屿/lagoon_island/island_effects.gd)、[音效](../assets/岛屿/lagoon_island/island_sound.gd)、[布娃娃](../assets/岛屿/lagoon_island/island_ragdoll.gd) | [演出](../tools/lagoon/staging_check.gd)、[性能](../tools/lagoon/staging_perf_check.gd) |
| 共享木舟、探索、航行与夜钓 | [木舟控制器](../scripts/vehicles/canoe.gd) → [航行](../assets/岛屿/lagoon_island/voyage.gd) / [夜钓与甲板](../assets/岛屿/lagoon_island/night_fishing.gd) / [探索](../assets/岛屿/lagoon_island/exploration.gd) | [木舟与 OP](../tools/lagoon/boat_op_check.gd)、[航行](../tools/lagoon/voyage_check.gd)、[外礁](../tools/lagoon/reef_check.gd)、[探索](../tools/lagoon/explore_check.gd) |

**存档隔离**　正常游玩通过 [SaveStore](../scripts/save/save_store.gd) 读写 `user://worlds/slot_1..3/save.json` 与 `user://worlds/index.json`（槽位 1 自动迁移旧版 `user://coconut_bay_v3.json` 且保留旧档；异常损坏或高版本自动进入只读保护）。`--fresh` 与 OP 模式（小键盘 `*` / `--op`）将 `state.path` 置空不写入正式槽位。带 `demo_check` 标记的测试场景使用独立测试路径（`island_check_v1.json`、`staging_v9.json` 或 `save_system_check_worlds`），同一测试存档的用例要串行运行。不要用清空玩家存档的办法重测。

## 怎样读测试结果

- **首岛**　[运行命令](../art_source/岛屿/交付说明.md)和[总回归脚本](../tools/lagoon/verify.ps1)配套。当前 `verify.ps1` 共含 **21 项**（在原有 12 项基础上新增 `boat_op`、`boss_rework`、`save_system`、`pistol_upgrade`、`vitals`、`fauna_contact`、`boss_contact`、`roast` 八个无头专项和 `rock_collision` 真实渲染专项）。只想跑其中几项时用 `-Only 名称,名称`（例如 `-Only boss_contact,rock_collision`），脚本会核对实际运行的数量。2026-12-17 本轮已跑通 `pistol_upgrade`、`save_system`、`boat_op`、`boss_rework`、`reuse`、`options`、`tide`、`reef`、`staging_edges`、`voyage`、`normal`、`island` 共 12 项（0 Error / 0 Warning），固定步长用于行为验证，帧率以实际渲染记录为准。2026-12-18 补跑全部 16 项与海岸回归 6 项，全部通过，见 [LOG-045](ai-log.md#log-045--2026-12-18--取舍确认文档同步与基线回归)；§07 与 §08 落地后的 18 项见 [LOG-047](ai-log.md#log-047--2026-12-18--工单-07-饱食度回血落地与-blender-mcp-注册) 与 [LOG-048](ai-log.md#log-048--2026-12-18--工单-07-08-攻击性生物碰撞伤害落地)；§09 与 §10 落地后的 20 项见 [LOG-049](ai-log.md#log-049--2026-12-18--工单-07-09-boss-碰撞统一与-10-石块碰撞落地)，§06 第一步落地后的 21 项见 [LOG-050](ai-log.md#log-050--2026-12-18--工单-07-06-篝火单烤第一步落地)。
- **专项**　岸抛、夜潮性能、演出及其边界和性能另跑。固定步长可查行为，帧率只引用实际渲染记录。第九版未复测电池模式。
- **共享逻辑**　[海岸回归](../tools/run_checks.ps1)和[双端测试](../tests/shore_lan_check.gd)独立于首岛。注意 `run_checks.ps1` 的 `-Godot` 参数当前无效（会被脚本内 `$script:godot = $null` 清空），要用环境变量 `GODOT_BIN` 指定 Godot；本机 `GODOT_BIN` 指向的路径不存在，调用前先改成实际路径。已有[房主](../art_source/岛屿/第九版实机/交互复测/lan_host.txt)和[访客](../art_source/岛屿/第九版实机/交互复测/lan_guest.txt)日志，未覆盖跨机器延迟。[12 月 7 日基线](test_baseline.md)供历史对照。
- **试玩**　自动化用例能证明对应条件下的结果。玩家报告的问题、舒适度和最终验收以工单反馈为准。

## 文档索引

| 需要查什么 | 读哪些文件 |
|---|---|
| 单机规则与实现 | [PRD](../PRD.md) 开头的第九版和第八版保留规则，[Design](../design.md) §4.15–4.17。更早条目与目标架构按标注使用。 |
| 版本演进 | [工单 02 美术](工单_02_潟湖岛美术.md) → [03 洞湖与生态](工单_03_潟湖岛洞湖与生态.md) → [04 第七版](工单_04_椰影湾Demo交互与营地.md) → [05 第八版](工单_05_椰影湾水域生态与自然遭遇.md) → [06 第九版](工单_06_椰影湾演出与交互反馈.md)。[07 试玩反馈](工单_07_椰影湾试玩反馈与下一轮调整.md)为需求记录，不代表已交付新版。选型编号只在各自工单内有效。 |
| 地图与美术 | [场景流程](岛屿场景优化流程.md)、[已批准的七条探索路线](潟湖岛探索设计_待审批.md)、[早期椰影岛素材](../assets/岛屿/椰影岛/README.md)、[模型规范](小型动物模型规范.md)、[调色板](stylized_palette.md)、[自动生成的资产审计](asset_quality_audit.md)。 |
| 后续设计 | [长期任务池](task.md)、[动物动作](长期优化计划.md)、[改件计划](长期优化计划_枪械改件与改件技能.md)、[飞天鱼竿](长期优化计划_飞天鱼竿.md)、[剧情研讨](../narrative_and_faust_analysis.html)。提案和任务优先级不代表当期排期。 |
| 历史和模板 | [每日任务](daily_task/)、[按日期归档的 Dev](dev-xianyan/)、[xianyan 日志](ai-log-xianyan/)、[haye 日志](ai-log-haye/)、[通用模板](../docs_prompt/README.md)。查过去的决定时再展开。 |
