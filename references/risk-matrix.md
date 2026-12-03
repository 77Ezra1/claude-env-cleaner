# Claude Environment Risk Matrix (macOS)

This reference explains which local Claude artifacts can cause account linkage, anomalous client fingerprints, or version conflicts, versus which files are purely local.

---

## Tier 1 — High Risk (Device Fingerprints, Auth State & Active Request Overrides)

These artifacts directly identify your device/session or alter outbound API requests:

1. **Claude Code persistent identifiers & feature caches**
   - Paths: `~/.claude.json`, `~/.claude.json.backup*`, `~/.claude/.claude.json`
   - Contents: `userID` (64-char hash), `machineID` (64-char hash), `oauthAccount`, `firstStartTime`, `customApiKeyResponses`, and cached experiment/feature-gate state (`cachedStatsigGates`, `cachedGrowthBookFeatures`).
   - Risk: Reusing the same `userID` / `machineID` after switching accounts can correlate old and new accounts on the server side.

2. **Active non-official settings & shell environment overrides**
   - Paths: `~/.claude/settings.json`, `~/.claude/config.json`, `~/.zshrc`, `~/.zprofile`, `~/.zshenv`, `~/.bashrc`, `~/.bash_profile`, `~/.profile`
   - Examples:
     - `CLAUDE_CODE_SUBAGENT_MODEL` set to a non-Anthropic model name (sends unexpected model parameters to Anthropic endpoints).
     - `ANTHROPIC_BASE_URL` / `ANTHROPIC_AUTH_TOKEN` / `primaryApiKey` pointing to third-party relays.
     - `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC="1"` and `CLAUDE_CODE_ATTRIBUTION_HEADER="0"` (common relay/modified-client overrides that strip official attribution headers and disable normal telemetry).

3. **Claude Desktop (`Claude` & `Claude-3p`) device identity & session storage**
   - Paths:
     - `~/Library/Application Support/Claude/`
     - `~/Library/Application Support/Claude-3p/`
     - `~/Library/HTTPStorages/com.anthropic.claudefordesktop`
     - `~/Library/Preferences/com.anthropic.claudefordesktop.plist`
     - Keychain: `Claude Safe Storage`, `Claude Code-credentials`
   - Contents: `ant-did` (Anthropic Device ID), `Cookies`, `Trust Tokens`, `Local Storage`, `IndexedDB`, `Session Storage`, `Network Persistent State`, and encrypted Keychain credentials.
   - Risk: Signing into a fresh account in Desktop without clearing these inherits the previous `ant-did`, cookies, and trust tokens.

---

## Tier 2 — Medium Risk (Conflicting Binaries, Backup Configs & Caches)

- **Duplicate CLI binaries**: Having both the native installer (`~/.local/bin/claude` -> `~/.local/share/claude/versions/...`) and an older npm/nvm/bun global package (`@anthropic-ai/claude-code`) can cause different shells or tools to invoke an outdated or mismatched client version.
- **Backup config files**: `~/.claude/settings.json.bak*` and `~/.claude/config.json.bak*` often still hold old relay `ANTHROPIC_BASE_URL` and tokens and can be restored accidentally by config switchers.
- **Runtime caches & logs**: `~/.cache/claude`, `~/.local/state/claude`, `~/Library/Caches/claude-cli-nodejs`, `~/Library/Caches/com.anthropic.claudefordesktop*`, `~/Library/Logs/Claude*`.

---

## Tier 3 — Low Risk (Local-Only Data)

These files do not trigger server-side detection by themselves, but should be backed up or tidied when resetting:

- `~/.claude/skills/` (check for unique skills missing from `~/.agents/skills/` before deleting)
- `~/.claude/projects/`, `history.jsonl`, `memory.md`
- `~/Applications/Claude Code URL Handler.app`
- `~/Library/Services/Claude - *.workflow`
- `crontab` jobs and shell aliases pointing to `~/.claude/skills/update_skills.sh`

---

## Non-Local Factors (Must Be Handled Outside Local Cleanup)

Local file cleanup cannot clear server-side or browser-side signals:

1. **Web browser storage**: Clear site data/cookies for `claude.ai` and `console.anthropic.com` in Chrome, Safari, Arc, or other browsers if you previously logged into flagged accounts there.
2. **Network / IP reputation**: Avoid frequent node hopping, shared/abusive datacenter IPs, or unsupported exit regions.
3. **OAuth subscription compliance**: Never extract or route official Pro/Max OAuth sessions through third-party proxies, reverse proxies, or modified clients.
4. **Account & billing linkage**: Avoid reusing phone numbers, recovery emails, or payment cards associated with previously restricted accounts.
