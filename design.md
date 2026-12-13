# 《如何开船》— 技术与系统设计文档（Design）

## 0. 文档元信息

| 项目 | 说明 |
|---|---|
| 版本 / 状态 | v0.18 · 2026-12-13 · 新增 §4.10 潟湖岛洞湖、生境、采摘和正交图标。保留 §4.8 钓鱼竿钩取与拉拽及 §4.9 飞天鱼竿预留接口，第 3 岛隐藏任务与数值待定 |
| 依据 | [PRD v0.2.23](<PRD.md>)、[长期优化计划 v0.3](<docs/长期优化计划.md>)、[飞天鱼竿计划](<docs/长期优化计划_飞天鱼竿.md>)、[每日任务书](docs/daily_task/daily_task_2026-12-08.md)、[Design 模板](<docs_prompt/02-design.md>)。 |
| 环境 | Windows；Godot 4.7.x、带类型标注的 GDScript、房主权威。测试期用 ENet 局域网直连，正式版目标 Steam P2P。具体插件、导出模板组合以两机实测为准。 |
| 深度 | M0–M2：第一岛公开 Demo 可拆任务；M3：第二岛内部验证后才扩岛；M4：终战与移动观感打磨；M5：发布回归。正式版目标五岛、1–4 人、简中/英文、键鼠/手柄。 |

**首岛的三种奖励不能互相代发：** 陆上精英蜜獾首胜掉钥匙（升级道具），不直接改营地等级；钳将军给船，不开下一岛；深海钓起的夺命三头鲨给离岛资格，不升级营地。第二岛起复用「岛上精英 → 营地升级；水上 Boss → 前往下一关」结构，不复制第一岛的领枪、领船奖励；第五岛不再升营地。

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

