# AI-Coding 五大文档标准模板与 Prompt 套件

本目录沉淀了面向通用软件与 **Godot 游戏引擎** 开发的 5 大标准文档纯骨架模板及配套 AI Prompt，适配 `dsh` 下的 **DeepSeek / Gemini / ChatGPT** 模型，支持跨项目直接复用。

## 1. 文件清单

| 序号 | 文件路径 | 文档类型 | 核心作用 |
| :--- | :--- | :--- | :--- |
| 01 | `docs/docs_prompt/01-prd.md` | **PRD** | 收敛产品定位、MVP 范围、核心循环、可验收需求与平台约束 |
| 02 | `docs/docs_prompt/02-design.md` | **Design** | 定义目录结构、Godot 场景树/节点设计、状态机、信号契约与数据结构 |
| 03 | `docs/docs_prompt/03-dev.md` | **Dev** | 定义编码规范、AI 协作红线、文件路径级 WBS 任务拆解与验证清单 |
| 04 | `docs/docs_prompt/04-readme.md` | **README** | 汇总项目定位、环境依赖、快速启动、键位操作、目录导航与署名信息 |
| 05 | `docs/docs_prompt/05-ai-log.md` | **AI-Log** | 贯穿全流程记录每次 AI 辅助任务的上下文、决策、改动、验证与踩坑沉淀 |

## 2. 标准串联工作流

```text
PRD (01) ──[人工确认]──> Design (02) ──[人工确认]──> Dev (03) ──[编码与验收]──> README (04)
   │                        │                        │                           │
   └────────────────────────┴──────── AI-Log (05) ───┴───────────────────────────┘
                   （每步执行 AI 辅助任务或产生关键决策时同步追加记录）
```

## 3. 使用方法与门禁规则

每份文档均包含 **Part 1（纯骨架模板）** 与 **Part 2（两阶段 AI Prompt）**，使用时遵循以下统一规范：

1. **组装 Prompt**：复制对应文件的 Part 2，并在 `# Context & Input` 中填入前置已确认文档，同时将 Part 1 模板附在 `# Output Template` 处（或直接整份喂给模型并指明使用 Part 2 执行）。
2. **阶段一（对齐确认）**：模型禁止直接生成正文，必须先以表格输出对齐问题与默认建议并暂停。
3. **人工回复确认**：针对对齐问题逐项确认或按默认放行。
4. **阶段二（生成 + 三态质量门禁）**：模型按纯骨架模板输出文档，并在末尾给出 `PASS` / `WARNING` / `BLOCKED` 三态自检报告。
5. **门禁放行与日志追加**：人工审核无 `BLOCKED` 项后再进入下一阶段，同时使用 `05-ai-log.md` 将本轮决策、改动与踩坑记录追加至项目的 `docs/ai-log.md`。

## 4. 新项目推荐归档结构

```text
<project-root>/
├── README.md                 # 由 04-readme.md 生成
└── docs/
    ├── prd.md                # 由 01-prd.md 生成
    ├── design.md             # 由 02-design.md 生成
    ├── dev.md                # 由 03-dev.md 生成
    ├── ai-log.md             # 由 05-ai-log.md 持续追加
    └── docs_prompt/          # 本标准模板与 Prompt 套件（可直接跨项目拷贝复用）
```
