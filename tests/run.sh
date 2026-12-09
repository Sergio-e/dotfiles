#!/usr/bin/env bash
# Regression tests for dotfiles mergers, installer, shell startup, and git
# hooks. Runs in disposable directories without touching the real $HOME or the
# dotfiles checkout. Safe to invoke from inside `git commit -a` hooks.

set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

# Clear inherited Git repository env vars (such as GIT_INDEX_FILE exported by
# `git commit -a`) so disposable git repos inside tests never collide with an
# outer commit's index or repository state.
clear_git_env() {
  local v
  while IFS= read -r v; do
    [ -n "$v" ] && unset "$v"
  done < <(git rev-parse --local-env-vars 2> /dev/null || true)
  unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_AUTHOR_DATE \
        GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL GIT_COMMITTER_DATE \
        GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT
}
clear_git_env

# Fast mode invoked inside our own `git commit -a` pre-commit hook test so we
# verify GIT_INDEX_FILE isolation without recursively re-running the full suite.
if [ "${1:-}" = "--hook-smoke" ]; then
  smoke_repo="$TMP_ROOT/smoke-repo"
  mkdir -p "$smoke_repo"
  (
    export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
    cd "$smoke_repo"
    git init -q
    git config user.name "Smoke"
    git config user.email "1+smoke@users.noreply.github.com"
    echo "ok" > file.txt
    git add file.txt
    git commit -q -m "smoke"
  )
  exit 0
fi

PASS=0
FAIL=0