这是目标目录，不要求搬迁原型。[工程配置](<project.godot#L11-L16>)已声明 4.7 / Forward Plus；优先把现有角色、船与动物模型作为表现子树复用，预览场景不负责权威结算。

| 模块（房主侧，除非注明） | 职责与对外边界 |
|---|---|
| Session / CommandRouter | 测试场地通过 F1 创建或加入局域网房间，输入房主 IP，使用 UDP 7000，最多 4 人。正式版目标 Steam 邀请。会话模块负责身份到角色的映射、命令排序与拒绝原因。 正式版 Demo 在大厅组队后开局，不承诺中途加入或房主迁移。 |
| World / Encounter | 加载岛、划分岸滩/浅海/深海/港线；接受召唤请求，维护遭遇实例、阶段和重试资格。生态刷新由房主选点。 |
| Harvest / Economy | 竿具与水域筛选、上钩搏斗、陆猎、偷取、渔获归属、卸港、打包、商店。产出写账，不从模型数量推算库存。 |
| Progress / Camp | 解析首胜奖励；向导兑换、隐藏任务、营地道具使用、个人领枪、船权与离岛各自校验。过场、成就只订阅已提交事件。 |
| Vehicle / Combat | 房主模拟浮力、座位、转向、炮位、碰撞、部位判定、技能与倒地；返回战斗结果，不直接改钱包。 |
| Presentation（各端） | 徒步默认第一人称、上载具默认第三人称，均可切换。按输入设备显示动作提示，出港前显示配方缺料及来源。 |
| Save / Replication | 从已提交状态生成房主存档、客户端快照/增量；访客不是世界存档作者。 |

## 2. 场景树与节点设计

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
| BearBlacksmith / Node3D | bear_blacksmith.gd | 熊铁匠：钳将军首杀后开放，与兔子向导分开（熊模型后补）。用点数卖枪、切换改件、展示改件技能；面板 = 上方 `SubViewport` 枪模型（顺时针旋转 + 上下浮动 + 选中改件的挂载件）+ 下方灰底单选改件栏（再点一次清空槽位）；不参与战斗结算。 |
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
| LootBundle / Area3D | loot_bundle.gd | 中型以上动物的掉落组：`loot_id`、`contents:Array[{item_id, count}]`、拾取区与高亮；一次 `E` 授予整组，组内物品不单独生成世界实体。 |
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
| ① 篝火取木杆，到岸滩钓蟹、虾类；陆地也可找配料 | 按竿具、区域及目标白名单生成捕获，0 级可加工基础单品换点。测试原型允许木杆验证有饵深水鱼闭环，主线鲨鱼仍用正式竿具。 | 错误水域给出可捕目标和去处，基础配方可在岸上完成。 |
| ② 在 0 级营地购买小刀、木棍或球棍，在向导处兑换召唤物 | 房主分别校验武器购买、召唤物兑换。使用召唤物时原子扣物并持久化挑战资格；兔子隐藏任务不是条件。 | 已有召唤物或有效资格时不再收取兑换费；团灭保留资格，可免费再战。 |
| ③ 用近战武器击倒 Boss 蜜獾 | 首胜事务同时记录击倒、结清挑战资格并生成一把钥匙（升级道具）掉落，不改营地等级。 | 硬直窗口可近身刺击或挥击；普通蜜獾和重复击倒不发钥匙。 |
| ④ 在营地使用钥匙 | 检查等级、道具及非战斗状态；占座者移到安全点，锁交互并广播砸落过场；提交升级后保存，解锁 1 级小屋、正式鱼竿、简易厨房。 | 无钥匙/战斗中只提示；过场无伤。升级事务可恢复，重复使用不再扣物。 |
| ⑤ 1 级营地每人免费领一把手枪；可用点数买冲浪板；内陆开始刷普通蜜獾 | 手枪按房主世界 × 玩家 ID 记领，冲浪板以营地等级开放购买，不检查钳将军首胜。普通蜜獾血量略低于 Boss。 | 领枪不重复；未购板仍可在沙滩打钳将军。 |
| ⑥ 在沙滩／浅海用手枪打钳将军 | 徒步或用冲浪板机动，手枪打砸钳后的关节；首胜授予团队首船并开放召船，不发冲浪板；同事务写手枪改件资格、生成悬浮凭证，并开放熊铁匠。 | 板越入深海会沉，不能借此开启深海内容；炮位礁槽打法留到获船后复战。 |
| ⑦ 驾船至深海，用正式鱼竿钓起夺命三头鲨 | 全队先见水面预警再开战，无需另购鲨鱼召唤物；击败后房主提交离岛资格。 | 多线同钓只生成一只；超时撤退可再钓，不回滚装备。公开 Demo 在离岛结算收束；完整构建才加载第二岛。 |

上述顺序是玩家体验路径，不代表每一步都要加隐藏进度锁。后续岛由 `IslandDef` 分别指定升级精英、水上守关者及目的地；离岛事件只读取资格，不调用营地升级。营地等级、已购装备跨岛保留。

### 3.2 局内状态与反馈

- **会话：** 启动 → 主菜单 → 大厅（单人可直开）→ 加载房主世界 → 游玩 → 离岛结算 → 下一岛/结束。联机打开菜单不暂停房主模拟；房主退出则结束会话，重开取最后成功存档。
- **战斗：** 蜜獾精英接近撕咬 → 半血蓄力 → 原地旋转放刺 → 硬直；0 级近战武器在旋转后硬直反击。钳将军抬钳 → 砸空 → 关节暴露 → 恢复；礁槽可额外延长暴露，但不要求船。三头鲨共享总血量，分头冲撞/喷流/侧袭，浅水压缩冲撞距离。单人可停船换炮位或用个人武器，不要求同时占两席。
- **经济：** 原料入库 → 核对配方 → 同次提交扣料和加点；鱼肉 10、兽肉 12、拼盒 28 为测试初值，不是木杆钓物定价。小型动物击杀后拾取整尸，中型以上按掉落表生成一个掉落组，二者都由房主裁决归属。缺料显示来源；单品即时卖，不排队、不配送。商店有未解锁/可购买/已拥有三态，代际资格来自对应精英，点数不能越代。精英首胜奖励可与选配资格并存，不默认额外发一把枪；改件不售卖——基础改件随枪附送、专属改件随首杀直接获得，首杀同时写资格并生成悬浮凭证，拾取只做确认。
- **倒地：** 存活 → 倒地计时 → 被拾起 → 手投/装炮 → 命中则安全点默认生命复活，落空则等原计时回营。超时、沉船、投出竞态以同一死亡序号裁决；单人直接走计时路径，不扣点。
- **技能：** 营地配置冲刺、加速跑；离开配置区锁装配。可用 → 执行 → 冷却 → 可用。大型载具弹射和自爆走载具技能入口；小型载具、手操武器只留扩展槽。自爆和毁船不能各发一次伤害。
- **木舟**　码头按 `E` 登船 → 对准船尾座位按 `E` 坐下 → `W` 前进、`S` 全速后退、`A/D` 转向 → `E` 起身 → 靠泊停稳后按 `E` 返回码头。乘客在甲板自由行动，随船体加速和转向。房主模拟，客户端插值。
- **游泳：** 入水 → 10 秒体力开始消耗 → 空格跳起后下沉，水中可反复跳（0.3 秒 CD）→ 贴生物/船体借力跳（同实体 0.5 秒、全局 0.25 秒）→ 上岸/上船恢复；体力耗尽发溺水死亡，单人 2 秒回小屋，多人留布娃娃接口。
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
* **掉落组拾取**：房主确认有足够的空槽后一次授予整组，再移除整个 `LootBundle`。一件可丢弃的物品在满栏时可进入临时手持位。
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

**熊铁匠与界面。** `BearBlacksmith` 在钳将军首杀后开放（熊模型后补）。面板由 `SubViewport` 的 3D 展示区（枪 `world_model` 顺时针约 `15°/s`、正弦上下浮动 ±`0.04m`、周期 `3.6s`）与 2D 改件单选栏组成：默认灰色格子、选中格背景与边框高亮、图标 ×`1.1`、右下角绿色 `√`；再点一次已选中的改件即卸下（允许空槽）；选中时按 `attach_socket` 在枪模型上显示该改件的挂载件（未配 `attach_model` 则只改数值、不显示）。点击即装配，切换不耗点数；战斗与掌舵中拒绝打开或换装。面板只读 `entitlements` / `owned_mods`、写 `PlayerRecord`。

**首杀解锁状态机。** `encounter_won(first_clear)` → 同一事务写 `first_clears`；若配了 `first_clear_mod_unlock_id`，写 `owned_mods` 并生成 `UnlockToken`（`grants_inventory=false`，TTL `60s`）；随后广播 `mod_unlocked`。`token_pickup` 由房主校验后移除实体、广播 `mod_picked`，HUD 一次全队横幅。**拾取、超时回收、从未拾取都不回滚资格**；熊铁匠面板以 `NEW` 标记兜底。

**改件技能（Demo 实装破裂钳）。** 技能挂在改件上（`WeaponModDef.weapon_skill_id`，每件最多 1 个），装备即生效、卸下失效；技能键独立、冷却制、不耗点数；客户端预测表现，房主校验冷却与效果。Demo 只实装破裂钳的「破甲射击」（暂名），其余改件只留字段；技能不占玩家两个主动槽。

**熟练度（每名玩家各自）。** 每把枪 2–3 个里程碑，计数器按玩家记录：爆头、瞬镜命中、急停命中、连杀。达标自动提升并写 `PlayerRecord.mastery`，奖励只作用于 `base_spread_deg`、`counter_strafe_recover_sec`、`recoil_reset_sec`、`ads_zoom_levels`、`reload_sec` 这些手感项，**不加 `base_damage`**；加成有上限，与改件叠加后仍受 `max_recoil_deg` 等上限约束。熟练度不消耗点数、不占技能槽、不广播全队。

**数值组合顺序。** 最终参数 = `FirearmDef` 基础值 → 熟练度手感加成 → 改件 `stat_deltas` / `drawback_deltas` → 改件技能的限时效果，逐项 clamp 到配置上下限；计算在房主完成并随装备快照下发，客户端用同一份配置本地重算准星表现，避免双端手感分叉。

**Demo 边界。** 破裂钳及其「破甲射击」技能、熊铁匠界面进 Demo；其余改件的 `weapon_skill_id` 只留接口。

### 4.8 钓鱼竿钩取与拉拽（v0.17）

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

### 4.10 潟湖岛洞湖、生境与采食（v0.18）

**地图与水体**　[主场景](assets/岛屿/lagoon_island/main.tscn)加载离线打包的 `lagoon.scn`。Blender 按 `(x, z, −y)` 转成 Godot 世界坐标。先调整内外两岸和上坡路，再用封闭体布尔差集切出洞室。地形与碰撞共用最终三角面，保留同一水平位置上的底床、拱顶和山顶。蜜獾场地中心为 `(-30.4, 23.48, -30.4)`，半径 10 m。洞湖水位 Y = 10.04 m，沿 +Z 降至 Y = 9.622 m 后抛落至岛心湖。独立水面着色器、冲击泡沫与粒子负责表现。洞湖允许浅涉，沿用海拔零点附近的岛心浅海判定，洞内不增加航海水域。

**生境**　[生成器](tools/lagoon/grotto.py)把满足坡度、间距和道路避让的尖叶丛替换成多枝灌木。枯木与横木有独立碰撞，邻近花草与灌木按格合批。静态地图的 `harvest_sites` 保存 `type / base / points / animal`。其中 `points` 为世界坐标挂点，`animal` 取 0、1、2 表示无巢、野兔、松鼠。19 个巢点各绑定一个个体。镜头 52 m 内采样短程地面路线，约 3.5 m 内感知玩家并沿原路退回。原型局部状态只处理出巢、停留、逃回和隐藏。

**物品数据**　[共享物品表](scripts/prototype/shore_items.gd)末尾追加三项，保留已有编号。每份占一格。图标由 [render_food.gd](tools/lagoon/render_food.gd) 在透明 256×256 独立视口正交拍摄，场景、手持和图标共用同一资产。两套界面均读取 [ICONS](scripts/prototype/shore_hotbar.gd)。

| ID / 键名 | 模型 | 图标 | 饱食 / 生命 | 再生秒数 |
|---|---|---|---|---:|
| 36 · `berry` | BerryCluster.scn | [红串浆果](assets/UI/item_icons/berry.png) | 12 / 2 | 75 |
| 37 · `coconut` | Coconut.scn | [椰子](assets/UI/item_icons/coconut.png) | 28 / 5 | 150 |
| 38 · `tree_fruit` | OrchardFruit.scn | [蜜金果](assets/UI/item_icons/tree_fruit.png) | 20 / 3 | 105 |

**运行状态**　[ecology.gd](assets/岛屿/lagoon_island/ecology.gd)随机抽取不重复的挂点，开局分别生成 0–4 串、1–3 枚、3–5 枚。营地浆果固定 4 串。空株与采空植株进入倒计时，再生至少一份。按与植株根部的水平距离、朝向和高差选择目标，采摘半径 2.85 m，放下后的拾回半径 2.1 m。先确认空槽再移除果实，放下时先确认落点再清槽。四格试玩栏独立于通用原型的八格配置。饱食初值 55，步行每秒消耗 0.2。进食满 0.48 秒才在同一帧扣物和结算两种恢复，均封顶 100。提前切槽或退出步行时取消。验收脚本固定种子，普通运行按局随机。

**范围与复测**　采摘、再生、地面物和库存只存在于本次地图运行中。后续进入联机时由房主裁决目标、空槽和口服生效帧，再向客户端广播结果。当前未接入存档、联机裁决或新增奖励。[验证脚本](tools/lagoon/verify.ps1)分进程检查普通启动退出、按键采食和实机巡游，详见[交付说明](art_source/岛屿/交付说明.md)。

## 5. 数据结构与持久化设计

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

**恢复约定：** 升级先持久化待办并预留道具，砸落结束后一次提交扣物、等级和解锁；过场中断则重载后安全完成同一待办。船仓按稳定船 ID 保存，不自动卸货。蜜獾挑战资格以 `entitlements` 中的岛屿遭遇 ID 保存；开战后团灭或断线只清遭遇实例，保留已付费资格。首胜、去资格与发钥匙同次提交，避免重复收费或有首胜无钥匙。

## 6. 关键算法与边界处理

### 海岸原型 T-23 至 T-33

- 咬钩由房主按浮漂落点选池，固定本次渔获并扣饵。收线成功创建活体 ID，拾取请求校验距离和容量后才消费该 ID。普通渔获可直接拾取，深水鱼先进入战斗，死亡生成一份整鱼掉落。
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
  - **消化与死亡双掉落：** 到达 `digest_at` 且狐狸仍存活时，清空 `carried_item` 并同步移除嘴部兔子；若在此之前狐狸死亡，房主在掉落事务中同时产出狐狸掉落（`FOX_MEAT`）与嘴中兔子（`RABBIT`）且各只授一份。狐狸主动扑杀兔子不累加向导兔的「击杀并拾取 10 只兔子」计数；击杀狐狸后从嘴中取回该兔子整尸也不计入（只认玩家直接击杀）。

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
| 游泳与溺水 | 水面跳给向上冲量后下沉；10 秒体力只按水中停留扣；水中跳 0.3 秒 CD；贴生物/船体借力，同实体 0.5 秒、全局 0.25 秒；耗尽发死亡事件，单人 2 秒回小屋，多人布娃娃接口。 |
| 木舟后退 | `S` 全速后退，`A/D` 仍转向，双桨反向划水；乘客挂接不甩飞。 |
| 生态、向导与击杀 | 房主限制区域容量，低频位置更新加惊动/偷取/扑杀/叼取/死亡事件；无玩家时动物在栖息地内随机游荡，客户端按物种模板驱动步足/四肢/跳跃动画，转向与起停按 L-21 渐变速并单独平滑 yaw。测试期所有动物 10 HP、所有武器 10 伤害，贝壳无血条、不进入伤害/死亡流程。死亡时小型生成一份可拾取整尸，中型以上按 `loot_table` 生成一个掉落组，均只由房主创建、只授一名拾取者。狐狸在附近有兔无玩家时跃扑击杀并叼在嘴里（定时消化），附近有玩家时蛰伏等待玩家杀兔后出来叼走；浣熊或狐狸偷走/叼取的是同一份食材或兔子，掉回或狐狸叼兔期间被击杀时掉出（狐狸同时掉狐肉与兔子），狐狸叼兔期间受非致死攻击保持叼取转入追击、不松口，均不复制。普通兔按玩家「击杀并拾取」累计 10 只解锁一次隐藏任务并存档，向导兔、狐狸扑杀与击杀狐狸后取回的兔子均不计。猎物击杀按实例一次结算，创意击杀倍率封顶，不能替代加工为主要收入。 |
| 操作与可读性 | 图形/动作加声音提示蓄力、收网、追击、Boss 时间与冷却，不依赖颜色；改键和手柄均能打包、领枪、投掷、施放两技能、重试。逐条在简中/英文验证缺料、拒绝原因和窄屏布局。 |
| Demo 测试入口 | 仅开发构建、隔离测试档；可注入钥匙、安排占座/模拟多端、切到升级后刷新池、准备船与礁槽复战。走正式校验与演出，不向正式档授资格，不作为新档通关测试的替代。 |
| 放行顺序 | M0 先通过局域网验证拾取、钓蟹和即时打包，再验证两机同船返港（测试船不写正式进度）。M1 实现蜜獾与免费重试，从新档实测近战首胜、升营、手枪胜蟹、得船进深海。M2 验证四人 30 分钟无崩溃/重复奖励，测复活、深浅水边界、过场中断重载；巨蟹首次交手以 5 名新手中 4 人辨认反击为观察目标。M3 内测满载返港/抛货/伏击及两种毁船；正式版四人 60 分钟无崩溃或账本分歧。 |
| 后续扩展 | 岛二“剑吻”验证个人载具追击；岛三装甲车与狭道、岛四狭水道多部位、岛五免费飞行与原创风暴终战。上一代装备能打下岛初期精英；每种最终代主武器均需单人可达的输出窗口，含近战。宽松/标准优先调动作预警而非只加血。岛三、五的具体陆水场地见 §7.3。 |

## 7. 技术风险与待定项

### 7.1 首岛规则对照（已同步）

| 产品规则 | 房主验收 |
|---|---|
| [0/1 级营地](<PRD.md#L82-L86>) | 新档可卖蟹虾单品、买近战武器；升营前无免费手枪或冲浪板购买资格。 |
| [Boss 蜜獾与普通蜜獾](<PRD.md#L121-L184>) | 小刀刺与球棍挥均有反击窗口；团灭再战不扣点。升营后普通版按独立配置生成。 |
| [钳将军与深海入口](<PRD.md#L319-L338>) | 先验证无船用手枪首胜；另测冲浪板浅海走位和越界沉没，再验证首船能带全队进入深海。 |
| [实施与回归](<PRD.md#L357-L367>) | 蜜獾开发在 M1，不是 M2 才引入；M2 做平衡与多人回归。 |

### 7.2 物品、交互与动作对照（已同步）

| 产品规则 | 房主／本地验收 |
|---|---|
| [物品栏、拾取与动作](<PRD.md#L220-L274>) | 快捷栏按 `slot_capacity` 生成，UI 与输入层不硬编码 4 格；同键取出/收回，回到空手；满栏拾取走 `overflow_held_item`，切槽或收起时落于玩家面前地面；双手搬运不占快捷栏，放下恢复原槽位。 |
| [拾取仲裁](<PRD.md#L230-L240>) | 同一世界物品只被一名玩家取得，其余客户端立即移除；丢弃由房主生成世界实体，客户端不自建可拾取物。 |
| [动物死亡拾取与掉落](<PRD.md#L121-L184>) | 小型死亡生成一份整尸，准心高亮＋`E` 整只进栏（占 1 格）；中型以上按 5.1 掉落表由房主 roll 一个掉落组；狐狸叼兔期间死亡额外掉落嘴中兔子整尸，与地面拾取抢夺均按唯一 ID 仲裁只授一人；Boss 首杀钥匙由 `first_clear_drop_id` 生成高亮悬浮 `WorldItem`；向导兔不产出、不计任务；不做活捉。 |
| [动物待机、移动模板与狐狸 AI](<PRD.md#L128-L176>) | 房主下发动作态枚举与速率，客户端按物种模板驱动步足/四肢/跳跃与跃扑动作；龙虾/螃蟹/狐狸先完成肢体节点拆分与 `MouthSocket` 挂点，复用现有贴图与碰撞；叼兔受非致死攻击保持叼取并转入追击，只有死亡才双掉落。 |
| [动物移动观感（M4）](<PRD.md#L158-L163>) | 房主维护 `heading`/角速度/速度并下发 `Transform3D`；客户端插值率 20–24/s 且单独平滑 yaw；蜜獾髋枢轴重组，松鼠/浣熊等 L-16；验收阈值见长期优化计划。 |
| [近战武器模型、图标与动作](<PRD.md#L242-L274>) | 五种近战武器各交付世界模型、第一人称模型与正交相机图标；五种各有一套动作模组，命中窗口绑定动画帧。 |
| [枪械模型、正交图标与射击手感](<PRD.md#L222-L253>) | 手枪、步枪、狙击枪各交付 `view_model`、`world_model`、共用 `albedo` 与正交相机图标（`pistol/rifle/sniper.png`）；静止首发极稳、急停 `0.12–0.18s` 收敛、小偏移后坐力可控封顶；射击扣弹与命中由房主权威裁决。 |
| [首杀改件、改件与改件技能](<PRD.md#L247-L298>) | 首杀事务同写改件资格并生成悬浮凭证；每枪固定 1 槽、可卸下；基础改件随枪附送、专属改件首杀直接获得且不出售；凭证 60 秒回收、不进背包、不可丢；首个拾取只让全队弹一次横幅；熊铁匠（钳将军首杀后开放）负责卖枪、免费切换与挂载显示；技能挂在改件上（Demo 只做破裂钳），卸下即失效、不占玩家槽。 |
| [丢弃](<PRD.md#L230-L240>) | `Q` 丢弃手持物：房主校验存在、`can_drop`、动作状态后生成世界物品并清槽；任务钥匙拒绝；客户端不自行生成。 |
| [划桨木舟](<PRD.md#L185-L198>) | 6 点浮力采样，船尾中线设唯一划桨位。直行双桨同步，W/S 双向，转向时外侧桨摆幅加大。测试乘客随船走动、攻击和钓鱼，以及占用碰撞、起身和返岸。 |
| [游泳与落水](<PRD.md#L197>) | 水面跳 0.3 秒 CD；10 秒体力只按水中停留扣；贴生物/船体借力，同实体 0.5 秒、全局 0.25 秒；耗尽死亡，单人 2 秒回小屋，多人布娃娃接口。 |
| [木舟后退](<PRD.md#L195>) | `S` 全速后退，`A/D` 仍转向，双桨反向划水；乘客挂接不甩飞。 |
| [进食与掌舵](<PRD.md#L254-L263>) | 进食只在生效帧由房主扣物并结算 `PlayerVitals`，中断不扣减、生效后不可退回；掌舵锁切槽并隐藏快捷栏，离舵恢复原槽位与 HUD。 |
| [模型与贴图的实体对应](<PRD.md#L265-L274>) | 每个物种与每把枪都有 `world_model`、`view_model`、`albedo`、`icon`；掉落、手持与队友视角同源；资产清单按 ID 对齐，缺项进缺失清单；正式构建不出现纯白、丢材质或只剩图标。 |

### 7.3 待评审与验证

1. **近战手感：** 用五种近战武器（蝴蝶刀、军刀、折刀、木棍、球棍）分别测旋转后能否安全接近、出手、撤离；五种先按 10 伤害测试，正式伤害、木棍具体动作、武器价格与硬直时长待调。
2. **深海边界：** 在边界前显示深海标记和冲浪板下沉提示。房主按区域判定一次沉没、解除骑乘；建议骑手退回最近浅海安全点。徒步或骑板不能取得深海准入，乘船队员不要求各自占舵。边界宽度与落点待测。
3. **后续岛怎样套用新规则？** 请确认岩甲巨犀是升级精英还是守关者，岛五是否作为空战终局例外。现阶段仅定义配置槽，不臆造替代 Boss。
4. **联机与数据风险：** 锁版前测试弱网越界、同时开战、团灭重载免费重试、断电恢复与同人换局领枪。正式新档通路不得依赖开发入口。
5. **数值与内容留白：** 普通蜜獾血量差、召唤价格、技能/车辆冷却、阶段上限、追猎阈值、网宽、动物刷新、动物正式血量与武器正式伤害、后续稀有掉落、枕木附加功能与隐藏奖励均留数据或试玩记录；海胆、海蜇的接触伤害与 HUD/拾取 UI 后续设定。素材许可台账覆盖船、角色、Boss、音效与字体；成就订阅里程碑，不反向修改游戏进度。
6. **贴图化后的预算（v0.4）：** 《小型动物模型规范》v0.2 已推翻 v0.1 的「单材质、顶点色、无贴图」约定，小型动物改为必带 1 张 ≤512×512 albedo。新的 GLB 体积上限（≤500 KB）、图集复用方案、统一调色板是否直接画进贴图，需美术确认后再定逐物种预算；确认前不按旧的无贴图预算出包。海胆、海蜇按同一规范补入资产清单。
7. **木舟。** 正式获取、可航行水域、甲板活动空间以及浮力与阻尼参数待试玩。帆船驾驶待后续接入。
8. **游泳与借力跳：** 10 秒体力、0.3/0.5/0.25 秒冷却、跳起冲量与下沉手感待试玩；溺水布娃娃与队友救援随 T-07，本期只接单人回小屋和尸体接口。
9. **小动物动作与狐狸 AI 参数（T-29–T-32，2026-12-04 定案）：** 叼兔消化时长定为 15 秒测试初值（可配置，试玩后微调）；玩家蛰伏警戒半径须大于狐狸捕食感知半径，捕食感知、跃扑起跳与蛰伏警戒的具体数值在 T-32 配置化并在加载时校验大小关系。叼兔期间受非致死攻击不松口：保持叼取、转入 `CHASE`，只有死亡才同时掉落狐肉与嘴中兔子（不再保留「立即松口」分支）。向导兔子的隐藏任务只统计玩家直接击杀的兔子；狐狸主动扑杀的兔子不计入，击杀狐狸后从嘴中取回的兔子也不计入。资产方案已确认：T-30 用静态节点拆分跑通原型，高精度骨骼/蒙皮动画升级继续归入 L-16。
10. **动物转向与移动动画（L-21–L-23，2026-12-04 定案）：** M4 批量：L-21 转向与起停渐变速（角速度/角加速度、转弯减速、瞬切白名单），L-22 蜜獾髋枢轴重组 + 松鼠/浣熊 L-16 骨骼，L-23 贴地/音效/LOD。参数先按 [长期优化计划](<docs/长期优化计划.md>) 测试初值跑一版，M4 试玩后回写；不改 AI 规则与战斗数值。
11. **枪械升级已定案（T-34–T-38，2026-12-05）：** A 作骨架（点数只买枪、每枪固定 1 槽、可卸下）、C 作薄手感层（每枪 2–3 个里程碑，只改手感）、B 改为首杀解锁专属改件（免费获得、不进背包、60 秒凭证回收）、D 暂缓；熊铁匠在钳将军首杀后开放，负责点数卖枪、免费切换与挂载显示；技能挂在改件上，Demo 实装破裂钳的「破甲射击」（暂名），卸下即失效。待定：熊模型与站位、破甲射击定名与效果、首杀改件对应表与数值、熟练度里程碑阈值、界面布局与挂载模型；仍需确认第一岛步枪/狙击枪开放时机与备弹规则。
12. **钓鱼竿钩取与飞天鱼竿（2026-12-08 定案）：** 木杆与正式鱼竿都生效；海胆/海蜇可钩；队友可用于救援；敌对落地硬直 `0.6 s`；不消耗鱼饵、无耐久；暂无冷却；落点不可达就地释放（深水/水面、帆船、木舟甲板、陡坡、岩石/棕榈、地形外）。仍待试玩：钩距与拉拽时长、木杆与正式鱼竿的参数差、海胆海蜇被钩后的表现、是否把 `BOAT_LAYER` 纳入救援落点。飞天鱼竿的第 3 岛隐藏任务内容与获取流程、无目标时钩玩家的具体效果、Boss 是否完全免疫、全部数值与可摧毁性待定，不早于第 3 岛白盒。

### 质量门禁自检报告

| 检查项 | 状态 | 结论 |
|---|---|---|
| PRD 覆盖度 | WARNING | 首岛规则、物品／交互与动作（§4）、枪械模型/正交图标/小偏移后坐力（§2.2、§4.6、§5）、枪械升级/改件/熊铁匠/改件技能（§3.3、§4.7、§5）、模型与贴图绑定（§5）、动物死亡与掉落（§5.1、§7.2）、近战武器模型与动作（§2.2、§4.3）、测试血量与伤害（§5）、丢弃与划桨木舟（§4.5、§6）、游泳与借力跳（§3.2、§4.4、§6）、动物转向与移动动画（§5、§12）均有模块落点；枪械升级已定案，后续陆水 Boss 身份待策划拍板。 |
| 耦合度与通信 | PASS | 输入、权威事务、复制、表现单向传递；奖励不在 UI、动画或访客端发放。 |
| 状态与持久化 | PASS | 已定义挑战资格跨团灭/重载、首胜原子发物、过场恢复与领枪去重；运行验证待执行。 |
| 可开发性 | PASS | 可按 M1 拆近战、召唤重试、升营、领枪购板、浅海战及深海准入任务；价格与窗口留待试玩。 |

**评审出口：** 请人工审核本版并确认是否进入 Dev；L-21–L-23 已确认按 M4 批量、蜜獾髋枢轴重组、参数先按 [长期优化计划](<docs/长期优化计划.md>) 初值跑一版，定案后把首岛奖励分工、房主存档归属和通信/配置方案记入 AI-Log。
