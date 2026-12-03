#!/usr/bin/env bash
# Read-only audit of residual Claude Code & Claude Desktop files, configs,
# Keychain items, shell env overrides, cron jobs, and duplicate CLI binaries on macOS.

set -u
shopt -s nullglob

TIER1_HITS=0
TIER2_HITS=0
TIER3_HITS=0

AGENTS_SKILLS_DIR="${AGENTS_SKILLS_DIR:-$HOME/.agents/skills}"

hit1() {
  TIER1_HITS=$((TIER1_HITS + 1))
  printf '  [TIER-1] %s\n' "$1"
}

hit2() {
  TIER2_HITS=$((TIER2_HITS + 1))
  printf '  [TIER-2] %s\n' "$1"
}

hit3() {
  TIER3_HITS=$((TIER3_HITS + 1))
  printf '  [TIER-3] %s\n' "$1"
}

size_of() {
  du -sh "$1" 2>/dev/null | awk '{print $1}'
}

redact_stream() {
  sed -E \
    -e 's/([A-Za-z0-9_]*(KEY|TOKEN|SECRET|PAT|PASSWORD)[A-Za-z0-9_]*[[:space:]]*[:=][[:space:]]*"?)[^"[:space:],}]+/\1<REDACTED>/Ig' \
    -e 's/(sk-[A-Za-z0-9_-]{8,}|ghp_[A-Za-z0-9]+|gho_[A-Za-z0-9]+|github_pat_[A-Za-z0-9_]+)/<REDACTED>/g'
}

echo "============================================================"
echo "Claude Environment Audit (macOS, Read-Only)"
echo "============================================================"

echo ""
echo "--- Running Processes ---"
PROCS="$(pgrep -ifl 'claude' 2>/dev/null || true)"
if [ -n "$PROCS" ]; then
  echo "$PROCS" | sed 's/^/  [RUNNING] /'
else
  echo "  (none)"
fi

echo ""
echo "--- Tier 1: Identity, Fingerprints, Active Overrides & Desktop Auth ---"

for p in "$HOME/.claude.json" "$HOME/.claude.json.backup"* "$HOME/.claude/.claude.json"; do
  if [ -e "$p" ]; then
    hit1 "$p ($(size_of "$p"))"
  fi
done

for p in "$HOME/.claude/settings.json" "$HOME/.claude/config.json" "$HOME/.claude/mcp.json"; do
  if [ -f "$p" ]; then
    hit1 "$p ($(size_of "$p"))"
    grep -nE 'BASE_URL|AUTH_TOKEN|API_KEY|ATTRIBUTION|NONESSENTIAL|primaryApiKey' "$p" 2>/dev/null \
      | redact_stream | sed 's/^/      /' || true
  fi
done

for p in \
  "$HOME/Library/Application Support/Claude" \
  "$HOME/Library/Application Support/Claude-3p" \
  "$HOME/Library/HTTPStorages/com.anthropic.claudefordesktop" \
  "$HOME/Library/Preferences/com.anthropic.claudefordesktop.plist"
do
  if [ -e "$p" ]; then
    extra=""
    if [ -f "$p/ant-did" ]; then
      extra=" [contains ant-did, Cookies/Storage]"
    fi
    hit1 "$p ($(size_of "$p"))$extra"
  fi
done

for svc in "Claude Safe Storage" "Claude Code-credentials"; do
  if security find-generic-password -s "$svc" >/dev/null 2>&1; then
    hit1 "Keychain generic-password service: $svc"
  fi
done

for rc in "$HOME/.zshrc" "$HOME/.zprofile" "$HOME/.zshenv" "$HOME/.bashrc" "$HOME/.bash_profile" "$HOME/.profile"; do
  if [ -f "$rc" ]; then
    matches="$(grep -nE '^[[:space:]]*(export[[:space:]]+)?(CLAUDE_|ANTHROPIC_)' "$rc" 2>/dev/null | redact_stream || true)"
    if [ -n "$matches" ]; then
      hit1 "Active env override in $rc:"
      echo "$matches" | sed 's/^/      /'
    fi
  fi
done

echo ""
echo "--- Tier 2: Conflicting CLI Builds, Backups, Caches & Logs ---"

NATIVE_BIN="$HOME/.local/bin/claude"
while IFS= read -r bin; do
  [ -n "$bin" ] || continue
  if [ "$bin" != "$NATIVE_BIN" ]; then
    hit2 "Non-native claude binary in PATH: $bin -> $(readlink "$bin" 2>/dev/null || echo 'regular file')"
  fi
done < <(which -a claude 2>/dev/null | awk '!seen[$0]++' || true)

