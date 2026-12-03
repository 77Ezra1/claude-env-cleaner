#!/usr/bin/env bash
# Safely clean residual Claude Code & Claude Desktop configurations on macOS.
# Dry-run by default; pass --apply to actually modify files, crontab, or Keychain.

set -euo pipefail
shopt -s nullglob

PLAN=""
APPLY=0
SKIP_DESKTOP=0
AUTO_YES=0
BACKUP_SKILLS_DIR="$HOME/.agents/skills"

usage() {
  cat <<'EOF'
Usage: clean_claude_env.sh --plan <a|b|c> [options]

Plans:
  a   Clean Reset (Recommended): back up unique skills, remove Tier 1 + Tier 2
      residuals, clean Claude env/alias lines and cron jobs, uninstall duplicate
      nvm/npm/bun Claude binaries, and clear Desktop data + Keychain while
      preserving ~/.local/bin/claude and /Applications/Claude.app.
  b   Full Uninstall: everything in Plan A, plus remove native CLI
      (~/.local/bin/claude, ~/.local/share/claude), URL Handler app, and
      Claude Finder Services workflows.
  c   High-Risk Only: remove only Tier 1 identity/fingerprint/config items,
      active env overrides, duplicate non-native CLI binaries, and Desktop
      data/Keychain; keep ~/.claude/skills, projects, and history.jsonl.

Options:
  --apply                    Execute changes (without this flag, runs dry-run)
  --backup-skills-dir <dir>  Destination for unique skills (default: ~/.agents/skills)
  --skip-desktop             Do not touch Claude Desktop data, caches, or Keychain
  --yes                      Skip interactive confirmation when --apply is set
  -h, --help                 Show this help message
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --plan)
      [ "$#" -ge 2 ] || { echo "Error: --plan requires a value (a, b, or c)" >&2; exit 2; }
      PLAN="$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')"
      shift 2
      ;;
    --apply)
      APPLY=1
      shift
      ;;
    --backup-skills-dir)
      [ "$#" -ge 2 ] || { echo "Error: --backup-skills-dir requires a path" >&2; exit 2; }
      BACKUP_SKILLS_DIR="$2"
      shift 2
      ;;
    --skip-desktop)
      SKIP_DESKTOP=1
      shift
      ;;
    --yes)
      AUTO_YES=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

case "$PLAN" in
  a|b|c) ;;
  *)
    echo "Error: --plan must be one of: a, b, c" >&2
    usage >&2
    exit 2
    ;;
esac

log_action() {
  if [ "$APPLY" -eq 1 ]; then
    printf '[APPLY] %s\n' "$1"
  else
    printf '[DRY-RUN] %s\n' "$1"
  fi
}

remove_path() {
  local target="$1"
  if [ -e "$target" ] || [ -L "$target" ]; then
    log_action "Remove: $target"
    if [ "$APPLY" -eq 1 ]; then
      rm -rf "$target"
    fi
  fi
}

# Check for running Claude Desktop / CLI processes when Desktop or full removal is targeted
if [ "$SKIP_DESKTOP" -eq 0 ] || [ "$PLAN" = "b" ]; then
  RUNNING_PROCS="$(pgrep -ifl '(^|/)Claude(\.app| |$)|@anthropic-ai/claude-code|versions/.*/claude' 2>/dev/null || true)"
  if [ -n "$RUNNING_PROCS" ]; then
    echo "Error: Claude process(es) appear to be running. Quit Claude Desktop and Claude Code before cleaning:" >&2
    echo "$RUNNING_PROCS" >&2
    exit 1
  fi
fi

if [ "$APPLY" -eq 1 ] && [ "$AUTO_YES" -eq 0 ]; then
  printf 'About to apply Plan %s (skip_desktop=%s). Continue? [y/N] ' "$PLAN" "$SKIP_DESKTOP"
  read -r reply
  case "$reply" in
    y|Y|yes|YES) ;;
    *)
      echo "Aborted."
      exit 0
      ;;
  esac
fi

echo "=== Plan $PLAN cleanup ($([ "$APPLY" -eq 1 ] && echo 'APPLY' || echo 'DRY-RUN')) ==="

