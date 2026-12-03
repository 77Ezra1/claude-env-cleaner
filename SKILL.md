---
name: claude-env-cleaner
description: Audit and cleanly reset residual Claude Code and Claude Desktop configurations, device identifiers, conflicting CLI installs, and third-party relay remnants on macOS.
metadata:
  version: "1.0.0"
user-invocable: true
---

# Claude Environment Cleaner (macOS)

Audit, classify by account-risk tier, and cleanly reset residual Claude Code (CLI) and Claude Desktop environments on macOS without losing unique local skills or unrelated credentials.

## When to use

- The user wants a fresh, clean Claude Code or Claude Desktop environment on macOS.
- The user previously used third-party API relays, custom base URLs, non-Anthropic subagent model overrides, or multiple CLI installations and wants to remove device/account linkage and conflicting configurations.

## Workflow

Follow these four steps strictly in order. Never delete files or Keychain entries before presenting the audit findings and receiving explicit user confirmation of the cleanup plan.

### 1. Read-Only Audit

Run the bundled audit script first to inventory every Claude-related artifact on the system:

```bash
bash scripts/audit_claude_env.sh
```

The script inspects without modifying anything and redacts secret values automatically. Review its output across three tiers (see `references/risk-matrix.md` for details on why each item matters):

- **Tier 1 (High Risk — Identity, Fingerprints & Active Request Overrides)**:
  - `~/.claude.json*` and `~/.claude/.claude.json` (`userID`, `machineID`, `oauthAccount`, `customApiKeyResponses`, feature-gate caches)
  - `~/.claude/settings.json` and `~/.claude/config.json` (active `ANTHROPIC_BASE_URL`, `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC`, `CLAUDE_CODE_ATTRIBUTION_HEADER`, `primaryApiKey`)
  - `~/Library/Application Support/Claude/` and `Claude-3p/` (`ant-did`, `Cookies`, `Trust Tokens`, `Local Storage`, `IndexedDB`, `Session Storage`, `sentry`, sessions)
  - `~/Library/HTTPStorages/com.anthropic.claudefordesktop` and `~/Library/Preferences/com.anthropic.claudefordesktop.plist`
  - macOS Keychain items (`Claude Safe Storage`, `Claude Code-credentials`)
  - Active shell rc overrides (`CLAUDE_*`, `ANTHROPIC_*` in `~/.zshrc`, `~/.zprofile`, `~/.zshenv`, `~/.bashrc`, `~/.bash_profile`, `~/.profile`)
- **Tier 2 (Medium Risk — Conflicting CLI Binaries, Backup Configs & Caches)**:
  - Duplicate `claude` binaries outside `~/.local/bin/claude` (e.g., nvm/npm `@anthropic-ai/claude-code`, Homebrew, bun)
  - Backup config files (`~/.claude/settings.json.bak*`) containing old relay URLs or tokens
  - Caches and logs (`~/.cache/claude`, `~/.local/state/claude`, `~/Library/Caches/claude-cli-nodejs`, `~/Library/Caches/com.anthropic.claudefordesktop*`, `~/Library/Logs/Claude*`)
- **Tier 3 (Low Risk — Local-Only Artifacts)**:
  - `~/.claude/skills/` (report any skill directories not already present in `~/.agents/skills/` so they can be backed up first)
  - `~/.claude/projects/`, `history.jsonl`, `memory.md`
  - `~/Applications/Claude Code URL Handler.app` and `~/Library/Services/Claude - *.workflow`
  - `crontab` entries referencing `~/.claude/skills/update_skills.sh` and shell aliases pointing to `~/.claude`

### 2. Present Findings & Confirm Cleanup Plan

Present the audit summary to the user, highlight any unique skills in `~/.claude/skills` that will be preserved, and ask the user to choose one plan:

- **Plan A (Recommended — Clean Reset)**: Back up unique skills to `~/.agents/skills/`, remove all Tier 1 & Tier 2 residuals (including Desktop data and Keychain entries), clean Claude-specific shell rc lines and crontab entries, and uninstall duplicate non-native CLI builds — while keeping the native `~/.local/bin/claude` binary and `/Applications/Claude.app`.
- **Plan B (Full Uninstall)**: Everything in Plan A, plus remove the native `~/.local/bin/claude` binary, `~/.local/share/claude`, `Claude Code URL Handler.app`, and `~/Library/Services/Claude - *.workflow`.
- **Plan C (High-Risk Only)**: Remove only Tier 1 identity/fingerprint/config items and duplicate non-native CLI binaries, keeping `~/.claude/skills`, `~/.claude/projects`, and `history.jsonl`.

Also confirm whether Claude Desktop should be included (default) or skipped (`--skip-desktop`).

### 3. Preview (Dry-Run) & Execute Cleanup

Ensure no Claude Desktop or Claude Code processes are running before modifying Desktop data (`scripts/clean_claude_env.sh` will abort Desktop cleanup if a running process is detected).

First preview exact actions in default dry-run mode:

```bash
bash scripts/clean_claude_env.sh --plan a
```

After verifying the dry-run list, run with `--apply --yes` (and optional `--skip-desktop` or `--backup-skills-dir <path>`):

```bash
bash scripts/clean_claude_env.sh --plan a --apply --yes
```

### 4. Verify & Share Non-Local Checklist

Re-run the audit script to confirm zero Tier 1 and Tier 2 items remain (avoid launching `claude` interactively during verification, as that recreates `~/.claude.json` and `~/.claude/`):

```bash
bash scripts/audit_claude_env.sh
```

Finally, remind the user of the non-local factors that local cleanup cannot clear:
1. Browser cookies/storage on `claude.ai` and `console.anthropic.com`.
2. Network/IP stability and supported region hygiene.
3. Official OAuth subscription compliance (never route official Pro/Max OAuth through third-party proxies or modified clients).
4. Payment method and account-registration linkage.
