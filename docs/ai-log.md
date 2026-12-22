# 《如何开船》协作日志

最新记录放在最前面，编号接续[原日志 LOG-038](ai-log-xianyan/ai-log-xianyan-2026-12-07.md)。当前状态看[开发索引](dev.md)。此前按成员归档的 [xianyan](ai-log-xianyan/) 和 [haye](ai-log-haye/) 记录保留原位。

## LOG-076 · 2026-12-21 · 双 Boss 实战与潮汐进退场

**范围**　接续本地工单 08 A–E 与已合入的 09。按玩家要求推进 [F 批实战](工单_08_椰影湾战斗演出与系统调整.md#f-批双-boss-实战试玩)。反胃时模型泛紫、黑线贴身和取消头顶紫云的意见只登记到[工单 10](工单_10_椰影湾试玩修改.md)，本批保留原效果。伤害和节奏供第一轮实战试玩，未做难度签收。

**复用与实现**　复查[海岸测试场](../scripts/prototype/shore_prototype.gd)的房主战斗、受击与结算，保留共享角色模型、步态和资源。F5 需要独立夜潮时钟、单人首胜交接和 OP 无伤复播，分段与判定从原 A 批提取到 [BossDirector](../assets/岛屿/lagoon_island/boss_director.gd)，由演出、[实战](../assets/岛屿/lagoon_island/boss_combat.gd)和[进退场](../assets/岛屿/lagoon_island/boss_passage.gd)分别驱动。替换首岛旧的两套陆地冲撞，沿用原命中、贴身冷却、首胜、掉落及三头鲨结算。保留 v12，无新存档字段，OP 测试路径为空。

**战斗**　蜜獾实测无刺撞岩、两刺一岩、急停折返、落刺中毒、半血切换与眩晕反击。钳将军卡沙打过半血先保留破绽，收势后落印一次，直接击败优先。陨石、落印按落地瞬间结算，鱼雨和尘墙无追加命中。近墙用例复现鱼弹从掩体另一侧生成，现从壳体检查到钳尖，之后逐步追踪飞行段。鱼弹与水刃分别测了身前 22%、60% 路程处的墙和开阔地。

**潮汐**　同一只钳将军先在原水域腾起回落，再涉水上岸。自然个体天亮撤销攻击和在途物，原模型无害回水后释放。补测天亮到下一物理步间的最后一击及已胜优先。复现远海把船后 19–24 米海滩当成登陆点，深水船钓改查十米内，找不到岸就留船侧，潮印召唤跨天继续。洞内钓蟹钳沿用 A2。

**回归调整**　旧 `boss_rework` 检查瞬时斜向登岸、旧水柱数量和左右钳扫，改验原地跃起回落、气泡与分层水柱、同模型交接、直冲及陨石的命中和侧移躲开。保留贴身、右键瞄准、Ctrl、沉船与鲨鱼原断言。`island` 实战随破绽移动、瞄准、闪避与攻击，等实际登岸后开战。`tide` 检查归海后再释放。新增 [boss_moves](../tools/lagoon/boss_moves_check.gd) 和 [crab_lifecycle](../tools/lagoon/crab_lifecycle_check.gd)，共 36 个首岛检查入口。专项脚本可设置边界状态，主线用实际操作取得武器和奖励。

**本次自动结果**　Godot 4.7.2，`tools/lagoon/verify.ps1 -Offscreen -Only` 分组执行 `normal,island,tide`、`boss_rework,boss_moves,crab_lifecycle,boss_contact,boss_preview,claw,pistol_upgrade,boat_op,view,survival,danger`，去重 14 项，均通过。`danger` 首次出现 WASAPI 输出设备断开，保留严格扫描，单独与 `pistol_upgrade` 重跑通过。新增两项分别通过 52、20 条断言。首岛离屏 1920×1080 主线 160.16 秒，平均 146.21 FPS，含初始小刀、普通手枪、三头鲨、离岛结算和通关读档。录像用 1080p 固定 60 帧，空场弹球用额外俯拍镜头，仅保存于本地交付目录。

**未测与接手**　这轮未跑全部 36 项或重跑 F6，未改海岸共享组件。未穷举所有岸形、极端障碍与手柄实机。用 `-- --op --combat-lab` 从小刀引撞、手枪卡沙开始，`J` 重试，`[` / `]` 换场。待玩家反馈后再决定反击时长、伤害与出招间隔。三头鲨无数值变化。

## LOG-075 · 2026-12-21 · 岛上威胁与受击反馈

**范围**　接续本地 `main` 的 `121fba3` 和工单 08 之前未提交的改动，保留 09 航海册、分组 OP 和视角切换。推进 [08 E](工单_08_椰影湾战斗演出与系统调整.md#e-批岛上威胁试玩) 第 12、05、04 项。按小键盘 `*` 选「岛上威胁 · 08」，或用 `-- --op --danger-lab` 启动。每个攻击情境可重置。录制本地 1080p / 60 FPS 演示，先站定再横移，另看近咬、洞内警示、山坡枪击及反胃。录制用固定步长和脚本操作，性能验收另跑。

**复用与差异**　先核对 F6 测试场地的[共享动物](../scripts/prototype/shore_wildlife.gd)与[动作](../scripts/prototype/wildlife_motion.gd)。捕兔、追击共用实体弹道，蹬地前检查落点和顶空，落地复核目标、代数、距离和遮挡。动作层只负责姿态。房主和访客共用落影位置与地面法线，常规动作包省去这两项。首岛[适配](../assets/岛屿/lagoon_island/island_fauna.gd)保留原接触规则，玩家目标的落点前移到身前 0.76 米，避免躯干叠进玩家。空中击倒时肉和叼住的兔子一起落地。

**野外领地**　[精英蜜獾](../assets/岛屿/lagoon_island/island_elites.gd)替代旧的两个低地实例，复用海岸近咬、转向和短扑。无头可用的两个洞内点受完整岩石碰撞阻挡，改为完整渲染核过的三个固定点及东西各一组山地候选点。一次命中记录领地、代数与前后生命。同步两份独立掉落及补刷冷却，读档时存活个体回巢。首次正式写入升级至 v12，读 v1–v11 和两种 v9。旧构建无法回读。使用隔离路径验证，OP 不写正式槽位。

**扣血**　通用伤害、Boss 命中、没顶及毒素保留各自的豁免规则，统一在生命下降后发 `health_lost`。[受击反馈](../assets/岛屿/lagoon_island/damage_feedback.gd)在反胃后绘制世界褪色与红边，HUD 单独绘制生命红框。`Esc` 可减弱受击闪烁。低生命与反胃情境从 13 开始，沿用浆果原本的 6 点回复。

**双端复测**　早期海岸 L-21 转向偏差和单帧跳变超限，另有一次 T-39 升营疏散与领枪失败。保留转向角差小于 10° 和单帧小于 18° 的门槛，蛰伏保持原转速，访客插值改为固定物理步长。房主在狐狸快速转身和跃扑时临时用 30 Hz 发送姿态，其他时段沿用原间隔。`tools/run_checks.ps1` 六项通过，含营地、领枪和联机。房主与访客跃扑实高 4.45 / 4.41 米，最大朝向差 4.46°，访客单帧最大 4.76°。另用临时双进程脚本重复 L-21 五次，最大差 7.75°。均为本机回环，未验证跨机丢包或高延迟。T-39 未另改逻辑，早先偶发现象的原因未确认。

**首岛验证**　Godot 4.7.2 `tools/lagoon/verify.ps1 -Offscreen` 分批通过 22 项，包含 `normal,island,reuse,view,survival,boat_op,boss_rework,claw,boss_preview,boss_contact,rock_collision,camp_heat,grill,danger,hut_landing,lore,save_system,pistol_upgrade,vitals,rabbit_quest,fauna_contact,shore`。1080p 离屏主线 147.11 秒，平均 195.81 FPS，通关和重读完成档通过。[danger](../tools/lagoon/danger_check.gd) 56 条断言，覆盖低顶、落空、空中击倒、击中次数、领地、满栏、补刷、临界值、暂停菜单开关与读档。`git diff --check` 通过。

**待试玩**　先复核两种人称下的预警、横移时机、洞岸抛竿和登山路线。狐狸和野外蜜獾的强度、补刷密度均为试玩初值。双 Boss 伤害、节奏、奖励和难度保持原样，F 批等玩家反馈。本轮未提交或推送。

## LOG-074 · 2026-12-21 · 三格自由料理与旧单迁移

**接续**　当前本地 `main` 已快进到 `121fba3`。保留上轮整合的工单 08 未提交内容、09 分组 OP、兔子教练、航海册和船上视角。本轮推进 [08 D](工单_08_椰影湾战斗演出与系统调整.md#d-批三格自由料理试玩)。未调双 Boss 数值，未提交或推送。

**实现**　先检查 F6 测试场地和海岸的烤蟹、背包、食物及图标。沿用共享物品、快捷栏、营地火焰和烤蟹材质。在 [料理](../assets/岛屿/lagoon_island/island_cooking.gd)保留三格实物直到装盘，按实际果肉鲜份数选七类十配比。准心命中实物优先取回，裸网选最近空格。取下一件熄火重算，改选、取消、交单均不动其余材料。两面纸牌按订单编号核对。满进度后只保留不可拾取的[过渡模型](../assets/岛屿/lagoon_island/grill_display.gd)，白汽结束才能领餐。混烤紫烟，纯装备黑烟且不出餐。满栏装备进待领区，找回会跳过架上与待领装备。手枪弹量和蟹钳编号随存档保留。

**素材与试玩**　[生成器](../tools/lagoon/render_cooking_assets.gd)追加 `-- --grill-only`，新增 59–62 四套场景和透明图标。`-- --op --grill-lab` 直达三格，重置当前情境可复测。小键盘 `*` →「营地与养成」可切换装备混烤。录制 1080p / 60 FPS 实机，核对抽果换龙虾、交单 50 → 98、紫烟和黑烟。收购价 30 / 32 / 32 与便当微毒为试玩初值。录后将已取成品对准铁网时的提示改为交单或自食。

**旧档**　首次正式写入升级至 v11，旧构建无法回读。旧两件和四件单在纸牌上续投，沿用原价、原投料和火候。取消退回旧材料，已点火且没有原物快照的批次只按余时完成。用独立路径验证 v1–v10 构造样档和两种 v9，未打开正式槽位。订单已不能限制新投料，原 `cooking` 中拒收非订单原料和点火即清空的断言改验自由投料、在制三件和过期请求。`camp_heat` 增加点火后熄火取料。`claw` 保持旧挂钩回读，三格持钳在 `grill` 单测。

**回归**　Godot 4.7.2 的 `tools/lagoon/verify.ps1 -Offscreen` 选跑 `reuse,reef,view,survival,boat_op,claw,boss_preview,camp_heat,grill,roast,cooking,hut_landing,lore,save_system,pistol_upgrade,vitals`，16 项通过，0 错误、0 警告。[grill](../tools/lagoon/grill_check.gd) 123 条断言，其中十种配比逐一验证六种投料排列，另测两面同单、同帧互斥、满栏、装备序号、弹药、旧单与白汽读档。[camp_heat](../tools/lagoon/camp_heat_check.gd) 142 条。海岸 `tools/run_checks.ps1` 首轮 L-21 联机转向偏差 53.38°，原样复跑 6 项通过，未改联机逻辑或阈值，偶发原因未定位。`git diff --check` 通过。

**交接**　未跑其余 17 项首岛检查，未验实体手柄、正式导出包和玩家历史档。请优先试玩炉面选择、取料手感、食物色差与装盘时长。下一批 E 先做实际扣血通知、低生命反馈及减弱效果，再做狐狸与野外精英蜜獾。Boss 伤害和难度继续留待试玩后讨论。

## LOG-073 · 2026-12-21 · 整合工单 08 与 09

**来源与范围**　按用户选择，更新当前本地 `main`，保留工单 08 的未提交状态。拉取后 `origin/main` 仍是 `7de0f89`。独立分支 `origin/feat/wo09-lore-coach-window` 新增工单 09 的 `121fba3`，本地快进到该提交。合并前对 24 个已修改文件和 7 个新文件做了快照。先在单独工作树试合并并核对内容，再还原到主工作区。原有暂存区和 stash 保留，未推送。两边协作日志撞号，09 保留 LOG-065、066，08 的人称修正和营地记录顺延为 LOG-071、072。

**冲突**　13 个同改文件中有 8 个文本冲突。`island_camp.gd` 保留续烤和兔子教练交互。`island_controls.gd` 保留船上插值与休息时环视。`island_op.gd` 沿用分组菜单，起点 9、10 归「营地与养成」，6–8 归「钓鱼与水域」。`island_run.gd` 同时初始化航海册和食效，交付面板区分并清理单件火候。`island_state.gd` 合并两组持久化字段。`verify.ps1` 保留两个分支的用例和窗口参数，共 32 项。其余冲突在本日志和[开发索引](dev.md)。`V` / Back 切人称，观景台用 `Tab` 远眺。

**兼容**　两边独立使用了 v9。整合版首次写入 v10，避免旧版覆盖自己不认识的字段。新建两组隔离的 v9 样档，各自补入另一组数据再写盘并重新读取，核对手持格、掉落、备料、剩余食效、航海册和奖励点。未转换玩家正式槽位。

**检查**　Godot 4.7.2。隔离副本 `verify.ps1 -Offscreen -Only camp_heat,roast,cooking,map,map_window,lore,save_system,rabbit_quest` 和主工作区 `-Only view,survival,boat_op,claw,boss_preview,camp_heat,lore` 均通过，共覆盖 13 个不同项目。首次离屏篝火长按第四档中断，后两次均通过，未放宽长按判定。最终营地专项 142 条断言。海岸 `tools/run_checks.ps1` 首跑 T-39 联机升营时房主的安全避让检查未通过，访客随后未能完成领枪检查。原样复跑 6 项全部通过，未改联机判定，原因尚未定位。 未跑其余 19 项首岛检查，未做玩家实机验收。

## LOG-072 · 2026-12-21 · 营地碰撞采果与火候

**接续**　工单 08 按顺序进入 C 批（03、06、11）。接手时已有 `7de0f89` 的 A、A2、B，以及工作区中 LOG-064、071 和船上人称切换修正。沿用这些改动，本批没有调整 Boss 伤害、节奏或难度。

**复现与复用**　在首岛检查一级屋原设施，碰撞形状数为 0。固定脚位，只在枝叶分界两侧各偏转 0.01 弧度，首丛同串浆果位置相差 1.5527 米。生熟浆果共用 `BerryCluster` 的着色器材质，原染色只处理标准材质。沿[海岸场景](../assets/水/测试场地.tscn)核对火堆、烤蟹、食物分类、物品栏、手持与相关检查。首岛直接用[原火堆](../assets/营地/campfire.tscn)的木柴、石圈和火焰，保留首岛灯光与互动。复用共享食材表和进食表现，烤蟹原材质只覆盖特定模型，因此首岛增加[按实例处理的烤斑和焦化](../assets/岛屿/lagoon_island/roast_surface.gdshader)。未改海岸共享文件。

**实现**　[营地](../assets/岛屿/lagoon_island/island_camp.gd)的柜、炉、两柱各用一个局部盒体，落地启用，纸牌正反面共用订单。枝叶淡出，浆果固定原位，复测位移为零。按键复核当前果实，同株射击优先白边且满足射程、遮挡和弹道限制。首岛 OP 起点 9、10 和 `-- --op --heat-lab` 可反复测试。篝火每次长按 1.2 秒推进一档。手持、背包、掉落、备料和成品都携带各自火候。原订单接受熟食，点火前可单退或全退，点火时只取最重焦食档。微焦暂用中毒 6 秒、每秒 2 点，焦透另有 6 秒反胃。与海蜇分别计时，`Esc` 可关画面扭曲。存档 v9 记录火候和剩余食效，旧熟食缺省为一档，旧餐无惩罚。保留高版本和主备损坏写保护，OP 空路径，读写检查使用隔离文件。

**边界修正**　贴近白耳朵投掷会进入原售卖分支，测试改向空地投掷。离屏模拟长按在物理步前刷新输入队列，避免按键事件与按下状态错开。用两串相距很近的果实复现了旁枝抢命中，补充同株目标优先。玩家移动测试从地面可走侧接近设施，避免把屋顶高度当成柜前地面。实测落屋时炉底会压住地面食物、挤开角色，已扩大落地避让到设施实际占地。读档时移出嵌在设施里的旧物和人物，保留台面上的物品。

**回归**　Godot 4.7.2，`tools/lagoon/verify.ps1 -Offscreen` 全 31 项通过，0 错误、0 警告。1080p 主线平均 199.09 FPS，场景自检 209 秒平均 189.05 FPS，p95 为 8.349 毫秒，仅代表本机这次实测。全量运行期间继续补测边界。菜单文字更新后用 `-Only camp_heat,cooking,roast,save_system,pistol_upgrade` 复跑 5 项。落地避让和读档修正后用 `-Only camp_heat,hut_landing,cooking,save_system` 复跑 4 项通过，最终营地专项 138 条断言。离线页以 1280 与 360 像素宽复验五段视频、章节定位、24 张分镜与页内链接。 原 `roast` 的“熟食不可再烤”改为中断续烤保留原档，`save_system` 增加暂停菜单第六项，`claw` 的旧档往返扩到 v1–v8。新增 [camp_heat](../tools/lagoon/camp_heat_check.gd) 覆盖四面和顶部射线、玩家移动、落地与旧位置恢复、双面选单、同名食物换格、额外手持、投掷回收、单退换料、在制及待取读档、混合食效、切起点、复活与采果。外部试玩包含 1080p 60 帧实录、五种状态同屏对照、启动脚本和离线评审页。对照图用首岛模型另设展示台与机位。录像在末轮菜单补字前录制，最终版烤制和取餐提示也标注焦食档。

**交接**　[起点 9、10](工单_08_椰影湾战斗演出与系统调整.md#c-批营地与火候试玩)先对照熟透和微焦，再对比焦果入餐与退换。未做实体手柄、多人、正式导出包或玩家主观验收，本批未重跑海岸六项。下批 D 接三格自由料理、烤制中取件、装备退还、七类十配比和旧订单迁移。奇妙便当、毒刺叠加及数值评审继续分批推进。

## LOG-071 · 2026-12-20 · 船上转镜与人称切换

**反馈与基线**　玩家反馈船上转镜明显抖动，要求不驾驶默认第一人称、驾驶默认第三人称，船上也能按 V 自由切换。续接时已有 `7de0f89` 和工作区的 LOG-064。沿海岸场景核对 [Player](../assets/角色/player.gd) 与项目 `toggle_view` 映射，F6 已绑定 V。F5 的外置相机关闭了 Player 的输入处理，需在首岛处理。

**复现**　鼠标在输入时改朝向，肩后位置只在物理步更新，右摇杆也只在物理步转动。固定模拟每秒 180 个显示帧、60 个物理步，每帧水平移动 5 像素，甲板和桨位的肩后横向偏差峰值约 0.124 米。匀速右摇杆在 181 个采样帧中有 121 帧没有更新。换座还测到人物插值和相机过渡重复移动。

**修正**　[首岛控制器](../assets/岛屿/lagoon_island/island_controls.gd)在相同渲染帧应用右摇杆、相机朝向、跟随位置和收臂。船与船上角色使用引擎插值，外置相机跟随插值后的眼位。座位变更等角色就位再过渡，丢弃旧姿态的插值历史。离场还原场景树开关。复用 `toggle_view` 的 V 和手柄 Back，甲板与徒步共用偏好，掌舵与冲浪板共用驾驶偏好。首岛观景台远眺移到 Tab，读册时翻页优先，其他位置兼容原 Tab。未改 F6、船体动力、Boss 演出与数值。

**验证**　Godot 4.7.2。新增 [view](../tools/lagoon/view_check.gd) 共 17 条断言，另跑 1080p 离屏真渲染。甲板第三人称、掌舵两种人称的鼠标和右摇杆共六组均未跳帧，横向偏差峰值小于 0.02 毫米。固定步长用于检查运动连续性，不代表机器帧率。[survival](../tools/lagoon/survival_check.gd) 更新后 86 条断言通过。另跑 `island,options,reef,boat_op,boss_rework,claw,boss_preview,boss_contact,pistol_upgrade` 9 项通过，主线平均 150.78 FPS。收尾的换座调整复跑了 view 和 survival。未重跑首岛其余项目和 F6，未连接实体手柄。

**交接**　[起点 7](工单_08_椰影湾战斗演出与系统调整.md#b-批视角与落水试玩)先站在甲板看岸，按 E 掌舵并横向扫视，按 V 来回切换，起身后再切一次。录像与离线评审页已更新。高刷显示器上的实际舒适度待玩家复验。

## LOG-070 · 2026-12-20 · 补通漂流箱展卷、北坡观景台航图传送与兔子教练交互面板

**范围**　响应用户实测反馈，修复并实装三项交互：漂流箱拿《退潮以前》自动展卷、按 `M` 传送「北坡观景台」触发《北岭望海图》、以及兔子教练聊天/交付物品面板。未提交 Git，未改动用户本地 `worlds/slot_2|3` 存档。

**改动**

- [voyage.gd](../assets/岛屿/lagoon_island/voyage.gd)、[island_lore.gd](../assets/岛屿/lagoon_island/island_lore.gd)、[logbook.gd](../assets/岛屿/lagoon_island/logbook.gd)：抽离 `try_open_chest()` 与 `sync_chest_lid()`，与 `voyage_check` 共用同一开箱逻辑；读档/状态同步时按 `book.owned[0]` 保持箱盖开启；调整第 1 页（《退潮以前》）三行正文 `y`（`487/533/579 → 466/508/550`），消除第 3 行贴近页脚 `Tab / ← → 翻页 · N 关闭` 的拥挤。
- [island_run.gd](../assets/岛屿/lagoon_island/island_run.gd)、[island_hud.gd](../assets/岛屿/lagoon_island/island_hud.gd)：
  1. `_interact()` 修复此前忽略 `focus.use() == false` 并直接返回 `true` 导致正常游玩模式下 `KEY_E` 永远传不到 `voyage.action()` 的缺陷；同时保留 `skiff.mode == 0` 下距箱 `2.51m` 内兜底开启。
  2. `TRIPS` / `POSES` 新增第 11 处地标 `北坡观景台`（`Vector3(-32.35, 33.28, -43.97)`，UV `(0.436, 0.331)`，地面实测 `33.24`），传送抵达后自动触发 `book.unlock(1)` 展卷《北岭望海图》、持久化 `voyage_1` 并提示关闭后可按 `V` 使用望远镜；`island_hud.gd` `_panel()` 副标题补宽度限制防溢出。
  3. 实装 `open_guide()`（打开 `page = "guide"` 前先执行 `chat()` 保持 10 兔奖励即时结算）、`guide_status_line()`、`guide_sellable_entries()`、`deliver_guide_slot()` 与 `deliver_guide_all()`：`guide` 提供「当前阶段指引 / 隐藏委托 · 野兔清理 / 闲聊 · 鲁滨逊？ / 驾校规矩与收购 / 交付物品 / 离开」，`guide_deliver` 列出 `slots` 与 `overflow`（标记`临时手持`）中的可售物，排除工具武器，支持单件或一键交付，大餐按原价结算且不关闭订单，`Esc` / 右键从交付页退回聊天页再退出；保留原有 `Q` 抛投交付。
- [island_camp.gd](../assets/岛屿/lagoon_island/island_camp.gd)：`guide` 交互点改为调用 `run.open_guide()`。
- [island_check.gd](../tools/lagoon/island_check.gd)、[rabbit_quest_check.gd](../tools/lagoon/rabbit_quest_check.gd)、[map_check.gd](../tools/lagoon/map_check.gd)、[capture_island_chart.gd](../tools/lagoon/capture_island_chart.gd)：同步面板关闭按键、地标数文案动态化（11 项）与重采元数据；`rabbit_quest_check` 改为在第 60 帧等待后挑选当前存活野兔做第 10 击，避免 `PACKS[0]` 内野狐先咬死 `rabbits[0]` 引起误报。

**验证（全部本地实跑）**

- `verify_wo10_fixes.gd`（`1280×720` 窗口，隔离临时档）：**24 / 24 PASS**（含满包防吞箱、正常战役模式开箱展卷 + 持久化 `voyage_0` + 读档箱盖保持、11 项航图传送自动展卷《北岭望海图》+ 持久化 `voyage_1` + `V` 望远镜、兔子教练聊天与交付含 `overflow`/排除工具武器/一键交付/`Esc` 回退/10 兔自动领奖）。目检 5 张截图（含 `logbook.gd` 微调后的 `demo_chest_book.jpg`）均排版清晰无裁切重叠。
- `tools/lagoon/verify.ps1 -Offscreen`：**10 / 10 PASS（0 Error, 0 Warning）**——`island`（191.99 FPS）、`reuse`、`options`、`voyage`（含微调后复跑）、`survival`、`cooking`、`map`、`map_window`、`lore`、`rabbit_quest`。

## LOG-069 · 2026-12-20 · 编辑器调试器报错排查与鼠标捕获防脱锁加固

**范围**　响应用户反馈「检查 Godot 调试器中的报错，又出现了无法转向的 bug，请全面地检查修改」。未改动全局 `editor_settings-4.7.tres`，未提交 Git。

**排查结论**

- **Godot 编辑器进程报错（经 `godot_editor_read get_log_messages` 读取，共 100 条 / 4 组，均在编辑器进程内）**：
  - `display_server_windows.cpp:7268` `_create_window`：`Failed to create Windows OS window.`（×25）
  - `display_server_windows.cpp:1850` `create_sub_window`：`Failed to create sub window.`（×25）
  - `scene/main/window.cpp:727` `_make_window`：`INVALID_WINDOW_ID`（×25）
  - `display_server_windows.cpp:2250` `window_get_current_screen`：`INVALID_SCREEN`（×77）
  - 根因：本地 `editor_settings-4.7.tres` 中 `interface/editor/display/single_window_mode = false` 且 `interface/multi_window/enable = true`，触发 Godot 4.7 Windows 多窗口/子窗口句柄创建失败（建议用户在编辑器设置开启 `Single Window Mode` 后重启编辑器）。
- **游戏代码与运行期全量核查**：
  - 对 `assets/岛屿/lagoon_island/`（38 个）与 `scripts/`、`assets/角色/`（36 个）共 **74 个 GDScript** 执行 `--check-only`：全部 **0 Error / 0 Warning**。
  - 首岛全量 **30 / 30** 回归（`LOG-068` 的 13 项 + 本轮剩余 17 项，含 `island` 191.35 FPS、`check` 212.76 FPS）：全部 **`PASS - 0 Error, 0 Warning`**。
  - 读取 `godot.log`（19:36:22）及在编辑器内以 `frozen=true` 挂载运行 `slot_3` 内存快照（`key=2, hunger=0.0`，不写盘）验证：0 运行期报错，且 `stop_controls = []`（无 `MOUSE_FILTER_STOP` 控件遮挡）。注：`godot_editor_read` 仅覆盖编辑器进程日志，不包含 DAP 运行期调试器面板专属消息。
  - 回放 `slot_3` 实战链路（山巅→蜜獾战→胜利→营地碎片→背包→坐枕木→起立→取消抛竿）均正常转向，0 运行期报错。

**防御性加固**

- [lagoon.gd](../assets/岛屿/lagoon_island/lagoon.gd)：`toggle_window_mode()` 切换全屏/窗口时保留并延迟恢复 `MOUSE_MODE_CAPTURED`（仅限此前已捕获且无弹窗），防止 `F11` 瞬态失焦意外解除锁定。
- [island_run.gd](../assets/岛屿/lagoon_island/island_run.gd)：同时校验 `Input.mouse_mode` 与 `DisplayServer.mouse_get_mode()`，点击重捕时同步调用 `DisplayServer.mouse_set_mode()` 与 `Input.mouse_mode`，消除两者失步。
- [island_hud.gd](../assets/岛屿/lagoon_island/island_hud.gd)：非测试局且无弹窗时，若 `Input.mouse_mode` 或 `DisplayServer.mouse_get_mode()` 脱离 `CAPTURED`，在顶部居中显示提示「`光标未锁定 · 点击画面恢复转向`」，便于实机一眼区分光标脱锁与逻辑异常。

**复验**

- `verify_fixes_and_op.gd`：**26 / 26 PASS**。
- `verify.ps1 -Only normal,reuse,map_window,vitals`：**4 / 4 PASS（0 Error, 0 Warning）**。

## LOG-068 · 2026-12-20 · 修复失焦/坐枕木视角卡死隐患并重组 OP 菜单

**范围**　响应用户反馈「坐了篝火旁枕木后视角卡死无法转向、钓完鱼后也会出现，并重组 OP 检查点」。保留原有 OP 命令 ID 兼容全部自动化测试；未提交 Git。

**排查结论（4 组实机探针，`test=false`，Godot 4.7.2 / D3D12）**

- 在 `Input.mouse_mode == MOUSE_MODE_CAPTURED` 下实测全部 4 张枕木（1P/3P、空手/持竿、`E`/`W`/`A`/`D`）、岸钓抛收竿与拖拽、洞湖蟹钳、开合 `B`/`N`/`OP` 与 `F11` 切换，均未复现 `CAPTURED` 态下的硬锁定，但定位出 **3 处真实缺陷**：
  1. [island_run.gd](../assets/岛屿/lagoon_island/island_run.gd) 陆地视角转动严格要求 `MOUSE_MODE_CAPTURED`，而 `player.gd` 的点击重捕因 `external_view` 被禁用，失焦后（`Alt+Tab` / 点窗外）光标变为 `VISIBLE` 且点击游戏窗口永不恢复捕获（船上与 Boss 战绕过该校验，表现为仅陆地营地/栈桥彻底卡死）。
  2. [island_controls.gd](../assets/岛屿/lagoon_island/island_controls.gd) 在 `rest >= 0` 时随 `run.busy()` 提前返回，导致坐枕木期间手柄右摇杆转向失效、角色 `camera_rig`/`pitch_pivot` 停止同步；且 [island_run.gd](../assets/岛屿/lagoon_island/island_run.gd) 未允许按 `A`/`D` 起身。
  3. [island_camp.gd](../assets/岛屿/lagoon_island/island_camp.gd) 坐下时未防御性清理残余抛竿状态与 ADS 缩放。

**改动**

- [lagoon.gd](../assets/岛屿/lagoon_island/lagoon.gd)：`_notification()` 监听失焦事件（`NOTIFICATION_WM_WINDOW_FOCUS_OUT` / `NOTIFICATION_APPLICATION_FOCUS_OUT`），非测试局切为 `MOUSE_MODE_VISIBLE`，确保切回点击必然触发有效重捕。
- [island_run.gd](../assets/岛屿/lagoon_island/island_run.gd)：非测试局且无弹窗时，点击鼠标立即重捕 `MOUSE_MODE_CAPTURED` 并吞掉该次聚焦点击防误开火/抛竿；坐枕木允许 `WASD`/`空格`/`E` 起身并更新提示为「起身（E / 移动）」；接入 OP 分组子菜单与 `Esc`/`右键` 回退。
- [island_controls.gd](../assets/岛屿/lagoon_island/island_controls.gd)：坐枕木期间放行手柄右摇杆转向与 `camera_rig`/`pitch_pivot` 同步（仍冻结位移）。
- [island_camp.gd](../assets/岛屿/lagoon_island/island_camp.gd)：坐下时防御性调用 `angling.reset()` 与 `sidearm.set_ads(false)`。
- [island_op.gd](../assets/岛屿/lagoon_island/island_op.gd)：主菜单由平铺 14 行重组为紧凑 **9 行**（4 个分类子菜单：`营地与养成`、`钓鱼与水域`、`实战 Boss`、`状态与船只工具` + `双 Boss 演出 · 08` + 3 个高频一键快捷项：`栈桥试船钓鱼`、`烤架双单食材`、`洞湖钓蟹钳` + `重置当前 OP 情境` 并显示中文名称）。新增检查点与工具：`op_campfire`（篝火与枕木休息，残血 60 + 鱼竿与生食材）、`op_lore`（林间树径 + 手枪直指树冠信封）、`op_badger_fight`（山巅蜜獾实战入口）、`op_lowtide`（西岸石拱最低潮测废锚碎片⑤）、`op_time`（循环切换白昼/阵雨/黄昏/星夜）。

**验证（全部本地实跑）**

- `verify_fixes_and_op.gd`：**26 / 26 PASS**（覆盖失焦释放、点击重捕不误抛竿、鼠标恢复转向、坐枕木清抛竿、手柄转向、按 `A` 起身、4 个子菜单 `Esc` 返回与 4 个新检查点）；目检 `demo_op_menu.jpg`（`1280×720` 排版清爽无裁切）。
- `verify.ps1 -Only boat_op,boss_preview,boss_rework,boss_contact,claw,cooking,hut_landing,pistol_upgrade,survival,vitals,lore,save_system,reuse`：**13 / 13 PASS（0 Error, 0 Warning）**。

**待用户确认**

- 若后续在实机全屏/窗口下仍出现**光标已隐藏（已捕获）**但依旧无法转向的现象，请补充触发前是否开过 `B`/`N`/`Esc`、使用键鼠还是手柄、以及 `WASD` 是否仍能移动。

## LOG-067 · 2026-12-20 · 支持窗口化/全屏启动与默认窗口化测试

**范围**　按用户要求保留 `project.godot` 的 `F5` 无边框全屏默认值（`mode=3`），补齐显式窗口化/全屏启动参数与运行期切换键，并将剩余渲染测试（`rock_collision`、`map_window`）一并改为默认可见小窗口运行。未提交 Git。

**改动**

- [lagoon.gd](../assets/岛屿/lagoon_island/lagoon.gd)：新增 `WINDOWED_DEFAULT (1280×720)`、`_set_window_mode()`、`_release_window_max_size()` 与 `toggle_window_mode()`。支持编辑器与导出包通过用户参数 `-- --windowed` / `-- --fullscreen`（及 `-- -w` / `-- -f`）启动；游玩中按 **`F11`** 或 **`Alt+Enter`** 在全屏与 `1280×720` 带标题栏窗口间切换。
- **修复 Godot 4.7.2 Windows 切窗回弹问题**：实测 `project.godot` 设 `viewport=1920×1080` + `mode=3` 时，直接退出 `MODE_FULLSCREEN` 会回弹为 `MODE_EXCLUSIVE_FULLSCREEN`（`ds=4`），且裸引擎参数 `-w`/`--windowed` 会被 Godot 提前消费并被 `mode=3` 覆盖；改为在退出全屏前短暂钳制 `window.max_size = target_size`，两帧后再异步复位为 `Vector2i.ZERO`（带 `_window_req_id` 防竞态）。
- [verify.ps1](../tools/lagoon/verify.ps1)：移除 `rock_collision` 与 `map_window` 的硬编码 `--verify-offscreen`，现全部常规渲染用例默认以 `960×540` / `1280×720` 带标题栏小窗口运行；`island` / `check` 仍默认 `--verify-offscreen --verify-1080p`（避免 1080p 标题栏裁切），可加 `-Visible1080p` 前台显示或加 `-Offscreen` 隐藏全部渲染测试。
- 同步更新[交付说明](../art_source/岛屿/交付说明.md)与[开发索引](dev.md)（并将交付说明旧写「24 项」修正为「30 项」）。

**验证（全部本地实跑，Godot 4.7.2 / D3D12）**

- 窗口模式探针（`scratch/window_mode_probe.gd`）：`-- --windowed`（含 `F11` → 全屏 → `Alt+Enter` → 窗口）、`-- --fullscreen`（含切换）与默认 `F5` 全屏启动（含切换）**3 组全部 PASS**；实测窗口态 `mode=0 ds=0 borderless=false size=(1280, 720) dec=(1296, 759) max=(0, 0)`，全屏态 `mode=3 ds=3 size=(1920, 1080)`。另复核裸引擎 `-w`/`--windowed` 在 GDScript 层不可见且被 `mode=3` 覆盖，已在文档明确需写在 `--` 之后。
- `verify.ps1 -Only normal,reuse,map_window,rock_collision`（不加 `-Offscreen`）：**4 / 4 PASS（0 Error, 0 Warning）**，`reuse` 实测 `window (960, 540)`，`map_window` 实测 `real 1280x720 chart window PASS`，`rock_collision` 实测 `ROCK-COLLISION-CHECK PASS`（`walk_frames=4377`）。

**遗留**

- 本轮改动位于首岛入口 `lagoon.gd`，未触碰海岸测试场（`assets/水/测试场地.tscn`）；`run_checks.ps1` 仍全程 `--headless`。

## LOG-066 · 2026-12-20 · 工单 09 B/C 批碎片化叙事、航海册 v9 与 0 字造景

**起点**　在 `LOG-065`（工单 09 A 批基础剧情骨架、改名「兔子教练」与默认小窗口测试）未提交工作区上继续完成 [工单 09](工单_09_方向A船长驾校剧情骨架与碎片化叙事.md) 剩余的 **B 批（6 片驾校碎片 + 保留《退潮以前》两页 + 存档 v8→v9 + 海图红圈）** 与 **C 批（4 处 0 字视觉造景）**。未提交 Git。

**本轮做了什么**

- **新增 [island_lore.gd](../assets/岛屿/lagoon_island/island_lore.gd)（挂载在 `Island/LoreProps`，零改 `lagoon.scn` 原地形）**：
  - **B 批 6 片驾校碎片**（均按对应区域 `y_hint + 3.5` 向下射线贴合地面，防洞窟/海底吸附错层，全部采用 `stylized_base.tres` 哑光材质）：`camp_bill`（篝火枕木旁，固定地标 `+2 点`）、`pier_marks`（栈桥尾柱，固定地标 `+2 点`）、`badger_board`（山顶入口，`+3 点`）、`cave_note`（洞窟水滴岸，油布便签暗示 A2 洞窟蟹钳彩蛋）、`arch_anchor`（西岸石拱退潮限定 `tide <= 0.16`，拾取触发兔子教练停顿气泡「……少翻沙里的废铁，螃蟹跑了。」）、`canopy_letter`（林间树径悬枝信封，近距 `E` 或**手枪击落**掉落地面后拾取，`+5 点` 并解锁熊铁匠第 3 句台词「真有学员嫌打完没证？外海可不像考场，拿着防身。」）。
  - **C 批 4 处 0 字造景**：`C1_BrokenOarAndHat`（栈桥斜插断桨与水面轻晃草帽）、`C2_TornBanner`（山顶破横幅）、`C3_SketchBoard`（熊铁匠旁红叉巨兽草图板，仅一级营地后显示）、`C4_OctopusCrateAndCreel`（沉船破鱼篓与紫墨章鱼印章木箱）。
- **泛化航海册 [logbook.gd](../assets/岛屿/lagoon_island/logbook.gd) 与翻页 [voyage.gd](../assets/岛屿/lagoon_island/voyage.gd)**：
  - 保留原有下标 `0/1`（《退潮以前》《北岭望海图》）与自动展卷体验，扩展为 **8 页**（`旧航记` 2 页 + `考场碎片` 6 页），为 6 片新增各绘制极简手绘墨线图，支持 `Tab / ← / → / A / D` 翻页并显示 `收录 X / 8`；修复切回空槽位时 `owned[0..1]` 可能残留的复位问题。
- **存档升级（`SCHEMA_VERSION` 8 → 9）**：
  - [island_state.gd](../assets/岛屿/lagoon_island/island_state.gd) 新增 `lore: Array[String]`、`add_lore()`、校验与持久化（v1..v8 旧档无损读入默认空数组，读档不重复发点数），并顺手清理最后一处残留文案「抛给白耳朵结款」→「抛给兔子教练凑学费」。
  - 同步 [claw_check.gd](../tools/lagoon/claw_check.gd) 硬编码 `==8` 为 `==State.SCHEMA_VERSION`。
- **交互、手枪与海图红圈**：
  - [island_focus.gd](../assets/岛屿/lagoon_island/island_focus.gd) 接入 `lore` 白边高亮与 `E` 提示（未收集提示查看/拾取，固定地标已收集提示「重读」）；
  - [island_run.gd](../assets/岛屿/lagoon_island/island_run.gd) 在 `_shoot_environment()` 接入 `lore.try_shoot()` 支持枪击落信封，并连接 `book.on_unlocked` 自动入档 `voyage_0 / voyage_1`；
  - [island_hud.gd](../assets/岛屿/lagoon_island/island_hud.gd) 在 `M` 键 `island_chart.png` 上仅对已发现条目画红墨水编号圈 ①–⑥（经目检错开重叠的 ③ 山顶 / ④ 洞窟编号），并在收集 ≥ 1 页后于右下角 `M 航图` 左侧显示 `N 航海册 X/8`。
- **新增专项 [lore_check.gd](../tools/lagoon/lore_check.gd)（29 条断言）并接入 [verify.ps1](../tools/lagoon/verify.ps1)（29 → 30 项）**。

**验证结果（全部本地实跑）**

- `lore_check.gd`（`--verify-offscreen --verify-720p`）：**29 / 29 PASS**（0 Error / 0 Warning）。目检 `demo_lore_logbook.jpg`（含背景 `C3_SketchBoard` 与 `№ 01` 铭牌页 `收录 8/8`）及修正偏移后的 `demo_lore_map.jpg`（①–⑥ 红圈全部清晰分离无重叠）。
- `verify.ps1 -Offscreen -Only lore,explore,voyage,claw,save_system,roast,cooking,map,map_window,pistol_upgrade,rabbit_quest,options,reuse,island,survival`：**15 / 15 PASS（0 Error / 0 Warning）**，耗时 `5m01s`，其中 `island = 191.92 FPS / 148.46 s`，`reuse = window (960, 540)`。

**未测项与待玩家验收**

- 未在本轮重跑未涉及的 15 项首岛检查（如 `boss_preview`、`rock_collision`、`hut_landing` 等）与海岸 6 项（`LOG-065` 已记既有 `T-29` `shore_lan_check` 时序抖动）。
- B 批碎片目前默认「拾取后右下角轻提示 + 按 `N` 翻阅」（固定地标二次按 `E` 重读直接展卷；旧两页保留自动展卷）；玩家实机体验后可按手感决定是否改为首次拾取直接展卷。

## LOG-065 · 2026-12-20 · 工单 09 A 批基础剧情骨架与改名兔子教练

**起点**　在 `7de0f89`（工单 08，存档 v8，`verify.ps1` 29 项）上按 [工单 09](工单_09_方向A船长驾校剧情骨架与碎片化叙事.md) 执行用户拍板的「先做 A 批，改名字」。跳过已被 `dev.md` 引用的 `LOG-064` 编号以免锚点撞车。本轮**不升存档版本（保持 v8）**，未做 B 批碎片与 C 批造景，未提交 Git。

**本轮做了什么**

- **统一改名「兔子向导 / 白耳朵」→「兔子教练」**：
  - 首岛：[island_run.gd](../assets/岛屿/lagoon_island/island_run.gd)（`TRIPS[1]`、`_route()`）、[island_camp.gd](../assets/岛屿/lagoon_island/island_camp.gd)（交互点与熟食提示）、[island_hud.gd](../assets/岛屿/lagoon_island/island_hud.gd)（气泡署名）、[shore_pack.gd](../assets/岛屿/lagoon_island/shore_pack.gd)（交付提示）、[capture_island_chart.gd](../tools/lagoon/capture_island_chart.gd)（地标表）。
  - 海岸测试场（F6）：[camp_defs.gd](../scripts/prototype/camp_defs.gd)、[shore_camp_panel.gd](../scripts/prototype/shore_camp_panel.gd)、[shore_props.gd](../scripts/prototype/shore_props.gd)、[shore_prototype.gd](../scripts/prototype/shore_prototype.gd)。
  - 全库脚本扫描确认无残留旧称呼与旧「离岛许可」字面值；保留玩家已定案的三句大餐气泡 `GUIDE_FEAST_QUOTES` 不动。
- **A 批基础剧情骨架（A1–A8，约 350 字，无长过场、不改战斗数值）**：
  - **A1 开场前情**：[island_run.gd](../assets/岛屿/lagoon_island/island_run.gd) 新档在营地面向兔子教练时触发一次开场气泡（「科目一考场到了。经费零元，拿火边木杆先混口饭吃。」），并在 `_apply_loaded_state()` 随切档复位。
  - **A2 教练人设**：重写 `chat()` 全部 7 段指引为抠门嘴硬驾校教练口吻（保留 `+30 点` 与清晰指路）。
  - **A3 空投与经济包装**：小屋落地同步提示并播气泡（「过科换宿，不退押金。旧篝火不算公物。」）；加工与投递提示改为「凑学费」。
  - **A4 熊铁匠人设**：`menu("smith")` 增加 `_smith_note` 状态与两句切换短台词（默认「哪家驾校要发破甲钳？别问，先拿去防海盗。」/ 基础配置「省力气也行，外面那东西皮越来越厚。」）。
  - **A5 Boss 考纲定位**：`_route()` 更新目标文案，[island_hud.gd](../assets/岛屿/lagoon_island/island_hud.gd) `_fight()` 血条左侧增加轻量身份标（`占章恶霸` / `守关蟹` / `深海加试`）。
  - **A6 倒地补考包装**：复活条扩宽至 `388×60` 并改为「科目一补考免费 · 回营 %d」，回营触发教练轻气泡。
  - **A7 反预期结业页**：`menu("end")` 标题改为「椰影湾 / 科目一结业」（首次截屏发现长标题压住右上 `×` 后缩短并把「暂未签发船长证」挪入副标题），右上目标同步为「科目一已结业 · 暂未签发船长证」。
  - **A8 可选提问入口**：`K` 键 `menu("abilities")` 末尾（下标 3，不影响既有 `0/1/2`）新增「问兔子教练：我算鲁滨逊还是星期五？」，点击后关窗播停顿气泡「……少看闲书。螃蟹跑了，不想变成怪物就赶紧练船。」。
- **气泡宽度适配**：[island_hud.gd](../assets/岛屿/lagoon_island/island_hud.gd) 将气泡扩至 `492×106`、字号 `18`、文本宽 `462`，确保全部 24 字内台词单行无裁边。
- **测试窗口改小窗（不占全屏）**：保留正常 `F5` 游玩的 `project.godot` 无边框全屏（`mode=3`）不变；在 [lagoon.gd](../assets/岛屿/lagoon_island/lagoon.gd) `_enter_tree()` 支持 `--verify-540p` / `--verify-window`（`960×540` 带标题栏小窗，停在 `(80, 60)`）并对直接命令行运行的非 1080p 测试脚本自动切小窗；[verify.ps1](../tools/lagoon/verify.ps1) 默认给 10 项常规渲染用例加 `--verify-540p`，`island` / `check` 两项 1080p 性能基准默认加 `--verify-offscreen` 离屏不占桌面（新增 `-Visible1080p` 开关供显式在前台观看）。

**验证结果（全部本地实跑）**

- **离屏渲染探针**（`scratch/story_a_probe.gd`）：**17 / 17 PASS**（0 Error / 0 Warning），校验 `SCHEMA_VERSION == 8`、`TRIPS[1]`、开场气泡、`ask_friday`、熊铁匠两态、7 段 `chat()` 与结业反转。目检 `demo_story_opening.jpg`、`demo_story_friday.jpg`、`demo_story_end.jpg`（修复标题与 `×` 重叠后复拍确认清晰无遮挡）。
- **小窗口验证**（不加 `-Offscreen`）：`verify.ps1 -Only normal,reuse,map_window` **3 / 3 PASS**（0 Error / 0 Warning），确认 `reuse` 输出 `window (960, 540)`、`map_window` 输出 `real 1280x720 chart window PASS`；直接命令行运行 `shore_check.gd`（不带 `--verify-540p`）同步复核自动切小窗。
- **首岛关联回归**（`verify.ps1 -Offscreen`，共 9 项，0 Error / 0 Warning）：
  - `options`、`rabbit_quest`、`cooking`、`hut_landing`、`map`、`boss_rework`、`save_system`、`vitals`：**8 / 8 PASS**；
  - `island`：首次与 `boss 1 victory` 处落入浅水失败，单独复跑 **`ISLAND-CHECK PASS`**（`149.25 s`，`166.36 FPS`）。
- **海岸测试场回归**（`tools/run_checks.ps1`）：**5 / 6 PASS**（`shore_water_zones_check`、`shore_ecology_check`、`shore_firearm_check`、`shore_camp_check`、`asset_audit_check` 全绿）；`shore_lan_check` 连续两次卡在既有的 `T-29` 狐狸/兔子游走同步时序断言（本轮未修改任何动物或网络同步代码，已在 logs `.checks/20261220-181848` 与 `20261220-182125` 保留记录）。

**未测项与下一步**

- 尚未经玩家实机键鼠/手柄终验全部气泡节奏、熊铁匠切装台词与 Boss 血条左侧角色标观感（`island_hud.gd` 血条标签本轮未另拍截图）。
- `shore_lan_check` 的 `T-29` 同步时序问题属既有抖动，未在本轮顺手修改；后续可单独排查 `tests/shore_lan_check.gd`。
- 确认 A 批口吻满意后，即可按 [工单 09 §3](工单_09_方向A船长驾校剧情骨架与碎片化叙事.md#3-b-批--碎片化叙事p16-片新增--2-页旧航记保留) 拍板拾取展卷/角标偏好并推进 **B 批（6 片驾校碎片 + 保留《退潮以前》两页 + 存档 v8→v9 + 海图红圈 + `lore_check.gd`）**。
## LOG-064 · 2026-12-20 · 视角落水与木舟维修

**范围和基线**　继续[工单 08 B 批](工单_08_椰影湾战斗演出与系统调整.md#b-批视角与落水试玩)的 07、01、02。承接工单 07、A 批双 Boss 和 A2 洞窟蟹钳。保留现有镜头回震、单招循环、掉落和 v8 存档，未改 Boss 数值与难度。开工时已有的改动和本批代码在续接时已见于仓库 `7de0f89`。

**改前复现**　F5 木舟坐下后每帧对准船头。受损至 70 耐久的船按 Q 上岸即回到 100。深水静止会消耗呼吸，脚底短暂离水就回满。旧肩后视角在持果、登舟和战斗时受限。复用检查从[海岸场景](../assets/水/测试场地.tscn)追到 [Player](../assets/角色/player.gd)、[木舟](../scripts/vehicles/canoe.gd)及海岸水域与联机检查。

**实现**　首岛继续用外置相机，共用 Player 的切换通知、身体与手持物显隐、桨位握点和借力探测。F6 保留自己的相机架、水域体力和动物借力。F5 [视角控制](../assets/岛屿/lagoon_island/island_controls.gd)分开记住徒步及载具偏好，切座从前一帧平滑衔接，球形扫掠收臂，交互和命中同时复查角色距离与眼前遮挡。修复举枪后直接入座残留变焦。船上提示避开人物，目标距离按角色位置算。

[水中状态](../assets/岛屿/lagoon_island/island_water.gd)在移动前处理下沉和起跳，移动后按当地水面和头顶判定扣血、按脚下真实支撑恢复体力。入水和蹬出水面用小粒径水花与已有短水声。最深位置借力向船舷探测，船头俯仰时也可按 E。木舟增量维修由首岛判定战斗、延迟、暂停和是否漂浮，船体信号更新耐久，沿用原存档时机。OP 起点 7 为 70 耐久甲板，起点 8 为船边零体力。直达参数 `-- --op --water-lab`，测试路径为空，耐久磁盘往返另用临时文件并清理。

**验证**　Godot 4.7.2。首岛 `verify.ps1 -Offscreen` 29 项全过，零错误和警告。1920×1080 主线 182.18 FPS，自检 142.59 FPS。海岸 `tools/run_checks.ps1` 6 项全过，含浅深水、主客机换座和乘客。中途一次联机营地弹离与一次资产报告写入失败，原检查未改，最终同轮 6 项通过，日志目录 `.checks/20261220-153935`。另跑 `staging_edges_check.gd` 通过。补水花和水声后复跑 `survival,boat_op,boss_rework,boss_preview,claw,pistol_upgrade,vitals,fauna_contact` 8 项全过。

- [B 批专项](../tools/lagoon/survival_check.gd) 83 条断言。模拟键鼠和手柄输入，包含远眺、书页、钓鱼、持枪、切座、贴墙、冲浪板、十次普通蹬水、四向零体力借力和爬船、没顶打断回血、沉船后慢游离开鲨鱼战、4 秒回营、维修打断和小数耐久读回。
- 沿用旧断言的判定目标。夜钓测试从肩后重新瞄准甲板鱼，未放宽射程。狐狸回血测试移回干地，重置咬击试验位置，避免在巢东深水溺水。溺水边界由静态清空呼吸改为实际没顶。
- OP 离屏真渲染录像 1080p60，18 秒，核对划桨、跳水、体力、借力与爬船。离线评审页以 1280 和 360 像素宽度检查章节定位、四段视频切换、24 张分镜与页内链接。录像采用固定步长，不作帧率依据。

**交接**　自动通过与玩家验收分开。未做实体手柄与跨机网络试玩。先看转镜舒适度和零体力贴船操作，8 秒等待、每秒修 2 点、10 格体力及没顶失血速度均为试玩参数。下一批 C 处理营地实体碰撞、采果稳定和四档火候。

## LOG-063 · 2026-12-20 · 洞窟蟹钳

**范围**　按工单 08 顺序推进 [A2 洞窟蟹钳](工单_08_椰影湾战斗演出与系统调整.md#e1-洞窟蟹钳)。保留原有 07 与 A 批未提交工作、双 Boss 演出和第四轮镜头。未调 Boss 难度。沿海岸测试场的物品表、饵盒、热栏、角色持物和近战轨迹复查。F5 继续用原抛竿、浮漂、鱼线、烤架和世界掉落。共享物品表在尾部追加蟹钳，角色增加横扫与喷泡握姿，F6 不新增发放入口。

**已实现**　[收竿](../assets/岛屿/lagoon_island/island_angling.gd)按首岛、浮漂入水点、洞湖剖面和洞顶分流。洞内用印冒泡、咬线、钓起和装备，洞外按原条件召唤。普通饵料保留原鱼池。修正提前收竿和错过咬钩也可调用用印结算的路径，隔离未入水的动物牵引。复验发现水边满栏时，最先查到的落脚处可能在水下，已改为继续往岸边查干地。无法安放、只读或结算失败均保印。

**装备**　[首岛攻击](../assets/岛屿/lagoon_island/island_claw.gd)区分短按横扫与持续喷泡。射线检查遮挡，泡群按发射次数命中。独立编号随手持、拖换、丢拾、找回和烤架暂挂迁移。烹饪完成优先返还，满栏满手留在架边。已能单独暂挂蟹钳，三格通用装备混烤与奇妙便当仍属 D 批。[存档](../assets/岛屿/lagoon_island/island_state.gd)首次写入升级到 v8，保护未知新版本，不改既有物品 ID 和商店索引。测试使用隔离临时文件或空路径，没有操作正式玩家槽位。

**资产复查**　第一版蟹钳有 24,712 个三角面。将握柄、外壳与关节合并为固定和活动两组，近远景分别生成并共享，12 米切换。沿用近战贴图和统一材质。两档合计 2,700 面，见[资产审计](asset_quality_audit.md)。更新快捷栏图标、实录和 E1 分镜。

**自动检查**　Godot 4.7.2。共享代码调整后 `tools/run_checks.ps1` 海岸 6 项通过，含双进程联机。首岛 `verify.ps1 -Offscreen` 原 27 项整轮通过，新增 [claw](../tools/lagoon/claw_check.gd) 后共 28 项。以 `-Only claw,boss_preview,tide,boss_rework,boss_contact,pistol_upgrade,save_system,cooking,boat_op` 复跑 9 项，0 错误、0 警告。模型优化与编号丢失保护后再跑 claw、save_system、cooking、boat_op、boss_preview。蟹钳专项 63 条通过，含 v1–v7 构造样档回写、重复及过期收竿、三次钓取、中途重载、满栏干地、暂挂取回、墙体阻挡、鼠标和模拟手柄输入。未使用真实旧槽位、实体手柄或第二岛。

**交接**　OP 起点 6 或 `-- --op --claw-lab` 直达洞湖，提供木杆和三枚印。录制并解码 1080p 60 帧视频，含咬钩、收竿和两种人称，离线评审页在 1280、360 宽度复验三段视频切换、跳转、图集和锚点。下一批 B 处理徒步与载具视角、落水求生及木舟脱战维修。玩家手感、跨岛持有和第二岛强度待实测。

## LOG-062 · 2026-12-20 · 钳将军自由下落与落地回震

**玩家反馈**　第三轮的空中停顿显得刻意。按玩家描述的《How to Fish》炸弹和弓头鲸震地时的感受调整玩家镜头。参考指向手感，未做原作逐帧比对。保留进入本轮时已有的 07 和 LOG-059 至 LOG-061 未提交工作。本次限定工单 08 的 OP 演出，实际伤害、难度、卡沙窗口、主线和存档均不变。

**复现与修改**　旧版头顶停顿后再下落，四个预设实际到顶耗时约 1.02–1.10 秒。OP 跳过潮汐时也跳过了每步偏移归零，旧震动累加。实测陨石结束后相机仍偏移约 0.023 米和 0.013 米，切到破水后延续。复查海岸测试场的共享角色震动、首岛后坐与潮汐实现。共享角色在外部镜头模式跳过震动，首岛使用玩家自己的相机。沿用现有模型、特效和声音，在[出招脚本](../assets/岛屿/lagoon_island/boss_general.gd)按项目重力计算下落，在[试演调度器](../assets/岛屿/lagoon_island/boss_rehearsal.gd)按渲染帧叠加有阻尼的俯仰与轻微侧倾，接触时才启动。陨石、海面回落与借海落印按距离及动作区分强弱。试演补回相机偏移复位，陨石初始仰角由 10° 调到 4°，留出视野看卡沙和反击。

**自动验证**　先在旧版复现快速起跳和自由下落断言不通过。修改后 60 Hz 下陨石和破水分别第 30、33 步到顶，下落加速度与项目重力一致。默认岸边站位砸沙最大低头约 2.27°、回弹 1.03°，落水约 1.15°、0.52°，均在 0.72 秒内回稳。Godot 4.7.2 离屏运行 `verify.ps1 -Offscreen -Only boss_preview,boss_rework,boss_contact,tide,pistol_upgrade,boat_op,map,fauna_contact,hut_landing`，9 项通过，0 错误、0 警告。[演出检查](../tools/lagoon/boss_preview_check.gd)155 条通过，包含模拟 30、60、144 FPS 同时刻采样、实际渲染帧回震、鼠标转镜中重播、切招、击败、距离衰减和残余偏移。未重跑全部 27 项。

**交付与下一步**　[工单与复验步骤](工单_08_椰影湾战斗演出与系统调整.md#钳将军第四轮自由下落与落地回震)、分镜、设计、开发索引和交付说明同步。实录解码核对 1080p 玩家视角 1616 帧、外部观察机位 487 帧、更新合集 1785 帧。离线评审页复验 1280 和 360 宽度、两段视频、5 与 10 个跳转入口、24 张正文图与锚点。下一轮由玩家体验近身下沉力度、远处回弹和持枪时的舒适度，实体设备手感与平衡仍待确认。

## LOG-061 · 2026-12-20 · 钳将军滞空与重砸

**反馈与范围**　玩家认可现有特效，希望钳将军在高处多停一拍，随后重重砸下。保留进入本轮时 07、LOG-059 和 LOG-060 的未提交改动。沿用首岛 OP 的模型、特效和声音。这次调整覆盖蟹壳陨石、远海陨石、破水登岸、远海引潮。普通遇敌、借海落印、实伤与正式难度未改。

**动作与镜头**　[出招逻辑](../assets/岛屿/lagoon_island/boss_general.gd)将腾空拆成上升、顶点蓄势和加速落下。陨石 1.44 → 1.78 秒，收钳对准锁点后直落，接触时壳体压缩回弹，反击仍为 3.42 秒。破水 1.65 → 1.93 秒。气泡和水柱按原速消散，砸回水面才起低浪。复查时看到陨石在近处滞空会裁掉眼柄。两个陨石预设初始仰角调到 10°，常态视野调到 88°，船侧提示避开木舟耐久条和壳体。保留轮内转镜、重播视线与举枪操作。

**检查**　先用旧动作测得 60 Hz 下最高点附近仅 13–18 帧。改后四个预设在标称顶点上下 0.16 米内共 46–49 帧，最后三步下降约 0.75–0.77 米，接触事件各一次。[演出检查](../tools/lagoon/boss_preview_check.gd)从 119 增至 135 条断言。Godot 4.7.2 离屏运行 `verify.ps1 -Offscreen -Only boss_preview,boss_rework,boss_contact,tide,pistol_upgrade,boat_op,map`，7 项通过，0 错误、0 警告。本轮未重跑 27 项全量。首次外部截图脚本直接退出报 4 个未释放对象，先卸载场景再退出后截图和录制均无此警告。

**交付与待验**　720p 第一人称复查岸边和船侧。1080p 观察机位重录两招，解码核对 510 帧短片和 1808 帧合集。更新[工单](工单_08_椰影湾战斗演出与系统调整.md#钳将军第三轮滞空与重砸)、[分镜](椰影湾_双Boss演出分镜.md)、设计、开发索引与试玩说明。离线评审页在 1280 和 360 宽下复验了锚点、24 张正文图、10 个片段入口和视频跳转。下一步请在 OP 按 `J` 复看顶点停顿和落地分量。真实键鼠手感、音响听感与难度仍待玩家判断。

## LOG-060 · 2026-12-19 · 钳将军扬尘与破水

**反馈与范围**　保留 LOG-059 和进入本轮时的未提交工作。玩家希望陨石落地扬尘，破水前先冒泡并细化水柱。复读 07 `island_tides.gd` 的预警、隆起、球形喷流和回落，以及测试场与首岛水花、翻卷烟团和声音实现。首轮 OP 陨石只有砂粒与壳面挂砂，出场水面隆起后接短促喷溅。普通 07、实伤和难度保持原状。

**实机调整**　[分镜与试玩](工单_08_椰影湾战斗演出与系统调整.md#钳将军第二轮特效)补入触沙、起泡、主柱和回落四张实录。[出招逻辑](../assets/岛屿/lagoon_island/boss_general.gd)在锁点后创建[临时特效](../assets/岛屿/lagoon_island/boss_breakwater.gd)。触沙同一拍启动砂砾、贴地尘浪、悬尘和岸边水雾。近侧压低并按场景深度软化交界，远海落水无尘。出水预警约 2.6 秒，复用原 `splash_small` 气泡声，配合分簇气泡与破泡涟漪。起跳带起主柱和浪冠，离水后水滴分别下坠。回落只展开低浪。更新设计、交付说明和开发索引。短片采用独立观察机位，OP 仍由玩家控镜。

**检查**　运行 `tools/lagoon/verify.ps1 -Godot $godot -Offscreen -Only boss_preview,boss_rework,boss_contact,hut_landing,tide`，5 项通过，0 错误、0 警告。[演出检查](../tools/lagoon/boss_preview_check.gd)由 101 增至 119 条断言，新增出水先后、气泡消退、水柱与外浪区分、落点、清场和远海无尘等。前一批的 27 项全量本轮未重复执行。720p 核查第一人称海岸与船侧，1080p 录制与解码 491 帧钳将军片段和 1789 帧合集。检查离线页 1280 与 360 宽度、24 张正文图、10 个片段及跳转。

**性能与清场**　Godot 4.7.2，D3D12，RTX 4060 Laptop，1080p 离屏，Dummy 音频，垂直同步关闭。自由帧率各播两轮，按渲染帧间隔计。陨石、破水登岸、远海引潮的 p95 分别为 9.01、8.53、7.76 ms，最长帧 18.38、15.87、13.86 ms。切回旧预设后战斗节点数为 0。录制工具直接退出曾报告两个未释放对象。详细日志核对实例号，均指向岛上 `falls_0` 瀑布循环音及其播放实例。先卸载场景再退出复测无该警告，未改主线音频退出逻辑。

**待评审**　按 `J` 复看触沙分量、近身能否辨清破绽、冒泡疏密和浪尖层次。实际设备听感、玩家体验和难度尚未验收。

## LOG-059 · 2026-12-19 · 工单 08 双 Boss 演出试玩

**起点**　`main` 在 `01b67f0`。保留进入任务时 07 的未提交实现与用例、工单 08 规划、原分镜、协作约定和 UID。仅在本地工程叠加 A 批，未提交或推送。用户要求先看演出和逐招复测，反馈原山顶岩壁画风不符、卡沙有大块感。平衡另议。

**本批实现**　[试玩路径](工单_08_椰影湾战斗演出与系统调整.md#a-批双-boss-试玩)有 5 个蜜獾、9 个钳将军预设。沿海岸测试场 `level_setup.gd`、`shore_prototype.gd`、物品定义、动物动作和海岸生态用例查复用。首岛沿用模型、步态、军刀和手枪、命中瞄准、翻卷烟团、空间音效与隔离加载。增加 [OP 演出调度](../assets/岛屿/lagoon_island/boss_rehearsal.gd)、两套动作、实岩扫掠、贴坡沙面、壳面挂砂、水幕及水刃。普通遇敌走原路径。按键、当前状态和实现边界同步到首页、PRD、Design、开发索引、任务池、交付说明、工单和分镜。交付目录另附本机启动器、操作页、带分段跳转的离线评审和 58 秒静音实录。

**调试与修正**　将落印烟团随批次销毁，先验证实例再作类型赋值，解决切招后旧引用报错。卡沙实机预览移开顶部提示，调宽初始可视范围，调整青圈和附砂密度。首次实测落印与陨石有过秒级长帧，未能稳定复现同等峰值。查到单片沙沿的同步建模开销和第二次落地音效合成。径向稀疏采样、保留索引生成法线、锁点后分帧准备、复播使用缓存音效。单片建模由约 13–15 ms 降至 4–7 ms。

**实测**　Godot 4.7.2、D3D12、RTX 4060 Laptop、1920×1080、离屏、无垂直同步，Dummy 音频。以 `--op` 依次选择下列预设，自由帧率各播两轮，按 `process_frame` 墙钟间隔统计，含循环重建。退出后战斗子节点 0。数据仅代表本机该次运行，首次驱动编译和实体设备听感待验。

| 场景 | 平均 FPS | p95 帧时 ms | 最大帧时 ms |
|---|---:|---:|---:|
| 留刺弹球 | 166.4 | 10.45 | 30.84 |
| 借海落印 | 164.4 | 10.21 | 32.63 |
| 蟹壳陨石 | 163.4 | 11.06 | 20.07 |

**自动与人工检查**　`tools/lagoon/verify.ps1 -Godot $godot -Only boss_preview` 通过 [101 条断言](../tools/lagoon/boss_preview_check.gd)。`tools/lagoon/verify.ps1 -Godot $godot -Offscreen` 全部 27 项通过，0 错误、0 警告。主线 140.94 FPS，自检 142.04 FPS、p95 为 14.645 ms。720p 实机检查了陆地两种人称、灰屏扭曲、落影和卡沙。离线页检查 1280 与 360 宽度、图片解码、视频跳转、锚点、弹窗翻页，短片 1751 帧解码通过。共享玩家、船、物品、存储及海岸场景均未改动，未另跑海岸多人套件。

**下一步**　玩家先看 B3、B5、K3–4 的画风与动作，再评其余招式、第一人称贴身视野和音画同步。样片采用固定场地和来源模拟，不验正式出招轮换、真实消耗潮印、跨夜判定、复杂地形寻路或奖励。实体手柄、正式包和完整低血系统未测。A2 洞湖蟹钳另做，F 批依试玩结论接实伤、强度与频率。

## LOG-058 · 2026-12-19 · 洞窟蟹钳与熟食再加工

**起点与决策**　当前 `main` 在 `01b67f0`，保留前两轮未提交工作。[08-09](工单_08_椰影湾战斗演出与系统调整.md#e1-洞窟蟹钳)以第一岛洞窟的浮漂落水点决定彩蛋，沿用每次成功消耗一枚潮汐之印，取消首次限制。区分多次钓获与单次重复回调。[08-11](工单_08_椰影湾战斗演出与系统调整.md#11-四档火候与熟食外观)允许熟食入炉，原料类别不变，成品继承最差火候的负面效果。同步工单、分镜、PRD、Design、开发索引、任务池和离线评审稿。

**验证与交接**　检查 Markdown 链接、章节跳转、评审稿导航与 19 帧图片。仅更新设计，未改游戏脚本和存档，未做玩法回归。下一步按 A 推进动态样片，A2 验证洞内连续用印和重载，D 验证生熟混放、取下焦食后重新计算与成品持久化。

## LOG-057 · 2026-12-19 · 工单 08 第二轮体验决策

**起点**　`main` 仍在 `01b67f0`，保留 07 未提交工作、引擎生成的 UID 和 LOG-056 的开单内容。本次只更新规划、概念分镜与文档，不改玩法、测试脚本、交付按键和存档版本。

**玩家结论**　[工单 08 的决策对照](工单_08_椰影湾战斗演出与系统调整.md#本轮决策)对应本次 12 条答复。[双 Boss 分镜](椰影湾_双Boss演出分镜.md)更新到 19 帧。蜜獾引撞毒刺或岩壁，半血后弹球累积碰撞。钳将军陨石卡沙，半血借海落印，之后增加潮汐剪刀。各一个大招，镜头自由，阶段外形保持。补洞窟蟹钳、野外蜜獾刷新、狐狸 4–5 米高扑、游泳与修船、七餐订单、退还装备和焦食状态。同步 [PRD v0.2.38](../PRD.md#工单-08-体验目标)、[Design §4.21](../design.md#421-工单-08-实现边界)、首页、开发索引和长期任务池。

**验证与限制**　外置脚本用 Godot 4.7.2 真渲染，`--fixed-fps 60 --op --verify-offscreen --verify-720p`，断言首岛存档路径为空。替换两张旧背刺图，增加弹球、蟹战和装备等概念帧。物理查询保持碰撞启用，向下射线确认山顶地面后，从中心朝 36 个方向探测未命中墙面。洞内七个样点能探到顶面。条件与局限见[工单复验](工单_08_椰影湾战斗演出与系统调整.md#复验依据与交接)。岩壁是分镜临时道具。尚未验证实际体宽、动态招式与玩家手感。`git diff --check` 和 `python tools/check_doc_links.py` 通过。54 份 Markdown 无缺失，8 份关联文档的 66 处章节跳转均可定位。离线稿用 Edge 在 1280 和 360 像素宽度检查导航、19 张图片和逐帧放大。对照本轮工作前的文件哈希，游戏脚本与检查程序未变化。本轮未重跑 07 的 26+6 回归，不将静态图记作实机通过。

**下一步**　按 A 和 A2 拆分可躲避的 OP 样片与蟹钳装备。复核山顶撞面，确认洞窟彩蛋与召唤的先后、熟食再加工规则。样片验收后再讨论伤害、频率、眩晕和卡沙时长。保留 07 试玩待办。

## LOG-056 · 2026-12-19 · 工单 08 开单与双 Boss 分镜

**起点**　`main` 在 `01b67f0`，07 的代码、测试和文档尚未提交，另有 Godot 生成的 UID。以上均保留。按首版 PRD（`10a55c3`）、当前产品规则、07 工单和海岸测试场到首岛的调用路径核对 12 条反馈。

**本轮交付**　[工单 08](工单_08_椰影湾战斗演出与系统调整.md)、[10 帧双 Boss 分镜](椰影湾_双Boss演出分镜.md)和 `art_source/岛屿/工单08分镜/` 下的静态概念图。同步 [PRD](../PRD.md#工单-08-体验目标)、[Design](../design.md#421-工单-08-实现边界)、首页、开发索引与长期任务池。玩家已提出增伤意向，先看演出，伤害和难度尚未定案。07 作为运行基线，操作说明保持现状。

**验证范围**　工作目录外置探针以 Godot 4.7.2、`--fixed-fps 60`、`--op --verify-offscreen --verify-720p` 临时启动首岛，确认存档路径为空。桨位偏航被覆盖、未着地呼吸回满、灌木中心镜头小幅转动导致果实跳边、设施缺少碰撞形状、生熟浆果材质一致，复现条件见工单。实测野外蜜獾初值 3，未确认两枪击倒的原因。用独立摆拍脚本生成十张图，不改模型、场景和运行脚本。本次未改动游戏代码、存档格式或测试脚本，未重跑完整玩法回归。07 的 26+6 通过记录仅适用于原基线。文档检查覆盖 54 份 Markdown，所涉及八份文档间的 62 处章节跳转都能定位。离线评审稿已核对十帧图片、页内导航及放大查看。未提交 Git。

**下一步**　先评 T1–T4、B1–B3、C1–C3，按镜号收集意见。制作 OP 单招复播和命中预览后再审难度。三格与旧单兼容、装备返还、三类混餐和无岸召唤分别在对应开发批次前确认。

## LOG-055 · 2026-12-19 · 工单 07 边界修正与复验

**起点**　`main` 的 `01b67f0`，工作区干净。十项功能和 24 项首岛检查已存在。按[工单 07](工单_07_椰影湾试玩反馈与下一轮调整.md)复核跨场景、重复操作和读档边界。先以 Godot 4.7.2 执行 `--headless --import` 补齐本机缺失的图标缓存。

| 复现或核对 | 修正和回归 |
|---|---|
| 首岛巡游兔第 10 次击倒后磁盘仍为 9，重复命中同一尸体会记为 11。测试场在拾取时才计数，狐狸抢走就漏记 | [共享动物脚本](../scripts/prototype/shore_wildlife.gd)仅在玩家致死命中时通知两端。首岛立即保存，巢穴兔共用计数入口。[隐藏任务](../tools/lagoon/rabbit_quest_check.gd)验证先领奖后拾取和重启不重复发放。海岸房主和访客同步验证抢走后仍只记一次 |
| 水果海鲜大餐「果 1 鲜 2」可交给「果 2 鲜 1」并收 42 点。取菜后的备份同时有背包成品与待取成品 | [烤架](../assets/岛屿/lagoon_island/island_cooking.gd)与[背包](../assets/岛屿/lagoon_island/shore_pack.gd)统一在转移结束后提交。v7 成品按实配交单，旧档无配比的存量餐仍按餐名匹配。[烹饪检查](../tools/lagoon/cooking_check.gd)覆盖换格、手持位、丢下再捡、读档、退料、备份和进食即时恢复 |
| OP 可从菜单触发删除，预设之间会残留鱼饵与测试奖励。将存档根目录指向测试目录后，空槽 1 仍可能回读正式旧档 | OP 禁止新建、重置、删除和覆盖，读取槽位退出。预设复用切槽清理，`--op` 直接进入独立菜单。旧档迁移限默认槽 1。[存档专项](../tools/lagoon/save_system_check.gd)复查另存目标只读保护、失败时绑定不变、v6 读入与 v7 写出 |
| 传送依赖发布前手工切换。实测 Windows 高 DPI 环境的系统逻辑尺寸为 1707×960，主屏实际为 2560×1440，全屏设置可覆盖命令行分辨率 | Release 自动关闭主动传送，OP 与系统回营保留。[海图](../tools/lagoon/map_check.gd)加入模拟手柄确认、逐键拦截和 1280×720 真渲染。编辑器回归显式设置物理窗口大小，保留 1080p、关闭垂直同步和 60 FPS 下限 |
| 海岸审计进程退出码为 0，但原始日志报告两个未释放的骨骼修改器 | [玩家](../assets/角色/player.gd)的持竿和划桨修改器改为就绪时创建，未入树的离线审计实例不再遗留节点。[海岸回归](../tools/run_checks.ps1)同时检查诊断日志与退出码 |

**本机验证**　海岸 6/6，含资产审计、房主和访客，日志在 `.checks/20261219-140414/`。自动审计仅重写了篝火体积统计，已还原该生成报告。首岛 [verify.ps1](../tools/lagoon/verify.ps1) 分组覆盖 26/26，日志在 `.checks/lagoon/`。场景自检与小窗 2 项、正常启动与主线等 12 项、专项与小窗复跑 13 项，合并去重后无错误或警告。石块 240/240，烹饪 46 条和隐藏任务 12 条断言均通过。主线含三场战斗、结算与重载，148.89 秒，平均 164.69 FPS。场景自检 209.001 秒，平均 215.17 FPS，p95 6.830 ms。目检 720p 航图的十行地标、底部状态和图例，均在面板内。另用空路径启动 `--op` 并进入起点 5。`git diff --check` 和 52 份 Markdown 的文件链接检查均通过。

**未验收**　未实机连接手柄、未导出 Release 包、未用正式存档做写入试验。手感、听感、战斗节奏和小窗易读性留给玩家，按[终验路线](工单_07_椰影湾试玩反馈与下一轮调整.md#玩家终验路线)记录。未提交或推送 Git。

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