# 1. Backup unique skills before removing ~/.claude (Plans A & B)
if [ "$PLAN" = "a" ] || [ "$PLAN" = "b" ]; then
  if [ -d "$HOME/.claude/skills" ]; then
    for sd in "$HOME/.claude/skills"/*/; do
      skill_name="$(basename "$sd")"
      [ "$skill_name" = "*" ] && continue
      dest="$BACKUP_SKILLS_DIR/$skill_name"
      if [ ! -e "$dest" ]; then
        log_action "Backup unique skill: $sd -> $dest"
        if [ "$APPLY" -eq 1 ]; then
          mkdir -p "$BACKUP_SKILLS_DIR"
          cp -R "${sd%/}" "$dest"
          diff -rq "${sd%/}" "$dest" >/dev/null
        fi
      fi
    done
  fi
fi

# 2. Remove Claude Code Tier 1 identity & config residuals
for p in \
  "$HOME/.claude.json" \
  "$HOME/.claude.json.backup"* \
  "$HOME/.claude/.claude.json" \
  "$HOME/.claude/settings.json" \
  "$HOME/.claude/settings.local.json" \
  "$HOME/.claude/config.json" \
  "$HOME/.claude/mcp.json"
do
  remove_path "$p"
done

# Plan A & B remove the entire ~/.claude directory and caches/states
if [ "$PLAN" = "a" ] || [ "$PLAN" = "b" ]; then
  remove_path "$HOME/.claude"
  for p in \
    "$HOME/.cache/claude" \
    "$HOME/.local/state/claude" \
    "$HOME/Library/Caches/claude-cli-nodejs"
  do
    remove_path "$p"
  done
fi

# 3. Remove duplicate non-native CLI installations (all plans)
for nvm_dir in "$HOME/.nvm/versions/node"/*; do
  [ -d "$nvm_dir" ] || continue
  nvm_bin="$nvm_dir/bin/claude"
  nvm_pkg="$nvm_dir/lib/node_modules/@anthropic-ai/claude-code"
  if [ -e "$nvm_bin" ] || [ -L "$nvm_bin" ] || [ -d "$nvm_pkg" ]; then
    log_action "Uninstall duplicate nvm claude under $nvm_dir"
    if [ "$APPLY" -eq 1 ]; then
      if [ -x "$nvm_dir/bin/npm" ]; then
        "$nvm_dir/bin/npm" uninstall -g @anthropic-ai/claude-code >/dev/null 2>&1 || true
      fi
      rm -rf "$nvm_bin" "$nvm_pkg"
    fi
  fi
done

for bun_pkg in "$HOME/.bun/install/global/node_modules/@anthropic-ai/claude-code"; do
  if [ -d "$bun_pkg" ]; then
    log_action "Remove bun global @anthropic-ai/claude-code: $bun_pkg"
    if [ "$APPLY" -eq 1 ]; then
      rm -rf "$bun_pkg" "$HOME/.bun/bin/claude"
    fi
  fi
done

# Plan B also removes native CLI and macOS system helpers
if [ "$PLAN" = "b" ]; then
  remove_path "$HOME/.local/bin/claude"
  remove_path "$HOME/.local/share/claude"
  remove_path "$HOME/Applications/Claude Code URL Handler.app"
  for wf in "$HOME/Library/Services/Claude - "*.workflow; do
    remove_path "$wf"
  done
fi

# 4. Clean shell rc files (keep unrelated tokens like GITHUB_PERSONAL_ACCESS_TOKEN)
clean_rc_file() {
  local rc="$1"
  local mode="$2" # tier1_only | all
  [ -f "$rc" ] || return 0

  local has_hits=0
  if [ "$mode" = "all" ]; then
    if grep -qE '^[[:space:]]*(export[[:space:]]+)?(CLAUDE_|ANTHROPIC_)|\.claude/skills/update_skills\.sh|alias[[:space:]]+update-skills=|Claude Code Skills' "$rc" 2>/dev/null; then
      has_hits=1
    fi
  else
    if grep -qE '^[[:space:]]*(export[[:space:]]+)?(CLAUDE_|ANTHROPIC_)' "$rc" 2>/dev/null; then
      has_hits=1
    fi
  fi

  [ "$has_hits" -eq 1 ] || return 0

  log_action "Clean Claude-specific lines in $rc (backup created if applied)"
  if [ "$APPLY" -eq 1 ]; then
    local ts
    ts="$(date +%Y%m%d-%H%M%S)"
    cp "$rc" "${rc}.bak.${ts}"
    python3 - "$rc" "$mode" <<'PY'
import re, sys
from pathlib import Path

path = Path(sys.argv[1])
mode = sys.argv[2]
lines = path.read_text().splitlines(keepends=True)
out = []
env_pat = re.compile(r'^\s*(?:export\s+)?(?:CLAUDE_|ANTHROPIC_)[A-Za-z0-9_]*=')
alias_pat = re.compile(r'^\s*alias\s+update-skills=.*update_skills\.sh')
comment_pat = re.compile(r'^\s*#\s*Claude Code Skills\b')

for line in lines:
    if env_pat.match(line):
        continue
    if mode == "all" and (alias_pat.match(line) or comment_pat.match(line)):
        continue
    out.append(line)

path.write_text("".join(out))
PY
  fi
}

RC_MODE="all"
[ "$PLAN" = "c" ] && RC_MODE="tier1_only"
for rc in "$HOME/.zshrc" "$HOME/.zprofile" "$HOME/.zshenv" "$HOME/.bashrc" "$HOME/.bash_profile" "$HOME/.profile"; do
  clean_rc_file "$rc" "$RC_MODE"
done

# 5. Clean ~/.claude/skills cron job (Plans A & B)
if [ "$PLAN" = "a" ] || [ "$PLAN" = "b" ]; then
  if crontab -l 2>/dev/null | grep -qE '\.claude/skills/update_skills\.sh|Claude Code Skills'; then
    log_action "Remove Claude Code Skills cron entry from crontab"
    if [ "$APPLY" -eq 1 ]; then
      python3 - <<'PY'
import subprocess
res = subprocess.run(["crontab", "-l"], capture_output=True, text=True)
lines = res.stdout.splitlines() if res.returncode == 0 else []
kept = [
    l for l in lines
    if ".claude/skills/update_skills.sh" not in l and "Claude Code Skills" not in l
]
while kept and not kept[-1].strip():
    kept.pop()
if kept:
    subprocess.run(["crontab", "-"], input="\n".join(kept) + "\n", text=True, check=True)
else:
    subprocess.run(["crontab", "-r"], check=False)
PY
    fi
  fi
fi

# 6. Clean Claude Desktop & Claude-3p data, preferences, caches, logs, and Keychain
if [ "$SKIP_DESKTOP" -eq 0 ]; then
  for p in \
    "$HOME/Library/Application Support/Claude" \
    "$HOME/Library/Application Support/Claude-3p" \
    "$HOME/Library/Preferences/com.anthropic.claudefordesktop.plist" \
    "$HOME/Library/HTTPStorages/com.anthropic.claudefordesktop" \
    "$HOME/Library/Caches/com.anthropic.claudefordesktop" \
    "$HOME/Library/Caches/com.anthropic.claudefordesktop.ShipIt" \
    "$HOME/Library/Logs/Claude" \
    "$HOME/Library/Logs/Claude-3p"
  do
    remove_path "$p"
  done

  if defaults read com.anthropic.claudefordesktop >/dev/null 2>&1; then
    log_action "Clear defaults domain com.anthropic.claudefordesktop"
    if [ "$APPLY" -eq 1 ]; then
      defaults delete com.anthropic.claudefordesktop >/dev/null 2>&1 || true
    fi
  fi

  for svc in "Claude Safe Storage" "Claude Code-credentials"; do
    if security find-generic-password -s "$svc" >/dev/null 2>&1; then
      log_action "Delete Keychain generic-password item: $svc"
      if [ "$APPLY" -eq 1 ]; then
        while security delete-generic-password -s "$svc" >/dev/null 2>&1; do
          :
        done
      fi
    fi
  done
fi

echo "=== Done ($([ "$APPLY" -eq 1 ] && echo 'changes applied' || echo 'dry-run only, pass --apply to execute')) ==="