pass() { printf '  PASS  %s\n' "$*"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL  %s\n' "$*" >&2; FAIL=$((FAIL + 1)); }

file_mode() {
  if [ "$(uname -s)" = Darwin ]; then
    stat -L -f '%Lp' "$1"
  else
    stat -L -c '%a' "$1"
  fi
}

TOMLLIB_PY=""
for _py in python3 python3.14 python3.13 python3.12 python3.11; do
  if command -v "$_py" > /dev/null 2>&1 && "$_py" -c 'import tomllib' 2> /dev/null; then
    TOMLLIB_PY="$(command -v "$_py")"
    break
  fi
done

parse_toml_json() {
  local file="$1"
  if [ -n "$TOMLLIB_PY" ]; then
    "$TOMLLIB_PY" -c 'import json, sys, tomllib; print(json.dumps(tomllib.loads(open(sys.argv[1], "rb").read().decode("utf-8")), sort_keys=True))' "$file"
  else
    yq -p toml -o json '.' "$file" | jq -S .
  fi
}

run_codex_merge() {
  awk -f "$DOTFILES/codex/merge.awk" "$DOTFILES/codex/config.toml" "$1"
}

echo "==> Codex merger fixtures"

# Fixture 1: quoted keys (including unicode escape) & spaced section header
f1="$TMP_ROOT/codex_f1.toml"
f1_out="$TMP_ROOT/codex_f1.out.toml"
f1_out2="$TMP_ROOT/codex_f1.out2.toml"
cat > "$f1" <<'TOML'
"\u0073andbox_mode" = "read-only"
'approval_policy' = "never"

[ features ]
experimental = true
TOML
run_codex_merge "$f1" > "$f1_out"
run_codex_merge "$f1_out" > "$f1_out2"
if f1_json="$(parse_toml_json "$f1_out")" \
  && cmp -s "$f1_out" "$f1_out2" \
  && [ "$(printf '%s\n' "$f1_json" | jq -r '.sandbox_mode')" = "workspace-write" ] \
  && [ "$(printf '%s\n' "$f1_json" | jq -r '.approval_policy')" = "on-request" ] \
  && [ "$(printf '%s\n' "$f1_json" | jq -r '.approvals_reviewer')" = "auto_review" ] \
  && [ "$(grep -c 'sandbox_mode' "$f1_out")" -eq 1 ]; then
  pass "quoted and unicode-escaped keys updated in place without duplicates"
else
  fail "quoted keys fixture failed"
  cat "$f1_out" >&2
fi

# Fixture 2: nested multiline array & multiline value override
f2="$TMP_ROOT/codex_f2.toml"
f2_out="$TMP_ROOT/codex_f2.out.toml"
f2_out2="$TMP_ROOT/codex_f2.out2.toml"
cat > "$f2" <<'TOML'
extra_args = [
  ["nested"],
  "keep"
]
sandbox_mode = """
legacy
multiline
"""

[projects."/tmp/demo"]
trust_level = "trusted"
TOML
run_codex_merge "$f2" > "$f2_out"
run_codex_merge "$f2_out" > "$f2_out2"
if f2_json="$(parse_toml_json "$f2_out")" \
  && cmp -s "$f2_out" "$f2_out2" \
  && [ "$(printf '%s\n' "$f2_json" | jq -r '.extra_args[0][0]')" = "nested" ] \
  && [ "$(printf '%s\n' "$f2_json" | jq -r '.sandbox_mode')" = "workspace-write" ] \
  && [ "$(printf '%s\n' "$f2_json" | jq -r '.approval_policy')" = "on-request" ]; then
  pass "nested multiline arrays and multiline overrides preserve valid TOML"
else
  fail "nested multiline array fixture failed"
  cat "$f2_out" >&2
fi

# Fixture 3: real nono markers (# >>> nono:... >>> .. # <<< nono:... <<<),
# # BEGIN .. # END, and an unclosed marker before a real managed block
nono_block='# >>> nono:codex >>>
# managed by nono — do not edit
[sandbox_workspace_write]
network_access = false
# <<< nono:codex <<<'

begin_block='# BEGIN MANAGED BLOCK
[other_managed]
enabled = true
# END MANAGED BLOCK'

for variant in nono_with_root nono_top_only nono_after_unclosed begin_with_root; do
  f3="$TMP_ROOT/codex_f3_${variant}.toml"
  f3_out="$TMP_ROOT/codex_f3_${variant}.out.toml"
  f3_out2="$TMP_ROOT/codex_f3_${variant}.out2.toml"
  case "$variant" in
    nono_with_root)
      printf 'model = "gpt-5"\n\n%s\n' "$nono_block" > "$f3"
      want_block="$nono_block"
      start_re='^# >>> nono:codex >>>$'
      end_re='^# <<< nono:codex <<<$'
      ;;
    nono_top_only)
      printf '%s\n' "$nono_block" > "$f3"
      want_block="$nono_block"
      start_re='^# >>> nono:codex >>>$'
      end_re='^# <<< nono:codex <<<$'
      ;;
    nono_after_unclosed)
      printf '# BEGIN stray note without end\nmodel = "gpt-5"\n\n%s\n' "$nono_block" > "$f3"
      want_block="$nono_block"
      start_re='^# >>> nono:codex >>>$'
      end_re='^# <<< nono:codex <<<$'
      ;;
    begin_with_root)
      printf 'model = "gpt-5"\n\n%s\n' "$begin_block" > "$f3"
      want_block="$begin_block"
      start_re='^# BEGIN MANAGED BLOCK$'
      end_re='^# END MANAGED BLOCK$'
      ;;
  esac
  run_codex_merge "$f3" > "$f3_out"
  run_codex_merge "$f3_out" > "$f3_out2"
  extracted="$(sed -n "/${start_re}/,/${end_re}/p" "$f3_out")"
  if f3_json="$(parse_toml_json "$f3_out")" \
    && cmp -s "$f3_out" "$f3_out2" \
    && [ "$extracted" = "$want_block" ] \
    && [ "$(printf '%s\n' "$f3_json" | jq -r '.sandbox_mode')" = "workspace-write" ]; then
    pass "managed block preserved byte-for-byte ($variant) and idempotent"
  else
    fail "managed block fixture ($variant) failed"
    cat "$f3_out" >&2
  fi
done

# Fixture 4: fresh empty config
f4_out="$TMP_ROOT/codex_f4.out.toml"
f4_out2="$TMP_ROOT/codex_f4.out2.toml"
run_codex_merge /dev/null > "$f4_out"
run_codex_merge "$f4_out" > "$f4_out2"
if parse_toml_json "$f4_out" > /dev/null && cmp -s "$f4_out" "$f4_out2"; then
  pass "fresh empty Codex config produces valid idempotent TOML"
else
  fail "fresh Codex config fixture failed"
fi