for nvm_bin in "$HOME/.nvm/versions/node"/*/bin/claude; do
  if [ -e "$nvm_bin" ] || [ -L "$nvm_bin" ]; then
    hit2 "nvm node claude binary: $nvm_bin"
  fi
done

for nvm_pkg in "$HOME/.nvm/versions/node"/*/lib/node_modules/@anthropic-ai/claude-code; do
  if [ -d "$nvm_pkg" ]; then
    hit2 "nvm global package: $nvm_pkg ($(size_of "$nvm_pkg"))"
  fi
done

for bun_pkg in "$HOME/.bun/install/global/node_modules/@anthropic-ai/claude-code"; do
  if [ -d "$bun_pkg" ]; then
    hit2 "bun global package: $bun_pkg ($(size_of "$bun_pkg"))"
  fi
done

for p in \
  "$HOME/.claude/settings.json.bak"* \
  "$HOME/.claude/config.json.bak"* \
  "$HOME/.claude/backups" \
  "$HOME/.claude/cache" \
  "$HOME/.cache/claude" \
  "$HOME/.local/state/claude" \
  "$HOME/Library/Caches/claude-cli-nodejs" \
  "$HOME/Library/Caches/com.anthropic.claudefordesktop" \
  "$HOME/Library/Caches/com.anthropic.claudefordesktop.ShipIt" \
  "$HOME/Library/Logs/Claude" \
  "$HOME/Library/Logs/Claude-3p"
do
  if [ -e "$p" ]; then
    hit2 "$p ($(size_of "$p"))"
  fi
done

echo ""
echo "--- Tier 3: Local Data, Skills, Aliases, Cron & Integrations ---"

if [ -d "$HOME/.claude" ]; then
  hit3 "$HOME/.claude directory total ($(size_of "$HOME/.claude"))"
fi

if [ -d "$HOME/.claude/skills" ]; then
  unique_skills=()
  for sd in "$HOME/.claude/skills"/*/; do
    name="$(basename "$sd")"
    [ "$name" = "*" ] && continue
    if [ ! -e "$AGENTS_SKILLS_DIR/$name" ]; then
      unique_skills+=("$name")
    fi
  done
  if [ "${#unique_skills[@]}" -gt 0 ]; then
    hit3 "Unique skills only in ~/.claude/skills (not in $AGENTS_SKILLS_DIR): ${unique_skills[*]}"
  else
    hit3 "~/.claude/skills present (all directories already exist in $AGENTS_SKILLS_DIR)"
  fi
fi

for p in \
  "$HOME/.claude/projects" \
  "$HOME/.claude/history.jsonl" \
  "$HOME/.claude/memory.md" \
  "$HOME/Applications/Claude Code URL Handler.app" \
  "$HOME/Library/Services/Claude - "*.workflow
do
  if [ -e "$p" ]; then
    hit3 "$p ($(size_of "$p"))"
  fi
done

for rc in "$HOME/.zshrc" "$HOME/.zprofile" "$HOME/.zshenv" "$HOME/.bashrc" "$HOME/.bash_profile" "$HOME/.profile"; do
  if [ -f "$rc" ]; then
    matches="$(grep -nE '\.claude/skills/update_skills\.sh|alias[[:space:]]+update-skills=' "$rc" 2>/dev/null || true)"
    if [ -n "$matches" ]; then
      hit3 "Shell alias/helper in $rc:"
      echo "$matches" | sed 's/^/      /'
    fi
  fi
done

CRON_OUT="$(crontab -l 2>/dev/null | grep -nE '\.claude/skills/update_skills\.sh|Claude Code Skills' || true)"
if [ -n "$CRON_OUT" ]; then
  hit3 "Crontab entry:"
  echo "$CRON_OUT" | sed 's/^/      /'
fi

echo ""
echo "--- Preserved App & Native CLI Status ---"
if [ -e "$HOME/.local/bin/claude" ] || [ -L "$HOME/.local/bin/claude" ]; then
  echo "  [INFO] Native CLI: $HOME/.local/bin/claude -> $(readlink "$HOME/.local/bin/claude" 2>/dev/null || echo 'regular file')"
else
  echo "  [INFO] Native CLI: not installed at $HOME/.local/bin/claude"
fi
if [ -d "/Applications/Claude.app" ]; then
  echo "  [INFO] Desktop App: /Applications/Claude.app (present)"
else
  echo "  [INFO] Desktop App: /Applications/Claude.app (not installed)"
fi

echo ""
echo "============================================================"
printf 'Summary: Tier-1=%d  Tier-2=%d  Tier-3=%d\n' "$TIER1_HITS" "$TIER2_HITS" "$TIER3_HITS"
echo "============================================================"
