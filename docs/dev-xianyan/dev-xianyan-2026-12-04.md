# 《如何开船》开发计划与实施文档

## 0. 文档元信息

| 项目 | 内容 |
|---|---|
| 编写 | xianyan · 2026-12-04 |
| 文档版本 | v0.9 |
| 当前阶段 | M0 海岸原型，T-29 至 T-33 已实现并通过单人与同机双进程 ENet 局域网验证 |
| 关联文档 | [每日任务书](../daily_task/daily_task_2026-12-04.md) · [本日 AI-Log](../ai-log-xianyan/ai-log-xianyan-2026-12-04.md) · [上一版 Dev](dev-xianyan-2026-12-02.md) · [PRD v0.2.17](../../PRD.md) · [Design v0.12](../../design.md) |

## 1. 当前实现

用 Godot 4.7.2 打开 [project.godot](../../project.godot)，按 `F5` 进入[海岸测试场地](../../assets/水/测试场地.tscn)。

| 任务 | 本日交付 | 本地与联机验收 |
|---|---|---|
| T-29 小动物待机游荡 | 草地动物（兔、松鼠、狐狸、浣熊、普通蜜獾）在无玩家与高优事件时于 `WildlifeHabitat` 内慢速随机游荡并驻足张望，避开椰树、陡坡、深水与营地安全区。 [生态脚本](../../scripts/prototype/shore_wildlife.gd) | 单人与双进程联机均验证远离草地时动物自然走动停顿、不越界、不进营地，玩家靠近平滑切换逃跑或蛰伏。 |
| T-30 肢体拆分与挂点 | 静态拆分 [龙虾](../../assets/动物/lobster.tscn)（左右各 4 步足）、[沙滩蟹](../../assets/beach_crab/beach_crab.glb)（左右各 3 步足，383 KB）与 [狐狸](../../assets/动物/fox.tscn)（四肢 + 尾巴 + `MouthSocket`），保留贴图、UV、朝向与碰撞。 | Forward+ 实机渲染与导入检查无白模或轴心偏移，烤蟹架、活体受击与拾取描边高亮正常。 |
| T-31 分物种移动模板 | 新增 [wildlife_motion.gd](../../scripts/prototype/wildlife_motion.gd)，按同步动作态与速度本地驱动虾直行动脚、蟹横移动脚、兔抛物线跳跃蹬腿、狐狸对角摆腿/蛰伏压低/Minecraft 式跃扑。 | 单人与联机插值下各物种步足与跳跃动画清晰，跃扑蓄力—腾空—俯冲节奏可辨，落地贴合地面。 |
| T-32 狐狸捕食与双掉落 | 配置 `alert=10.0m > perception=8.0m`、`pounce=2.8m`、`digest=15.0s`；无玩家跃扑活兔入嘴定时消化；有玩家蛰伏并抢拾地面死兔；叼兔受非致死伤不松口转追击，击杀掉 `[狐肉, 野兔]`；向导兔任务仅计玩家直杀直拾。 [权威交互](../../scripts/prototype/shore_prototype.gd) | 覆盖扑兔无地面残尸、15s 消化消失、非致死受击保持叼兔追击、击杀双掉落抢拾不复制、玩家杀兔捡漏与抢先拾取计任务。 |
| T-33 联机验收与文档 | 扩展 [单人生态测试](../../tests/shore_ecology_check.gd) 与 [双进程局域网测试](../../tests/shore_lan_check.gd)，回写 PRD / Design 测试配置参数并归档日志。 | `shore_ecology_check.gd`、`shore_water_zones_check.gd` 与双进程 `shore_lan_check.gd` 全部 `PASS`。 |

## 2. 验证边界与后续顺序

1. 本轮动物肢体采用静态子节点旋转驱动原型表现，高精度 Blender 骨骼蒙皮与 `AnimationPlayer` 升级保留在 [长期任务池](../task.md) `L-16`；深水鱼撞船的船体耐久与沉船结算保留在 `L-09`。
2. 当前测试参数（全动物 `10 HP`、默认武器 `10` 伤害、狐狸警戒 `10.0m` / 捕食 `8.0m` / 跃扑 `2.8m` / 消化 `15.0s`）均为原型测试初值，后续随 M1 首岛近战与营地升级闭环试玩微调，并在两台实体电脑间补做跨机局域网联调。