echo "==> Claude merger fixture"
c_in="$TMP_ROOT/claude_in.json"
c_out="$TMP_ROOT/claude_out.json"
c_out2="$TMP_ROOT/claude_out2.json"
cat > "$c_in" <<'JSON'
{
  "statusLine": {
    "type": "command",
    "command": "bash \"$HOME/.claude/statusline.sh\""
  },
  "hooks": {
    "SessionStart": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "bash \"$HOME/.claude/hooks/mise-env.sh\"",
            "timeout": 10
          }
        ]
      },
      {
        "hooks": [
          {
            "type": "command",
            "command": "local-tool-hook"
          }
        ]
      }
    ]
  }
}
JSON
jq --slurpfile ours "$DOTFILES/claude/settings.json" \
  --slurpfile retired "$DOTFILES/claude/retired.json" \
  -f "$DOTFILES/claude/merge.jq" "$c_in" > "$c_out"
jq --slurpfile ours "$DOTFILES/claude/settings.json" \
  --slurpfile retired "$DOTFILES/claude/retired.json" \
  -f "$DOTFILES/claude/merge.jq" "$c_out" > "$c_out2"
if cmp -s "$c_out" "$c_out2" \
  && [ "$(jq '.hooks.SessionStart | length' "$c_out")" -eq 2 ] \
  && jq -e '.hooks.SessionStart | map(.hooks[].command) | index("local-tool-hook") != null' "$c_out" > /dev/null \
  && jq -e '.hooks.SessionStart | map(.hooks[].command) | index("bash \"$HOME/.claude/hooks/mise-env.sh\"") == null' "$c_out" > /dev/null \
  && jq -e '.permissions.deny | index("Read(~/.bash_history)") != null' "$c_out" > /dev/null \
  && jq -e '.sandbox.filesystem.denyRead | index("~/.extra") != null' "$c_out" > /dev/null; then
  pass "retired old Claude hook, preserved local hook, added deny rules, idempotent"
else
  fail "Claude merger fixture failed"
  cat "$c_out" >&2
fi

echo "==> Git config parsing, betterleaks fallback, and transition safety"
pager_val="$(HOME="$TMP_ROOT" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null \
  git config --file "$DOTFILES/gitconfig" --no-includes --get core.pager)"
df_val="$(HOME="$TMP_ROOT" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null \
  git config --file "$DOTFILES/gitconfig" --no-includes --get interactive.diffFilter)"
if [[ "$pager_val" == *"exec less -FRX; fi'" ]] \
  && [[ "$df_val" == *"exec cat; fi'" ]] \
  && [ "$(printf 'ok\n' | PATH=/usr/bin:/bin sh -c "$pager_val")" = "ok" ] \
  && [ "$(printf 'ok\n' | PATH=/usr/bin:/bin sh -c "$df_val")" = "ok" ]; then
  pass "gitconfig core.pager and interactive.diffFilter parse intact and execute without delta"
else
  fail "gitconfig pager/diffFilter check failed (pager=$pager_val, diffFilter=$df_val)"
fi

# Verify gitconfig_betterleaks hook command works both with mise and when mise
# lacks betterleaks (falling back to PATH so pulling never breaks commits).
bl_cmd="$(HOME="$TMP_ROOT" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null \
  git config --file "$DOTFILES/gitconfig_betterleaks" --no-includes --get hook.betterleaks.command)"
bl_home="$TMP_ROOT/bl-home"
mkdir -p "$bl_home/.local/bin"
cat > "$bl_home/.local/bin/mise" <<'SH'
#!/usr/bin/env bash
exit 1
SH
cat > "$bl_home/.local/bin/betterleaks" <<'SH'
#!/usr/bin/env bash
printf 'fallback-ok:%s\n' "$1"
SH
chmod +x "$bl_home/.local/bin/mise" "$bl_home/.local/bin/betterleaks"
bl_out="$(HOME="$bl_home" PATH="/usr/bin:/bin" sh -c "$bl_cmd")"
if [ "$bl_out" = "fallback-ok:git" ]; then
  pass "gitconfig_betterleaks prefers mise and falls back to PATH when mise copy is absent"
else
  fail "gitconfig_betterleaks fallback failed (got: $bl_out)"
fi

legacy_home="$TMP_ROOT/legacy-git-home"
mkdir -p "$legacy_home"
ln -s "$DOTFILES/gitconfig" "$legacy_home/.gitconfig"
ln -s "$DOTFILES/gitconfig_betterleaks" "$legacy_home/.gitconfig_betterleaks"
cat > "$legacy_home/.gitconfig_local" <<'LOCAL'
[user]
  name = Legacy User
  email = legacy@users.noreply.github.com
