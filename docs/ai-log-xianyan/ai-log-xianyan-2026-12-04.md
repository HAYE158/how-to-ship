# 《如何开船》AI 协作与开发日志 · 2026-12-04

| 项目 | 内容 |
|---|---|
| 编写 | xianyan · 2026-12-04 |
| 协作工具 | Antigravity |
| 关联 | [每日任务书](../daily_task/daily_task_2026-12-04.md) · [上一日 AI-Log](ai-log-xianyan-2026-12-03.md) · [本日 Dev](../dev-xianyan/dev-xianyan-2026-12-04.md) · [PRD v0.2.17](../../PRD.md) · [Design v0.12](../../design.md) |

## LOG-022 · T-29 小动物待机游荡

- 为草地栖息地物种（兔、松鼠、狐狸、浣熊、普通蜜獾）接入无玩家干扰时的房主权威随机游荡（`_tick_wander` / `_pick_wander_goal`）。在所属 `WildlifeHabitat` 多边形内采样落点，校验坡度、浸水深度、椰树障碍与营地安全区，抵达目标或超时后驻足 `0.85–1.8s` 并带呼吸/左右张望，再切换下一目标点；普通蜜獾围绕 `home` 领地半径游荡。海蜇维持沙滩漂移，贝壳保持静止拾取物。 [生态脚本](../../scripts/prototype/shore_wildlife.gd)

## LOG-023 · T-30 虾/蟹/狐狸静态肢体拆分与挂点

- 按《小型动物模型规范》v0.2 静态节点拆分方案处理原有单网格资产，保留原 UV、albedo 贴图、`-Z` 朝向、脚底原点及受击/拾取碰撞：
  - `assets/动物/lobster.tscn`：拆分为 `Body` 与 `LeftLeg1..4`、`RightLeg1..4` 共 8 条可动步足。
  - `assets/beach_crab/beach_crab.glb`：拆分为 `Body` 与 `LeftLeg1..3`、`RightLeg1..3` 共 6 条可动步足，内嵌 JPEG albedo，文件体积 `383 KB`（≤ 500 KB），保持根空间尺寸与烤蟹架兼容。
  - `assets/动物/fox.tscn`：拆分为 `Body`、`Tail`、`FrontLeftLeg`、`FrontRightLeg`、`HindLeftLeg`、`HindRightLeg`，并在吻部前方新增 `MouthSocket`（`Marker3D`）挂点。`white_rabbit.tscn` 复用既有 `Sculpt` 腿脚子节点。 [龙虾](../../assets/动物/lobster.tscn) · [沙滩蟹](../../assets/beach_crab/beach_crab.glb) · [狐狸](../../assets/动物/fox.tscn)

## LOG-024 · T-31 分物种移动动画模板

- 新增客户端动画驱动器 [wildlife_motion.gd](../../scripts/prototype/wildlife_motion.gd)，依据房主同步的动作态枚举（`IDLE / WANDER / FLEE / CHASE / STALK / POUNCE / CARRY`）、水平速率 `move_speed` 与跃扑进度 `pounce_progress` 本地计算肢体相位，不逐帧同步骨骼：
  - 龙虾：`-Z` 直行，左右 4 对步足交替前后摆动，停步平滑归位。
  - 螃蟹：侧身横移（`turn = PI * 0.5`），左右 3 对步足交替划动并带壳体起伏与倾角。
  - 兔子：抛物线跳跃步态（蓄力 → 滞空 → 落地缓冲），同步驱动前后腿与脚掌蹬伸收拢，贴地不穿模。
  - 狐狸：行进与叼物时对角四肢交替摆动；`STALK` 蛰伏压低躯干重心；`POUNCE` 执行 Minecraft 式蓄力蹲伏 → 高抛物线腾空 → 俯冲扑下动作，并在 `MouthSocket` 挂接 `CarriedRabbit` 实体表现。

## LOG-025 · T-32 狐狸捕食、蛰伏、叼兔消化与双掉落 AI

- 在 `shore_wildlife.gd` 配置并校验原型测试参数：`fox_player_alert_radius = 10.0m`、`fox_prey_perception_radius = 8.0m`（加载强制 `alert > perception`）、`fox_pounce_radius = 2.8m`、跃扑时长 `0.68s`、`fox_digest_seconds = 15.0s`。
- 警戒半径内无玩家且感知内有活兔时，狐狸接近并跃扑处决兔子，不留地面尸体，直接转入 `MouthSocket` 叼取（`carried_item = Item.RABBIT`），存活满 `15s` 后消化移除。
- 警戒半径内有玩家时，狐狸进入 `STALK` 蛰伏观察不扑活兔；一旦附近出现玩家击杀或丢下的地面兔子，狐狸冲出通过统一 `claim(token)` 与玩家 `E` 拾取按先到先得仲裁叼走，杜绝复制。
- 叼兔期间受非致死攻击保持叼取不松口并转入 `CHASE`；叼兔期间死亡生成 `[Item.FOX_MEAT, Item.RABBIT]` 双掉落组及双模型表现，一次拾取授予整组。向导兔隐藏任务计数 `_rabbit_quest_count` 仅统计玩家直接击杀并由玩家拾取的野生兔子。 [生态与捕食](../../scripts/prototype/shore_wildlife.gd) · [任务计数与仲裁](../../scripts/prototype/shore_prototype.gd)

## LOG-026 · T-33 单双人联机验收与文档回写

- 通过 Forward+ 渲染核验拆分资产贴图、步足/腿部姿态、狐狸跃扑、嘴部叼兔与双掉落表现；单人生态脚本 [shore_ecology_check.gd](../../tests/shore_ecology_check.gd) 与水域回归 [shore_water_zones_check.gd](../../tests/shore_water_zones_check.gd) 全部通过。
- 同机双 Godot 进程通过 ENet UDP `7000` 完成 [shore_lan_check.gd](../../tests/shore_lan_check.gd) 联机回归：草地动物游荡同步、狐狸扑兔入嘴同步、非致死受击保持叼兔追击与脱战、击杀叼兔狐狸双掉落双人抢拾唯一发放、玩家在场蛰伏与杀兔捡漏同步，以及既有钓鱼/烤蟹/木舟/断线重连全部通过。实测参数已回写 [PRD](../../PRD.md) 与 [Design](../../design.md)。
