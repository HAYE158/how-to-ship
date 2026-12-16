# 《如何开船》开发计划与实施文档

> **归档提示**　以下「当前实现」指 12 月 7 日的海岸原型。现在按 F5 启动椰影湾，接手工作先看[开发现状](../dev.md)。下文保留当时的进度和验证结果。

## 0. 文档元信息

| 项目 | 内容 |
|---|---|
| 编写 | lead（AI 协作）· 2026-12-07 |
| 文档版本 | v0.11 |
| 当前阶段 | M0 末 → M1 前：L-21 转向与 L-22 蜜獾步态完成，资产 QA 管线与统一调色板就绪；首岛闭链（升营 → 领枪 → 钳将军 → 首船 → 三头鲨）尚未开始 |
| 关联文档 | [每日任务书](../daily_task/daily_task_2026-12-07.md) · [本日 AI-Log](../ai-log-xianyan/ai-log-xianyan-2026-12-07.md) · [上一版 Dev](dev-xianyan-2026-12-05.md) · [PRD v0.2.21](../../PRD.md) · [Design v0.16](../../design.md) · [动物长期优化计划 v0.3](../长期优化计划.md) |

## 1. 当前实现

用 Godot 4.7.2 打开 [project.godot](../../project.godot)，按 `F5` 进入[海岸测试场地](../../assets/水/测试场地.tscn)。本轮补齐 2026-12-06 至 12-07 的四个提交（此前未落档）。

| 提交 | 本日交付 | 验收 |
|---|---|---|
| `1edc71e` 文档重组 | `docs/daily_task/`、`docs/dev-xianyan/`、`docs/ai-log-xianyan/`、`docs/ai-log-haye/` 四个子目录；全库相对链接修正工具 [check_doc_links.py](../../tools/check_doc_links.py) | 全库 markdown 相对链接 0 断链（生成器可重跑） |
| `971939e` 资产 QA 管线 | [inspect_glb.py](../../tools/inspect_glb.py)、[glb_clean.py](../../tools/glb_clean.py)、[asset_audit_check.gd](../../tests/asset_audit_check.gd)、[stylized_palette](../../assets/materials/stylized_palette.tres) 24 色与 [stylized_base.tres](../../assets/materials/stylized_base.tres)、[stylized_palette.md](../stylized_palette.md) | `docs/asset_quality_audit.md` 自动生成：45 文件 / 40 有效资产 / 0 加载失败 |
| `2502d98` 模型贴图化 | 动物、道具、木舟统一 albedo 贴图与哑光 PBR（`roughness 0.85`、`metallic 0`）；`beach_crab.glb` 383 KB → 140 KB 并开启 LOD | 审计无白模；螃蟹是唯一全项 PASS 的资产 |
| `80eb636` L-21/L-22 | [shore_wildlife.gd](../../scripts/prototype/shore_wildlife.gd) 新增 `snap_facing()` / `steer_toward()` / `steer_config()`、同侧避障迟滞 420 ms、转向-位移耦合、`REPLICA_INTERP_RATE 24`；[wildlife_motion.gd](../../scripts/prototype/wildlife_motion.gd) 新增 `turn_blend` / `run_blend` / 收步落定 / 蜜獾髋枢轴步态 | 生态用例覆盖 180° 转身、单帧 yaw、起步到 90% 速度、绕障反转、转身 roll、头部预转；LAN 用例覆盖双端位置/朝向差与单帧跳变 |
| `85368c5` 玩家手感 | [player.gd](../../assets/角色/player.gd) 第一人称手臂建模、呼吸/摇摆/落地下沉；[rowing_pose.gd](../../assets/角色/rowing_pose.gd) 划桨骨骼姿态；[melee_attack.gd](../../scripts/prototype/melee_attack.gd) 近战拖影与命中停顿 | 单人枪械/近战回归与 LAN 持姿用例保持 PASS |

## 2. 本轮验证

1. **自动化**：`shore_water_zones_check.gd`、`shore_ecology_check.gd`、`shore_firearm_check.gd`、`asset_audit_check.gd` 单进程 headless；`shore_lan_check.gd` 双进程 ENet UDP 7000。统一入口为 [run_checks.ps1](../../tools/run_checks.ps1)（本轮新增），跑完输出 PASS/FAIL 汇总、用例耗时与日志目录，失败 exit 1。
2. **L-21 指标**（阈值见[长期优化计划 §2](../长期优化计划.md)）：兔 180° 转身 0.45–0.70 s、狐 0.70–1.00 s、浣熊 0.80–1.10 s、蜜獾 1.10–1.60 s；单帧 yaw ≤ `turn_rate_max × dt × 1.25`；兔起步 ≤0.20 s、狐 ≤0.30 s、蜜獾 ≤0.50 s；绕障 1 s 内 yaw 反转 ≤2 次；LAN 双端位置差 <0.15 m、朝向差 <10°、单帧跳变 <18°。
3. **L-22 指标**：蜜獾四足对角步态 + 髋部沉降 + 冲锋前倾 + 转身内侧 roll（≤0.12 rad）+ 头部预转（0.06–0.22 rad）；松鼠/浣熊仍走通用回退（见 §3）。
4. **资产审计**：40 个有效资产中，纯原生占位 2、缺贴图/低清 12、PBR 偏离 6、超 3,000 面 3、无 LOD 39。整改优先级见[审计报告 §4](../asset_quality_audit.md)。

## 3. 验证边界与后续顺序

1. **首岛主线仍未开始**：`scripts/` 中没有升营、商店、钳将军、三头鲨、帆船驾驶的实现；现有 Boss 只有测试场里带 `is_boss` 的蜜獾，掉一把营地钥匙。下一步按 [每日任务书](../daily_task/daily_task_2026-12-07.md) T-39 → T-40 补营地闭环，再进 T-43 钳将军与 T-44 首船/三头鲨。
2. **L-22 只完成蜜獾**：松鼠与浣熊仍是单网格，需要 L-16 的骨骼与 `AnimationPlayer/AnimationTree`；《小型动物模型规范》v0.3 把三者移动动画列为必交项之前，不重复拆分静态节点。
3. **L-23 未做**：足部贴地、脚步音效、远端 30 Hz 与 LOD、调试面板仍归 M4。当前姿态包维持 `POSE_INTERVAL = 0.075`（13.3 Hz）+ 24 Hz 插值，LAN 用例已达标；若后续弱网回归出现甩头，再提到 20–24 Hz（决策记录见计划书 §3.3）。
4. **资产未达 Demo 标准**：帆船 24 个纯色材质项、两个纯原生占位，以及水母（7,760 面）、海胆（3,700 面）两只超面小动物需要在 T-42 处理；`wolf.tscn` 已定为第 2 岛精英，按规范 v0.3 §2.1 本轮只并材质 + 补贴图，面数与 LOD 归 L-16；物种接入随第 2 岛内容另排（T-47）。
5. **未在实体双机复测**：本轮 LAN 全部为同机双进程；T-46 前补实体双机与四人压力。