LOCAL
legacy_email="$(HOME="$legacy_home" GIT_CONFIG_GLOBAL="$legacy_home/.gitconfig" GIT_CONFIG_SYSTEM=/dev/null git config --global --includes --get user.email)"
legacy_uco="$(HOME="$legacy_home" GIT_CONFIG_GLOBAL="$legacy_home/.gitconfig" GIT_CONFIG_SYSTEM=/dev/null git config --global --includes --bool --get user.useConfigOnly)"
legacy_hook="$(HOME="$legacy_home" GIT_CONFIG_GLOBAL="$legacy_home/.gitconfig" GIT_CONFIG_SYSTEM=/dev/null git config --global --includes --get hook.betterleaks.event)"
if [ "$legacy_email" = "legacy@users.noreply.github.com" ] \
  && [ "$legacy_uco" = "true" ] \
  && [ "$legacy_hook" = "pre-commit" ]; then
  pass "legacy ~/.gitconfig symlink preserves identity, useConfigOnly, and betterleaks hook prior to install.sh"
else
  fail "legacy ~/.gitconfig transition failed (email=$legacy_email, useConfigOnly=$legacy_uco, hook=$legacy_hook)"
fi

echo "==> Disposable-HOME twice-run install.sh"
mock_home="$TMP_ROOT/home"
mock_bin="$TMP_ROOT/mock-bin"
shared_cfg="$TMP_ROOT/shared-cfg"
mkdir -p "$mock_home" "$mock_bin" "$shared_cfg"

# Shadow macOS GUI tools so the test never touches host desktop apps/settings
# and verify install.sh still succeeds when launchctl/osascript fail.
for noop_cmd in defaults killall open; do
  cat > "$mock_bin/$noop_cmd" <<'SH'
#!/usr/bin/env bash
exit 0
SH
  chmod +x "$mock_bin/$noop_cmd"
done
for fail_cmd in launchctl osascript pgrep; do
  cat > "$mock_bin/$fail_cmd" <<'SH'
#!/usr/bin/env bash
exit 1
SH
  chmod +x "$mock_bin/$fail_cmd"
done

# Verify an outer XDG_CONFIG_HOME with an existing homebrew/brew.env is never
# touched by the disposable-HOME installer run (XDG vars stay under $mock_home).
outer_xdg="$TMP_ROOT/outer-xdg"
mkdir -p "$outer_xdg/homebrew"
printf 'HOMEBREW_NO_AUTO_UPDATE=1\n' > "$outer_xdg/homebrew/brew.env"

# Pre-seed a working legacy ~/.gitconfig_betterleaks + fallback betterleaks
# binary (with mise reporting betterleaks absent) to verify install.sh preserves
# working secret scanning instead of pruning it.
mkdir -p "$mock_home/.local/bin"
cat > "$mock_home/.local/bin/mise" <<'SH'
#!/usr/bin/env bash
exit 1
SH
cat > "$mock_home/.local/bin/betterleaks" <<'SH'
#!/usr/bin/env bash
exit 0
SH
chmod +x "$mock_home/.local/bin/mise" "$mock_home/.local/bin/betterleaks"
ln -s "$DOTFILES/gitconfig_betterleaks" "$mock_home/.gitconfig_betterleaks"

# Compute a valid RELATIVE symlink from $mock_home/.gitconfig to $DOTFILES/gitconfig
# (using realpath so macOS /var -> /private/var resolves accurately) to verify
# relative repo symlinks are detected and never written through.
rel_gitconfig="$(python3 -c 'import os, sys; print(os.path.relpath(os.path.realpath(sys.argv[1]), os.path.realpath(sys.argv[2])))' "$DOTFILES/gitconfig" "$mock_home")"
ln -s "$rel_gitconfig" "$mock_home/.gitconfig"
[ "$mock_home/.gitconfig" -ef "$DOTFILES/gitconfig" ] || { fail "test setup: relative symlink broken"; exit 1; }

