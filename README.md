# claude-env-cleaner

一个用于 **macOS** 的可复用 Agent Skill 与命令行脚本工具集，用来审计、按封号/风控风险分级并安全重置电脑上残留的 **Claude Code（CLI）** 与 **Claude Desktop** 配置、设备指纹、钥匙串凭据以及第三方中转站遗留参数。

## 目录结构

```text
claude-env-cleaner/
├── SKILL.md                   # Agent Skill 主流程定义
├── README.md                  # 使用说明
├── references/
│   └── risk-matrix.md         # Tier 1 / Tier 2 / Tier 3 风险对照表与合规提醒
└── scripts/
    ├── audit_claude_env.sh    # 只读审计脚本（自动脱敏密钥）
    └── clean_claude_env.sh    # 安全清理脚本（默认 dry-run，加 --apply 才执行）
```

## 快速使用（独立命令行）

### 1. 只读审计

```bash
bash scripts/audit_claude_env.sh
```

输出会按 **Tier 1（高风险指纹/登录态/异常环境变量）**、**Tier 2（冲突安装/备份/缓存）**、**Tier 3（本地技能/历史/定时任务）** 分类展示，并提示 `~/.claude/skills/` 中是否有仅存于本地的独有 Skill。

### 2. 预览清理（Dry-Run）

```bash
bash scripts/clean_claude_env.sh --plan a
```

### 3. 正式执行清理

- **方案 A（推荐：干净重置，保留原生 CLI、`Claude.app` 本体与独有 Skill）**：

```bash
bash scripts/clean_claude_env.sh --plan a --apply
```

- **方案 B（彻底卸载，连原生 CLI、URL Handler 和右键服务一并移除）**：

```bash
bash scripts/clean_claude_env.sh --plan b --apply
```

- **方案 C（仅清 Tier 1 高风险标识/环境变量/桌面端登录态与重复 CLI，保留 skills 与对话历史）**：

```bash
bash scripts/clean_claude_env.sh --plan c --apply
```

常用可选参数：
- `--backup-skills-dir <dir>`：指定独有 Skill 备份目录（默认 `~/.agents/skills`）
- `--skip-desktop`：仅清理 Claude Code CLI，不清理 Claude Desktop 与钥匙串
- `--yes`：跳过交互式确认提示（供自动化流程或已确认的 Agent 调用）

## 作为 Agent Skill 安装

将整个 `claude-env-cleaner/` 目录放到你的 Skill 目录（例如 `~/.agents/skills/claude-env-cleaner` 或 `~/.claude/skills/claude-env-cleaner`）即可在支持 Agent Skills 的客户端中直接调用。
