#!/bin/bash
#
# Claude Code status line: model, folder, context used, and the 5-hour and
# 7-day quota used (shown once the first response arrives; absent on API keys).

jq_bin="$(command -v jq 2> /dev/null || true)"
[ -z "$jq_bin" ] && [ -x /opt/homebrew/bin/jq ] && jq_bin=/opt/homebrew/bin/jq
[ -n "$jq_bin" ] || exit 0

"$jq_bin" -r '
  def pct(x): if x == null then empty else "\(x | floor)%" end;
  [ .model.display_name,
    (.workspace.current_dir // .cwd // empty | if . == "/" then . else split("/") | last end),
    ("ctx " + pct(.context_window.used_percentage)),
    ("5h " + pct(.rate_limits.five_hour.used_percentage)),
    ("7d " + pct(.rate_limits.seven_day.used_percentage))
  ] | map(select(. != null)) | join(" · ")'