alt_claude="$mock_home/.claude-alt"
alt_codex="$mock_home/.codex-alt"
(umask 077 && mkdir -p "$alt_claude" "$alt_codex")
printf '{"localOnly": true}\n' > "$shared_cfg/claude-settings.json"
chmod 600 "$shared_cfg/claude-settings.json"
ln -s "$shared_cfg/claude-settings.json" "$alt_claude/settings.json"
printf 'model = "gpt-5"\n\n%s\n' "$nono_block" > "$alt_codex/config.toml"
chmod 600 "$alt_codex/config.toml"
cat > "$mock_home/.gitconfig_local" <<'LOCAL'
[user]
  name = Disposable User
  email = 999+disposable@users.noreply.github.com
LOCAL
cat > "$mock_home/.extra" <<EXTRA
export CLAUDE_CONFIG_DIR="$alt_claude"
export CODEX_HOME="$alt_codex"
EXTRA

run1_log="$TMP_ROOT/install_run1.log"
run2_log="$TMP_ROOT/install_run2.log"
run_mock_install() {
  HOME="$mock_home" \
  XDG_CONFIG_HOME="$mock_home/.config" \
  XDG_DATA_HOME="$mock_home/.local/share" \
  XDG_STATE_HOME="$mock_home/.local/state" \
  XDG_CACHE_HOME="$mock_home/.cache" \
  DOTFILES_SKIP_LEFTHOOK_INSTALL=1 \
  PATH="$mock_bin:$PATH" \
  env -u CLAUDE_CONFIG_DIR -u CODEX_HOME \
  bash "$DOTFILES/install.sh"
}
XDG_CONFIG_HOME="$outer_xdg" run_mock_install > "$run1_log" 2>&1
XDG_CONFIG_HOME="$outer_xdg" run_mock_install > "$run2_log" 2>&1

if [ ! -L "$outer_xdg/homebrew/brew.env" ] \
  && [ "$(cat "$outer_xdg/homebrew/brew.env")" = "HOMEBREW_NO_AUTO_UPDATE=1" ]; then
  pass "disposable install isolates XDG dirs and never touches outer XDG_CONFIG_HOME"
else
  fail "disposable install modified outer XDG_CONFIG_HOME/homebrew/brew.env"
fi

