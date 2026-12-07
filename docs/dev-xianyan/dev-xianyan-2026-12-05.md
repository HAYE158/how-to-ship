# 《如何开船》开发计划与实施文档

## 0. 文档元信息

| 项目 | 内容 |
|---|---|
| 编写 | xianyan · 2026-12-05 |
| 文档版本 | v0.10 |
| 当前阶段 | M0 海岸原型，T-34 至 T-38 枪械原型、类 Valorant 手感、升级接口与双端联机验收完成 |
| 关联文档 | [每日任务书](../daily_task/daily_task_2026-12-05.md) · [本日 AI-Log](../ai-log-xianyan/ai-log-xianyan-2026-12-05.md) · [上一版 Dev](dev-xianyan-2026-12-04.md) · [PRD v0.2.20](../../PRD.md) · [Design v0.15](../../design.md) |

## 1. 当前实现

用 Godot 4.7.2 打开 [project.godot](../../project.godot)，按 `F5` 进入[海岸测试场地](../../assets/水/测试场地.tscn)。在原近战练习区陈列台旁新增手枪、步枪、狙击枪陈列台，靶场新增 30m 远距靶与头部弱点判定。

| 任务 | 本日交付 | 本地与联机验收 |
|---|---|---|
| T-34 模型与正交图标 | 生成共用调色板贴图 [firearms_albedo.png](../../assets/道具/firearms_albedo.png)、三把枪实体场景（[pistol.tscn](../../assets/道具/pistol.tscn) / [rifle.tscn](../../assets/道具/rifle.tscn) / [sniper.tscn](../../assets/道具/sniper.tscn)）与正交渲染脚本 [render_firearm_icons.gd](../../tools/render_firearm_icons.gd)，输出 256×256 透明 PNG 并注册进物品栏。 | Forward+ 实机目视核验无裁边/无白模，地面掉落、第一/第三人称与快捷栏四处一致。 |
| T-35 参数与手感数学 | 新增 [firearm_defs.gd](../../scripts/prototype/firearm_defs.gd) 与 [firearm_rules.gd](../../scripts/prototype/firearm_rules.gd)，落地急停收敛（`< 0.6m/s`，`0.12–0.18s`）、前 3 发极低横向偏移、后坐封顶与回正、距离衰减与爆头倍率。 | 自动化校验 10m 静止首发精度、步枪前 3 发横向 ≤ `±0.10°`、移动扩散与急停收敛全绿。 |
| T-36 射击/换弹与靶场 | 接入 [player.gd](../../assets/角色/player.gd) 持枪/后坐/拉栓/换弹/ADS、[shore_hud.gd](../../scripts/prototype/shore_hud.gd) 动态 4 线准星与航海刻度狙击镜、[shore_prototype.gd](../../scripts/prototype/shore_prototype.gd) 房主权威开火/扣弹/换弹打断与曳光弹道、[melee_practice.gd](../../scripts/prototype/melee_practice.gd) 头部弱点与 3s 靶面弹着点。 | 验证单点/全自动连发、空弹拒射、`R` 换弹与切槽打断不补弹、正式爆头倍率与测试 `10` 伤开关。 |
| T-37 升级接口预留 | 新增 [weapon_upgrade_defs.gd](../../scripts/prototype/weapon_upgrade_defs.gd)，定义 `WeaponModDef`（无售价、必带收益与代价）、`WeaponUpgradeDef`（固定 1 槽）、`ModUnlockDef`（60s 凭证不进背包）与 `PlayerWeaponState`。 | 校验缺代价拒载、固定 1 槽、空槽卸下与 `resolve_effective()` 组合逻辑全绿。 |
| T-38 单双人验收与文档 | 新增 [shore_firearm_check.gd](../../tests/shore_firearm_check.gd)，扩展 [shore_lan_check.gd](../../tests/shore_lan_check.gd) 并回写日志与任务书。 | 4 套自动化测试（单人枪械、单人生态、水域回归、双进程 ENet 局域网）全部 `PASS`。 |

## 2. 验证边界与待人工拍板项

1. 本轮按指令未包含熊铁匠 NPC 与 3D 改造界面（L-24）、破裂钳「破甲射击」技能实装（L-25）及正式怪物多部位护甲数值（L-02）。
2. `daily_task_2026-12-05.md` §4 中仍待策划拍板的事项（不影响本轮测试场试用）：正式主线第一岛是否仅开放手枪、正式版弹药是否锁定“无限备弹 + 需换弹匣”、熊铁匠站位、破裂钳破甲射击具体数值及第 2 岛起首杀改件对应表。
