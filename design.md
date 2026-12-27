# 《如何开船》— 技术与系统设计文档（Design）

> **接手当前工程**　先看[开发索引](docs/dev.md)与[工单 08](docs/工单_08_椰影湾战斗演出与系统调整.md)。第十版基线见 §4.19–4.20，各批实现进度见 [§4.21](#421-工单-08-实现边界)。多人目标与单机实现分开验收。

## 0. 文档元信息

| 项目 | 说明 |
|---|---|
| 版本 / 状态 | 第十版见 §4.19–4.20，工单 08 实施方案见 §4.21，当前存档为 v14 |
| 依据 | [PRD v0.2.38](<PRD.md>)、[长期优化计划 v0.3](<docs/长期优化计划.md>)、[飞天鱼竿计划](<docs/长期优化计划_飞天鱼竿.md>)、[12 月 8 日鱼竿任务书](docs/daily_task/daily_task_2026-12-08.md)、[Design 模板](<docs_prompt/02-design.md>)。 |
| 环境 | Windows；Godot 4.7.x、带类型标注的 GDScript、房主权威。测试期用 ENet 局域网直连，正式版目标 Steam P2P。具体插件、导出模板组合以两机实测为准。 |
| 深度 | M0–M2：第一岛公开 Demo 可拆任务；M3：第二岛内部验证后才扩岛；M4：终战与移动观感打磨；M5：发布回归。正式版目标五岛、1–4 人、简中/英文、键鼠/手柄。 |

**首岛的三种奖励不能互相代发：** 陆上精英蜜獾首胜掉钥匙（升级道具），不直接改营地等级；钳将军给船，不开下一岛；外海遭遇的夺命三头鲨给离岛资格，不升级营地。第二岛起复用「岛上精英 → 营地升级；水上 Boss → 前往下一关」结构，不复制第一岛的领枪、领船奖励；第五岛不再升营地。

## 1. 整体架构设计

采用**场景组件 + 房主领域系统 + 局部状态机**。单人与房主运行同一套规则；客户端发意图，不上报“我已命中/已获得奖励”。菜单、HUD、音效都是结果的观察者。全局只保留 Steam 会话与用户设置，不使用全局事件总线承载玩法。

```text
res://
├─ scenes/       # session、islands、actors、vehicles、camp、ui、tests（拟建）
├─ scripts/      # net、world、economy、progress、combat、persistence
├─ resources/    # 岛屿规则、物种、配方、装备、技能、翻译键
├─ autoloads/    # SteamSession、UserSettings
├─ assets/       # 保留现有角色、岛屿、水、船、动物与预览场景
└─ addons/       # 验证后锁版的 Steam 接入
```

这是目标目录，不要求搬迁原型。[工程配置](project.godot)已声明 4.7 / Forward Plus；优先把现有角色、船与动物模型作为表现子树复用，预览场景不负责权威结算。

| 模块（房主侧，除非注明） | 职责与对外边界 |
|---|---|
| Session / CommandRouter | 测试场地通过 F1 创建或加入局域网房间，输入房主 IP，使用 UDP 7000，最多 4 人。正式版目标 Steam 邀请。会话模块负责身份到角色的映射、命令排序与拒绝原因。 正式版 Demo 在大厅组队后开局，不承诺中途加入或房主迁移。 |
| World / Encounter | 加载岛、划分岸滩/浅海/深海/港线；接受召唤请求，维护遭遇实例、阶段和重试资格。生态刷新由房主选点。 |
| Harvest / Economy | 竿具与水域筛选、上钩搏斗、陆猎、偷取、渔获归属、卸港、打包、商店。产出写账，不从模型数量推算库存。 |
| Progress / Camp | 解析首胜奖励；向导结款、隐藏任务、营地道具使用、个人领枪、船权与离岛各自校验。过场、成就只订阅已提交事件。 |
| Vehicle / Combat | 房主模拟浮力、座位、转向、炮位、碰撞、部位判定、技能与倒地；返回战斗结果，不直接改钱包。 |
| Presentation（各端） | 徒步与甲板走动默认第一人称、驾驶默认第三人称，均可按 `V` 切换。按输入设备显示动作提示，出港前显示配方缺料及来源。 |
| Save / Replication | 从已提交状态生成房主存档、客户端快照/增量；访客不是世界存档作者。 |

## 2. 场景树与节点设计

### 当前单机入口

[main.tscn](assets/岛屿/lagoon_island/main.tscn) 引用打包地图 `lagoon.scn` 和 [lagoon.gd](assets/岛屿/lagoon_island/lagoon.gd)。正常游玩时 `_ready()` 创建 [Campaign](assets/岛屿/lagoon_island/island_run.gd) 并调用 `setup()`。从 `_unhandled_input()` 跟到 `controls.adapt_event()`，再查主流程的按键分支。巡游、自检和截图走独立分支。F5 首岛不启动海岸测试场的联机房间。

### 2.1 主场景（目标结构）

```text
GameRoot (Node)
├─ SessionController           # 装配依赖；主菜单 → 大厅 → 世界 → 结算
├─ World (Node3D)
│  ├─ IslandRoot               # 营地、向导、地形、水域、港线、刷新区、礁槽
│  ├─ Actors / Vehicles        # 玩家、动物、遭遇实体；按稳定实体 ID 查找
│  └─ LocalView                # 本机输入、镜头、声音；不参与结算
├─ Systems                     # CommandRouter、各权威模块、复制与存档适配器
└─ UI (CanvasLayer)            # HUD、对话、配方、商店、装备、结算、改键
```

### 2.2 核心预制体（名称为设计接口）

| 场景 / 根节点 | 脚本 | 关键子节点与职责 |
|---|---|---|
| Player / CharacterBody3D | player_actor.gd | InteractionSensor、PlayerInventory、EquipStateMachine、PlayerVitals、PlayerSwim、SkillSlots[2]、相机挂点；控制分离于角色外观，死亡后解绑输入。物品与动作细节见 §4。 |
| MeleeWeapon / Node3D | melee_weapon.gd | 世界模型、第一人称视图模型、正交相机物品栏图标、动作模组（小刀刺/球棍挥/木棍）；命中窗口由 AnimationPlayer 驱动。 |
| FirearmWeapon / Node3D | firearm_weapon.gd | 手枪/步枪/狙击枪：`view_model`、`world_model`、共用 `albedo` 与正交相机物品栏图标（`pistol/rifle/sniper.png`）；统一挂点 `MuzzleSocket`、`GripSocket`、`OffhandSocket`（长枪）与狙击 `ScopeCamera`；本地驱动枪口火光、后坐力微抬、准星扩散与换弹动画，射击命中与扣弹走房主权威。装备改件后按 `FirearmDef + 改件 + 熟练度` 重算手感参数，伤害与命中不变。 |
| BearBlacksmith / Node3D | bear_blacksmith.gd | 熊铁匠：一级小屋建成且首胜钳将军后开放，与兔子向导分开。用点数卖枪、切换改件、展示改件技能；面板 = 上方 `SubViewport` 枪模型（顺时针旋转 + 上下浮动 + 选中改件的挂载件）+ 下方灰底单选改件栏（再点一次清空槽位）；不参与战斗结算。 |
| UnlockToken / Area3D | unlock_token.gd | 首杀悬浮凭证：直接复用该改件的 `world_model` 与 `WorldItem` 高亮、提示锚点、拾取区，但 `grants_inventory=false`；TTL `60s` 自动淡出回收；拾取只发一次 `mod_picked` 确认事件并移除，不写 `ItemData` / `InventorySlot`。 |
| Camp / Node3D | camp.gd | Seat[4]、CraftStation、UpgradeZone、领取点、AnimationPlayer；等级决定篝火/小屋等设施，不由动画发放奖励。 |
| GuideRabbit / CharacterBody3D | guide_rabbit.gd | 对话区、名牌、商兑菜单；与普通兔不同实体 ID，建议不可攻击、不可计入兔子隐藏任务。每人独立对话。 |
| FishingZone / Area3D | fishing_zone.gd | 水域标签、钓点、捕获表；木杆专用目标与正式鱼竿分表，深海召唤不属于普通掉落表。 |
| Wildlife / CharacterBody3D | wildlife.gd | 感知、待机游荡、分物种移动动画模板（虾/蟹/兔/狐狸）、逃逸/偷取、狐狸捕食/蛰伏/叼取、死亡产出、尸体/掉落物拾取区、领地；普通蜜獾独立物种配置；海胆、海蜇按小型物种配置。蚌类暂用可采集的 Area3D。 |
| EncounterActor / CharacterBody3D | encounter_actor.gd | 部位受击区、预警动作、阶段控制器。蜜獾精英、巨蟹、三头鲨独立配置；仅遭遇实例能产出首胜。 |
| Boat / RigidBody3D | boat.gd | 舵位、炮位、船仓、弹射点、重召计时；模型与浮力体分开。个人载具复用座位/召唤接口。 |
| Canoe / RigidBody3D | canoe.gd | 木舟外壳、甲板碰撞、6 个浮力采样点、船尾居中的划桨位、左右两支桨和登船点。双手跟随各自桨柄，转向时外侧桨的动作幅度较大。划桨位占用时启用独立碰撞，乘客通过移动平台碰撞随船。 |
| Surfboard / RigidBody3D | surfboard.gd | 读取房主水域标签；浅海航行 → 深海越界沉没 → 解除骑乘并进入个人载具冷却。 |
| ReviveBody / Node3D | revive_body.gd | 拾取区、炮位挂点、预测弧线；表现随角色死亡序号创建/销毁，不把尸体刚体当权威状态。 |
| WorldItem / Area3D | world_item.gd | 拾取区、世界模型（引用 `ItemData.world_model`）、描边高亮、提示锚点；销毁只发事件，不掉落副本。 |
| 普通动物掉落 | shore_pack.gd / shore_wildlife.gd | 一次死亡可生成多个独立物件。单机逐件入栏及存档，联机测试场按每件的 token 仲裁。 |
| School / Area3D（岛二） | school.gd | 鱼群体积与群 ID；网区检测整群入网，不同步每根网绳。 |
| WildlifeSpawn / Marker3D | wildlife_spawn.gd | 物种、比例及 Boss 配置。常规物种把标记作为模板，Boss 与海胆使用各自的位置。 |
| WildlifeHabitat / Area3D | wildlife_habitat.gd | `Grass`、`Beach` 的投影多边形、容量和刷新间隔。房主在区域内选地面位置。 |
| WaterZone / Area3D | water_zone_area.gd | 从 `CollisionPolygon3D` 读取编辑器多边形，控制鱼池、泳耗和水面底色。测试岛用海岸 10 米浅水带，外海默认深水。 |
| 活体渔获 / Node3D | shore_wildlife.gd | 活体 ID、原钓手、血量、受击区及普通活体拾取区；按虾直行/蟹横移驱动步足摆动模板。死亡转为一个世界掉落。 |
| StaticProp / Node3D | — | 篝火、木杆架、陈列台、稻草靶、路牌作为场景实例；交互脚本通过导出引用获取，不在运行时重复创建。 |

## 3. 核心状态机与数据流

### 3.1 首岛从新档到离岛

| 顺序与玩家动作 | 房主检查 → 唯一结果 | 失败/重复路径 |
|---|---|---|
| ① 篝火取木杆，到岸滩钓蟹、虾类；陆地也可找配料 | 按竿具、区域及目标白名单生成捕获，0 级可加工基础单品，白耳朵接到后才加点。测试原型允许木杆验证有饵深水鱼闭环，主线鲨鱼仍用正式竿具。 | 错误水域给出可捕目标和去处，基础配方可在岸上完成。 |
| ② 选择枕木上的装备，前往山顶 | 装备独立结算。精英蜜獾开局巡游，玩家进入可见领地后开战。 | 向导与隐藏任务均不设挑战门槛。首胜前失败可再上山。 |
| ③ 击倒山顶蜜獾 | 首胜记录击倒并生成一把实体钥匙，拾取后才能回营升级。 | 读档保留落地或持有状态。普通蜜獾不发钥匙。 |
| ④ 在营地使用钥匙 | 检查等级、道具及非战斗状态。吊装期间玩家照常行动，落地时只移开地基内的占位者。提交升级后保存，解锁 1 级小屋、正式鱼竿、简易厨房。 | 无钥匙/战斗中只提示；吊装无伤。升级事务可恢复，重复使用不再扣物。 |
| ⑤ 1 级营地每人免费领一把手枪；可用点数买冲浪板；内陆开始刷普通蜜獾 | 手枪按房主世界 × 玩家 ID 记领，冲浪板以营地等级开放购买，不检查钳将军首胜。普通蜜獾血量略低于 Boss。 | 领枪不重复；未购板仍可在沙滩打钳将军。 |
| ⑥ 首夜起可在湖岸遇到钳将军，也可在一级屋外买印引出 | 自然出现先中立，成功用印直接开战。首胜记资格与凭证，一级小屋建成且首胜后授予木舟并开放铁匠。 | 可在步骤②至⑤之前首胜。自然战天亮结束，主动战可跨天。复战不再发首胜奖励。 |
| ⑦ 驾船进入外海深水区自动遇到夺命三头鲨 | 全队先见水面预警再开战，无需另购鲨鱼召唤物；击败后房主提交离岛资格。 | 一次进入只生成一只，超时撤退后重入可再战，不回滚装备。公开 Demo 在离岛结算收束；完整构建才加载第二岛。 |

上述顺序是玩家体验路径，不代表每一步都要加隐藏进度锁。后续岛由 `IslandDef` 分别指定升级精英、水上守关者及目的地；离岛事件只读取资格，不调用营地升级。营地等级、已购装备跨岛保留。

### 3.2 局内状态与反馈

- **会话：** 启动 → 主菜单 → 大厅（单人可直开）→ 加载房主世界 → 游玩 → 离岛结算 → 下一岛/结束。联机打开菜单不暂停房主模拟；房主退出则结束会话，重开取最后成功存档。
- **战斗：** 蜜獾精英接近撕咬 → 半血蓄力 → 原地旋转放刺 → 硬直；0 级近战武器在旋转后硬直反击。钳将军抬钳 → 砸空 → 关节暴露 → 恢复；礁槽可额外延长暴露，但不要求船。三头鲨共享总血量，分头冲撞/喷流/侧袭，浅水压缩冲撞距离。单人可停船换炮位或用个人武器，不要求同时占两席。
- **经济：** 原料入库 → 核对配方 → 同次提交扣料和加点；鱼肉 10、兽肉 12、拼盒 28 为测试初值，不是木杆钓物定价。小型动物击杀后拾取整尸，中型以上按掉落表生成独立物品，二者都由房主裁决归属。缺料显示来源；单品即时卖，不排队、不配送。商店有未解锁/可购买/已拥有三态，代际资格来自对应精英，点数不能越代。精英首胜奖励可与选配资格并存，不默认额外发一把枪；改件不售卖——基础改件随枪附送、专属改件随首杀直接获得，首杀同时写资格并生成悬浮凭证，拾取只做确认。
- **倒地：** 存活 → 倒地计时 → 被拾起 → 手投/装炮 → 命中则安全点默认生命复活，落空则等原计时回营。超时、沉船、投出竞态以同一死亡序号裁决；单人直接走计时路径，不扣点。
- **技能：** 营地内按 `K` 配置加速跑和短冲刺，离营锁定。`Shift` 按住即跑，无冷却。`Ctrl` 冲刺后独立冷却 1.48 秒。大型载具弹射和自爆走载具技能入口；小型载具、手操武器只留扩展槽。自爆和毁船不能各发一次伤害。
- **海岸测试场木舟**　码头按 `E` 登船 → 对准船尾座位按 `E` 坐下 → `W` 前进、`S` 全速后退、`A/D` 转向 → `E` 起身 → 靠泊停稳后按 `E` 返回码头。乘客在甲板自由行动，随船体加速和转向。房主模拟，客户端插值。
- **游泳：** 入水 → 10 秒体力开始消耗 → 空格跳起后下沉，水中可反复跳（0.3 秒 CD）→ 贴生物/船体借力跳（同实体 0.5 秒、全局 0.25 秒）→ 上岸/上船恢复；体力耗尽发溺水死亡，单人第三人称布娃娃 4 秒后回营，多人留布娃娃接口。
- **第二岛：** 空闲 → 放网 → 掠过鱼群 → 收网入本船仓。单船载量越阈 → 血迹/鱼群散开预警 → 尾浪追击；保货越港线结束追击但不自动卸货，抛货扣本船货换脱身窗口，诱入礁槽可猎杀。首杀开同代选配，复杀产高价食材，仍须返港出售。第一岛不装配船网与追击系统，也不显示对应 HUD。

### 3.3 通信契约

子节点发信号给父级，父级调用指定组件；跨域变更由 SessionController 装配的命令处理器协调。下列为接口签名，不是实现代码。`StringName` 表示配置 ID，网络与存档映射为稳定字符串。

| 契约与参数 | 发送 → 接收 | 语义 |
|---|---|---|
| `request(cmd_id: String, actor_id: String, verb: StringName, args: Dictionary)` | 输入/交互 → 房主路由 | 按 verb 校验参数、身份、距离、座位、冷却；actor 必须与连接身份匹配。拒绝回同一 cmd_id 及本地化原因键。 |
| `ledger_committed(tx_id: String, revision: int, delta: Dictionary)` | 房主交易 → 复制、HUD、保存 | 扣料、加点、转移、发权作为整体提交；客户端按版本应用，不靠 HUD 回调写账。 |
| `encounter_changed(instance_id: String, kind: StringName, phase: StringName, tick: int)` | 遭遇 → 复制、音画、计时 UI | 召唤、预警、开战、撤退、胜利；只有房主胜利事务读首胜表。 |
| `mod_unlocked(tx_id: String, weapon_id: StringName, mod_id: StringName, source: StringName)` | 首杀事务 → 复制、HUD、熊铁匠 | 队伍资格与首胜同事务提交；熊铁匠面板据此刷新。`source=first_clear` 时 `UnlockToken` 已在同一事务生成；该改件的技能随所有权自动生效，不单独发资格；横幅不在此事件弹出。 |
| `mod_picked(tx_id: String, token_id: String, actor_id: String)` | 凭证 → 复制、HUD | 资格早已存在，本事件只做确认演出：全队横幅一次并移除世界实体；重连、重载不重放。 |
| `mastery_changed(actor_id: String, weapon_id: StringName, counter: int, rank: int)` | 房主 → 该玩家 HUD、武器面板 | 只影响该玩家的手感参数；不写伤害、不代替代数、不广播全队。 |
| `camp_transition(tx_id: String, level: int, phase: StringName, tick: int)` | 营地 → 座位/演出/复制 | 准备、砸落、完成；相同事务不再播放或发奖。 |
| `revive_resolved(death_id: String, actor_id: String, position: Vector3, hit: bool)` | 战斗 → 玩家/表现 | 命中时房主一次裁决伤害和复活；未命中不据此创建角色。 |
| `world_snapshot(tick: int, revision: int, entities: Array)` | 房主 → 客户端 | 载具位置/速度按快照插值，关键事务可靠有序；丢位置包不重放交易。 |

## 4. 玩家物品、交互与动作系统设计

### 4.1 数据结构与可扩展性（GDScript + Custom Resource）

* **`ItemData`（自定义 Resource）**：
  * `item_id: StringName`（稳定 ID，用于存档与联机同步）
  * `hold_category: HoldCategory`（枚举：`UNARMED / ONE_HAND_SMALL / ONE_HAND_MELEE / TWO_HAND_LONG / PISTOL / TWO_HAND_CARRY`，预留扩展）
  * `max_stack: int = 1`（当前食物统一填 `1`，后期改数值即可开启堆叠）
  * `heal_amount: float` / `hunger_restore: float`（食物属性，后期配表）
  * `can_drop: bool = true`
  * `world_model: PackedScene`（地面掉落与队友可见的世界模型，必须与贴图配套交付）
  * `view_model: PackedScene`（第一人称手持视图模型，与 `world_model` 共用贴图与配色）
  * `icon: Texture2D`（快捷栏与商店图标；近战武器与枪械均用现有正交相机渲染，外观必须与模型一致）
  * `albedo: Texture2D`（该物品的贴图；两个模型的内嵌材质引用同一份，不另存第二套）
  * `lod_model: PackedScene`（可选低模，轮廓与比例须与主模型一致）
* **`PlayerInventory`（组件，挂于玩家节点下）**：
  * `slot_capacity: int = 4`（动态数组 `slots: Array[InventorySlot]`，通过 `resize_capacity(new_cap: int)` 支持后期道具/升级扩容，严禁在 UI 或输入层硬编码 `4`）。
  * `active_slot_index: int = -1`（`-1` 表示空手；按当前已激活的槽位键时，直接置回 `-1` 实现同键收起）。
  * `overflow_held_item: InventorySlot = null`（用于 **B3 满栏临时手持**；当 `overflow_held_item != null` 时，切换槽位或收起会自动触发 `drop_overflow_item()` 将其丢弃在玩家面前）。
  * `carry_entity: Node = null`（用于 **B5 双手搬运**，独立于快捷栏；进入搬运时暂存 `prev_slot_index`，放下后恢复）。

**动物同样按 ID 绑定资源。** `SpeciesDef` 带 `tier`、`world_model`、`albedo`、`icon`、`motion_template`（移动动画模板）、`limb_nodes` / `mouth_socket`、`corpse_item_id` 与 `loot_table`、`behavior_params`（感知/扑杀/蛰伏半径、消化时长与转向/起停参数，见 §5、§6）；小型物种只配尸体道具，中型以上只配掉落表；生态实例、尸体与掉落物共用同一个 `world_model`，不单独为拾取再做一份模型。模型或贴图缺失时，由 §5 的 `AssetBinding` 提供占位体并登记进缺失清单，不静默显示纯白。

### 4.2 交互检测与高亮（`InteractionSensor`）

* 第一人称相机发射射线（`RayCast3D`），检测 `Interactable` 层。
* 命中多个重叠碰撞体时，按“准心夹角最小 → 距离最近”选出唯一 `focused_target`。
* 目标切换时，通过信号通知目标节点的描边/高亮组件（Outline Shader 或 Overlay Material）开关高亮，并更新 HUD 准心提示文本（如 `[E] 拾取木杆` / `[E] 交谈`）。

### 4.3 动作状态机与视角分离

* **输入覆盖策略**：`EquipStateMachine` 记录 `target_slot_index`。快速连续切换（如 `2 → 3 → 1`）时，仅刷新 `target_slot_index` 并中断当前切出/切入动画，直接向最终目标过渡，不建立动画队列。
* **拾取拉伸表现**：通过局部手部骨骼/节点缩放或 Tween 实现“手部变形拉伸拾取”，不依赖按物品定制的拾取动画资产。
* **第一 / 第三人称表现**：
  * 第一人称手臂挂于相机视图模型节点，由移动速度驱动水平正弦摆动（行走小幅、奔跑大幅）。
  * 第三人称/队友可见模型使用 `AnimationTree` 上下半身混合（UpperBody Mask 维持 `hold_category` 对应持姿与使用/进食动作，LowerBody 播放移动混合树）。
* **效果同步**：近战命中框（Hitbox）开关与进食结算（`consume_commit`）均通过 `AnimationPlayer` 的 **Call Method Track** 在指定帧触发；动作被中断时未走到该帧即自动取消，不做额外回滚。
* **近战动作模组**：小刀（刺）、球棍（挥）、木棍（动作待调）各自一套持握、攻击、收回动画；第一/第三人称共用时间轴，命中窗口与伤害帧绑定。

### 4.4 生存数值与载具输入上下文

* **`PlayerVitals`（组件）**：维护 `health`、`hunger` 与 `water_stamina`（入水 10 秒，仅按水中时间消耗，暂不做 HUD）；由房主权威结算进食恢复、饥饿衰减与溺水死亡，通过带类型信号通知本地 HUD 刷新。
* **输入上下文切换（`InputContext`）**：
  * `ON_FOOT` / `PASSENGER`：快捷栏数字键、滚轮、手柄切槽生效；主动技能键独立响应。
  * `HELM_DRIVER`（掌舵）：自动记录 `prev_slot_index` 并将手持状态置为空手；锁定切槽输入；HUD 发出 `hide_hotbar` 信号隐去快捷物品栏，切换显示操船、开炮与载具技能键位提示。离舵后恢复 `prev_slot_index` 并重新显示快捷栏。

### 4.5 联机权威与同步边界

* **拾取仲裁**：客户端按 `E` 时向房主发送带世界物品标识的拾取请求。房主校验物品是否存在、距离、遮挡与容量，成功后移除世界实体并同步快捷栏或临时手持状态。同一标识只能拾取一次。
* **逐件拾取**　一次按键只提交当前目标。成功则移除该件，其余部分保留。满栏时沿用允许丢弃物品的临时手持规则。
* **丢弃仲裁**：`drop_item`（`Q`）携带当前手持物类型向房主请求。房主以库存、`can_drop`、动作状态和身前地面为准，生成带唯一标识的常驻地面物品，并在同一状态快照清空原槽位或临时手持位。客户端根据房主快照显示或移除地面物品。地上的专属武器和木杆继续占用原陈列库存。
* **进食**：进食生效帧由本地动画触发请求，房主校验持有的食物后扣减槽位并结算 `PlayerVitals`，同步动作状态给其余客户端播放。
* **存档边界**：仅持久化 `slot_capacity` 与各槽位内的 `item_id`、数量等稳定数据；临时手持物（`overflow_held_item`）与双手搬运状态不直接写为节点引用。

### 4.6 枪械射击、类《无畏契约》小偏移后坐力与急停机制（v0.14）

* **持姿与挂点规范**：手枪归入 `HoldCategory.PISTOL`，步枪与狙击枪归入 `HoldCategory.TWO_HAND_LONG`。三把枪均交付 `view_model` 与 `world_model`（共用同一 `albedo` 贴图），统一预留 `MuzzleSocket`、`GripSocket`、`OffhandSocket`（长枪）及狙击 `ScopeCamera` 参考点；物品栏图标由现有正交相机渲染至 `assets/UI/item_icons/{pistol,rifle,sniper}.png` 并注册进 `shore_items.gd` 与 `shore_hotbar.gd`。
* **急停收敛与散布模型**：
  * 角色水平速度 `< 0.6 m/s` 且落地时视作静止/急停状态，当前散布角以 `counter_strafe_recover_sec`（`0.12–0.18s`）线性/指数收敛回 `base_spread_deg`（手枪 `0.15°`、步枪 `0.08°`、狙击开镜 `0.02°`）；移动或滞空时按 `move_spread_deg`（`1.80° / 3.20° / 6.50°`）实时放大散布，并同步驱动动态准星外扩。
* **小偏移可控后坐力曲线**：
  * 每次射击累加 `recoil_pitch`（纵向温和线性上抬：手枪 `+0.65°`、步枪前 3 发 `+0.45°` / 后续 `+0.60°`、狙击 `+2.20°` 视觉上跳）与严格收敛的 `recoil_yaw`（横向小区间随机：手枪 `±0.15°`、步枪前 3 发 `±0.10°` / 后续 `±0.35°`、狙击 `±0.05°`），总偏移受 `max_recoil_deg`（`2.40° / 3.60° / 2.20°`）封顶，避免扫射失控。
  * 停火后经 `recoil_reset_sec`（`0.22 / 0.30 / 0.45s`）平滑回正；狙击枪在拉栓冷却（`1.33s`）期间自动完成回正。
* **换弹与瞄准（ADS）**：
  * 按 `R` 触发换弹，切槽或触发高优先级交互时打断换弹且不补弹匣；步枪右键 `1.2×` 微缩散布，狙击枪右键 `2.5× / 4.5×` 开镜并预留瞬镜判定窗口。
* **房主权威与客户端手感边界**：
  * 客户端本地即时响应开火音效、枪口火光、拉栓/换弹动画、视角微抬与动态准星反馈；
  * 客户端向房主发送 `fire_weapon(cmd_id, weapon_id, muzzle_origin, aim_dir, ads_state, client_tick)` 意图；房主校验持枪状态、弹匣余弹、射速冷却、换弹锁与最大角度合理性后，在房主物理世界执行射线与部位（弱点/爆头）命中判定、扣弹与伤害结算，广播弹道/受击与弹药同步事件，杜绝客户端自报必中或绕过射速限制。

### 4.7 枪械升级、改件、改件技能与熟练度（v0.15）

**成长四层与权威边界。** 与 PRD §6 一一对应：代数决定 `tier_cap`（纵向上限）、点数决定可购买枪械（横向）、首杀决定可解锁的改件（含其技能）（限定）、熟练度按玩家自身记录提升手感。点数不卖改件；改件与改件技能都不占玩家技能槽；伤害、扣弹与命中始终由房主裁决。

**改件所有权与槽位。** 每把枪固定 1 槽（`mod_slot_count = 1`）。基础改件随购买该枪一次性写入队伍 `owned_mods`；专属改件随首杀直接写入。改件不售卖、不进背包、不进 `ItemData`；`equipped_mods: Dictionary[weapon_id → mod_id]` 每枪最多 1 项，装拆只写 `PlayerRecord`，不改世界账本。

**熊铁匠与界面。** `BearBlacksmith` 在一级小屋落地且已首胜钳将军后开放。面板由 `SubViewport` 的 3D 展示区（枪 `world_model` 顺时针约 `15°/s`、正弦上下浮动 ±`0.04m`、周期 `3.6s`）与 2D 改件单选栏组成：默认灰色格子、选中格背景与边框高亮、图标 ×`1.1`、右下角绿色 `√`；再点一次已选中的改件即卸下（允许空槽）；选中时按 `attach_socket` 在枪模型上显示该改件的挂载件（未配 `attach_model` 则只改数值、不显示）。点击即装配，切换不耗点数；战斗与掌舵中拒绝打开或换装。面板只读 `entitlements` / `owned_mods`、写 `PlayerRecord`。

**首杀解锁状态机。** `encounter_won(first_clear)` → 同一事务写 `first_clears`；若配了 `first_clear_mod_unlock_id`，写 `owned_mods` 并生成 `UnlockToken`（`grants_inventory=false`，TTL `60s`）；随后广播 `mod_unlocked`。`token_pickup` 由房主校验后移除实体、广播 `mod_picked`，HUD 一次全队横幅。**拾取、超时回收、从未拾取都不回滚资格**；熊铁匠面板以 `NEW` 标记兜底。

**改件技能（Demo 实装破裂钳）。** 技能挂在改件上（`WeaponModDef.weapon_skill_id`，每件最多 1 个），装备即生效、卸下失效；技能键独立、冷却制、不耗点数；客户端预测表现，房主校验冷却与效果。Demo 只实装破裂钳的「潮印」（旧稿暂称「破甲射击」，见 §4.15），其余改件只留字段；技能不占玩家两个主动槽。

**熟练度（每名玩家各自）。** 每把枪 2–3 个里程碑，计数器按玩家记录：爆头、瞬镜命中、急停命中、连杀。达标自动提升并写 `PlayerRecord.mastery`，奖励只作用于 `base_spread_deg`、`counter_strafe_recover_sec`、`recoil_reset_sec`、`ads_zoom_levels`、`reload_sec` 这些手感项，**不加 `base_damage`**；加成有上限，与改件叠加后仍受 `max_recoil_deg` 等上限约束。熟练度不消耗点数、不占技能槽、不广播全队。

**数值组合顺序。** 最终参数 = `FirearmDef` 基础值 → 熟练度手感加成 → 改件 `stat_deltas` / `drawback_deltas` → 改件技能的限时效果，逐项 clamp 到配置上下限；计算在房主完成并随装备快照下发，客户端用同一份配置本地重算准星表现，避免双端手感分叉。

**Demo 边界。** 破裂钳及其「潮印」技能、熊铁匠界面进 Demo；其余改件的 `weapon_skill_id` 只留接口。

### 4.8 钓鱼竿钩取与拉拽（v0.17 方案，见 T-48）

**状态机分叉。** 复用 [fishing_phases.gd](scripts/prototype/fishing_phases.gd) 的 `IDLE → WINDUP → FLIGHT`，之后分两条路：
- **钓鱼路径（不变）：** 浮漂落水 → `WAITING → BITE → REELING`，产出渔获。
- **钩取路径（新增）：** 浮漂在飞行中或落点 `0.5 s` 内与目标 `Hurtbox` 相交 → `HOOKED`；玩家收杆 → `PULLING` → `LANDED`。钩中后不再进入 `WAITING/BITE`，不消耗鱼饵，也不触发咬钩计时。

**数据。** `RodDef` 扩展钩取字段（下表 `FishingRodDef` 仅作字段组说明，不单独新建资源）：`hook_range`、`hook_pull_sec_small / mid / large`、`hook_max_tier`、`can_hook_teammate`、`hook_cooldown`（默认 `0`，暂不启用）、`hook_requires_water`（默认 `false`）、`hook_landing_layers`（默认 `GROUND_LAYER`）。目标筛选复用 `SpeciesDef.tier` 与 `is_boss`：Boss 直接拒绝，尸体/掉落物不在 `Hurtbox` 层，自然排除。运行期只记录 `hook_target_rid`、`hook_start`、`hook_end`、`hook_started_at`，不写存档。

**拉拽。** 房主计算二次贝塞尔：起点为钩中时目标位置，控制点为中点抬高 `1.2 m`，终点为玩家身前 `1.2 m` 的落点。落点用 `hook_landing_layers` 向下射线找地：找不到（深水/水面、帆船、木舟甲板、陡坡法线 `y < 0.65`、地形外）时**目标就地释放**，不强行吸附、不传送到玩家脚下。每物理帧推进归一化 `t`，直接写目标 `global_position` 并清速度与朝向外的分量；结束时按体型给 `stagger_sec`（敌对 `0.6 s`，已定）。全程不结算伤害、不改掉落。木舟甲板在 `BOAT_LAYER = 1<<7`，默认不计入落点层，所以船上的救援会释放；以后要支持船上救人再调 `hook_landing_layers`。

**表现。** 客户端按事件本地插值（目标 ID、起点、终点、时长），不逐帧同步轨迹；鱼线复用 [fishing_line.gd](scripts/prototype/fishing_line.gd) 的线段，竿身弯曲复用现有持竿姿态；目标挣扎复用 `wildlife_motion` 的相位。

**权威与边界。**
- 客户端发 `hook_request(rod_slot, aim_dir, client_time)`；房主校验持竿、距离 ≤ `hook_range`、遮挡、目标存活、`is_boss == false`、目标未被他人钩中。
- 同一目标只授先到者，失败回 `hook_rejected(reason)`；客户端据此播放空线/弹开提示。
- 目标死亡、离场、超距、玩家取消 → `hook_released`，房主恢复目标 AI 状态。
- 队友：先取消其钓鱼/进食状态，再进入 `PULLING`；不改武器、快捷栏与库存。**可用于救援**：站岸上把落水/溺水队友拉上岸，被钩期间不重置溺水计时，落岸后按原规则恢复体力；拉拽落点仍走 `hook_landing_layers`，找不到地面则释放（因此船上救援暂不成立）。
- 存档不写钩取状态；重连后按目标当前位置重建，不恢复拉拽。

### 4.9 飞天鱼竿（预留，v0.17）

**只定义接口，不实现。** 概念、规则与数值见[《长期优化计划书 · 飞天鱼竿》](docs/长期优化计划_飞天鱼竿.md)；第 3 岛白盒后再拆任务，不进入第一岛 Demo。

- **`FlyingRodDef`（Resource）：** `flight_distance`、`flight_height`、`flight_sec`、`hover_sec`、`scan_radius`、`scan_interval`、`max_hooks`、`tether_radius`、`radius_scale`、`immobilize_hooks`、`pinned_radius`、`max_rods`、`cooldown_sec`、`affects_players: bool`、`boss_immune: bool`。
- **运行期：** `FlyingRod`（`Node3D` 锚点）+ `HookLauncher`（计时索敌）+ `TetherState`（`anchor`、`target_id`、`radius`）；房主每物理帧对目标做球形约束（越界 clamp 并清径向速度），客户端只按锚点/目标/半径表现线段。
- **同步与性能：** 不逐帧同步绳顶点；锚点与钩索列表走低频状态，线段客户端插值；上限 3 竿 × 3 钩，远处降频。
- **数据边界：** 竿体归属投出者，束缚对全队生效；不写长期存档，只记 `quest_items` 中的持有状态。

### 4.10 潟湖岛洞湖、生境与采食（v0.21）

**地图与水体**　[主场景](assets/岛屿/lagoon_island/main.tscn)加载离线打包的 `lagoon.scn`。Blender 按 `(x, z, −y)` 转成 Godot 世界坐标。先调整内外两岸和上坡路，再用封闭体布尔差集切出洞室。地形与碰撞共用最终三角面，保留同一水平位置上的底床、拱顶和山顶。蜜獾场地中心为 `(-30.4, 23.48, -30.4)`，半径 10 m。洞湖水位 Y = 10.04 m，沿 +Z 降至 Y = 9.622 m 后抛落至岛心湖。独立水面着色器、冲击泡沫与粒子负责表现。洞湖允许浅涉，沿用海拔零点附近的岛心浅海判定，洞内不增加航海水域。

**生境**　[生成器](tools/lagoon/grotto.py)把满足坡度、间距和道路避让的尖叶丛替换成多枝灌木。枯木与横木有独立碰撞，邻近花草与灌木按格合批。静态地图的 `harvest_sites` 保存 `type / base / points / animal`。其中 `points` 为世界坐标挂点，`animal` 取 0、1、2 表示无巢、野兔、松鼠。19 个巢点各绑定一个个体。镜头 52 m 内采样短程地面路线，约 3.5 m 内感知玩家并沿原路退回。原型局部状态只处理出巢、停留、逃回和隐藏。

**物品数据**　[共享物品表](scripts/prototype/shore_items.gd)末尾追加三项，保留已有编号。每份占一格。图标由 [render_food.gd](tools/lagoon/render_food.gd) 在透明 256×256 独立视口正交拍摄，场景、手持和图标共用同一资产。两套界面均读取 [ICONS](scripts/prototype/shore_hotbar.gd)。

| ID / 键名 | 模型 | 图标 | 饱食 / 生命 | 再生秒数 |
|---|---|---|---|---:|
| 36 · `berry` | BerryCluster.scn | [红串浆果](assets/UI/item_icons/berry.png) | 12 / 2 | 75 |
| 37 · `coconut` | Coconut.scn | [椰子](assets/UI/item_icons/coconut.png) | 28 / 5 | 150 |
| 38 · `tree_fruit` | OrchardFruit.scn | [蜜金果](assets/UI/item_icons/tree_fruit.png) | 20 / 3 | 105 |

**运行状态**　[ecology.gd](assets/岛屿/lagoon_island/ecology.gd)仅从结果植株的不重复挂点中抽取浆果 1–3 串、椰子 1–3 枚、蜜金果 2–4 枚。营地浆果固定 4 串。采空后按物品表倒计时。无果灌木的数据为 `type = -1` 和空 `points`，先登记动物巢点，再跳过采集与再生。无果树直接使用普通树网格，不写入采集表。按与植株根部的水平距离、朝向和高差选择目标，采摘半径 2.85 m，放下后的拾回半径 2.1 m。先确认空槽再移除果实，放下时先确认落点再清槽。四格试玩栏独立于通用原型的八格配置。饱食初值 55，步行每秒消耗 0.2。进食满 0.48 秒才在同一帧扣物和结算两种恢复，均封顶 100。提前切槽或退出步行时取消。验收脚本固定种子，普通运行按局随机。

**范围与复测**　采摘、再生、地面物和库存只存在于本次地图运行中。后续进入联机时由房主裁决目标、空槽和进食生效帧，再向客户端广播结果。这部分临时采食状态不写进主线存档。[验证脚本](tools/lagoon/verify.ps1)分进程检查普通启动退出、按键采食、七条探索路线和实机巡游，详见[交付说明](art_source/岛屿/交付说明.md)。

### 4.11 潟湖岛探索与回访（v0.19）

[第四版源图](art_source/岛屿/lagoon_island_v4.blend)使用[探索建模模块](tools/lagoon/exploration.py)和洞室切割器生成。现有主场景创建一个 [Exploration 实例](assets/岛屿/lagoon_island/exploration.gd)，引用当前水面材质、生态实例及已打包的岛屿。所有坐标均为 Godot 世界坐标，单位为米。

| 路线 | 位置与输入 | 更新及判定 |
|---|---|---|
| A · 退潮潮池 | 珠贝在 `(-122.72, -0.49, -11.64)`，观察入口 `U` | 以 55 秒为周期，局部潮高为 `0.45 + 0.59 × cos(2πt / 55)`。在[水面着色器](assets/岛屿/lagoon_island/lagoon_water.gdshader)中按石拱周边椭圆范围渐退，保留池中浅水。以潮高 ≤ 0.16 m 开放拾取，波峰细节不反复切换交互。北侧回坡与海床使用同一份三角面碰撞 |
| B · 北坡支洞 | 藤幕在 `(-30.22, 12.93, -47)`，湖后岸入口 `I` | 三个 3D 声源使用 24 kHz 单声道合成滴水声，相邻落点相差 0.7 秒，反射延迟依次为 190、150、110 ms。落点、音频与[水纹](assets/岛屿/lagoon_island/echo.gdshader)共用 3.7 秒循环。角色从南侧走近藤幕时，两半藤条在 1.32 秒内平滑分开，进度超过 66% 后撤掉阻挡，本局保持通行。北侧不能提前触发 |
| C · 松鼠储藏处 | 起点灌木 `(64.23, 1.53, 32.15)`，储藏点 `(77.48, 1.92, 31.99)`，入口 `Y` | 19 个巢点中复用 1 个松鼠个体，跳过默认短程行为。由 6 个路径点向下采样形成约 14 m 的贴地曲线。镜头进入 30 m 后出巢，正常到达后休息 13 秒。距离玩家小于 2.3 m 时撤回，5 秒后再尝试。叼着的模型只供观察，玩家从树洞取物 |

**结算与资源**　两处特殊拾取点使用 `Ecology.Site` 并放入 `finds`，不参加普通植株计时。水平拾取距离 2.1 m，复用朝向、高差、满栏、放下与拾回判定。新物品 `39 / tide_opal` 使用 [TideOpal.scn](assets/岛屿/lagoon_island/TideOpal.scn) 和[正交图标](assets/UI/item_icons/tide_opal.png)，不写入 `FOOD`。树洞使用既有编号 38 → 36 → 37。世界时间每满 1200 秒更换一次树洞库存，补回已取的珠贝。旧库存不叠加。切换巡游、步行和观察点均保留当前日、库存及通路状态。此时钟还驱动 §4.12 的天气与光照。任务进度保持独立。

**验收边界**　[路线回归](tools/lagoon/explore_check.gd)用角色胶囊体与真实碰撞验证去回程，并推进局部计时检查潮窗和跨日。回归中的固定时间步长仅用于复现交互。性能在单独进程按实际耗时测量。

### 4.12 沉船、北岭、夜钓和雨溪（v0.21）

[第六版源图](art_source/岛屿/lagoon_island_v6.blend)由 [voyage.py](tools/lagoon/voyage.py) 参与生成。地形、浅滩、折返栈道、泊位和避雨棚随地图打包。主场景创建一个 [Voyage 实例](assets/岛屿/lagoon_island/voyage.gd)，读取 `Exploration.time` 与 `day`，复用步行角色、镜头和四格库存。按键切换地点只退出读册、远眺和操舟状态。已开箱、已收录、已通行和当天的鱼获记录都保留到相应的重置点。

| 路线 | 空间设计 | 交互和结算 |
|---|---|---|
| D · 南岸沉船 | `F1` 落在破洞内的木板上。眼高约 2.04 m，向东看，5 m 外的断桅与 10 m 外的斜礁在投影中相接。绳索不阻断涉水路线 | 靠近 `(74, 0.35, 59.45)` 的木箱 2.51 m 内按 `E`，先调用 `Ecology.receive` 放入一份蜜金果。仅成功后掀盖、收录手记。满栏不改箱子状态。每局一次 |
| E · 北坡林脊 | `F2` 到达栈道起点，三段连续坡面连接两块转角平台与观景台。栏绳和木板采用独立可见网格。修剪视线内树冠后再采集果实挂点 | 在 `(-32.35, 33.24, -43.97)` 周围 2.32 m 内且脚底高于 32.86 m 时首次收录望海图。首岛主线在台上按 `Tab`（独立探索测试用 `V`）依次朝向石拱、营地、沉船，第四次或离台恢复 67° 视野 |
| F · 西南外礁 | `F3` 抵达营地栈桥 `(33.7, 1.22, 13.68)`。唯一木舟泊于 `(32.9, 0, 18.75)`。`E` 登舟，再按切换划行和停桨。`Q` 在距系泊点 2.85 m 内下船。沿海口中心线经过 `(19.55, 0, 44)` 进入外海 | 夜里在发光水带内以低于 2.25 m/s 的速度沿航道累计划过 6 m 后，在 `(-74, 0, 90)` 生成可见鱼群。鱼群在天亮时隐去。停桨、距离鱼群中心小于 5.7 m 且有空槽时可抛钩 |
| G · 内湾雨溪 | `F4` 到达溪口。雨丝在棚顶下方和洞室内裁掉。漂枝沿与溪床相同的曲线运动，三道蓝纹与上游倒木呼应 | 接近倒木根或进入棚下后移除栅栏碰撞，木栅下沉。解锁与天气无关，本局跨日保留。向东沿踏石回营 |

**天气与时钟**　按 1200 秒取模，详见[§4.23](#423-工单-10-平台蜜獾与时钟设计)。第 160 至 310 秒起雨再放晴，漂枝从第 245 秒开始按原流速漂下，停留到第 525 秒。第 565 至 625 秒转暗，第 1140 至 1200 秒转亮。夜钓和自然夜潮从第 600 秒生效，到次日结束。`T` 依次快进到暴雨、雨后、入夜和次日清晨，对应第 220、335、650 秒和次日第 2 秒。

**航海册和鱼获**　[航海册](assets/岛屿/lagoon_island/logbook.gd)分两页记录，可先取任意一页。读册时收起快捷栏并暂停移动，`N` 开合，`Tab` 翻页。[外礁夜钓](assets/岛屿/lagoon_island/night_fishing.gd)复用木舟模型与桨动画，关闭本实例的网络插值。左键抛钩后第 1.6 至 4 秒浮标下沉，再按左键触发 0.83 秒收线。超时、天亮或切换机位中止，只有成功入栏才记当天已领取。`40 / moonfin` 使用[月鳍鱼模型](assets/岛屿/lagoon_island/Moonfin.scn)与[正交图标](assets/UI/item_icons/moonfin.png)。鱼可在岸上放下和拾回，无直接进食效果。该活动不写入船仓和联网经济。

**回归测试**　[四条路线检查](tools/lagoon/voyage_check.gd)使用主场景和真实碰撞，覆盖岸线往返、满栏、唯一奖励、两页切换、三处观景、雨前与雨后、干路回营、昼夜划船、脱钩重试、上鱼、摆放拾回及跨日。完整自检分进程运行，分别统计单人主线和 19 段实时巡游，见[交付说明](art_source/岛屿/交付说明.md)。

### 4.13 岸坡、洞湖与海口（v0.21）

**地形过渡**　[导出脚本](tools/lagoon/refine.py)按三角形面积加权，分别求室外地表和洞室共享顶点的法线与颜色。室外顶点色向相邻面过渡一次，写回 Blender 顶点色层。Godot 的[岛屿材质](assets/岛屿/lagoon_island/island.gdshader)使用插值法线、海拔和纹理连续混合湿沙、砂岩与草坡。坡面较陡时混入侧向纹理，防止纵向拉伸。北坡栈道结构件与桥面共同保留到远景。细草按 16 m 网格合批，在距镜头 36 至 50 m 逐株缩小，65 m 外不再提交整批。方向光的动态阴影距离为 112 m。

**洞湖照明**　洞壁、钟乳石和岸边页岩使用同一组矿物色。洞壁以缓慢明暗起伏模拟水边反光，水面以上 2.3 m 左右淡出，暴雨不降低洞内岩壁粗糙度。[洞湖水面](assets/岛屿/lagoon_island/spring.gdshader)降低静水区的高光和法线扰动，保留支洞的滴水波纹与瀑布水沫。

**结果分布**　先锁定营地灌木、示范椰树、示范蜜金果树和树洞附近的果树，再逐次选取距已选植株最远的同类候选。按固定布局保留 30 丛浆果、15 棵结果椰树和 18 棵蜜金果树。其余 60 丛生境灌木、30 棵椰树和 188 棵阔叶树永久无果。灌木保留巢点，非结果椰树同时移除原网格里的装饰椰子。局部挂点在潮池和溪床塑形结束后再转换为世界坐标，Blender 构建对照导出的模型变换校验全部 123 条植物记录，位置误差须小于 2 mm。

**唯一泊位**　移除西南木栈桥、碰撞体、两列礁柱及营地的展示帆船。夜钓只创建一艘木舟，内湾和西南外海由同一条 `Curve3D` 航线连接。`W / S` 顺航线前进与倒划，`A / D` 在水道内调整横向位置。港口自动归中，经过狭口后横向可调范围逐渐从 1.28 m 扩至 3.4 m。巡航速度 6.75 m/s，夜间接近发光水带自动降至 1.84 m/s。持续加速会错过鱼群，可松开加速键再穿过水带。

**复核**　[海岸与植被检查](tools/lagoon/shore_check.gd)核对植物批次、采集表和动物巢点。用 2.18 × 1.04 × 4.56 m 的船身包围盒沿中心线和两侧边界每 0.5 m 检查静态碰撞，并输出七个日间对照机位。[探索回归](tools/lagoon/voyage_check.gd)实测经海口出航、遇鱼、收线、回到营地和上岸拾回。

### 4.14 椰影湾单人 Demo（v0.22 历史基线，现行规则见 §4.15–4.17）

**场景与输入**　[主场景脚本](assets/岛屿/lagoon_island/lagoon.gd)直接生成步行角色并载入[单人流程](assets/岛屿/lagoon_island/island_run.gd)。[行走视角与手柄](assets/岛屿/lagoon_island/island_controls.gd)复用水手骨架、衣服与动作。先由交互面板、过场、挑战和钓鱼处理输入，剩余事件交给航海册、木舟和生态。航图允许快速到达地标，地点变化不发放资格。巡游、录图和地图回归共用同一主场景，单独运行时不访问主线存档。

**进度与恢复**　[单人存档](assets/岛屿/lagoon_island/island_state.gd)记录材料、点数、装备、香囊、免费再战、钥匙阶段、木舟、印记与离岛许可。渔获进篓后在篝火转入库存。首次召唤先扣香囊并写入再战资格。击倒、平台拾取、空投落地分别提交钥匙的地面、持有、已用三个阶段。空投持续 4 秒，途中退出保留手中钥匙。重载回到营地，山巅未捡的钥匙还在。进度写入临时文件后轮换上一份。此实现只负责一个本地玩家。

**交手与航线**　[遭遇脚本](assets/岛屿/lagoon_island/island_encounter.gd)依次处理入场、接近、蓄力、出招、破绽与恢复。沿用蜜獾髋关节动画，半血后切换回旋。钳将军首胜解锁同一艘木舟，熊铁匠开放基础配置和破裂钳。印记 60 秒后自动收起，资格在首胜时生效。木舟经海口到达深水且世界坐标 Z 至少为 54 m，停桨用正式竿抛线。三头共享生命，入场预警 3.7 秒。离岛资格只进入结算，保留营地等级。

**复测**　[首岛检查](tools/lagoon/island_check.gd)使用隔离存档与输入事件，验证新档拒绝越级、经济、倒地、免费重试、跨读档实体钥匙、升营、首船、深海与离岛结算。[总检查](tools/lagoon/verify.ps1)中首岛从开场到重载结束按实耗时间计帧，包含中途读取和截图。单独的 209 秒巡游覆盖地图性能。固定时间步的探索测试仅验证交互。

### 4.15 椰影湾交互与捕获（第八版沿用，遭遇与水域见 §4.16）

本节记录单机 Demo 的基础流程。普通掉落、容量、死亡与交互演出以 §4.17 为准。首岛单机，预留事件接口。四格共享快捷栏、六格饵栏，B 打开人物面板，F 装自然饵。Shift 按住加速跑，无冷却，Ctrl 独立短冲刺。枕木陈列物付费，篝火和烤架只加工，白耳朵是唯一结款人。对准它抛出可交易物，接到后结算，投偏可捡回。一级小屋实时吊运到旧屋地基，不接管镜头。

| 条件或鱼种 | 捕获与结算 |
|---|---|
| 初始无饵 | 浅海仅出沙蟹与龙虾。收竿落地，E 直接拾取活体。可卖、加工或转饵。 |
| 初级饵、虾或蟹 | 浅海必出鱼。第一岛初级饵从火边制取，初始不送饵。吃口才判定耗饵。所有常规鱼的生命清零后才可按 E 整只拾起。 |
| 银纹飞鱼、蓝鳍飞鱼 | 无伤。落地摆尾，寻找水边，分别以短连跳和蓄力长跳逃回海中。入海脱离后无法再拾取。 |
| 赤尾飞鱼 | 鱼身周围先亮起橘色水圈，短延迟后向四周放出一次环浪。圈心与圈外安全，跳起可躲过浪沿。 |
| 金鳍飞鱼 | 先在玩家当时的位置留下金色潮印，再依次喷出三道水柱。前摇结束后不追踪，横移可避开。 |
| 乘木舟进入外海深水区 | 未获离岛资格时自动遇鲨，撤战后可继续钓鱼。外礁夜钓保留，月鳍鱼也会跃回海中，需先清空生命再拾取。 |

**实体状态**　抛出 → 浮漂判区 → 咬钩结算一次 → 收回落地 → 活体逃逸或反应 → 可拾取 → 快捷栏。物品和钓线各自只有一个状态源。飞行和环浪按物理帧处理，命中按同一轮次去重。营地升级独立计时，只有落地后才消耗钥匙。详见[工单 04](docs/工单_04_椰影湾Demo交互与营地.md)。

**动作和数值**　[垂钓脚本](assets/岛屿/lagoon_island/island_angling.gd)根据浮漂实际落点和咬钩瞬间选中的饵决策。角色移动不取消出线，切槽收线。28 段钓线以 90 Hz 子步计算。初级饵、虾、蟹在咬钩瞬间各有 30% 概率消耗。小动物饵和整鱼饵必耗，整鱼保底自身等级。空挥或提前收回不消耗。

| 浅海渔获 | 初级饵或虾蟹饵占比 | 生命 | 落地行为 |
|---|---:|---:|---|
| 银纹飞鱼 | 40% | 18 | 2.45 秒后朝水面短跳，每跳约 1.6 m。月鳍鱼复用该行为 |
| 蓝鳍飞鱼 | 30% | 25 | 3.1 秒后长跳，每跳约 3.1 m。未入水时继续找岸线 |
| 赤尾飞鱼 | 19% | 38 | 每轮先静置 1.17 秒，再亮圈 0.85 秒，环浪从 0.92 m 向外扩至 4.46 m。本轮只扣一次 9 点生命 |
| 金鳍飞鱼 | 11% | 52 | 在当时的玩家落脚点与左右各放一枚潮印，1.02 秒后间隔 0.31 秒依次喷发，整轮最多扣 13 点。预警后保持原位 |

**角色与营地**　共享 [玩家场景](assets/角色/player.tscn) 的碰撞、骨架、手持和动画。战斗保留第一人称自主观察。篝火附近或小屋旁按 `K` 配置两项移动技能，亦可收回地上的已购装备或木杆。钳将军首胜时记录资格，一级小屋落地后熊铁匠开放免费切换。首岛的破裂钳技能显示为「潮印」，按 `R` 激活后 4 秒内首次有效命中强化，独立冷却 8 秒。它不占移动技能槽。后续收藏暂时锁定。

**世界交互**　[随身物品](assets/岛屿/lagoon_island/shore_pack.gd)管理四格快捷栏、六格饵、临时手持和丢出的物品。按住 `Q` 至少 0.18 秒显示弧线，用真实重力轨迹检测接收与遮挡。短按放在身前。按 `E` 交谈与投递结款互不代办。小屋在 `(30.3, 1.47, -15.5)` 实时吊装，约 5 秒落地，约 7 秒离场。单机流程通过 `island_event` 发出投递、吊装、落地、胜利等事件，未接入联机。

**持久化与验证**　优先读 `coconut_bay_v3.json` 及其上一份有效副本。首次升级只读旧档，旧的无物种库存保留为营地材料。用[分支回归](tools/lagoon/island_options_check.gd)验证转饵、逃脱、伤害去重、找回与迁移，用[树冠回归](tools/lagoon/canopy_check.gd)验证单向承重面和落地。详见[交付说明](art_source/岛屿/交付说明.md)。

### 4.16 椰影湾水域、生态与自然遭遇（2026-12-14）

本节对应[工单 05](docs/工单_05_椰影湾水域生态与自然遭遇.md)。单机入口仍为[椰影湾](assets/岛屿/lagoon_island/main.tscn)。[主流程](assets/岛屿/lagoon_island/island_run.gd)协调时间、输入与奖励。地图旅行只负责移动。

**落水判定**　[垂钓](assets/岛屿/lagoon_island/island_angling.gd)在放竿时记下是否从岸上发起。逐物理帧先用碰撞截短抛物线段，再取水面交点。洞湖与溪流按[洞穴源图参数](tools/lagoon/grotto.py)计算局部高度和宽度，石拱附近跟随潮位。水帘、浪花不产生额外鱼池。岸抛落水算浅海，木舟停桨时按落点查询浅海和深海。收竿时只允许一条结算路径。

| 优先顺序 | 条件与处理 |
|---|---|
| 1 · 潮汐之印 | 一级屋外点数足够且饵栏可收才扣 20 点，加入并选中。入水先检查是否允许出场，咬钩时保留原饵格，成功收线再次确认，出场获准再扣一枚。冲突、取消或抛空不耗印。 |
| 2 · 外礁夜钓 | 停舟、夜间、已发现鱼群且当天尚未捕获，按月鳍鱼处理。 |
| 3 · 首岛深海挑战 | 乘木舟进入外海深水区且尚无离岛许可时自动迎战三头鲨。 |
| 4 · 普通渔获 | 其余有效水面正常咬钩，按 §4.15 和所处鱼池选取。螃蟹落地停留约 2.5 秒再侧跑。龙虾面朝来水方向，落稳约 0.25 秒后匀速前进。两者均使用地面射线检查落差和障碍，入水后移除。 |

**自然遭遇**　[潮汐与山顶](assets/岛屿/lagoon_island/island_tides.gd)维护未交战的模型，[交战逻辑](assets/岛屿/lagoon_island/island_encounter.gd)接管已激活的个体。山顶蜜獾从开局就存在，距离平台中心小于 9.6 米、视线通畅且玩家可参与时进入战斗。钥匙一旦掉落，本档停止生成山顶精英。

| 来源 | 阶段 | 结束条件 |
|---|---|---|
| 自然 B2 | 每晚首次进入夜间先写入夜次。内湖持续有光群，5 秒内气泡增密、光群向外退、水色变暗，镜头偏移逐渐增强。再用 1 秒破水上岸，随后中立巡游。首次攻击切入战斗并结算伤害。 | 拉脱或放弃后回岸巡游。死亡或天亮结束。该夜不再次生成。 |
| 主动 C1、D1 | 从浮漂落点直接播放末段 1 秒短震与水柱，在附近寻找可落脚岸面。附近无岸时允许水上交战。该次直接入战。 | 天亮不打断。胜利、死亡、拉脱或放弃后结束，已使用的印不退。 |

两种出场共用一个个体槽。震动叠加在当前相机，保留视角控制。钳将军没有交战倒计时，距离规则见[§4.22](#422-工单-10-原地脱战)。移动时探测坡度、落差和前方障碍。内湖光群与随船光点分开绘制。声光、震动和空中的模型不写进存档。

**预设与物品**　从[测试场地](assets/水/测试场地.tscn)共用木舟和首岛已开放的装备资源，维持商店与墙面领取条件。第一人称将世界手持模型的根网格与子网格统一处理为只投影，镜头前只保留一份便当。木舟由[原控制器](scripts/vehicles/canoe.gd)负责浮力、碰撞与划桨，[航行](assets/岛屿/lagoon_island/night_fishing.gd)传入玩家前后、转向输入和波高。海口是地形约束。回归工具的模拟按键只在测试中使用。

**生态**　[岛屿生境](assets/岛屿/lagoon_island/island_fauna.gd)在原巢点之外补四片草地，复用[测试场行为](scripts/prototype/shore_wildlife.gd)和[动作模板](scripts/prototype/wildlife_motion.gd)。每片配置一狐三兔，46 米内更新游荡和捕食。潮线采样放置 30 枚普通贝壳与 10 只海蜇，拾取后等待 60 秒且玩家离开才补。海蜇脚底接触首次触发滑行、0.8 秒眩晕和 5 秒毒效，每秒 2 点。重复接触刷新毒时长，拾取移除个体，倒地清除状态。

**进度与恢复**　[存档](assets/岛屿/lagoon_island/island_state.gd)分别记录首胜、木舟、凭证位置、世界时钟和已触发夜次。早胜先记资格，落屋时再兑现。旧档无钥匙且有香囊或再战资格时只返还 20 点一次，清除旧标志，保留销售总额及旧文件。[专项检查](tools/lagoon/tide_check.gd)覆盖洞湖、便当、动物、自然出场和跨天主动战。[岸抛检查](tools/lagoon/cast_check.gd)覆盖五处水面与三种遮挡。[连续夜钓](tools/lagoon/reef_check.gd)从黄昏出发，中途不修改时钟，验证鱼群发现、拾取、返航和读档。[实机主线](tools/lagoon/island_check.gd)、[夜潮](tools/lagoon/night_check.gd)与巡游独立核算帧率，结果见[工单 05](docs/工单_05_椰影湾水域生态与自然遭遇.md)。

### 4.17 椰影湾演出与交互反馈（2026-12-15）

[工单 06](docs/工单_06_椰影湾演出与交互反馈.md)的选型编号仅适用于本节。正常入口和存档文件沿用 §4.16。

- **死亡与结算**　[动物](assets/岛屿/lagoon_island/island_fauna.gd)停止行为后交给[演出脚本](assets/岛屿/lagoon_island/island_effects.gd)驱动姿势副本。巡游兔落稳后才进入可叼取状态，狐狸携带的兔子从口边落下。可存档的普通掉落按最终落点登记，临时模型与粒子不写入存档。受击、倒地、松钩和重砸由[空间音效](assets/岛屿/lagoon_island/island_sound.gd)分别播放。
- **A1 与 D1**　[遭遇](assets/岛屿/lagoon_island/island_encounter.gd)归零进入 DEFEATED，停伤并记录一次胜利，约 0.65 秒爆裂，约 1.43 秒后清场和展示奖励。三头共享生命。逃跑、撤战、天亮及直接拾取不触发死亡。未开放受击的物种只留声音配置。
- **B2**　[选中逻辑](assets/岛屿/lagoon_island/island_focus.gd)先查距离和遮挡，再按可见网格局部包围盒命中深度与近轴偏差选一件。白边只覆写该视角的网格实例，切走恢复。首岛[物品栏](assets/岛屿/lagoon_island/shore_pack.gd)在入栏时保留余件，测试场为每件分配独立 token，沿用原房主裁决。首岛当前仍是单机。
- **C1**　[局部水场](assets/岛屿/lagoon_island/island_flow.gd)以 30 Hz 更新溪道 18 × 80 和潭面 30 × 26 两块网格，四通道分别记录水位偏移、横纵速度与泡沫强度。河床、石位及边界按地形预设，漂枝、脚步与浮漂读取局部数据。瀑布用分股曲面、喷溅和潭面扰动。重建时先从 v7 副本执行 [river.py](tools/lagoon/river.py)，再对已经生成的岛图执行 [bake_river.gd](tools/lagoon/bake_river.gd)，同步地面与泉眼碰撞。
- **回营**　[布娃娃](assets/岛屿/lagoon_island/island_ragdoll.gd)用 12 个刚体与 11 个受限关节驱动水手骨架，接管视角期间暂停常规姿势和移动。每次死亡只计数一次。满 4 秒清理临时物体，恢复碰撞与原视角偏好，回到篝火营地。新增验证见[场景演示](tools/lagoon/staging_check.gd)、[交互及物理检查](tools/lagoon/staging_edges_check.gd)与[性能检查](tools/lagoon/staging_perf_check.gd)。

#### 首岛交互复测

- **复用顺序**　按[项目开发约定](AGENTS.md)，新增或扩展 Demo 内容时，先检查[测试场地](assets/水/测试场地.tscn)及运行时引用，再复用已有资源和逻辑。
- **挂板与准心**　挂板按模型旋转后的实际包围盒留出间距。陈列与手持引用同一场景。首岛沿用[测试场地 HUD](scripts/prototype/shore_hud.gd)的十字准心、玩家动作与[共用视觉效果](scripts/prototype/shore_shot_fx.gd)。空处点击也有反馈，命中标记只在命中时显示。保留首岛的潮印技能与既有遭遇规则。
- **龙虾**　沿用[回水朝向与步速](scripts/prototype/shore_wildlife.gd)和[分节步足动画](scripts/prototype/wildlife_motion.gd)。正常岸段速度为每秒 1.15 米，步足随移动交替，入水时回收。螃蟹的停顿、侧移和节奏保持原样。
- **容量**　采果、潮滩拾取、渔获与普通掉落共用[物品栏](assets/岛屿/lagoon_island/shore_pack.gd)。优先填首个空格，满四格后用和测试场地一致的临时手持规则。再满才拒绝拾取并保留实物。临时手持按物品 ID 存档，吃掉、放下或加工时只扣一份。转饵或加工腾出空格，临时物自动补入。
- **验证**　[专项复测](tools/lagoon/reuse_check.gd)进入首岛实际场景，用独立测试存档核对挂板、准心、满栏采果和回水动作。[龙虾回水截图](art_source/岛屿/第九版实机/交互复测/lobster_forward.png)取自近景跟拍，完整片段仅留本地。

### 4.18 第九版试玩后的设计补记

[工单 07](docs/工单_07_椰影湾试玩反馈与下一轮调整.md)列出七项反馈、代码核对与复验建议。以下是实现前需要留意的边界，当前 F5 行为见 §4.15–4.17。

| 模块 | 核对结果与下一轮建议 |
|---|---|
| 船与角色 | [测试场](assets/水/测试场地.tscn)和[首岛航行](assets/岛屿/lagoon_island/night_fishing.gd)共用 `canoe.tscn`。前者通过[海岸原型](scripts/prototype/shore_prototype.gd)处理甲板、座位和上岸。后者的 `SHORE / DECK / ROW` 与[主流程](assets/岛屿/lagoon_island/island_run.gd)配合，`DECK` 下持续覆写角色位置。应复用甲板相对运动、座位占用和落脚检查，分开离座、跳水、游泳爬回与靠岸。跳水不能直接复用会重置船的 `leave()`。 |
| 耐久与首胜 | [存档](assets/岛屿/lagoon_island/island_state.gd)里的 `data.boat` 代表已解锁木舟，并关联铁匠等功能。建议将当前船实例、耐久、沉没及待重召状态与该资格分开。复查读档、回营、重复召船和倒地同时发生的情况。 |
| Boss | [破水](assets/岛屿/lagoon_island/island_tides.gd)与[交战](assets/岛屿/lagoon_island/island_encounter.gd)分别检查。改碰撞时一并核对原 `STRIKE` 时间判断，防止同一动作重复扣血。咬空不能扣船耐久。三头鲨的有效范围要随船体和甲板走位变化。 |
| 小屋 | [落地逻辑](assets/岛屿/lagoon_island/island_run.gd)的接地时刻保留。按同一机位对照 `land` 声音、球状烟团扩散和现有面片。单独检查其他动物复用的 `dust()`，避免一并改变它们。 |
| 测试与地图 | 建议 OP 使用与主线隔离的进度。将俯视图的显示与主动传送权限分开，复核 `M`、菜单、手柄和地标快捷键。保留出生与倒地回营调用的 `travel()`。 |
| 烹饪与订单 | [背包](assets/岛屿/lagoon_island/shore_pack.gd)目前直接换盒。建议区分食材种类、熟度、菜单类别、当张订单的配比、制作进度和成品去向。库存检查包括临时手持，取消与重载不重复结算。已有物品编号与旧存档需兼容。 |
| 恢复 | [生态进食](assets/岛屿/lagoon_island/ecology.gd)处理吃下瞬间的两项增量。另查受伤后自动回血与枕木休息、溺水、倒地的关系。饱食度测试分 49%、50%、51% 三点记录，50% 等值行为待定。 |

**沿用现有计数时点**　普通兔由[巢穴路径](assets/岛屿/lagoon_island/island_run.gd)或[巡游路径](assets/岛屿/lagoon_island/island_fauna.gd)记录玩家直接击倒事件。拾取和交付不累加。`chat()` 在 `rabbits >= 10` 且未领取时发放现有奖励并置 `gift`。此规则已由玩家确认，单独验收持久化和去重。

### 4.19 椰影湾第十版进展：甲板木舟、Boss 重做、多槽位存档与手枪交互（2026-12-17）

对照 §4.18 与[工单 07](docs/工单_07_椰影湾试玩反馈与下一轮调整.md)，本轮已落地的共享实现与首岛接入约定如下（完整变更见 [LOG-043](docs/ai-log.md#log-043--2026-12-17--工单-07-前两批3-槽位存档与手枪交互升级)）：

- **共享木舟与水面起跳**：[canoe.gd](scripts/vehicles/canoe.gd) 承载耐久（`DEFAULT_HULL_MAX = 100`）、咬船常量（`25/30/10`）、沉没禁碰撞与隐身、`can_climb_from_water`（`±2.9m × ±3.9m`）及通过 `PhysicsServer3D.body_set_state` 同步刚体坐标的 `reset()` / `set_saved_pose()`；[shore_prototype.gd](scripts/prototype/shore_prototype.gd) 与 [night_fishing.gd](assets/岛屿/lagoon_island/night_fishing.gd) 共用该几何契约。[lagoon.gd](assets/岛屿/lagoon_island/lagoon.gd) 为水中步行体补充 `6.6 m/s` 水面起跳与 `0.35 s` 冷却，避免浮力回拉吃掉起跳速度。
- **隔离 OP 测试面板**：[island_op.gd](assets/岛屿/lagoon_island/island_op.gd) 由 **小键盘 `*`** 或 `--op` 唤起，进入即置空 `state.path` 严禁写盘，提供 5 个测试起点、生命/饱食度循环、模拟咬船/沉船与情境重置；在 OP 模式下主动读取或新建正式槽位会自动退出 OP 模式。
- **Boss 破水与真实碰撞**：[island_tides.gd](assets/岛屿/lagoon_island/island_tides.gd) 用 `dome` 隆起 + 15 股错峰外挤水柱（起始半径 `≥ 1.28 m`）+ `1.35 s` 余波替代同步圆锥；[island_encounter.gd](assets/岛屿/lagoon_island/island_encounter.gd) 移除 `t >= 0.49` 定时假命中，用 `strike_hit_player` / `strike_hit_boat` / `body_contact_cd` 保证单次接触不重复扣血，三头鲨实时绕船并在 `z < 50 m` 或非 `DEEP` 水域启用 `0.58×` 冲撞缩短与 `0.5×` 半伤。
- **手枪视听、机制与环境交互**：[shore_shot_fx.gd](scripts/prototype/shore_shot_fx.gd) 扩展可选参数（星芒火光、`OmniLight3D`、薄烟、黄铜抛壳、高速光梭与 `water/spark/dust/foliage/crit` 表面反馈）并保持 4 参向后兼容；[player.gd](assets/角色/player.gd) 改用弹簧阻尼后坐、拔枪过渡、潮印微光并修正外部相机下抢写 FOV 与枪口挂点判定；[island_sidearm.gd](assets/岛屿/lagoon_island/island_sidearm.gd) 承载 12 发弹匣、自动/智能 `R` 换弹、右键 `1.08×` ADS 与 `run.cam` 弹性回正后坐；[island_encounter.gd](assets/岛屿/lagoon_island/island_encounter.gd) 将手枪 Boss 受击间隔收敛到 `0.20 s` 并补充眼冠/鱼吻弱点暴击；[ecology.gd](assets/岛屿/lagoon_island/ecology.gd) 的 `knock_fruit()` 与 [island_run.gd](assets/岛屿/lagoon_island/island_run.gd) 的 `_shoot_environment()` 实现射击树果落地拾取、踢飞掉落物、篝火火花与水面水花。
- **验证入口**：新增 [boat_op_check.gd](tools/lagoon/boat_op_check.gd)、[boss_rework_check.gd](tools/lagoon/boss_rework_check.gd)、[save_system_check.gd](tools/lagoon/save_system_check.gd)、[pistol_upgrade_check.gd](tools/lagoon/pistol_upgrade_check.gd)，均已登记到 [verify.ps1](tools/lagoon/verify.ps1)。

<a id="420-工单-07-第三四批实现方案计划稿未实施"></a>

### 4.20 工单 07 第三、四批实现与复验

**状态（2026-12-19）**　[工单 07](docs/工单_07_椰影湾试玩反馈与下一轮调整.md)十项均已实现。下文保留各批次的验收数据，追加复验见 [LOG-055](docs/ai-log.md#log-055--2026-12-19--工单-07-边界修正与复验)。

**白耳朵计数**　[共享动物脚本](scripts/prototype/shore_wildlife.gd)仅在玩家造成普通兔致死伤害时发出一次 `player_killed_rabbit`。海岸房主和首岛各接一次。首岛的巢穴兔沿用同一计数入口，向导兔排除在狩猎目标外。掉落、狐狸抢走和拾取均不参与计数。

**2026-12-18 已确认的取舍**　① §07：枕木休息保持免费回血，休息期间饱食度完全不掉（步行每秒 `0.2` 的衰减也暂停），也不叠加自动回血，`50` 为地板、恰好 `50` 不回血；② §06：本批范围是篝火单烤 + 烤架订单全流程，不做熟过头与烧焦；大餐直接与烤架上方夹单绳上的订单交互交付，按基础价的 `1.5` 倍结款，也可以按基础价卖给兔子向导，兔子向导会随机说三句之一：「哇，真是太美味了！」「谢谢，我最喜欢吃这个了」「要是有瓶啤酒就更好了」；③ §05：底图以手绘风为主、按真实地形重画，并叠加玩家朝向箭头和视野扇形。

**通用约束**

| 约束 | 约定 |
|---|---|
| 特性开关 | 已在 [island_features.gd](assets/岛屿/lagoon_island/island_features.gd) 落地 `VITALS_REGEN`、`FAUNA_CONTACT`、`COOKING_V2`、`HUT_LANDING_V2` 与 `MAP_TELEPORT`（调试版默认开启，Release 版自动关闭主动传送，OP 模式放行）。 |
| 存档兼容 | v6 新增物品 46–57 及 `state.cooking`。v7 使用 `cooking.batch_need` 保留烤制中和待取成品的配比，`inventory.meal_needs` 按快捷栏下标或手持位 `-1` 保存配比，地面物的可选第 5 项保存同一信息。旧成品没有配比时按菜名交付。 |
| 共享脚本 | `shore_items.gd`、`shore_hotbar.gd`、`player.gd`、`save_store.gd` 改动后同时跑首岛与测试场回归（已修 `run_checks.ps1` `-Godot` 参数被清空问题）。 |
| 键位 | 不占用 `F8`、`F9`、`V`；右键仍为手枪瞄准；小键盘 `*` 仍为 OP。 |
| 自动化 | 每项新增专项并登记到 `verify.ps1`（共 26 项，含 `rabbit_quest` 和 `map_window`）；断言标题不包含 `warning`、`error`、`fail`、`failed`、`cancelled`。 |
| 基线 | 2026-12-18 在 `main`（`402e994`）补跑 [verify.ps1](tools/lagoon/verify.ps1) 16 项与[海岸回归](tools/run_checks.ps1) 6 项，全部通过；记录见 [LOG-045](docs/ai-log.md#log-045--2026-12-18--取舍确认文档同步与基线回归)。之后每步改动都要重跑受影响的检查。 |

**§07 饱食度回血（2026-12-18 已实现）**

- 现状：`ecology.gd` 持有 `health` 与 `hunger`，步行每秒减 `0.2`，`not walking` 时整个 `_physics_process` 直接返回；`_feed()` 在 `0.48 s` 生效帧一次性加值，且只认 `FOOD` 列表里的三种果实；`island_run.gd` 的 `damage()` 扣血，枕木 `rest >= 0` 时每秒 `+12`，溺水每秒 `-12.5`，倒地回营回满（集中在 1500–1650 行）。
- 实现：`ecology.gd` 的 `_vitals(delta)` 在存活、`health < 100`、饱食度高于 `50`、距上次受伤已满 `REGEN_DELAY`、非枕木休息、非倒地/复活时运行；按 `REGEN_HP_PER_SEC` 回血，每点生命消耗 `SATIETY_PER_HP` 饱食度，饱食度最多扣到 `50`；吃下食物的直接恢复仍在 `_feed()` 单独结算。`hurt_clock` 在 `not walking` 提前返回之前累加，菜单与脱战期间也会走完延迟。
- 受伤记账：`life.hurt()` 由 `island_run.gd` 的 `damage()`、溺水扣血和 `island_encounter.gd` 的 `_hurt_player()` 三处调用；不用「检测到掉血」的推断——OP 面板调血和读档回写都会被误判成受伤。读档改用 `life.restart_regen()` 重新计一次延迟。
- `50` 的语义（2026-12-18 定案）：`50` 是地板，只有高出 `50` 的部分能拿去换血；恰好 `50` 时没有可用额度，所以不回血。[PRD §7.4](PRD.md#74-进食生存与载具衔接)已补上这半句，测试按 `49 / 50 / 51` 三点断言。
- 数值（测试初值，待试玩）：`REGEN_HP_PER_SEC = 1.5`、`SATIETY_PER_HP = 0.15`、`REGEN_DELAY = 3 s`、`SATIETY_FLOOR = 50`。开局饱食度 `55` 距地板只有 `5` 点余量，按 `0.2/s` 的步行衰减约 25 秒后落到地板。
- 已定（2026-12-18）：枕木休息保持免费回血（`12 HP/s`），休息期间饱食度完全不掉（步行每秒 `0.2` 的衰减也暂停），也不叠加自动回血。
- 验证：新增 [vitals_check.gd](tools/lagoon/vitals_check.gd)（23 条断言）并登记到 `verify.ps1`（16 → 17 项），覆盖 `49 / 50 / 51` 三点、速率与消耗比、地板不被突破、满血不消耗、受伤延迟、枕木休息、倒地与复活、进食独立结算、快照与读档；输出 `VITALS-CHECK PASS`。

**§08 带攻击性生物的碰撞伤害（2026-12-18 已实现）**

- 来源：试玩 §07 第 6 步「受伤延迟」时没法测——带攻击性的生物出手延迟很高。工单 07 原本没有这一栏，2026-12-18 新增。用户随后定案：接触伤害只在动物想攻击玩家时生效。
- 范围：首岛会攻击玩家的非 Boss 生物只有狐狸。狐狸原本必须先被玩家打过才还手，咬一口要贴身到约 `0.96 m` 且间隔 `1.3 s`。Boss 的碰撞伤害见 §4.19；水母是接触即眩晕加中毒，普通蜜獾不攻击，钓鱼时的红鱼/金鱼是范围脉冲，都不在这一栏。
- 实现：[island_fauna.gd](assets/岛屿/lagoon_island/island_fauna.gd) 的 `_contact()` 在 `_tick_animal()` 之前结算。条件是 `AGGRESSIVE` 列表（目前只有 `FOX_MEAT`）且 `site.aggressor != 0`（正在追击玩家）；玩家与生物的平面距离不超过 `CONTACT_RADIUS`、高差不超过 `CONTACT_HEIGHT`、中间没有地面挡住（沿用 `_move_path_clear`）即扣 `CONTACT_DAMAGE`。没在追玩家的狐狸碰到不掉血。玩家在船上、骑乘、枕木休息、倒地或闪避冲刺中不结算。
- 去重：接触先于咬击结算，两者共用 `site.attack_ready_at`，同一次贴身最多结算一次；刚出生的狐狸保留原有 `0.8 s` 出手保护。
- 受伤记账：走 `island_run.gd` 的 `damage()`，因此会调用 `life.hurt()` 重新计 §07 的受伤延迟。
- 开关：`island_features.gd` 的 `FAUNA_CONTACT`（默认开启）。
- 数值（测试初值，待试玩）：`CONTACT_DAMAGE = 5`、`CONTACT_RADIUS = 0.85 m`、`CONTACT_HEIGHT = 0.9 m`、`CONTACT_COOLDOWN_MS = 1000`。
- 验证：新增 [fauna_contact_check.gd](tools/lagoon/fauna_contact_check.gd)（13 条断言）并登记到 `verify.ps1`（17 → 18 项），覆盖站开不扣、追击时接触扣一次并重计延迟、冷却内不连扣、冷却后再次扣、离开后先走完延迟再回血、咬击在自己的距离单独结算、没惹过的狐狸与兔子和死狐狸不扣；输出 `FAUNA-CONTACT-CHECK PASS`。
- 待确认：普通蜜獾是否也纳入 `AGGRESSIVE`；数值。

**§09 Boss 碰撞伤害与狐狸统一（2026-12-18 已实现）**

- 来源：玩家实机测蜜獾和钳将军，只有 Boss 脚底有圈时才有碰撞伤害。改前逐阶段实测，「回撤」阶段贴身不扣，其余与代码的阶段划分一致。
- 规则（玩家定案「破绽期不扣」）：[island_encounter.gd](assets/岛屿/lagoon_island/island_encounter.gd) 的 `_check_land_body_contact()` 在「逼近、蓄力、回撤」三个阶段结算贴身碰撞（蜜獾半径 `1.12 m` 扣 `10`，钳将军 `1.78 m` 扣 `12`，冷却 `0.95 s`，高差 `1.7 m`），与屏幕上有没有圈无关；「入场演出、破绽、击败后」不结算；「出招」只由出招碰撞结算，不叠加。
- 豁免与狐狸一致：复活中、闪避冲刺中、在船上、骑乘、枕木休息时不结算。不加视线遮挡检测。三头鲨不加贴身碰撞。
- 验证：新增 [boss_contact_check.gd](tools/lagoon/boss_contact_check.gd)（18 条断言）并登记到 `verify.ps1`（18 → 19 项）；`boss_rework` 回归同轮通过。

**§10 瀑布与洞窟石块碰撞（2026-12-18 已实现）**

- 范围：`SpringShale_*`（瀑布崖壁、上口、落水潭和洞窟，`152` 个实例）和 `Calcite_*`（洞顶钟乳，`88` 个实例）。`P_Rock2/3/4` 已有 `Habitat` 凸包碰撞；`PoolSlab_*`（西岸潮池石板）不在范围。
- 实现：新增 [island_rocks.gd](assets/岛屿/lagoon_island/island_rocks.gd)，由 `lagoon.gd` 的 `_ready()` 挂到 `Island/Rocks`，启动时按实例生成凸包（实测 `43 ms`），不改 `lagoon.scn`。凸包点烘入实例拉伸，碰撞体本身不带缩放；无头模式读不到实例变换时跳过。
- 边界：物理引擎把凸包的棱和尖倒圆 `5 cm`，石块主体与模型吻合（棱角处约 `4 cm`），很尖的钟乳尖端会短几厘米到几十厘米。
- 验证：新增 [rock_collision_check.gd](tools/lagoon/rock_collision_check.gd)（需真实渲染，登记到 `verify.ps1`，19 → 20 项）：`240/240` 生成且实体、表皮与凸包吻合、瀑布净空 `flow_clear=true`、`ROUTE` 两段试走走通、蜜獾场地 `blocked=0`；`boat_op` 无头回归确认岛心没有多出碰撞体。

**§06 篝火单烤与烤架订单（2026-12-18 已实现）**

- 数据与统一进食：[shore_items.gd](scripts/prototype/shore_items.gd) 末尾追加 8 种单件熟食（`ROAST_COCONUT..ROAST_FISH`，编号 `46..53`；生蟹复用 `GOOD_CRAB` 编号 `3`）与 4 道烤架大餐（`MEAL_FRUIT_BBQ / MEAL_FRUIT_SEAFOOD / MEAL_FRUIT_FEAST / MEAL_MEAT_BBQ`，编号 `54..57`），补齐 `ingredient_category()`（`fruit / meat / seafood`）、`is_edible()`、`is_feast()` 与 `tint_cooked()`；[ecology.gd](assets/岛屿/lagoon_island/ecology.gd) 放开全部 `Items.is_edible()` 进食（6 种生/熟果实沿用相机 `hand`，其余生肉/熟食/旧便当/大餐复用 `player.gd` 双手托举视图模型且保持第三人称投影正确）。生肉/生虾蟹直食仅加饱食度（`health = 0`），水果少量，单件熟食中等，大餐大量。
- 零级篝火（已定案统一长按单烤）：在 `COOKING_V2` 下，手持任意可烤生食材（果实/生肉/兔子/虾蟹/鱼）面向篝火提示「按住烤熟」，长按 `E` `1.2 s`（测试值）原位替换为对应熟食，松开/移开视角/切物/忙碌即打断不扣物；旧短按便当路径不再从篝火触发（`shore_pack.gd` 保留 `cook()` 供旧兼容测试与回退开关，旧便当 41..43 可读可吃可卖）；制饵小锅限定仅收生果实（`ingredient_category == &"fruit"`）。
- 一级烤架与夹单绳订单（新增 [island_cooking.gd](assets/岛屿/lagoon_island/island_cooking.gd)）：
  - 4 道固定餐名 + 多套可变类别配比（同名异配），基础价（测试值）：水果大餐 `18`、水果烧烤大餐 `26`、水果海鲜大餐 `28`、肉类烧烤 `30`；夹单绳交互交付按 `1.5×` 结款（`27 / 39 / 42 / 45` 点），同时最多挂 2 张活动订单（`order0 / order1` 带 `Label3D` 展示），完成或手动取消后 20 秒补新单。
  - 交互与防复制：对准烤架投合格生食材即扣除并展示在铁网上，未满额前可取消并原样退回（满栏时安全落于烤架旁），类别不对或已放够明确报缺项；凑齐立即进入 `10 s` 不可退料烤制（可离开，HUD 右上角同步倒计时条），烤好后大餐模型留置铁网待取（满栏暂留不丢）；空手按 `E` 打开订单板切换/取消。
  - 兔子向导白耳朵收购（已定案）：抛掷任意大餐给白耳朵按基础价（`1.0×`）结款，随机播出三句气泡之一（「哇，真是太美味了！」「谢谢，我最喜欢吃这个了」「要是有瓶啤酒就更好了」），**不关闭夹单绳上的现有订单**；自食与交付严格互斥。
- 资产与图标：新增 [render_cooking_assets.gd](tools/lagoon/render_cooking_assets.gd)，生成 4 套低多边形大餐盘装模型（`meal_*.scn`）与 13 张 256×256 透明正交图标（4 道大餐 + 9 种单件熟食，替换此前借用生浆果的占位图标），并在 `player.gd`、`ecology.gd`、`shore_pack.gd` 与烤架上对熟食模型统一施加暖焦糖烤色。
- 存档与 OP：`SCHEMA_VERSION` 升至 `6`，`state.cooking` 持久化活动订单、补单倒计时、已投食材、10 秒烤制进度与待取成品；OP `op_grill` 预设自动挂好同名异配双单（水果海鲜大餐 `果1 鲜2` 与 `果2 鲜1`）并备齐水果/海鲜/肉类原料。
- 验证：更新 [roast_check.gd](tools/lagoon/roast_check.gd)（27 条）、[island_check.gd](tools/lagoon/island_check.gd)、[tide_check.gd](tools/lagoon/tide_check.gd)，新增 [cooking_check.gd](tools/lagoon/cooking_check.gd)（29 条）并登记到 `verify.ps1`（21 → 22 项）；首岛专项、主线 `island` 与海岸 6 项全量回归均通过。

**§03 一级小屋落地（2026-12-19 已实现）**

- 开关：[island_features.gd](assets/岛屿/lagoon_island/island_features.gd) 新增 `HUT_LANDING_V2 := true`。
- 声音：[island_sound.gd](assets/岛屿/lagoon_island/island_sound.gd) 保留旧 `"land"` 供既有调用者不变，新增独立样本 `"hut_land"`（`1.65 s`、`46 → 32 Hz` 下滑低音 + 双级低通 `sub_low` 闷响，RMS 归一去除高频脆响）与通用进食 `"bite"`（`0.16 s`）；实测 `"land"`（`hf_ratio = 0.574`，`zcr = 4934.6 Hz`）→ `"hut_land"`（`hf_ratio = 0.027`，`zcr = 135.2 Hz`）。
- 烟团：新增 [rolling_dust.gdshader](assets/岛屿/lagoon_island/rolling_dust.gdshader)（基于 `normalize(VERTEX)` 的三维无接缝谐波扰动，`diffuse_burley, specular_disabled`）；[island_effects.gd](assets/岛屿/lagoon_island/island_effects.gd) 保留 `dust()` 不动供 Boss/蜜獾复用，新增 `ground_burst()` 在地基外缘（`1.98..2.25 m`）生成 22 个低面数 `SphereMesh`（非粒子、纯 Y 轴翻卷），门廊 `-Z` 前侧更外扩、更小且更早消散，确保门口不被遮挡。[island_run.gd](assets/岛屿/lagoon_island/island_run.gd) 在 `cut >= 5.0` 接地时刻触发新声与新烟团。
- 验证：新增 [hut_landing_check.gd](tools/lagoon/hut_landing_check.gd)（17 条断言，覆盖开关、音色频谱、`"bite"` 合成、熟兔第一/第三人称进食抬手与大餐中断、落地前无尘、22 球非粒子、门前提前消散、`3.5 s` 清空与旧 `dust()` 未变）并登记到 `verify.ps1`（22 → 23 项）；离屏复拍 `demo_hut_01/05/10/20.jpg` 确认无 UV 接缝、无侧倾与门廊清晰，`verify.ps1` 23/23 与海岸 6/6 全绿（详见 [LOG-053](docs/ai-log.md#log-053--2026-12-19--通用进食动画咬食音效与工单-07-03-一级小屋重低音球状烟团)）。

**§05 俯视地图与传送（2026-12-19 已实现）**

- 底图管线：新增 [capture_island_chart.gd](tools/lagoon/capture_island_chart.gd) 正交俯拍真实椰影湾（`CAM_CENTER = (-15, 180, 2)`、`ORTHO_SIZE = 272`，导出 `256×256` 高程与浅水掩码）→ [build_island_chart.py](tools/lagoon/build_island_chart.py) 合成暖羊皮纸与等高墨线风格手绘海图 [island_chart.png](assets/岛屿/lagoon_island/island_chart.png)（`1024×1024`）及世界↔UV 转换模块 [island_chart_meta.gd](assets/岛屿/lagoon_island/island_chart_meta.gd)（正逆转换误差 `< 2 cm`）。
- 界面叠加：[island_hud.gd](assets/岛屿/lagoon_island/island_hud.gd) 的 `_draw_map()` 渲染宽幅海图弹窗（左侧海图 + 右侧 10 地标距离列表 + 矢量图例 + 传送策略提示条），实时叠加 10 地标图钉（支持鼠标直接点击）、目标菱形、木舟位置/沉船叉号、按 `cam.global_basis` 与水平 FOV 计算的发光视野扇形和朝向箭头。
- 传送总开关：[island_features.gd](assets/岛屿/lagoon_island/island_features.gd) 新增 `MAP_TELEPORT := true`；[island_run.gd](assets/岛屿/lagoon_island/island_run.gd) 新增 `map_teleport_override`、`teleport_enabled()` 与 `_teleport()`（OP 模式强制放行）。`travel()` 保留给读档、死亡回营、结局返营与安全保底；地图确认/图钉点击、`H / X / F3` 以及 [lagoon.gd](assets/岛屿/lagoon_island/lagoon.gd) 的 `C / G / O / P / U / I / Y / F1–F4` 全部受开关统一控制。
- 验证：新增 [map_check.gd](tools/lagoon/map_check.gd)（18 条断言，使用 `root.push_input(ev, true)` 避免无头拉伸偏移）并登记到 `verify.ps1`（23 → 24 项）；`--headless` 与 `--fullscreen` 双模式均 18/18 通过，离屏截图 `demo_map_open.jpg`、`demo_map_boat.jpg`、`demo_map_locked.jpg` 已目检（详见 [LOG-054](docs/ai-log.md#log-054--2026-12-19--工单-07-05-俯视手绘地图与传送总开关落地)）。

**顺序与依赖**

1. 补跑基线回归（2026-12-18 已完成），再建特性开关与 schema 迁移骨架。
2. §07 饱食度回血、§08/§09 接触伤害、§10 石块碰撞、§06 完整单烤与烤架订单全流程、§03 一级小屋重低音球状烟团（连同通用进食动画与咬食音效）以及 §05 俯视手绘海图与传送总开关已全部实现并通过自动化回归（2026-12-19，待玩家集中实机终验）。

每步先跑新增专项与全量回归，再交用户实机试玩；自动检查与玩家验收分别记录。

### 4.21 工单 08 实现边界

**A 至 F 批已可试玩 · 双 Boss 难度待评**　优先级和体验验收见[工单 08](docs/工单_08_椰影湾战斗演出与系统调整.md)，镜号见[双 Boss 分镜](docs/椰影湾_双Boss演出分镜.md)。沿用 F5 单人权威和 F6 海岸房主权威。未落地的接口名为候选，§4.19–4.20 与 §5 仍描述运行基线。

#### 已接入的 OP 试演路径

[IslandOP](assets/岛屿/lagoon_island/island_op.gd) 先清空存档路径和旧场景，再经 `_begin` 复用模型移交、军刀与手枪。只有选中演出预设才挂载 [BossRehearsal](assets/岛屿/lagoon_island/boss_rehearsal.gd)。`IslandEncounter.tick` 分流到样片，`hit` 在原瞄准检查后分流到试击。两条路径均在旧伤害与胜利结算前返回。样片暂停普通潮汐更新，`clear` 还原视角偏好与天气，按遭遇释放临时物。预设初始化取景，轮内与重播不重置玩家视线。

- 调度器维护预设、轮次、分段、阶段、待转场与有界事件列表。通过 `island_event("boss_preview", item)` 发出位置、锁点、朝向、时刻和事件详情。射线与扫掠记录预测，毒刺按进出边沿触发。跨半、击败、天亮由测试键注入。单招循环不参与正式存档。
- [蜜獾](assets/岛屿/lagoon_island/boss_badger.gd)沿用共享步态和四髋。测得模型宽约 1.28 米，冲锋以半径 0.65 米前探，蜷身另用球形扫掠。[六组岩面](assets/岛屿/lagoon_island/boss_summit.gd)取自岛上页岩与山石，按同一变换烘焙凸包。层 1 阻挡行走，附加位仅供撞岩查询。缺口转回不计数，眩晕积分和计时与实战共用。
- [钳将军](assets/岛屿/lagoon_island/boss_general.gd)使用原壳体与双钳，试演时增加六足、眼柄转轴。预警、落影与接地使用同一锁点。脚底投影、垂直差、遮挡和闪避参与落印预测。[地面与水体表现](assets/岛屿/lagoon_island/boss_signals.gd)沿坡采样，锁点后分帧准备沙沿，接地驱动起伏。壳面砂粒按局部坐标附着。复用落屋翻卷烟团和已缓存的撞击音。第一人称与第三人称在陆地样片可自由切换。
- [钳将军特效](assets/岛屿/lagoon_island/boss_breakwater.gd)挂在当轮动作的临时节点下，沿用动作时钟。陨石锁点后按坡度和海岸线预采样，接地启动贴地、翻卷和悬尘三层，按深度软化交界。远海跳过沙尘。出水前批量绘制气泡与破泡涟漪，复用 `splash_small`。隆起、主水柱、外浪和白沫共用环形网格，起跳高度驱动柱身，回落关闭主柱。飞溅按各自抛物线运动。天亮、重播和切预设释放效果，不增加命中段。
- OP 两种腾空共用 `_flight_height`，高度以锁定落点为基准。陨石和破水分别用 0.50、0.55 秒上升至 4.15、4.59 米。起跳附加位移按剩余上升时间的三次方衰减，到顶时与自由落体的高度、速度和加速度连续。下落时长由项目重力和高度计算。水柱保留原 1.65 秒时钟。陨石触地只预测一次，在反击窗口内压缩回弹。
- [试演调度器](assets/岛屿/lagoon_island/boss_rehearsal.gd)在陨石、破水回落或双钳接触时启动一次镜头反馈。按玩家与落点的距离衰减，渲染帧更新俯仰和少量侧倾。每帧先扣去上帧的震动角度，再叠加新角度，保留转镜和后坐。0.72 秒回稳，重播、中断或离场立即清除。试演跳过潮汐更新，由 `island_run.gd` 在通用特效前恢复相机偏移基准。
- 测试场沿 `shore_prototype.gd`、`shore_items.gd`、`wildlife_motion.gd` 复查。复用共享动物动作、鱼和贝壳资源，双 Boss 的分段与 OP 调度局限于首岛。正式流程的生命跨半、潮汐来源移交、选点与伤害结算见下文。

#### 演出和伤害分开验收

- F5 的 [BossDirector](assets/岛屿/lagoon_island/boss_director.gd)统一分段、地面圆、扫掠、回震和记录。[蜜獾](assets/岛屿/lagoon_island/boss_badger.gd)与[钳将军](assets/岛屿/lagoon_island/boss_general.gd)分别驱动动作。`boss_preview` 由演出预设接收，仅预测，`boss_combat` 对应普通首岛和 OP 实战，`crab_passage` 对应潮汐进退场。三者分别维护时钟和记录，不占用其他遭遇的受击状态。
- [BossCombat](assets/岛屿/lagoon_island/boss_combat.gd)持有轮次、半血排队、单段去重与刺毒倒计时。招式伤害表为 `POWER`，钳将军前后两个轮换表为 `FIRST` 与 `SECOND`。攻击命中与原贴身规则共用冷却，破绽期间不结算接触伤。按遭遇保留最近 160 条记录，实战附带分段时长、已过时间和双方当时生命。结算、装备及首胜仍由原战斗和存档层负责。
- [BossPassage](assets/岛屿/lagoon_island/boss_passage.gd)按沿途高度与三道射线选取涉水路径，按累计路长采样。深水船钓在破水点十米内找岸，其余召唤最远查二十四米。无岸时在船侧水战。自然个体天亮先撤销战斗归属，退场沿用同一个模型，没顶后才释放。潮印召唤可跨天。

- [IslandEncounter](assets/岛屿/lagoon_island/island_encounter.gd)持有战斗状态。把招式进度和生命阶段分离。沿用 `TRACK → TELL → STRIKE → OPEN → RECOVER`，另记半血是否已触发、待转阶段和当前招式。首次从大于半血降到小于等于半血才排一次转场，按当前生命乘二与满血比较，避免取整。已击败或撤退优先，卡沙和眩晕时先兑现实有破绽。转场不改变角色模型和相机归属。
- [工单 12](docs/工单_12_椰影湾Boss持续受击与血量重算.md) 由 `IslandEncounter._targetable()` 检查实战归属、黎明和击败状态，`hit()` 与 `claw_hit()` 共用 `_resolve_hit()`。山巅蜜獾、钳将军接战后含警戒与转场均可受击，`OPEN` 以外乘 `1 - LAND_REDUCTION = 0.58`。破绽期全伤，钳将军眼部此时有 1.28 倍部位倍率。远射在逼近时触发半血，逼近段结束就执行落印，普通招式的距离和高差要求保留。
- 每次攻击记录遭遇号、攻击编号、分段号、锁定位置和朝向、命中形状、有效时间和取消原因。按分段和目标去重。取消时废弃后续投射物、预告和接触体。接触、主动攻击与无害演出分别标记，落地跨帧仍能结算一次。伤害与特效复用同一个接触事件。
- [OP](assets/岛屿/lagoon_island/island_op.gd)已加逐招复播、模拟跨半血与天亮、清空地刺、近壁、无岸和灰屏反胃滤镜。起点 6 是洞湖，7 和 8 是受损木舟与零体力落水。记轨迹、预期命中、撞击累计、状态来源、取消原因。单招保留无伤复播。F 批增加六种实战起点，首轮参数及反馈路线见[工单 08 F](docs/工单_08_椰影湾战斗演出与系统调整.md#f-批双-boss-实战试玩)。复用[动物动作](scripts/prototype/wildlife_motion.gd)、[翻卷烟团](assets/岛屿/lagoon_island/island_effects.gd)与[音效](assets/岛屿/lagoon_island/island_sound.gd)，按遭遇清理。

#### 蜜獾的场地与碰撞

1. 从 `MOUNTAIN` 按真实体宽和斜坡采样，复测目前 11.8 米退出条件。新岩壁优先选现有可达实岩。若不足，在平台边缘补分段岩体，模型与实体共用变换，给有效撞面显式标记。验证未升营、升营后、登山与退路。空气墙、植物、战区边界和地面法线不计撞击。
2. 每段连冲先定向再锁点。连续扫掠身体经过的体积，取最早有效碰撞。起滚原地掉刺，二阶段跃岩回滚落地再掉一根，急停不掉刺，等蜜獾脱离初始重叠后才允许回撞。玩家进入完整刺时触发一次受击与中毒，持续接触不按物理帧重打。撞碎时先撤销伤害形状，再播碎屑。若同一时刻撞碎和触刺，建议优先碎刺。场地上限与新刺位置要保证可走通道。
3. 半血前撞墙或撞刺立即进入眩晕破绽。半血后继承余刺，新一轮弹球从零计数。碎刺加 2 分，岩壁接触从离开到再次进入加 1 分。同一墙面拼接、贴墙及角落重叠只算一次撞击。按法线反弹，余下物理步继续扫掠，限单步迭代并做脱困。累计 8 分且满 10 秒后在安全地面停滚并眩晕。逐段校验无刺时仍存在反弹路径。重试、撤退、击败或切槽均销毁刺和计数。

#### 钳将军的招式与进退场

[工单 11](docs/工单_11_椰影湾Boss战演出第二轮优化.md) 的第二轮规则由实战与演练共用。仅自然出场走冒泡段。[工单 12 第 04 项](docs/工单_12_椰影湾Boss持续受击与血量重算.md#04-用印拉起钳将军立即开战)让用印收竿直接进入 `FIGHT`。收竿前保留饵格编号，避免切换武器时重置钓鱼状态导致漏扣印。`IslandEncounter` 从破水起负责血量和受击，`BossPassage` 只驱动原模型沿入场路线移动。到位后同场继续，撤战或击败时终止入场。海鲜炮台三波共用离口点和锁向，每条鱼按离口时刻独立计程，命中与闪避按波次去重。按工单 12，自然挑衅剩 1740 血，用印 1750 血，跨过 875 后先结清当前破绽。落印后拔钳继续进攻，落鱼独立播放。

| 动作 | 生效条件 | 结束与互斥 |
|---|---|---|
| K1 横行霸道、K2 海鲜炮台 | 预告横移带再扫掠。炮弹校验地形和受击目标，随遭遇取消 | 炮弹不可拾取。半血落鱼与此分开，无碰撞与奖励 |
| K3–K4 蟹壳陨石 | 预告落点、腾空、落地一次、陷沙、拔壳。与出场跃水分开 | 陷沙进入 `OPEN`，解除减伤且无接触伤。远海以水面受困替代沙地表现，保留破绽 |
| C1–C3 借海落印 | 仅首次半血转场。[工单 15](docs/工单_15_钳将军翻海复印三重水带.md)岸战三圈半径 3、7、11 米，宽 1.6 米，角色半径按 0.35 米，同层无遮挡、相切命中、闪避豁免。同拍最多 32 点。远海保留五米实心圆 | 岸战 2.82 秒内移速保留 40%，起手无地面环影和边线，水珠升入空中三环后原位重砸。接地恢复移速，拔钳续攻。浪花与鱼雨无额外命中 |
| K5 潮汐剪刀 | 转场结束后加入水刃，按锁定朝向向前扫掠 | 实墙阻断，不与五米圆叠放。退场时清除在途水刃 |

- [IslandTides](assets/岛屿/lagoon_island/island_tides.gd)负责非战斗个体。原 `SURGE` 拆成破水、腾空、回落、涉水，先在当地水面上方 4–5 米做壳体净空检查。回落后才开始找浅滩逐步上岸。远海无岸切换为船侧水面移动，不吸向玩家。两个来源共享入场，来源标记跟随同一模型移交。
- 交战仍用 `transfer()`。自然个体黎明时先撤伤害、受击、血条、预告和在途事件，战斗模型按全局变换交还潮汐层，解绑后清战斗子节点。避免直接走会释放模型的 `_finish()`。空中先无害落水，岸上沿可达路径回撤，遇阻重选，没顶后回收。退场占用唯一实例直至结束。已确认击败优先，本步新命中晚于天亮。付费召唤可跨天。切槽、死亡、读档与 OP 重置取消残留回调。存档保留本夜资格。

#### 潮汐之印与蟹钳

- [收竿](assets/岛屿/lagoon_island/island_angling.gd)在抛出时记录本竿编号、饵格和枚数。落水时按首岛场景、[洞湖剖面](tools/lagoon/grotto.py)、水面高度和洞顶射线确定去向。有效洞内用印跳过 Boss 资格检查，洞外保留原召唤。未用印沿用原鱼池。错过、提前收竿和中断直接清场。
- [物品表](scripts/prototype/shore_items.gd)末尾追加 `TIDE_CLAW`，沿用共享持物、手臂和近战轨迹。商店 `data.melee` 索引不变。成功收竿先关闭本次结算，再重验印。按[背包](assets/岛屿/lagoon_island/shore_pack.gd)空格或干地决定去向。编号、交付和扣印合并提交，写入失败回滚。快捷栏、额外手持、世界掉落和架边暂挂均保留同一编号。烤架现有配比与烹饪计时不变。
- [蟹钳动作](assets/岛屿/lagoon_island/island_claw.gd)按装备编号区分按压。释放短按触发扇形横扫，持续按住 0.32 秒开始喷泡，松开不补近战。每 0.15 秒发一簇，最多 10 簇、射程 13 米，每簇只结算一次，装饰细泡无额外命中。两种攻击均受实体遮挡，复用生物、渔获及 Boss 结算。参数供试玩，第二岛另验。
- [自然夜潮](assets/岛屿/lagoon_island/island_tides.gd)中，横扫或飞行中的泡泡命中登岸巡逻的钳将军时，交接原模型并按挑衅首击扣 10 点。飞行中的泡泡按实际接触判定，不复查玩家此刻的朝向。开战的那一击不再结算横扫或喷泡伤害，后续攻击按命中时的减伤与部位判定。
- 通过 `-- --op --claw-lab` 直达起点 6。主线首胜、破裂钳、船权与蟹钳获取相互独立。双 Boss 分招模式仍只记录预测命中。

#### 相机、水体和木舟

**B 批实现 · 2026-12-20**　首岛进入 OP 后选起点 7 或 8。新增参数只用于本轮试玩，保存格式沿用 v8。

- **相机。** [控制器](assets/岛屿/lagoon_island/island_controls.gd)维护步行与驾驶两份会话偏好。站在甲板沿用徒步视角，坐下掌舵和冲浪板使用驾驶视角。复用 [Player](assets/角色/player.gd) 的 `apply_view_mode()`、`view_changed`、划桨握点和手持物。F6 继续用原生 `SpringArm3D`，F5 的外置镜头从眼位向肩后做半径 0.17 米的球形扫掠，碰墙立即缩短，离墙逐步放开。换座和上下船时保留上一帧与新跟随点的差值，再随船衰减。镜头转向与 [木舟操舵](assets/岛屿/lagoon_island/night_fishing.gd)分离。
- **转镜时序。** F5 的人物和操舵仍按物理步推进。[首岛根节点](assets/岛屿/lagoon_island/lagoon.gd)在静态模型入树前开启物理插值，根节点默认不向子节点传递插值。运行时只给船和船上角色开启，避免栈桥、枕木等模型显示在世界原点。外置镜头保持手动更新。右摇杆输入、肩后位置与收臂在同一渲染帧计算，跟随人物的插值位置。换座等到角色实际就位才启动过渡，清掉旧的插值历史，退出场景还原本次开启的插值开关。
- **输入与瞄准。** `V` / Back 切换，书页优先。观景台 `Tab` 远眺，其他场合兼容原 `Tab` 切换。远眺、倒地与重生保留原偏好。准心选中后，第三人称再用角色位置核对距离、眼位复查地形和船体遮挡。坐下时清除手枪瞄准和残留变焦。世界标记显示从角色到目的地的距离。
- **落水。** [水中状态](assets/岛屿/lagoon_island/island_water.gd)在行走前处理纵向速度，移动后用[当地水位](assets/岛屿/lagoon_island/island_angling.gd)采样。脚底水深达到 0.25 米转游泳，最深约 1.94 米。没顶按角色高度 1.80 米计算，入水加 0.035 米滞回，露头停扣。没顶每秒扣 12.5 生命并打断回血，死亡走原有 4 秒回营。普通蹬水由深度和重力推算初速，成功才从 10 格中扣 1 格。耗尽后仍能以 1.95 米/秒游向船或浅滩。脚底射线复核干地或甲板，持续支撑 0.045 秒才补满。露头、空中、水底和坐桨位不补。
- **借力。** 复用共享 `Player._try_brace_jump()` 的胶囊、同次腾空记录和实体及全局冷却。F5 限定可用木舟 RID，没顶时向上探到水线船舷，检查中间的墙。借力成功发出 `water_kick` 事件并标记 `boat=true`，体力不变。`E` 爬船仍独立判定，按当地水面补偿船体倾斜。F6 保留贴动物借力和原水域消耗。
- **维修。** [主流程](assets/岛屿/lagoon_island/island_run.gd)在木舟已解锁、可见、漂浮且未沉没时调用 [Canoe.repair_hull()](scripts/vehicles/canoe.gd)。有 Boss 战、野兽追击、受伤或新船损时重计 8 秒，暂停不计时。之后每秒加 2，最多 100。靠泊不满修，沉没仍需回栈桥重召。`hull_changed` 只同步实时耐久，沿用原有保存时机。读档保留小数耐久，从头等待，无离线收益。

#### 生态、拾取和低血画面

- [共享动物](scripts/prototype/shore_wildlife.gd)负责追击、扑跃和落地判定，[首岛适配](assets/岛屿/lagoon_island/island_fauna.gd)负责伤害与掉落。狐狸先更新已开始的跃扑，再判断追击。沿弹道做 12 段球形扫掠，地面法线用于落影。起跳后目标锁定，捕兔还要复核实例代数。起跳点到实际顶点的垂直差为 4–5 米，水平射程独立。实际位置与可见模型只叠加一次抛物线高度，动作层仅调肩、尾、腿。起跳前检查顶空和落点，落地复核活目标、范围、遮挡和所有权。空中不判地面接触。跳扑、咬击和追击接触共用一次有效命中冷却。海岸房主决定轨迹和结果，客户端在固定物理步插值。狐狸快速转向或腾空时临时按 30 Hz 同步姿态，平时沿用原间隔。首岛对玩家起扑时预留 0.76 米身位。
- [首岛野外领地](assets/岛屿/lagoon_island/island_elites.gd)取代两个低地巡游点。升营后洞内三处固定标识，山坡东西各用一组候选点。采样复核地表、坡度、水位、四周净空与洞顶，限定在洞内地面约 10.3 ± 1.85 米，排除入口和山顶战区。警告距离 5.9 米，持续至少 0.75 秒且逼近 3.55 米内转追击，或受击后反击。离开约 7.2 米领地后回巢。死亡先关闭碰撞并保存冷却，再生成两份独立肉。补刷还要求玩家离开 8 米，山顶奖励独立。
- [选物](assets/岛屿/lagoon_island/island_focus.gd)保留实体标识与距离复核，浆果渲染与命中共享不随镜头翻转的锚点。柜、架、柱用静态实体，订单牌、食材和空网用独立可选区域。朝向、遮挡、距离均合格后，优先选真实命中食材，其次空格或订单，最后整架。避免自己新增的实体挡住全部交互射线。
- 通用伤害、Boss、没顶和毒素都经 `lose_health` 在生命实际减少后发 `health_lost` 事件，携带来源、扣减前后生命和方向。保留原有豁免与 `life.hurt()` 延迟。[受击反馈](assets/岛屿/lagoon_island/damage_feedback.gd)在反胃之后、HUD 之前对世界做去饱和与晕边，0.76 秒内合并脉冲，减弱选项将红边强度降至 22% 并改用静态红框，移除重复的 Boss 全屏红色覆盖。生命比例驱动世界去饱和，HUD 和关键预警独立合成或用保留亮度、形状的标记。持续伤害合并画面脉冲，重生和读档清瞬态。

- [现有海蜇中毒](assets/岛屿/lagoon_island/island_fauna.gd)只有一对毒计时器。提取来源、持续时间、强度和下一跳，按来源区分海蜇、毒刺、奇妙便当和焦食，避免食物获得海蜇眩晕。微焦给毒，焦透再叠独立反胃计时。渲染在世界层扭曲，保留中心瞄准与预警位置，HUD 后合成。第三人称在共享角色的皮肤和服装实例上叠加[反胃材质](assets/岛屿/lagoon_island/food_flush.gdshader)，黑线按头部 UV 绘制，避开眼睛和嘴。切回第一人称或反胃结束时恢复原叠加材质。重置与切槽清理效果，读档恢复本槽未结束的食效。多来源叠加规则和时长留待调校。

#### 营地与火候 · C 批实现

- 首岛复用[海岸火堆](assets/营地/campfire.tscn)的石圈、木柴和火焰。室外设施各挂局部盒体，跟随一级屋变换和落地状态。下落末段按盒体水平投影避让。读档时再按高度区分设施内部和台面，只有嵌入其中的人物和掉落需要移出。绳和单据不挡人，正反两面显示同一订单。食材展示更新不销毁碰撞。灌木只淡出枝叶，果实留在枝头。交互按白边实体复核存活、归属、距离和视线。同株多果在射击容差内时优先选中白边果，其他植株仍按距离遮挡。
- [火候](assets/岛屿/lagoon_island/island_heat.gd)沿用原物品 ID，生料为 0，单件熟食为 1–4，旧熟食默认为 1。按下时记住手持格、物品和档位，持续对准 1.2 秒只推进一次。按格或实体传递火候，模型按实例设置[材质](assets/岛屿/lagoon_island/roast_surface.gdshader)，沿用原贴图或顶点色。旧两种烤蟹首档保留原模型表现。
- 现有烤架按原料类别收生熟食材。装盘前可整批退料或按备料修订号取回一件，旧请求作废。按点火时仍在架上的食材计算最重焦食档，成品只携带 0、3、4。只在实际吃下时结算。[食效](assets/岛屿/lagoon_island/food_effects.gd)与海蜇独立计时，重复食用刷新毒时长。微焦不新加反胃，也不抹掉已有反胃。暂停菜单可在本次运行中关闭世界扭曲，HUD 和第三人称贴身表现保留。
- **当前存档 v14**　`inventory.heat` 以格位为键，`-1` 表示额外手持。掉落行在配比和蟹钳编号之后追加火候。`cooking.staged_heat` 与备料逐件对应，`batch_heat` 跟随烤制和待取成品。`food_effects` 存剩余毒时长、反胃时长和下一跳。旧档缺项按 ID 回填，旧餐无惩罚。`lore` 收录 09 航海册页。v1–v8 和 08、09 两种 v9 均可读，缺失的另一组字段按初值处理。兼容 v10 整合档和 v11 三格料理。v12 用 `elites` 按领地记录山坡候选点、代数、生命和剩余补刷时间，和背包掉落一起保存。v13 记录日刷状态和新时钟。v14 将普通蜜獾满血从 4 改为 88，旧档按比例换算，保留死亡和重生计时。首次正式写入升级到 v14，旧构建无法回读。更高版本及主备双损坏继续只读。OP 使用空路径。

#### 烤架与存档

**D 批实现**　[三格烤架](docs/工单_08_椰影湾战斗演出与系统调整.md#d-批三格自由料理试玩)将订单从点火条件中移除。`staged_items / staged_heat / staged_slots / staged_uid` 按相同索引保存物品、火候、物理格和蟹钳编号。`pending` 保存未领装备，`inventory.pistol_mag` 保存弹量。旧单的 `old` 记录独立投料。旧版在途餐没有原料快照。

1. [IslandCooking](assets/岛屿/lagoon_island/island_cooking.gd)将订单、三格容器和加工批次解耦。格位保存原物品 ID、火候、装备标识，批次保存阶段、配比、经过时间和唯一成品。订单只做验收、补单与付款。输入命令带格位与当前物品标识，旧焦点失效时拒绝。每条命令先校验容量和资格，再与[背包](assets/岛屿/lagoon_island/shore_pack.gd)同步提交一次。
2. 空架 → 备料 → 满三件烤制 → 满进度装盘 → 待取。取料和完成均推进修订号，迟到的请求作废。已满进度则只可取成品。完成时原子转换原料、装备返还记录与成品。纯可返装备分支直接进入退还，黑烟后无成品，不能套用默认转盒。装盘动画显示原物快照，读档直接进入待取。任何时候原物、待领装备、可取成品只存一份。找回装备检查烤架占用及返还区。
3. [营地](assets/岛屿/lagoon_island/island_camp.gd)通过[炉面显示](assets/岛屿/lagoon_island/grill_display.gd)管理三个展示点，切换订单只更新文字。炭火和火舌参考[营地火焰](assets/营地/campfire_flame.gdshader)，火候参考[烤蟹](assets/营地/roasting_crab.gd)的两个材质参数。熟度与火焰不按帧重建模型。`ShaderMaterial` 与标准材质各有适配入口，只改实例参数，图标与模型来自同一档位。投掷、丢弃、换格和额外手持位沿用 v7 配比元数据的传递路径。
4. 三格按果、肉、鲜的计数元组归类，七种餐名覆盖十种配比。新订单池从三件配方生成。按任意顺序投料都得到同一结果，交付继续核对配比。非食材混入优先判奇妙便当，纯装备例外优先处理。熟食按原始食材类别计数。以当前三格的真实火候计算最重负面效果，焦透高于微焦，其余无焦食惩罚。装盘时随配比写入成品，仅在进食时触发。微焦中毒，焦透中毒加反胃，同一餐不按焦食件数叠加。中途撤换后重新计算，不读取过程变色。
5. **A2 存档为 v8。** 保留旧 ID，背包新增蟹钳序号上限、格位编号、手持编号、暂挂编号及掉落记录末尾编号。加载时检查重复和范围。旧档沿用原配比和料理状态。C 批 v9 已扩展单件火候、成品继承与剩余食效。D 批 v11 增加通用退还区与旧单标识，用 v1–v10 构造样档，覆盖旧便当、无配比餐、两件和四件旧单、备料中、烤制中、待取、掉落和手持。v7 开烤后已清原料，迁移仅恢复成品 ID、已有配比与进度，不虚构可退原料。旧成品没有焦食记录时按无焦食惩罚读取。这类在途餐保留旧计时且不可退，完成后回到三格规则。未开火的旧单按旧路径完成或取消，不再生成两件和四件单。高版本、双损坏只读，OP 和自动化继续空路径或隔离目录。改格式后回滚用备份副本，不能强降版本或让旧构建覆写。

#### 工程验收

[boss_preview](tools/lagoon/boss_preview_check.gd)、[claw](tools/lagoon/claw_check.gd)、[survival](tools/lagoon/survival_check.gd)、[view](tools/lagoon/view_check.gd) 和 [camp_heat](tools/lagoon/camp_heat_check.gd) 与 [lore](tools/lagoon/lore_check.gd) 以及 [grill](tools/lagoon/grill_check.gd) 及 [danger](tools/lagoon/danger_check.gd) 及 [boss_moves](tools/lagoon/boss_moves_check.gd)、[crab_lifecycle](tools/lagoon/crab_lifecycle_check.gd) 已列入首岛 36 项。下表其余拟增用例待相应批次接入。先建立失败用例再改规则。确需替换旧断言时在日志说明新旧语义，保留仍适用的边界。

| 范围 | 现有检查 | 补充验证 |
|---|---|---|
| 08、09 | `boss_preview`、`boss_rework`、`boss_contact`、`tide`、`island`、`boss_moves`、`crab_lifecycle` | 逐阶段观测无刺、连续顶墙、混合累计、陨石卡沙跨半、一次转场、落印边界、炮弹与水刃取消、远海和黎明归海 |
| 09 洞窟 | `tide`、`save_system`、`cooking` | `cave_claw`。洞内重复钓获和跨档重进、分层落水、一次扣印、失败保印、点按与长按互斥、装备暂存和首胜隔离 |
| 01、02、07 | `view`、`survival`、`boat_op`、`options`、`reef`、`save_system`、`staging_edges_check.gd` | 落水、露头、登岸分测，溺水由实际没顶触发。实机补测低矮洞壁、远眺与连续转镜。海岸另测水域、乘客、换座 |
| 03、06、10、11 | `reuse`、`pistol_upgrade`、`roast`、`cooking`、`save_system` | `camp_heat` 已覆盖碰撞、采果、现行退料、火候和食效。D 批 `grill` 覆盖三格转移，旧版已点火餐仍不可退。十种配比排列、生熟混放、最差火候继承、撤换焦食、纯装备、跨档还原和食效复测。实体射线、四档同屏、双面文字必须真渲染 |
| 04、05、12 | `fauna_contact`、`rabbit_quest`、`vitals`、海岸生态与 LAN | `danger` 已覆盖野外个体、跃扑与低血，另需实机核对路线和预警。洞内三只、同高山坡、扑跃实高、同帧竞态、低血叠加中毒反胃、首胜隔离 |

每批跑受影响的专项，合入前跑 [verify.ps1](tools/lagoon/verify.ps1)。修改共享脚本同时跑 [run_checks.ps1](tools/run_checks.ps1)，覆盖海岸六项和双进程联机。同路径测试串行。保留 1080p、关闭垂直同步、至少 60 FPS 的既有要求。另记录双 Boss 高峰帧耗时与 p95、清场后残留节点和重复召唤表现，720p 检查提示与低血叠加。固定步只验证行为，不能用来背书实际帧率。

### 4.22 工单 10 原地脱战

**优先级**　[实战](assets/岛屿/lagoon_island/island_encounter.gd)先保留已经确认的击败。死亡由原流程回营。存活时 Esc、超时、领地或海域退出、自然黎明统一调用 [withdraw](assets/岛屿/lagoon_island/island_run.gd)。停止伤害、毒刺与在途投射物，先交还需要继续活动的模型，再清战斗和血条。跳过传送、补血、修船与胜利结算。保留当前步行、游泳、甲板、桨位，常规回血和缓修仍按自身条件计时。

**山巅蜜獾**　[巡逻层](assets/岛屿/lagoon_island/island_tides.gd)接回原模型并恢复动作。按平台中心距离计算，超过 11.8 米解除重战限制，重新进入 9.6 米内并满足可见与可操作条件才开战。撤战后在圈内恢复非战斗位置时也要先离开。

**钳将军**　实战每个物理步在新攻击前，检查钳将军当前位置到存活玩家的水平距离平方。≤ 50² 继续，范围内无人立即脱战。站立取角色位置，掌舵取实时座位。空船不参与。F5 当前只有本地玩家，将来由房主遍历存活参与者，有一人仍在范围内即保留战斗。

| 触发 | [进退场](assets/岛屿/lagoon_island/boss_passage.gd)与下一状态 |
|---|---|
| 自然夜间拉脱或 Esc | FIGHT → RETURNING → ROAM。同一模型无害落地、沿登岸路线返回。回岸前不能受击或重召。重战重置生命，挑衅只扣一次 10 点，夜次不变 |
| 自然黎明，包括回岸途中 | 立刻改为 RETREAT → ABSENT。撤销攻击、归海没顶后释放个体槽 |
| 用印拉脱或 Esc | 同样进入 RETREAT，消耗不回滚。用印免于黎明退场，仍接受主动撤战和 50 米判定 |

**三头鲨**　保留原有登岸和沉船后游离深海条件。超时与 Esc 同样原地收战，退出深海后重入可再战。详见[工单 10](docs/工单_10_椰影湾试玩修改.md#10-boss-原地脱战)及[专项验证](tools/lagoon/disengage_check.gd)。

**工单 10 试玩规则**　[05–09](docs/工单_10_椰影湾试玩修改.md#05-山巅蜜獾场地岩石常驻)中，六组山岩随岛加载，栈桥按 14 根柱脚分别阻挡。首岛可食用品可拖放或按 `F` 装饵。新增食物饵咬钩消耗一份，不按火候改变权重。v13 可选字段 `inventory.bait_food` 记录各格火候与配方，`shark_seen` 记录本次外海是否已经迎战。旧档缺省为空和假。

### 4.23 工单 10 平台、蜜獾与时钟设计

**实施进度**　[工单 10](docs/工单_10_椰影湾试玩修改.md#2026-12-22-蘑菇平台与山巅蜜獾试玩)第 11～15 项已接入，单人战长和难度待玩家复验。营地按 `Island/Rigging` 的杆身顶点生成四个独立凸包，两组彩旗中间均不设碰撞。

**蘑菇与树冠**　[岛上攀爬组件](assets/岛屿/lagoon_island/island_camp.gd)将六个菌盖从单向树冠层分离，用三层菌盖网格的局部顶点生成一个共享凸包，斑点仅作装饰。第五阶上移 0.23 米，顶面高于下层树冠。角色已踩到实体时跳过 `land_on_crown()`，普通树冠仍只接住下落中的角色。[攀爬回归](tools/lagoon/canopy_check.gd)逐个检查菌盖轮廓和顶、侧、底阻挡，再通过连续跳跃核对实际落脚物。

**冲锋、跃岩与回滚**

1. [蜜獾动作](assets/岛屿/lagoon_island/boss_badger.gd)在锁定时读取目标脚下支撑与真实高度，区分岩顶、地面和空中。两阶段优先追岩顶。一阶段平地保留原引撞，二阶段每两次有效撞岩安排一次主动跳岩。高处追击与主动跳岩重合时只跳一次。
2. 保留[场地](assets/岛屿/lagoon_island/boss_summit.gd)的六组真实岩壁和入口。近墙起跳前检查顶空、岩顶与返场落点。复用[共享野生动物](scripts/prototype/shore_wildlife.gd)的 `leap_point()` 曲线，沿弧分段扫掠体积。狐狸跳扑规划限制起终点高差，岩顶目标另做落点校验。无可达路径时重新选合法起跳点，禁止穿墙、瞬移和在场地缺口触发虚假撞击。
3. 岩壁接触保留三维法线。俯视回滚以 70% 概率瞄准玩家、30% 概率选场内随机方向，触顶锁定后冻结本段目标。一阶段保留预警，二阶段立即回滚且不提前转向、不显示方向线或落点圈。用真实位移和遮挡判断空中命中，保留闪避，演练和实战共用轨迹。第一阶段追高时完成跃击再在安全落点结算撞击眩晕。
4. 二阶段分开统计眩晕积分和本轮玩家受击次数。独立撞岩 +1、碎刺 +2，至少 8 分且滚动满 10 秒才可在地面眩晕 2.86 秒。连续贴墙去重，腾空时达标延至落地。无余刺也可完成。原来按出招段去重的判伤须允许脱离后再次接触，一轮最多两次，每次为基准玩家最大生命的 27.5%。一次持续重叠不连扣，回弹不刷新次数。撤战、死亡及切场清理未结算的攻击、落点提示和本轮计数。

**数值校准**　按[开发设计原则 S01](docs/开发设计原则.md#单人-boss-战长与承伤基准)及[S03](docs/开发设计原则.md#s03-战斗与数值)对照。工单 12 按持续输出重算，蜜獾 1400 血、700 转场。军刀打蜜獾和手枪打钳将军各约 120 秒，喷泡打钳将军约 70 秒。蜜獾和三头鲨的实战限时先试 180 秒。自然和用印钳将军共用生命配置，保留无倒计时、黎明差异及原地拉脱。记录破绽外伤害、每次有效命中和船战耗时，避免把武器面板秒伤直接乘以战长。

**世界时钟和旧档**

- [世界时间](assets/岛屿/lagoon_island/exploration.gd)按 1200 秒取日内相位，前 600 秒白天，后 600 秒黑夜。晨昏光照在时段内过渡。[天气与快进](assets/岛屿/lagoon_island/voyage.gd)、[夜钓](assets/岛屿/lagoon_island/night_fishing.gd)、夜潮及日刷逻辑共同读取昼夜边界，避免亮度阈值缩短实际夜间。同步雨天、溪流漂枝和 OP 起点、切时、强制黎明及自动检查的目标时刻。
- 不缩放物理帧时间。独立潮水周期仍为 55 秒，饥饿、炉火、技能冷却和战斗时间按实际秒数推进。
- v13 按版本区分新旧时钟，首次加载旧档时只在内存换算，成功保存后不再重复。[首岛存档](assets/岛屿/lagoon_island/island_state.gd)保留旧档完整天数，按旧光照曲线判定的昼夜与阶段内相对进度换算 `world_time`。保留 `last_night`，保证已触发当夜事件不重复。旧曲线在约第 165.18 秒已过黎明，余下短暂亮天段映射到下一清晨，保留已过夜次。v13 另存 `shell_day / cache_day / moonfin_day`。旧档没有这些字段，无法反推出已领取的日刷物。用隔离样档覆盖白天、夜间、黎明、跨日和二次读回，遵守只读保护。

## 5. 数据结构与持久化设计

**当前单机存档（2026-12-22）**　[首岛状态](assets/岛屿/lagoon_island/island_state.gd)使用 [SaveStore](scripts/save/save_store.gd)，当前 `SCHEMA_VERSION = 12`。主档路径为 `user://worlds/slot_1..3/save.json`，索引为 `user://worlds/index.json`。仅默认目录下的槽位 1 可自动迁移旧版 `coconut_bay_v3.json` 及 v2/v1，保留原文件。支持非战斗安全位置、生命和饱食度、木舟停泊与船上状态、物品和烤架订单。

- 写入先落 `.pending` 并回读校验，再轮转 `.previous`、替换主档。主档损坏时可回退备份。双损坏或版本过高时只读保护。指定槽位另存也要复查目标，成功后再更新绑定、版本、修订号和活动槽位索引。
- [烤架](assets/岛屿/lagoon_island/island_cooking.gd)与[背包](assets/岛屿/lagoon_island/shore_pack.gd)转移食物时，先完成内存变更再提交一次。退料、取菜和交付均遵守该约定。进食也同时保存食物消耗和即时恢复。
- `--fresh` 与 `--op` 启动时不读正式槽位。OP 预设复用切槽清理流程，使用空路径和默认账本。读取槽位主动退出 OP。自检使用独立路径。
- 首岛仍为单人。下表描述后续多人目标模型。

| 数据 / 类型 | 必要字段与不变量 |
|---|---|
| `IslandDef / EncounterDef`（Resource） | `id, zones, camp_elite_id, water_boss_id, first_clear_rewards, first_clear_drop_id, first_clear_mod_unlock_id, next_island_id, feature_flags`。首岛额外登记钳将军船权；第五岛目的地为终局。Boss 蜜獾首杀钥匙通过 `first_clear_drop_id` 生成高亮悬浮掉落，不写入普通 `loot_table`；`first_clear_mod_unlock_id` 为空表示该场首杀不发改件（如三头鲨只发离岛资格）。 |
| `SpeciesDef / RodDef / RecipeDef`（Resource） | `SpeciesDef`：物种、层级（小/中/大）、生态容量、`max_hp`（测试期统一 10）、行为、`motion_template`（`LOBSTER_WALK / CRAB_STRAFE / RABBIT_HOP / FOX_PROWL` 等）、`behavior_params`（`prey_perception_radius` 捕食感知、`pounce_radius` 跃扑起跳、`player_alert_radius` 玩家触发蛰伏、`digest_seconds` 叼兔消化测试初值 15、`carry_on_hit=true` 受非致死攻击保持叼取、`turn_rate_max` / `turn_accel` / `turn_decel` / `speed_accel` / `speed_decel` / `turn_in_place` 转向与起停参数；L-21 原型期先放测试常量，调优后迁入）、可选肢体节点映射与 `MouthSocket` 挂点、`corpse_item_id`（小型整尸道具）或 `loot_table`（中型以上），必带 `world_model, albedo, icon`；加载时校验 `player_alert_radius > prey_perception_radius`；生态实例、尸体与掉落共用同一模型。竿具目标标签和区域；`RodDef` 另有钩取字段 `hook_range`、`hook_pull_sec_small/mid/large`、`hook_max_tier`、`can_hook_teammate`、`hook_cooldown`、`hook_requires_water`（v0.17）；配方原料数量、点数、最低设施与来源提示键。普通与首领蜜獾分 ID、刷新池、奖励表；Boss 首胜奖励不写入 `loot_table`。 |
| `LootTable / LootEntry`（Resource） | `entries:Array[{item_id, min, max, chance, guaranteed}]`；先授予 `guaranteed` 项，再对非必给项按 chance 各 roll 一次，结果合并为一个 `LootBundle`；每只动物死亡只执行一次掉落事务；小型物种不使用本表，直接生成 `corpse_item_id` 对应的尸体。本期只配 `guaranteed` 项，稀有项不配置。 |
| `GearDef / SkillDef / VehicleDef`（Resource） | 最低营地等级、价格、`world_model/view_model/ortho_icon`、`weapon_action_id`、攻击动作（小刀刺、球棍挥，木棍动作待调）、测试伤害 10；载具类型（帆船/木舟）、座位（划桨/站立）、浮力探测点、前进/后退速度、通航区和越界行为（冲浪板：浅海通航、入深海沉没；船：允许进深海）、冷却与座位。技能独立配置载体、冷却与落点。 |
| `FirearmDef / WeaponUpgradeDef`（Resource，v0.15） | `FirearmDef`：挂接于 `ItemData / GearDef`，含 `fire_mode`（半自动/全自动/栓动）、`base_damage`、`headshot_mult`、`test_damage_override`（测试期可切 10 伤）、`fire_rate`、`mag_size`、`reload_sec`、`effective_range`、`min_falloff_ratio`、`base_spread_deg`、`move_spread_deg`、`counter_strafe_recover_sec`、`recoil_pitch_curve`、`recoil_yaw_range`、`max_recoil_deg`、`recoil_reset_sec`、`ads_zoom_levels`、`instant_scope_window_sec`、`ammo_reserve_mode`。<br>`WeaponUpgradeDef`：`weapon_id`、`tier_cap`、`mod_slot_count = 1`、`equipped_mods:Array[StringName]`（最多 1）、`mastery_milestones:Array[{counter, threshold, deltas}]`。**技能不挂武器**，挂在改件上；改件资格存 `WorldSave.owned_mods`。 |
| `WeaponModDef`（Resource，v0.15） | `mod_id, weapon_ids:Array[StringName], stat_deltas:Dictionary, drawback_deltas:Dictionary, unlock_source: StringName`（`base_with_weapon / first_clear`）、`icon, world_model, albedo`、`weapon_skill_id`（可空，每件最多 1 个技能）、`attach_model` / `attach_socket`（可空，熊铁匠界面显示挂载）。**无售价字段：改件永不售卖。** 加载时校验 `stat_deltas` 与 `drawback_deltas` 均非空——改件必须是「换」不是「纯加」。 |
| `ModUnlockDef / UnlockToken`（Resource / 世界物，v0.15） | `ModUnlockDef`：`unlock_id, weapon_id, mod_id, source_encounter_id, island_id, drop_token:bool, banner_text_key`。<br>`UnlockToken`：`token_id, unlock_id, tx_id, ttl_sec = 60`，直接复用该改件的 `world_model` / `albedo`；`grants_inventory=false`，不写 `ItemData` / `InventorySlot`、不占快捷栏、不可 `Q` 丢弃；拾取只发一次 `mod_picked`，超时由房主淡出回收。 |
| `FlyingRodDef`（Resource，预留 v0.17） | `flight_distance, flight_height, flight_sec, hover_sec, scan_radius, scan_interval, max_hooks, tether_radius, radius_scale, immobilize_hooks, pinned_radius, max_rods, cooldown_sec, affects_players:bool, boss_immune:bool`。运行期只存锚点、目标 ID 与半径，不写存档；第 3 岛白盒前不实现。 |
| 木舟运行状态 | 房主保存船体变换、速度、唯一划桨者 ID 和推进、转向输入。客户端根据快照插值。上下船和入座由房主校验距离、速度、动作状态及落脚点占用后执行。 |
| `WorldSave`（JSON） | `schema_version:int, world_id:String, revision:int, island_id:String, camp_level:int, points:int, port_stock:Dictionary, quest_items:Dictionary, first_clears:Array, entitlements:Array, owned_mods:Array, purchased:Array, rabbit_count:int, quest_flags:Array, exit_flags:Array`。`entitlements` 存 `mod_unlock:<weapon_id>:<mod_id>`；`owned_mods` 为队伍已拥有改件（技能随改件所有权自动生效），`purchased` 只记枪械与设备。点数非负；首胜、改件资格与对应凭证生成在同一版本提交；凭证拾取不改账本。 |
| `PlayerRecord`（随房主世界保存） | 稳定玩家 ID → `pistol_claimed:bool, personal_grants:Array, equipped_ids:Array, active_skills:Array`（两个主动槽）、`equipped_mods:Dictionary[weapon_id → mod_id]`（每枪最多 1 项）、`mastery:Dictionary[weapon_id → {counters:Dictionary, rank:int}]`（按玩家各自计）。改件所有权世界共享、装配按玩家存；改件技能不占 `active_skills`；个人赠枪不等于给全队重复增加可售库存；共享装备使用权与个人当前装配分开。 |
| `ItemData / InventorySlot`（Resource / 值对象） | `item_id, hold_category, max_stack, can_drop, world_model, view_model, icon, albedo, lod_model` 与食物数值字段；模型与贴图必填，缺项进缺失清单。槽位只存稳定数据，`slot_capacity` 随存档升级，`overflow_held_item` 与 `carry_entity` 仅为运行期状态，不写节点引用。 |
| `AssetBinding / AssetManifest`（Resource / JSON） | `stable_id → world_model, view_model, icon, albedo, lod, license, source`，按 `item_id`／物种 ID 与配置对齐；缺失项写入 `missing_assets:Array`，开发构建只告警，正式构建拒绝出包。 |
| `CargoLot / EncounterRun / Life / UpgradeTxn` | 批次 ID、数量、唯一容器/终态；遭遇 ID、首领类型、阶段、截止 tick；玩家死亡序号与发射标记；升级事务 ID、源/目标等级、道具与完成标记。位置快照、动画帧不写入长期成长。 |

**存储边界（首版提案）：** `user://worlds/<world_id>/save.json` 由房主写入；设置、改键、语言另存本机。卸港、打包、兑换、首胜、领枪、购买、升级、离岛等有价值变更在同一事务提交点保存。写临时文件并校验，成功后替换，保留上一份有效备份；保存失败不广播持久交易成功，提示房主重试。Steam 云同步已提交文件，不合并两个房主账本。新字段有默认值，未知高版本拒绝覆盖；读取失败先验备份，再提示选择恢复，不静默建新档。

**恢复约定：** 升级先持久化待办并预留道具，砸落结束后一次提交扣物、等级和解锁；吊装中断保留原钥匙，重载后可重试。船仓按稳定船 ID 保存，不自动卸货。蜜獾挑战资格以 `entitlements` 中的岛屿遭遇 ID 保存；开战后团灭或断线只清遭遇实例，保留已付费资格。首胜、去资格与发钥匙同次提交，避免重复收费或有首胜无钥匙。

## 6. 关键算法与边界处理

### 海岸原型 T-23 至 T-33

- 咬钩由房主按浮漂落点选池，固定本次渔获并扣饵。收线成功创建活体 ID，拾取请求校验距离和容量后才消费该 ID。沙蟹与龙虾直接拾取。其他鱼类先判断生命值，清零后保留一个可拾取实例，玩家按 `E` 才转入物品栏。
- 浅水边界由测试岛静水海岸线外扩 10 米得到，并保留编辑器 `Area3D`。形状同时供水面遮罩及玩法查询。深水重叠区优先。逃脱判定使用实际浸水深度。
- 生成、死亡、逃脱、拾取、偷取、受击及狐狸扑杀/蛰伏/叼取/消化使用权威状态或事件。移动姿态与动作态枚举（`IDLE / WANDER / FLEE / CHASE / STALK / POUNCE / CARRY`）走 ENet 的顺序不可靠更新，客户端插值并本地驱动步态与肢体相位，不逐帧同步骨骼矩阵。刷新世代（`generation`）隔离上一只动物的延迟位置包。
- 测试配置包含动物及活体渔获 10 HP、默认武器 10 伤害、深水耗体力倍率 1.5、商店与虾蟹饵咬钩消耗概率 30%、狐狸玩家蛰伏警戒半径 `10.0m`、捕食感知半径 `8.0m`、跃扑起跳半径 `2.8m`（跃扑时长 `0.68s`）、狐狸叼兔消化时长 `15.0s`（加载时校验 `fox_player_alert_radius > fox_prey_perception_radius`）。用原型的非致死测试伤害验证狐狸在叼兔状态下转入追击且不松口。深水鱼咬中玩家扣测试生命，撞击木舟产生反馈，船损归入 L-09。

**待机游荡、分物种移动模板与狐狸捕食/蛰伏设计（T-29–T-32）：**

- **待机游荡（T-29）：** 草地动物处于无玩家警戒、非追击/逃跑/偷取/捕食状态时，房主在所属 `WildlifeHabitat` 多边形内随机选点慢速游荡，到达后短暂驻足张望再换点，复用障碍绕行并限制不得进入营地安全区。
- **资产拆分与动画模板（T-30、T-31）：** 当前资产中 `white_rabbit.tscn` 已具备独立腿脚子节点（`LeftHaunch` / `LeftHindFoot` / `LeftForeleg` / `LeftFrontFoot` 等），而 `beach_crab.glb`、`lobster.tscn`、`fox.tscn` 等原为单网格静态模型，需先拆分可独立摆动的步足/四肢节点并为狐狸添加 `MouthSocket` 挂点，再由客户端按物种驱动模板。**已定案（2026-12-04）：** T-30 先在现有 `.tscn` / `.glb` 上做静态节点拆分、`MouthSocket` 用 `Marker3D` / `Node3D`，以最快跑通原型；Blender 骨骼 + `AnimationPlayer` 的高精度方案继续归入 `L-16`，本期不改 `world_model` 与贴图。
  - 虾（龙虾）：`-Z` 朝前直行，步足按水平速度交替前后摆动；
  - 螃蟹：侧身横移（`turn = PI * 0.5`），步足左右交替划动并带轻微壳体起伏；
  - 兔子：按跳跃周期做抛物线起跳与落地（保留本地地面贴合防悬空/穿模），同步驱动前后腿蹬伸与收拢；
  - 狐狸：行进与叼物奔跑时四肢交替摆动；蛰伏时压低躯干重心；捕食时触发 Minecraft 式跃扑（短蓄力 → 高跃前倾扑下 → 落地击杀）。
- **狐狸捕食、蛰伏与双掉落状态机（T-32）：**
  - **状态转换：** `WANDER / IDLE` ⇄ `STALK`（玩家进入警戒且周边有兔） / `POUNCE`（周边有活兔且无玩家干扰，接近至扑杀距后起跳）；扑杀命中直接处决兔子、不落地面尸体，转为 `CARRY`（叼取，状态附带 `carried_item = RABBIT` 与消化截止时间戳 `digest_at`），客户端把兔子表现模型挂接至 `MouthSocket`；`CHASE`（受非致死攻击触发）优先级仅次于死亡；叼兔期间受击转入 `CHASE` 时保留 `carried_item` 与 `digest_at`，不松口、不生成地面兔子，直到死亡才双掉落。
  - **感知半径约束：** `player_alert_radius > prey_perception_radius`，`pounce_radius` 单列；原型测试配置实测取 `fox_player_alert_radius = 10.0m`、`fox_prey_perception_radius = 8.0m`、`fox_pounce_radius = 2.8m`、`fox_digest_seconds = 15.0s`（均在加载时校验并随试玩微调）。
  - **玩家杀兔后的捡漏：** 处于 `STALK` 的狐狸持续监视附近新生成的兔子地面掉落，一旦玩家击杀兔子形成地上尸体，房主派狐狸冲出拾取；若玩家与狐狸几乎同时请求拾取同一兔子实例，房主按唯一实体 ID 串行裁决先到先得，仅一方取得并立即销毁地面实例。
  - **消化与死亡双掉落：** 到达 `digest_at` 且狐狸仍存活时，清空 `carried_item` 并同步移除嘴部兔子；若在此之前狐狸死亡，房主在掉落事务中同时产出狐狸掉落（`FOX_MEAT`）与嘴中兔子（`RABBIT`）且各只授一份。狐狸主动扑杀兔子不累加向导兔的「亲手击倒 10 只普通兔」计数；击杀狐狸后从嘴中取回该兔子整尸也不计入（只认玩家直接击杀）。

**动物转向与移动动画打磨（L-21–L-23，M4，2026-12-04 定案）：**

- **排期与范围：** 按 M4 批量执行：M4 前段 L-21 转向/起停 + L-22 松鼠/浣熊/蜜獾动画，M4 末至 M5 前 L-23 贴地/音效/LOD。只改移动表现与转向手感，不改 AI 规则、感知半径、血量与伤害；攻击动画另归 L-03 / L-05。
- **转向状态（L-21，房主权威）：** 每只动物维护 `heading`、`angular_velocity`、`speed`；参数 `turn_rate_max / turn_accel / turn_decel / speed_accel / speed_decel / turn_in_place` 按物种配置，原型期先写 `shore_wildlife.gd` 测试常量，试玩后迁入 `SpeciesDef.behavior_params`，不进存档。
- **求解：** 期望朝向来自目标点/逃跑/追击/避障候选；`delta = wrapf(desired_heading - heading, -PI, PI)`；`angular_velocity` 以 `turn_accel` 逼近 `clamp(delta × k, ±turn_rate_max)`，接近目标按 `turn_decel` 收敛；`heading += angular_velocity × dt`。`|delta| > 60°` 时目标速度压到 20%–40% 或原地转身；避障候选保留现有七方向探测但加同侧迟滞 0.3–0.5s；速度按 `speed_accel/decel` 加减速，驻足先减速到 0。`_step_land` 仍负责栖息地/营地/地形校验，碰撞与朝向解耦。
- **瞬切白名单：** 生成、传送、复活、`POUNCE` 落地、被叼挂接直接设 `heading`；其余一律平滑。
- **联机：** 不改协议，继续用 `motion_snapshot` 的完整 `Transform3D`；客户端动物插值率已由 16/s 提到 `REPLICA_INTERP_RATE = 24`，并对 yaw 单独平滑，避免 180° 时甩头；**姿态包维持 `POSE_INTERVAL = 0.075`（v0.3 决策：LAN 用例已达标，弱网或四人同屏超标时再提到 20–24 Hz）**；保留 `generation` 丢弃旧包。`angular_velocity` 作为姿态包未来可选第 6 位，本期不做。
- **落地状态（v0.16）：** 上述 L-21 全部落地于 `shore_wildlife.gd`（`steer_toward` / `snap_facing` / `_decelerate_site` / `steer_config`）；L-22 蜜獾落地于 `honey_badger.tscn` 的 `FrontLeftHip / FrontRightHip / HindLeftHip / HindRightHip` 四节点与 `wildlife_motion._animate_badger()`；松鼠/浣熊仍走 `_animate_generic_land()`，等 L-16。验收断言在 `tests/shore_ecology_check.gd`、`tests/shore_lan_check.gd`，统一入口 `tools/run_checks.ps1`。
- **动画驱动：** `wildlife_motion.step()` 增加 `turn_rate`（归一化）与 `alignment` 入参，驱动转身 roll（≤0.12rad）、头部预转（0.1–0.2rad）与原地转身碎步；步态相位按实际 `speed` 推进；狐狸/兔子专用动作进入退出做 0.12–0.2s 混合。
- **L-22 资产方案（已确认）：** 蜜獾走**髋关节枢轴重组**：把现有 `ShortLegsAndPaws` 下的腿与脚掌按左右前后重组到 `HipFrontLeft / HipFrontRight / HipBackLeft / HipBackRight` 四个髋部 `Node3D`（命名可调），髋部承担旋转、脚掌作为子节点跟随；保留贴图、材质与 `world_model` 复用，普通与 Boss 共用。松鼠、浣熊等 L-16 骨骼 + `AnimationTree`；《小型动物模型规范》v0.3 将三者移动动画列为必交项。
- **模板与混合：** `BADGER_HEAVY_TROT` / `BADGER_BOSS`（冲锋前倾）、`SQUIRREL_SCURRY`、`RACCOON_TROT`；速度分档 `IDLE 0–0.4 / WALK 0.4–1.4 / RUN >1.4`，混合 0.12–0.2s，播放速率 0.6–1.6×，停止 0.15–0.25s 收步。
- **验收：** 单帧 yaw 限幅、180° 转身时长、侧滑夹角、绕障反转次数、双端一致性、40 只动物性能；阈值与测试场景见 [长期优化计划](<docs/长期优化计划.md>)。

| 场景 | 裁决与验收重点（待测） |
|---|---|
| 并发与船仓 | 输入包含会话、发送者、命令号；房主串行判版本并缓存结果。四人同时兑换最后一份材料只成功一次。卸货与自爆按房主顺序：先卸则入库部分保留，先沉则本船未卸货全损，无打捞包；别船、港库、装备不变。大鱼拉网施加可反舵的转向偏移，单人可拖至浅滩，双人可用鱼叉。 |
| 技能、复活与物理 | 固定物理步判定，弱网插值不改命中。弹射校验起落点并保护落地；尸体同时抢拾只授一人，命中找不到安全地面则回营，落空不延长死亡计时。自爆检查同船同事件、同阶段伤害上限；四船连爆不能跳过全阶段。毁船可空船重召，无维修费。 |
| 木舟浮力与乘客 | 6 点按水面波形采样，施加与浸没深度相关的浮力、垂直阻尼和回正力矩。目标航速 2.7 米/秒，原型航区取停泊点周边 26 米。甲板继承船体平移与旋转，保留人物步行、攻击与抛竿。划桨者随座位，独立碰撞隔开乘客，离座时校验过道。 |
| 游泳与溺水 | 水面跳给向上冲量后下沉；10 秒体力只按水中停留扣；水中跳 0.3 秒 CD；贴生物/船体借力，同实体 0.5 秒、全局 0.25 秒；耗尽发死亡事件，单人第三人称布娃娃 4 秒后回营，多人布娃娃接口。 |
| 木舟后退 | `S` 全速后退，`A/D` 仍转向，双桨反向划水；乘客挂接不甩飞。 |
| 生态、向导与击杀 | 房主限制区域容量，低频位置更新加惊动/偷取/扑杀/叼取/死亡事件；无玩家时动物在栖息地内随机游荡，客户端按物种模板驱动步足/四肢/跳跃动画，转向与起停按 L-21 渐变速并单独平滑 yaw。测试期所有动物 10 HP、所有武器 10 伤害，贝壳无血条、不进入伤害/死亡流程。死亡时小型生成一份可拾取整尸，中型以上按 `loot_table` 分件落地，每件由房主创建并只授一人。狐狸在附近有兔无玩家时跃扑击杀并叼在嘴里（定时消化），附近有玩家时蛰伏等待玩家杀兔后出来叼走；浣熊或狐狸偷走/叼取的是同一份食材或兔子，掉回或狐狸叼兔期间被击杀时掉出（狐狸同时掉狐肉与兔子），狐狸叼兔期间受非致死攻击保持叼取转入追击、不松口，均不复制。普通兔在玩家亲手击倒时计数，无需拾取，累计 10 只解锁一次隐藏任务并存档，向导兔、狐狸扑杀与击杀狐狸后取回的兔子均不计。猎物击杀按实例一次结算，创意击杀倍率封顶，不能替代加工为主要收入。 |
| 操作与可读性 | 图形/动作加声音提示蓄力、收网、追击、Boss 时间与冷却，不依赖颜色；改键和手柄均能打包、领枪、投掷、施放两技能、重试。逐条在简中/英文验证缺料、拒绝原因和窄屏布局。 |
| Demo 测试入口 | 仅开发构建、隔离测试档；可注入钥匙、安排占座/模拟多端、切到升级后刷新池、准备船与礁槽复战。走正式校验与演出，不向正式档授资格，不作为新档通关测试的替代。 |
| 放行顺序 | M0 先通过局域网验证拾取、钓蟹和即时打包，再验证两机同船返港（测试船不写正式进度）。M1 实现蜜獾与免费重试，从新档实测近战首胜、升营、手枪胜蟹、得船进深海。M2 验证四人 30 分钟无崩溃/重复奖励，测复活、深浅水边界、吊装中断重载；巨蟹首次交手以 5 名新手中 4 人辨认反击为观察目标。M3 内测满载返港/抛货/伏击及两种毁船；正式版四人 60 分钟无崩溃或账本分歧。 |
| 后续扩展 | 岛二“剑吻”验证个人载具追击；岛三装甲车与狭道、岛四狭水道多部位、岛五免费飞行与原创风暴终战。上一代装备能打下岛初期精英；每种最终代主武器均需单人可达的输出窗口，含近战。宽松/标准优先调动作预警而非只加血。岛三、五的具体陆水场地见 §7.3。 |

## 7. 技术风险与待定项

### 7.1 首岛规则对照（验收目标）

| 产品规则 | 房主验收 |
|---|---|
| [0/1 级营地](PRD.md#3-营地升级与岛内-npc) | 新档可卖蟹虾单品、买近战武器；升营前无免费手枪或冲浪板购买资格。 |
| [Boss 蜜獾与普通蜜獾](PRD.md#山顶精英与普通动物) | 小刀刺与球棍挥均有反击窗口；团灭再战不扣点。升营后普通版按独立配置生成。 |
| [钳将军与深海入口](PRD.md#第一岛的三场仗) | 先验证无船用手枪首胜；另测冲浪板浅海走位和越界沉没，再验证首船能带全队进入深海。 |
| [实施与回归](PRD.md#11-两人排期与取舍建议) | 蜜獾开发在 M1，不是 M2 才引入；M2 做平衡与多人回归。 |

### 7.2 物品、交互与动作对照（验收目标）

| 产品规则 | 房主／本地验收 |
|---|---|
| [物品栏、拾取与动作](PRD.md#7-玩家物品栏交互与动作规范) | 快捷栏按 `slot_capacity` 生成，UI 与输入层不硬编码 4 格；同键取出/收回，回到空手；满栏拾取走 `overflow_held_item`，切槽或收起时落于玩家面前地面；双手搬运不占快捷栏，放下恢复原槽位。 |
| [拾取仲裁](PRD.md#72-拾取丢弃与搬运) | 同一世界物品只被一名玩家取得，其余客户端立即移除；丢弃由房主生成世界实体，客户端不自建可拾取物。 |
| [动物死亡拾取与掉落](PRD.md#死亡拾取与掉落) | 小型死亡生成一份整尸，准心高亮＋`E` 整只进栏（占 1 格）；中型以上由房主按 §5.1 生成独立掉落物；狐狸叼兔期间死亡额外掉落嘴中兔子整尸，与地面拾取抢夺均按唯一 ID 仲裁只授一人；Boss 首杀钥匙由 `first_clear_drop_id` 生成高亮悬浮 `WorldItem`；向导兔不产出、不计任务；不做活捉。 |
| [动物待机、移动模板与狐狸 AI](PRD.md#待机与分物种移动表现) | 房主下发动作态枚举与速率，客户端按物种模板驱动步足/四肢/跳跃与跃扑动作；龙虾/螃蟹/狐狸先完成肢体节点拆分与 `MouthSocket` 挂点，复用现有贴图与碰撞；叼兔受非致死攻击保持叼取并转入追击，只有死亡才双掉落。 |
| [动物移动观感（M4）](PRD.md#移动观感打磨) | 房主维护 `heading`/角速度/速度并下发 `Transform3D`；客户端插值率 20–24/s 且单独平滑 yaw；蜜獾髋枢轴重组，松鼠/浣熊等 L-16；验收阈值见长期优化计划。 |
| [近战武器模型、图标与动作](PRD.md#73-动作视角与表现) | 五种近战武器各交付世界模型、第一人称模型与正交相机图标；五种各有一套动作模组，命中窗口绑定动画帧。 |
| [枪械模型、正交图标与射击手感](PRD.md#6-装备载具与战斗) | 手枪、步枪、狙击枪各交付 `view_model`、`world_model`、共用 `albedo` 与正交相机图标（`pistol/rifle/sniper.png`）；静止首发极稳、急停 `0.12–0.18s` 收敛、小偏移后坐力可控封顶；射击扣弹与命中由房主权威裁决。 |
| [首杀改件、改件与改件技能](PRD.md#装备升级与首胜解锁) | 首杀事务同写改件资格并生成悬浮凭证；每枪固定 1 槽、可卸下；基础改件随枪附送、专属改件首杀直接获得且不出售；凭证 60 秒回收、不进背包、不可丢；首个拾取只让全队弹一次横幅；熊铁匠（钳将军首杀后开放）负责卖枪、免费切换与挂载显示；技能挂在改件上（Demo 只做破裂钳），卸下即失效、不占玩家槽。 |
| [丢弃](PRD.md#72-拾取丢弃与搬运) | `Q` 丢弃手持物：房主校验存在、`can_drop`、动作状态后生成世界物品并清槽；任务钥匙拒绝；客户端不自行生成。 |
| [划桨木舟](PRD.md#近岸划桨木舟) | 6 点浮力采样，船尾中线设唯一划桨位。直行双桨同步，W/S 双向，转向时外侧桨摆幅加大。测试乘客随船走动、攻击和钓鱼，以及占用碰撞、起身和返岸。 |
| [游泳与落水](PRD.md#游泳与落水) | 水面跳 0.3 秒 CD；10 秒体力只按水中停留扣；贴生物/船体借力，同实体 0.5 秒、全局 0.25 秒；耗尽死亡，单人第三人称布娃娃 4 秒后回营，多人布娃娃接口。 |
| [木舟后退](PRD.md#近岸划桨木舟) | `S` 全速后退，`A/D` 仍转向，双桨反向划水；乘客挂接不甩飞。 |
| [进食与掌舵](PRD.md#74-进食生存与载具衔接) | 进食只在生效帧由房主扣物并结算 `PlayerVitals`，中断不扣减、生效后不可退回；掌舵锁切槽并隐藏快捷栏，离舵恢复原槽位与 HUD。 |
| [模型与贴图的实体对应](PRD.md#75-模型与贴图的实体对应动物道具与枪械) | 每个物种与每把枪都有 `world_model`、`view_model`、`albedo`、`icon`；掉落、手持与队友视角同源；资产清单按 ID 对齐，缺项进缺失清单；正式构建不出现纯白、丢材质或只剩图标。 |

### 7.3 待评审与验证

1. **近战手感：** 用五种近战武器（蝴蝶刀、军刀、折刀、木棍、球棍）分别测旋转后能否安全接近、出手、撤离；五种先按 10 伤害测试，正式伤害、木棍具体动作、武器价格与硬直时长待调。
2. **深海边界：** 在边界前显示深海标记和冲浪板下沉提示。房主按区域判定一次沉没、解除骑乘；建议骑手退回最近浅海安全点。徒步或骑板不能取得深海准入，乘船队员不要求各自占舵。边界宽度与落点待测。
3. **后续岛怎样套用新规则？** 请确认岩甲巨犀是升级精英还是守关者，岛五是否作为空战终局例外。现阶段仅定义配置槽，不臆造替代 Boss。
4. **联机与数据风险：** 锁版前测试弱网越界、同时开战、团灭重载免费重试、断电恢复与同人换局领枪。正式新档通路不得依赖开发入口。
5. **数值与内容留白：** 普通蜜獾血量差、售印价格平衡、技能/车辆冷却、阶段上限、追猎阈值、网宽、动物刷新、动物正式血量与武器正式伤害、后续稀有掉落、枕木附加功能与隐藏奖励均留数据或试玩记录；海蜇按 §4.16 处理，海胆反馈另定。素材许可台账覆盖船、角色、Boss、音效与字体；成就订阅里程碑，不反向修改游戏进度。
6. **贴图化后的预算（v0.4）：** 《小型动物模型规范》v0.2 已推翻 v0.1 的「单材质、顶点色、无贴图」约定，小型动物改为必带 1 张 ≤512×512 albedo。新的 GLB 体积上限（≤500 KB）、图集复用方案、统一调色板是否直接画进贴图，需美术确认后再定逐物种预算；确认前不按旧的无贴图预算出包。海胆、海蜇按同一规范补入资产清单。
7. **木舟。** 正式获取、可航行水域、甲板活动空间以及浮力与阻尼参数待试玩。帆船驾驶待后续接入。
8. **游泳与借力跳：** 10 秒体力、0.3/0.5/0.25 秒冷却、跳起冲量与下沉手感待试玩；首岛已接入溺水布娃娃与 4 秒回营，队友救援仍随 T-07。
9. **小动物动作与狐狸 AI 参数（T-29–T-32，2026-12-04 定案）：** 叼兔消化时长定为 15 秒测试初值（可配置，试玩后微调）；玩家蛰伏警戒半径须大于狐狸捕食感知半径，捕食感知、跃扑起跳与蛰伏警戒的具体数值在 T-32 配置化并在加载时校验大小关系。叼兔期间受非致死攻击不松口：保持叼取、转入 `CHASE`，只有死亡才同时掉落狐肉与嘴中兔子（不再保留「立即松口」分支）。向导兔子的隐藏任务只统计玩家直接击杀的兔子；狐狸主动扑杀的兔子不计入，击杀狐狸后从嘴中取回的兔子也不计入。资产方案已确认：T-30 用静态节点拆分跑通原型，高精度骨骼/蒙皮动画升级继续归入 L-16。
10. **动物转向与移动动画**　12 月 7 日已提前完成 L-21 和 L-22 的蜜獾步态。松鼠、浣熊仍依赖 L-16，L-23 留待后续。调参先查[实测基线](docs/test_baseline.md)与[长期优化计划](docs/长期优化计划.md)。
11. **枪械升级已定案（T-34–T-38，2026-12-05）：** A 作骨架（点数只买枪、每枪固定 1 槽、可卸下）、C 作薄手感层（每枪 2–3 个里程碑，只改手感）、B 改为首杀解锁专属改件（免费获得、不进背包、60 秒凭证回收）、D 暂缓；熊铁匠在钳将军首杀后开放，负责点数卖枪、免费切换与挂载显示；技能挂在改件上，Demo 实装破裂钳的「破甲射击」（暂名），卸下即失效。待定：熊模型与站位、破甲射击定名与效果、首杀改件对应表与数值、熟练度里程碑阈值、界面布局与挂载模型；仍需确认第一岛步枪/狙击枪开放时机与备弹规则。
12. **钓鱼竿钩取与飞天鱼竿（2026-12-08 定案）：** 木杆与正式鱼竿都生效；海胆/海蜇可钩；队友可用于救援；敌对落地硬直 `0.6 s`；不消耗鱼饵、无耐久；暂无冷却；落点不可达就地释放（深水/水面、帆船、木舟甲板、陡坡、岩石/棕榈、地形外）。仍待试玩：钩距与拉拽时长、木杆与正式鱼竿的参数差、海胆海蜇被钩后的表现、是否把 `BOAT_LAYER` 纳入救援落点。飞天鱼竿的第 3 岛隐藏任务内容与获取流程、无目标时钩玩家的具体效果、Boss 是否完全免疫、全部数值与可摧毁性待定，不早于第 3 岛白盒。

### 历史设计自检报告

下表是原设计阶段的自评。代码验证与玩家验收分别查[开发现状](docs/dev.md)和对应工单。

| 检查项 | 状态 | 结论 |
|---|---|---|
| PRD 覆盖度 | WARNING | 首岛规则、物品／交互与动作（§4）、枪械模型/正交图标/小偏移后坐力（§2.2、§4.6、§5）、枪械升级/改件/熊铁匠/改件技能（§3.3、§4.7、§5）、模型与贴图绑定（§5）、动物死亡与掉落（§5.1、§7.2）、近战武器模型与动作（§2.2、§4.3）、测试血量与伤害（§5）、丢弃与划桨木舟（§4.5、§6）、游泳与借力跳（§3.2、§4.4、§6）、动物转向与移动动画（§5、§12）均有模块落点；枪械升级已定案，后续陆水 Boss 身份待策划拍板。 |
| 耦合度与通信 | PASS | 输入、权威事务、复制、表现单向传递；奖励不在 UI、动画或访客端发放。 |
| 状态与持久化 | PASS | 已定义挑战资格跨团灭/重载、首胜原子发物、过场恢复与领枪去重；运行验证待执行。 |
| 可开发性 | PASS | 可按 M1 拆近战、召唤重试、升营、领枪购板、浅海战及深海准入任务；价格与窗口留待试玩。 |

**后续评审**　继续区分首岛单机已实现的奖励和正式联机的存档、通信方案。后者有新决定时补入[协作日志](docs/ai-log.md)。