git_at_least_2_54() {
  local p="$PATH" ver major minor
  if [ "$(uname -s)" = Darwin ] && [ -d /opt/homebrew/bin ] && [[ ":$p:" != *":/opt/homebrew/bin:"* ]]; then
    p="/opt/homebrew/bin:$p"
  fi
  ver="$(PATH="$p" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null git --version 2> /dev/null || true)"
  [[ "$ver" =~ ([0-9]+)\.([0-9]+) ]] || return 1
  major="${BASH_REMATCH[1]}"
  minor="${BASH_REMATCH[2]}"
  (( 10#$major > 2 || (10#$major == 2 && 10#$minor >= 54) ))
}

if git_at_least_2_54; then
  if [ -L "$mock_home/.gitconfig_betterleaks" ] \
    && grep -qF "WARN  ~/.gitconfig_betterleaks kept via fallback betterleaks" "$run1_log"; then
    pass "install.sh preserves working betterleaks hook when Git >= 2.54 and fallback binary exists"
  else
    fail "install.sh disabled working betterleaks hook on Git >= 2.54"
    cat "$run1_log" >&2
  fi
else
  if [ ! -e "$mock_home/.gitconfig_betterleaks" ] \
    && grep -qF "needs Git >= 2.54 for config hooks" "$run1_log"; then
    pass "install.sh skips and prunes betterleaks hook on Git < 2.54"
  else
    fail "install.sh did not prune unsupported betterleaks hook on Git < 2.54"
    cat "$run1_log" >&2
  fi
fi

# Explicitly test BOTH Git version branches (Debian 13's 2.47 vs modern 2.56)
# regardless of the host's installed Git version.
for fake_git_ver in 2.47.2 2.56.1; do
  gv_home="$TMP_ROOT/gv-home-${fake_git_ver}"
  gv_bin="$TMP_ROOT/gv-bin-${fake_git_ver}"
  gv_log="$TMP_ROOT/gv-${fake_git_ver}.log"
  mkdir -p "$gv_home/.local/bin" "$gv_bin"
  cat > "$gv_bin/git" <<SH
#!/usr/bin/env bash
if [ "\${1:-}" = "--version" ]; then
  printf 'git version %s\n' "$fake_git_ver"
  exit 0
fi
exec "$(command -v git)" "\$@"
SH
  cat > "$gv_home/.local/bin/mise" <<'SH'
#!/usr/bin/env bash
exit 1
SH
  cat > "$gv_home/.local/bin/betterleaks" <<'SH'
#!/usr/bin/env bash
exit 0
SH
  chmod +x "$gv_bin/git" "$gv_home/.local/bin/mise" "$gv_home/.local/bin/betterleaks"
  ln -s "$DOTFILES/gitconfig_betterleaks" "$gv_home/.gitconfig_betterleaks"
  HOME="$gv_home" \
    XDG_CONFIG_HOME="$gv_home/.config" \
    XDG_DATA_HOME="$gv_home/.local/share" \
    XDG_STATE_HOME="$gv_home/.local/state" \
    XDG_CACHE_HOME="$gv_home/.cache" \
    DOTFILES_SKIP_LEFTHOOK_INSTALL=1 \
    PATH="$gv_bin:$mock_bin:$PATH" \
    env -u CLAUDE_CONFIG_DIR -u CODEX_HOME \
    bash "$DOTFILES/install.sh" > "$gv_log" 2>&1
  if [ "$fake_git_ver" = "2.47.2" ]; then
    if [ ! -e "$gv_home/.gitconfig_betterleaks" ] \
      && grep -qF "needs Git >= 2.54 for config hooks" "$gv_log"; then
      pass "Git 2.47 branch prunes unsupported betterleaks hook with warning"
    else
      fail "Git 2.47 branch failed"
      cat "$gv_log" >&2
    fi
  else
    if [ -L "$gv_home/.gitconfig_betterleaks" ] \
      && grep -qF "WARN  ~/.gitconfig_betterleaks kept via fallback betterleaks" "$gv_log"; then
      pass "Git 2.56 branch keeps working fallback betterleaks hook"
    else
      fail "Git 2.56 branch failed"
      cat "$gv_log" >&2
    fi
  fi
done

if [ ! -e "$mock_home/.claude" ] \
  && [ -L "$alt_claude/hooks/mise-env.sh" ] \
  && [ -L "$alt_claude/statusline.sh" ] \
  && [ -L "$alt_claude/settings.json" ] \
  && [ "$(file_mode "$shared_cfg/claude-settings.json")" = "600" ] \
  && jq -e '.localOnly == true and (.permissions.deny | index("Read(~/.bash_history)") != null)' "$shared_cfg/claude-settings.json" > /dev/null; then
  pass "CLAUDE_CONFIG_DIR applied and symlinked 0600 settings preserved target & mode"
else
  fail "CLAUDE_CONFIG_DIR / symlinked settings check failed"
  cat "$run1_log" >&2
fi

if grep -qE 'previous copy in ~/.dotfiles-backup/[^/]+/' "$run1_log" \
  && ! grep -qF 'previous copy in /' "$run1_log"; then
  pass "backup log message includes the real ~/.dotfiles-backup/<run> path"
else
  fail "backup log message missing backup directory path"
  cat "$run1_log" >&2
fi

if [ -n "$TOMLLIB_PY" ]; then
  if [ ! -e "$mock_home/.codex" ] \
    && parse_toml_json "$alt_codex/config.toml" > /dev/null \
    && [ "$(file_mode "$alt_codex/config.toml")" = "600" ] \
    && [ "$(sed -n '/^# >>> nono:codex >>>$/,/^# <<< nono:codex <<<$/p' "$alt_codex/config.toml")" = "$nono_block" ] \
    && grep -qF "ok    ~/.codex-alt/config.toml" "$run2_log"; then
    pass "CODEX_HOME merged with tomllib, preserved nono block and 0600 mode, ok on 2nd run"
  else
    fail "CODEX_HOME tomllib install verification failed"
    cat "$run2_log" >&2
  fi
else
  if grep -qF "WARN  skipping ~/.codex-alt/config.toml merge" "$run1_log" \
    && grep -qF "Done" "$run1_log" \
    && [ "$(file_mode "$alt_codex/config.toml")" = "600" ] \
    && [ "$(sed -n '/^# >>> nono:codex >>>$/,/^# <<< nono:codex <<<$/p' "$alt_codex/config.toml")" = "$nono_block" ]; then
    pass "without tomllib, install.sh warns, skips Codex write safely, and finishes"
  else
    fail "CODEX_HOME without-tomllib safety check failed"
    cat "$run1_log" >&2
  fi
fi

if [ -f "$mock_home/.gitconfig" ] && [ ! -L "$mock_home/.gitconfig" ] \
  && [ -L "$mock_home/.gitconfig_dotfiles" ] \
  && ! grep -qF "path = ~/.gitconfig_dotfiles" "$DOTFILES/gitconfig"; then
  migrated_email="$(HOME="$mock_home" GIT_CONFIG_GLOBAL="$mock_home/.gitconfig" GIT_CONFIG_SYSTEM=/dev/null git config --global --includes --get user.email)"
  HOME="$mock_home" GIT_CONFIG_GLOBAL="$mock_home/.gitconfig" GIT_CONFIG_SYSTEM=/dev/null \
    git config --global user.email "disposable@example.com"
  if [ "$migrated_email" = "999+disposable@users.noreply.github.com" ] \
    && HOME="$mock_home" GIT_CONFIG_GLOBAL="$mock_home/.gitconfig" GIT_CONFIG_SYSTEM=/dev/null git config --global --includes --list > /dev/null \
    && grep -qF "disposable@example.com" "$mock_home/.gitconfig" \
    && ! grep -qF "disposable@example.com" "$DOTFILES/gitconfig"; then
    pass "relative ~/.gitconfig symlink migrated cleanly; repo untouched and no include loop"
  else
    fail "relative ~/.gitconfig migration check failed"
  fi
else
  fail "relative ~/.gitconfig migration check failed"
fi

backup_root_mode="$(file_mode "$mock_home/.dotfiles-backup")"
if [ "$backup_root_mode" = "700" ]; then
  pass "installer backup root enforced 0700 permissions"
else
  fail "expected backup root mode 700, got $backup_root_mode"
fi

if [ "$(uname -s)" = Darwin ]; then
  if [ -L "$mock_home/.bashrc" ] && [ -L "$mock_home/.bash_profile" ]; then
    pass "macOS links both ~/.bash_profile and ~/.bashrc"
  else
    fail "macOS did not link both ~/.bash_profile and ~/.bashrc"
  fi
fi

echo "==> Shell startup & history safety"
if HOME="$mock_home" bash -e -c 'source "$1"' _ "$DOTFILES/bash_profile" \
  && HOME="$mock_home" bash -e -c 'source "$1"' _ "$DOTFILES/bashrc"; then
  pass "sourcing bash_profile and bashrc non-interactively under set -e exits 0"
else
  fail "non-interactive sourcing under set -e failed"
fi

hist_home="$TMP_ROOT/hist-home"
mkdir -p "$hist_home"
ln -s "$DOTFILES/bashrc" "$hist_home/.bashrc"
ln -s "$DOTFILES/bash_profile" "$hist_home/.bash_profile"
ln -s "$DOTFILES/aliases" "$hist_home/.aliases"
for n in $(seq 1 1200); do
  printf 'echo line_%d\n' "$n"
done > "$hist_home/.bash_history"

HOME="$hist_home" PATH="/usr/bin:/bin" bash -i <<< 'exit' > /dev/null 2>&1 || true
lines_after="$(wc -l < "$hist_home/.bash_history" | tr -d ' ')"
if [ "$lines_after" -ge 1200 ]; then
  pass "interactive non-login bash preserves 1200-line ~/.bash_history ($lines_after lines)"
else
  fail "interactive non-login bash truncated ~/.bash_history to $lines_after lines"
fi

if command -v atuin > /dev/null 2>&1; then
  atuin_home="$TMP_ROOT/atuin-home"
  mkdir -p "$atuin_home/.config/atuin"
  ln -s "$DOTFILES/bashrc" "$atuin_home/.bashrc"
  ln -s "$DOTFILES/config/atuin/config.toml" "$atuin_home/.config/atuin/config.toml"
  HOME="$atuin_home" PATH="/opt/homebrew/bin:/usr/bin:/bin" bash -i <<'EOF' > /dev/null 2>&1 || true
echo visible_cmd
 echo space_secret_cmd
exit
EOF
  if [ ! -e "$atuin_home/.bash_history" ]; then
    pass "Atuin-active interactive bash writes nothing to ~/.bash_history"
  else
    fail "Atuin-active bash created ~/.bash_history"
  fi
fi

echo "==> Real Git + Lefthook two-remote pre-push & git commit -a tests"
public_bare="$TMP_ROOT/public.git"
private_bare="$TMP_ROOT/private.git"
work_repo="$TMP_ROOT/work-repo"
mkdir -p "$public_bare" "$private_bare" "$work_repo"

if (
  export GIT_CONFIG_GLOBAL=/dev/null
  export GIT_CONFIG_SYSTEM=/dev/null
  git init --bare -q "$public_bare"
  git init --bare -q "$private_bare"
  cd "$work_repo"
  git init -q
  git config user.name "Test User"
  git config user.email "12345+test@users.noreply.github.com"
  git remote add origin "$public_bare"
  git remote add private "$private_bare"
  mkdir -p .lefthook/pre-push tests
  cp "$DOTFILES/lefthook.yml" lefthook.yml
  cp "$DOTFILES/.lefthook/pre-push/check-commit-identity.sh" .lefthook/pre-push/check-commit-identity.sh
  cp "$DOTFILES/tests/check-commit-identity.sh" tests/check-commit-identity.sh
  chmod +x .lefthook/pre-push/check-commit-identity.sh tests/check-commit-identity.sh
  git add lefthook.yml .lefthook tests
  git commit -q -m "init"
  lefthook install -f > /dev/null

  # Push current clean branch to origin -> must succeed
  git push -q -u origin HEAD

  # Push a disallowed commit to a SECOND remote (private) first, then switch
  # back to main and push that branch to origin -> MUST STILL be blocked!
  git checkout -q -b leaked-branch
  GIT_AUTHOR_EMAIL="private@corp.example" git commit -q --allow-empty -m "bad author"
  git push -q --no-verify private leaked-branch
  git checkout -q -
  if git push -q origin leaked-branch 2> /dev/null; then
    echo "ERROR: push to origin of branch already on private remote was not blocked" >&2
    exit 1
  fi

  # Split fetch url / pushurl on origin: fetch from private_bare (which has the
  # disallowed commit) while pushing to an empty public bare repo -> MUST block!
  split_public_bare="$TMP_ROOT/split-public.git"
  git init --bare -q "$split_public_bare"
  git remote add split "$private_bare"
  git remote set-url --push split "$split_public_bare"
  git fetch -q split
  if git push -q split leaked-branch 2> /dev/null; then
    echo "ERROR: push to split pushurl with private commit was not blocked" >&2
    exit 1
  fi

  # Even if git config --local user.email is set to a private address, pushing
  # commits with that private address MUST still be blocked.
  git checkout -q -b private-local-branch
  git config --local user.email "private@corp.example"
  git commit -q --allow-empty -m "local private email"
  if git push -q origin private-local-branch 2> /dev/null; then
    echo "ERROR: push with private git config --local user.email was not blocked" >&2
    exit 1
  fi
  git config --local user.email "12345+test@users.noreply.github.com"
  git checkout -q -

  # Push a clean non-current branch to origin -> must succeed
  git checkout -q -b good-branch
  git commit -q --allow-empty -m "good commit"
  git checkout -q -
  git push -q origin good-branch
); then
  pass "installed Lefthook pre-push blocks disallowed commits across remotes, split pushurl, and private local user.email"
else
  fail "two-remote / split-pushurl / private-local-email Lefthook pre-push test failed"
fi

# Verify `git commit -a` works cleanly when pre-commit hook invokes tests/run.sh.
commit_repo="$TMP_ROOT/commit-a-repo"
mkdir -p "$commit_repo"
if (
  export GIT_CONFIG_GLOBAL=/dev/null
  export GIT_CONFIG_SYSTEM=/dev/null
  cd "$commit_repo"
  git init -q
  git config user.name "Test User"
  git config user.email "12345+test@users.noreply.github.com"
  echo "v1" > tracked.txt
  git add tracked.txt
  git commit -q -m "initial"
  cat > .git/hooks/pre-commit <<HOOK
#!/usr/bin/env bash
set -euo pipefail
bash "$DOTFILES/tests/run.sh" --hook-smoke
HOOK
  chmod +x .git/hooks/pre-commit
  echo "v2" > tracked.txt
  git commit -q -a -m "commit with -a through pre-commit hook"
); then
  pass "git commit -a succeeds when pre-commit hook invokes tests/run.sh"
else
  fail "git commit -a failed under pre-commit hook (GIT_INDEX_FILE leak)"
fi

echo ""
printf 'Results: %d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
