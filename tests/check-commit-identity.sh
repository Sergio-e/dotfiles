#!/usr/bin/env bash
# Pre-push check: verify author and committer emails on every outgoing commit
# so private or work addresses are never pushed to this public repo.
#
# Every outgoing commit's author and committer must use a GitHub noreply
# address (*@users.noreply.github.com). If `git config --local user.email` is
# set to a noreply address, it further narrows the allowed identity to that
# exact address; a non-noreply local user.email is never accepted.

set -euo pipefail

remote_name="${1:-}"
remote_url="${2:-}"
expected="$(git config --local --get user.email 2> /dev/null || true)"
zero="0000000000000000000000000000000000000000"
bad=0

check_email() {
  local email="$1"
  [[ "$email" == *@users.noreply.github.com ]] || return 1
  [ -z "$expected" ] || [ "$email" = "$expected" ]
}

check_revs() {
  local commits sha ae ce
  commits="$(git log --format='%h%x09%ae%x09%ce' "$@")"
  [ -n "$commits" ] || return 0
  while IFS=$'\t' read -r sha ae ce; do
    [ -n "$sha" ] || continue
    if ! check_email "$ae" || ! check_email "$ce"; then
      printf 'ERROR commit %s has disallowed identity (author=%s, committer=%s)\n' "$sha" "$ae" "$ce" >&2
      bad=1
    fi
  done <<< "$commits"
}

# Collect commit SHAs confirmed present at the actual push destination URL so a
# split fetch url / pushurl (or stale remote-tracking refs) can never hide
# unpushed commits. Fails closed: if destination refs cannot be established,
# checks the full history of the outgoing ref.
dest_loaded=0
dest_commits=()
load_dest_commits() {
  [ "$dest_loaded" -eq 0 ] || return 0
  dest_loaded=1
  local target="${remote_url:-$remote_name}"
  [ -n "$target" ] || return 0
  local ls_out sha _ref
  if ! ls_out="$(git ls-remote "$target" 2> /dev/null)"; then
    return 0
  fi
  [ -n "$ls_out" ] || return 0
  while read -r sha _ref; do
    [ -n "$sha" ] || continue
    if git cat-file -e "${sha}^{commit}" 2> /dev/null; then
      dest_commits+=("$sha")
    fi
  done <<< "$ls_out"
}

check_new_ref() {
  local local_sha="$1"
  load_dest_commits
  if [ "${#dest_commits[@]}" -gt 0 ]; then
    check_revs "$local_sha" --not "${dest_commits[@]}"
  else
    check_revs "$local_sha"
  fi
}

# Read standard Git pre-push ref lines from stdin when piped; if stdin had no
# ref lines (e.g. manual invocation), inspect commits ahead of upstream or
# commits not confirmed on the destination remote.
saw_ref=0
if [ ! -t 0 ]; then
  while read -r _local_ref local_sha _remote_ref remote_sha; do
    [ -n "${local_sha:-}" ] || continue
    saw_ref=1
    [ "$local_sha" = "$zero" ] && continue
    if [ "$remote_sha" = "$zero" ]; then
      check_new_ref "$local_sha"
    else
      check_revs "${remote_sha}..${local_sha}"
    fi
  done
fi

if [ "$saw_ref" -eq 0 ]; then
  if git rev-parse --verify '@{u}' > /dev/null 2>&1; then
    check_revs '@{u}..HEAD'
  else
    check_new_ref HEAD
  fi
fi

if [ "$bad" -ne 0 ]; then
  if [ -n "$expected" ] && [[ "$expected" == *@users.noreply.github.com ]]; then
    printf 'Expected author and committer email: %s\n' "$expected" >&2
  else
    printf 'Expected *@users.noreply.github.com for both author and committer.\n' >&2
  fi
  exit 1
fi
